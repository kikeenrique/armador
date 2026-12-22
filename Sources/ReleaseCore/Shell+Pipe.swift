//
//  Shell+Pipe.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  swift-subprocess has no pipeline API, so this process is the link: it reads the producer's output and
//  writes it to the consumer, each child in a task of its own. The two never share one OS pipe, because a
//  consumer on such a pipe sees end-of-file only when every process holding its write end has closed it,
//  and a process the producer left behind may never do so.
//

import Foundation
import Subprocess

extension Shell {
    /// Run `first 2>&1 | second` with pipefail semantics: `first`'s combined stdout+stderr feeds
    /// `second`'s stdin; `second`'s combined output streams to this process's stderr and is returned.
    /// Throws `CommandError` for whichever process exits non-zero, `first` checked first.
    ///
    /// - Both `first` and `second` inherit this process's environment, plus ``TuistLaunchEnvironment``'s
    ///   variables for a `tuist`.
    /// - `echo` logs `→ <first> … | <second> …` through `ArmadorLog.diagnostics` first, shown through
    ///   ``CommandEchoRedaction``.
    /// - A program that cannot be launched counts as exiting 127 (not found) or 126 (not runnable), as
    ///   `env` reports them; the launch error's text goes to this process's stderr.
    /// - This process reads `first`'s output and passes it on to `second`, byte for byte. With a
    ///   `lineFilter`, `second` reads only the lines the filter admits, in order (``ShellLineForwarding``),
    ///   and a line it refuses is printed nowhere.
    /// - `second`'s input ends when `first` exits, even if a process `first` started still holds its
    ///   output; what such a process writes afterwards is lost.
    /// - A `second` that stops reading before `first`'s output ends is a failure even when both exit 0:
    ///   the error names `second`, has ``CommandError/closedInputEarly`` set and carries SIGPIPE's number,
    ///   what a shell would have ended `first` with. `second` is waited for either way. A process that has
    ///   not called ``BrokenPipe/failsTheWrite()`` is ended by SIGPIPE instead.
    @discardableResult
    public static func pipe(_ first: String,
                            _ firstArguments: [String],
                            into second: String,
                            _ secondArguments: [String],
                            lineFilter: (any ShellLineFilter)? = nil,
                            echo: Bool = true) async throws -> String {
        if echo {
            let line = "→ \(CommandEchoRedaction.line(first, firstArguments)) | \(CommandEchoRedaction.line(second, secondArguments))"
            ArmadorLog.diagnostics.info("\(line)")
        }

        let producer = try Configuration(
            executable: executable(for: first),
            arguments: Arguments(firstArguments),
            environment: environment(for: first, merging: [:]),
            platformOptions: boundedPlatformOptions()
        )
        let consumer = try Configuration(
            executable: executable(for: second),
            arguments: Arguments(secondArguments),
            environment: environment(for: second, merging: [:]),
            platformOptions: boundedPlatformOptions()
        )
        let outcome = try await relay(producer, named: first, into: consumer, through: lineFilter)
        let text = String(data: outcome.captured, encoding: .utf8) ?? ""
        guard outcome.producerCode == 0 else {
            throw CommandError(executable: first, arguments: firstArguments, exitCode: outcome.producerCode, output: text)
        }
        guard outcome.consumerCode == 0 else {
            throw CommandError(executable: second, arguments: secondArguments, exitCode: outcome.consumerCode, output: text)
        }
        guard !outcome.wasCutShort else {
            throw CommandError(executable: second,
                               arguments: secondArguments,
                               exitCode: SIGPIPE,
                               output: text,
                               closedInputEarly: true)
        }
        return text
    }

