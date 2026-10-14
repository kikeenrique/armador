//
//  Shell+Run.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `Shell.run`, on swift-subprocess (TC-155). It replaced a synchronous `run` built on Foundation's
//  `Process` and our own pipe reader, keeping its parameters and its `CommandError` contract.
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
    /// - `environment` is MERGED over this process's environment (empty inherits it unchanged).
    /// - `echo` logs `→ <command>` through `ArmadorLog.diagnostics` first.
    /// - `stream` copies the captured output to this process's stderr live, so long builds aren't
    ///   silent; `false` captures only — for output that is *data* to parse, not progress to watch
    ///   (`axe describe-ui` JSON), so it doesn't flood the console.
    /// - `mergeStandardError: false` captures stdout only and passes the command's stderr through to
    ///   this process's stderr — for a capture written somewhere that must hold only stdout: `log
    ///   show`'s "Filtering the log data using …" banner used to land as the first line of the sim-logs
    ///   NDJSON archive (B4 P80).
    /// - `input` feeds a file to the command's stdin (`armador test`'s second xcsift pass reads the
    ///   saved raw log this way); `nil` leaves stdin inherited.
    /// - `inputLineFilter` feeds only the lines of `input` the filter admits (``ShellLineForwarding``),
    ///   read whole into memory first; the file itself is not changed. Ignored without an `input`.
    /// - `timeout` (seconds) stops a command still running at the deadline with SIGTERM to the
    ///   launched process, then SIGKILL 5 s later, and throws `CommandError` with `timedOutAfter` set;
    ///   `nil` waits for as long as the command runs. Users: the `.xcresult` reads behind the timing
    ///   line (TC-75), the simulator boot wait (TC-114), the PR comment's `gh` calls.
    ///
    /// The capture has no size limit. A program that cannot be launched throws `CommandError` with exit
    /// 127 (not found) or 126 (not runnable) — what `/usr/bin/env`, which every child was launched
    /// through before TC-155, exited with — and the launch error's text where the command's stderr
    /// would have gone.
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
            ArmadorLog.diagnostics.info("→ \(executable) \(arguments.joined(separator: " "))")
        }
        let configuration = Configuration(
            executable: Self.executable(for: executable),
            arguments: Arguments(arguments),
            environment: Self.environment(merging: environment),
            platformOptions: boundedPlatformOptions()
        )

        let outcome: ShellCapture
        do {
            outcome = if let input, let inputLineFilter {
                try await capture(configuration,
                                  input: .data(filteredLines(of: input, through: inputLineFilter)),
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
                FileHandle.standardError.write(Data(message.utf8))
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
