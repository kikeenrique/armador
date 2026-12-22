//
//  Shell+Run.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Subprocess
#if canImport(System)
    import System
#else
    import SystemPackage
#endif

extension Shell {
    /// Run `executable` with `arguments`, returning the captured combined stdout+stderr. Throws
    /// `CommandError` on a non-zero exit.
    ///
    /// - `executable` is a name looked up on the child environment's `PATH`, or a path when it holds a `/`.
    /// - `environment` is MERGED over this process's environment (empty inherits it unchanged); a
    ///   `tuist` launch also gets ``TuistLaunchEnvironment``'s variables, under `environment`.
    /// - `echo` logs `→ <command>` through `ArmadorLog.diagnostics` first: the program and its arguments,
    ///   never the environment, so a variable's value (the signing team) stays out of the log. The
    ///   arguments are shown through ``CommandEchoRedaction``: a team or key value as `[REDACTED]`, the
    ///   home folder as `~`; the program receives them unchanged.
    /// - `stream` copies the captured output to this process's stderr live, so long builds aren't
    ///   silent; `false` captures only — for output that is *data* to parse, not progress to watch
    ///   (`manzanero tree` JSON), so it doesn't flood the console.
    /// - `mergeStandardError: false` captures stdout only and passes the command's stderr through to
    ///   this process's stderr — for a capture that must hold only data (`log show` prints a
    ///   "Filtering the log data using …" banner on stderr that must not open the sim-logs archive).
    /// - `input` feeds a file to the command's stdin; `nil` leaves stdin inherited.
    /// - `inputLineFilter` feeds only the lines of `input` the filter admits (``ShellLineForwarding``),
    ///   read whole into memory first; the file itself is not changed. Ignored without an `input`. A
    ///   command that does not read them all is judged by its exit code, as with the file itself, once
    ///   ``BrokenPipe/failsTheWrite()`` has been called.
    /// - `timeout` (seconds) stops a command still running at the deadline with SIGTERM to the
    ///   launched process, then SIGKILL 5 s later, and throws `CommandError` with `timedOutAfter` set;
    ///   `nil` waits for as long as the command runs.
    ///
    /// The capture has no size limit. A program that cannot be launched throws `CommandError` with exit
    /// 127 (not found) or 126 (not runnable), as `env` reports them, and the launch error's text where
    /// the command's stderr would have gone.
    @discardableResult
    public static func run(_ executable: String,
                           _ arguments: [String],
                           environment: [String: String] = [:],
                           echo: Bool = true,
                           stream: Bool = true,
                           mergeStandardError: Bool = true,
                           input: URL? = nil,
                           inputLineFilter: (any ShellLineFilter)? = nil,
                           timeout: TimeInterval? = nil) async throws -> String {
        if echo {
            ArmadorLog.diagnostics.info("→ \(CommandEchoRedaction.line(executable, arguments))")
        }
        let configuration = try Configuration(
            executable: Self.executable(for: executable),
            arguments: Arguments(arguments),
            environment: Self.environment(for: executable, merging: environment),
            platformOptions: boundedPlatformOptions()
        )

        let outcome: ShellCapture
        do {
            outcome = if let input, let inputLineFilter {
                try await capture(configuration,
                                  input: ShellChildInput(filteredLines(of: input, through: inputLineFilter)),
                                  mergeStandardError: mergeStandardError,
                                  stream: stream,
                                  timeout: timeout)
            } else {
                try await capture(configuration,
                                  input: standardInput(reading: input),
                                  mergeStandardError: mergeStandardError,
                                  stream: stream,
                                  timeout: timeout)
            }
        } catch let error as SubprocessError {
            guard let exitCode = launchFailureExitCode(error) else {
                throw error
            }
            let message = "\(executable): \(error.description)\n"
            if !mergeStandardError || stream {
                ArmadorLogStream.write(.standardError, message)
            }
            throw CommandError(executable: executable,
                               arguments: arguments,
                               exitCode: exitCode,
                               output: mergeStandardError ? message : "")
        }

        let output = String(data: outcome.output, encoding: .utf8) ?? ""
        guard outcome.status.isSuccess, !outcome.timedOut else {
            throw CommandError(
                executable: executable,
                arguments: arguments,
                exitCode: exitCode(of: outcome.status),
                output: output,
                timedOutAfter: outcome.timedOut ? timeout : nil
            )
        }
        return output
    }

    /// The child's stdin: `file`, opened here and closed once the child has it, or — `nil` — this
    /// process's own stdin, inherited.
    static func standardInput(reading file: URL?) throws -> FileDescriptorInput {
        guard let file else {
            return .currentStandardInput
        }
        return try .fileDescriptor(FileDescriptor.open(FilePath(file.path), .readOnly), closeAfterSpawningProcess: true)
    }

    /// The lines of `file` that `filter` admits, byte for byte.
    static func filteredLines(of file: URL, through filter: any ShellLineFilter) throws -> Data {
        var forwarding = ShellLineForwarding(filter: filter)
        return try forwarding.admittedLines(of: Data(contentsOf: file))
    }

    /// ``capture(_:input:error:stream:timeout:)`` with stderr merged into the capture or passed through.
    static func capture(_ configuration: Configuration,
                        input: some InputProtocol,
                        mergeStandardError: Bool,
                        stream: Bool,
                        timeout: TimeInterval?) async throws -> ShellCapture {
        if mergeStandardError {
            try await capture(configuration, input: input, error: .combinedWithOutput, stream: stream, timeout: timeout)
        } else {
            try await capture(configuration, input: input, error: .currentStandardError, stream: stream, timeout: timeout)
        }
    }

    /// Platform options whose teardown — run by swift-subprocess when the calling task is cancelled —
    /// is the bounded stop, so a cancelled run ends the child the way a timed-out one does.
    static func boundedPlatformOptions() -> PlatformOptions {
        var options = PlatformOptions()
        options.teardownSequence = boundedStop
        return options
    }

    /// Launches `configuration` with its stdout read through a sequence (and stderr routed by `error`),
    /// and reads it to its end under `timeout`. Generic over the stderr routing because merged and
    /// passed-through stderr are different swift-subprocess types.
    static func capture(_ configuration: Configuration,
                        input: some InputProtocol,
                        error: some ErrorOutputProtocol,
                        stream: Bool,
                        timeout: TimeInterval?) async throws -> ShellCapture {
        let result = try await Subprocess.run(configuration,
                                              input: input,
                                              output: .sequence,
                                              error: error) { execution in
            await readToEnd(execution, echoesToStandardError: stream, timeout: timeout)
        }
        return ShellCapture(status: result.terminationStatus,
                            output: result.closureResult.output,
                            timedOut: result.closureResult.timedOut)
    }
}