    /// The two children with this process between them: the producer's combined output is read here and
    /// written to the consumer's stdin, whole or, with a `filter`, only the lines it admits. The stream
    /// between the two ends when the producer's output does, when the producer has exited and what its
    /// pipe held is read, or when it could not be launched, so the consumer always sees end-of-file.
    static func relay(_ producer: Configuration,
                      named first: String,
                      into consumer: Configuration,
                      through filter: (any ShellLineFilter)?) async throws -> ShellPipeOutcome {
        let (admitted, continuation) = AsyncStream<Data>.makeStream()
        let delivery = ShellPipeDelivery()
        async let producerExit = exitCode(launching: first) {
            defer {
                continuation.finish()
            }
            let result = try await Subprocess.run(
                producer,
                input: .currentStandardInput,
                output: .sequence,
                error: .combinedWithOutput
            ) { execution in
                await forward(execution.standardOutput, through: filter, into: continuation, delivery: delivery)
            }
            return result.terminationStatus
        }
        // Finished as soon as the consumer stops reading, so the producer's side learns it on its next
        // piece of output instead of queueing bytes nobody will take.
        let input = ShellChildInput(chunks: admitted) {
            await delivery.cutShort()
            continuation.finish()
        }
        async let consumerRun = consume(consumer, input: input) {
            continuation.finish()
        }

        let producerCode = try await producerExit
        let (consumerCode, captured) = try await consumerRun
        return await ShellPipeOutcome(producerCode: producerCode,
                                      consumerCode: consumerCode,
                                      captured: captured,
                                      wasCutShort: delivery.wasCutShort)
    }

    /// Passes `output` on until its end: each chunk as it arrives, so a line still being written is not
    /// held back; or, with a `filter`, the admitted lines of each chunk, then the admitted last line if the
    /// output ended without a terminator.
    ///
    /// Without a filter, the read stops once the consumer has exited or closed its input: the producer's
    /// pipe then closes and SIGPIPE ends a producer that keeps printing, as in a shell pipe. With one, the
    /// output is read to its end whatever the consumer does. Output that has nowhere to go is recorded in
    /// `delivery`.
    static func forward(_ output: SubprocessOutputSequence,
                        through filter: (any ShellLineFilter)?,
                        into continuation: AsyncStream<Data>.Continuation,
                        delivery: ShellPipeDelivery) async {
        var forwarding = filter.map { ShellLineForwarding(filter: $0) }
        do {
            for try await buffer in output {
                let chunk = Data(buffer: buffer)
                let admitted = forwarding?.admitted(from: chunk) ?? chunk
                guard !admitted.isEmpty else {
                    continue
                }
                if case .terminated = continuation.yield(admitted) {
                    await delivery.cutShort()
                    if forwarding == nil {
                        return
                    }
                }
            }
        } catch {
            // The read ends here, as `readToEnd`'s does; what was admitted so far was already yielded.
        }
        if let remainder = forwarding?.admittedRemainder(), !remainder.isEmpty,
           case .terminated = continuation.yield(remainder) {
            await delivery.cutShort()
        }
    }

    /// Runs the pipe's consumer on `input`, streaming and capturing its combined output. `onEnd` runs once
    /// it has exited or could not be launched.
    static func consume(_ consumer: Configuration,
                        input: ShellChildInput,
                        onEnd: @Sendable () -> Void) async throws -> (Int32, Data) {
        defer {
            onEnd()
        }
        var captured = Data()
        let code = try await exitCode(launching: consumer.executable.description) {
            let result = try await Subprocess.run(
                consumer,
                input: input,
                output: .sequence,
                error: .combinedWithOutput
            ) { execution in
                await readToEnd(execution.standardOutput, echoesToStandardError: true)
            }
            captured = result.closureResult
            return result.terminationStatus
        }
        return (code, captured)
    }

    /// The exit code of the child `launch` runs, with a launch failure turned into 127/126 and its
    /// text written to this process's stderr.
    static func exitCode(launching program: String,
                         _ launch: () async throws -> TerminationStatus) async throws -> Int32 {
        do {
            return try await exitCode(of: launch())
        } catch let error as SubprocessError {
            guard let code = launchFailureExitCode(error) else {
                throw error
            }
            ArmadorLogStream.write(.standardError, "\(program): \(error.description)\n")
            return code
        }
    }
}
