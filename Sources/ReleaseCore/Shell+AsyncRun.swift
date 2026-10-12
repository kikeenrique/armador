//
//  Shell+AsyncRun.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The async `Shell.run`, on swift-subprocess (TC-155). Same parameters and the same `CommandError`
//  contract as the sync `run` in Shell.swift, which stays until its callers move over.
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
    /// `CommandError` on a non-zero exit. The async form of the sync `run` — every parameter means
    /// what it means there:
    ///
    /// - `executable` is a name looked up on the child environment's `PATH`, or a path when it holds a `/`.
    /// - `environment` is MERGED over this process's environment (empty inherits it unchanged).
    /// - `echo` logs `→ <command>` through `ArmadorLog.diagnostics` first.
    /// - `stream` copies the captured output to this process's stderr live; `false` captures only.
    /// - `mergeStandardError: false` captures stdout only and passes the command's stderr through.
    /// - `input` feeds a file to the command's stdin; `nil` leaves stdin inherited.
    /// - `timeout` (seconds) stops a command still running at the deadline with SIGTERM, then SIGKILL
    ///   5 s later, and throws `CommandError` with `timedOutAfter` set.
    ///
    /// A program that cannot be launched throws `CommandError` with exit 127 (not found) or 126 (not
    /// runnable) — what `/usr/bin/env`, which the sync `run` launched every child through, exited with —
    /// and the launch error's text where the command's stderr would have gone.
    @discardableResult
    public static func run(_ executable: String,
                           _ arguments: [String],
                           environment: [String: String] = [:],
                           echo: Bool = true,
                           stream: Bool = true,
                           mergeStandardError: Bool = true,
                           input: URL? = nil,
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
        let standardInput = try standardInput(reading: input)

        let outcome: ShellCapture
        do {
            outcome = if mergeStandardError {
                try await capture(configuration,
                                  input: standardInput,
                                  error: .combinedWithOutput,
                                  stream: stream,
                                  timeout: timeout)
            } else {
                try await capture(configuration,
                                  input: standardInput,
                                  error: .currentStandardError,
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
    /// process's own stdin, inherited as the sync `run` left it.
    static func standardInput(reading file: URL?) throws -> FileDescriptorInput {
        guard let file else {
            return .currentStandardInput
        }
        return try .fileDescriptor(FileDescriptor.open(FilePath(file.path), .readOnly), closeAfterSpawningProcess: true)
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
                        input: FileDescriptorInput,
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
