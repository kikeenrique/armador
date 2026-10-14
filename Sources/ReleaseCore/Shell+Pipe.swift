//
//  Shell+Pipe.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `Shell.pipe`, on swift-subprocess (TC-155). swift-subprocess has no pipeline API, so the link
//  between the two children is a pipe wired by hand, and each child runs in a task of its own. It
//  replaced a synchronous `pipe` built on Foundation's `Process`, keeping its parameters and its
//  `CommandError` contract. With a `lineFilter` the producer's output is read by this process instead and
//  only the admitted lines are written on to the consumer (`ShellLineForwarding`) — how `armador build`
//  keeps Tuist's post-build lines out of xcsift (`XcodebuildOutputBoundary`).
//

import Foundation
import Subprocess
#if canImport(System)
    import System
#else
    import SystemPackage
#endif

extension Shell {
    /// Run `first 2>&1 | second` with pipefail semantics: `first`'s combined stdout+stderr feeds
    /// `second`'s stdin; `second`'s combined output streams to this process's stderr and is returned.
    /// Throws `CommandError` for whichever process exits non-zero, `first` checked first. This is the
    /// `tuist xcodebuild … | xcsift` contract the build/test tasks rely on (ADR-0022).
    ///
    /// - A non-empty `producerEnvironment` REPLACES `first`'s whole environment; empty inherits this
    ///   process's. `second` always inherits this process's environment. No armador command passes one
    ///   today (the build's TC-103 use was retired with `--verbose`).
    /// - `echo` logs `→ <first> … | <second> …` through `ArmadorLog.diagnostics` first.
    /// - A program that cannot be launched counts as exiting 127 (not found) or 126 (not runnable), as
    ///   under `/usr/bin/env`; the launch error's text goes to this process's stderr.
    /// - A `lineFilter` puts this process between the two: it reads `first`'s output, and `second` reads
    ///   only the lines the filter admits, unchanged and in order (``ShellLineForwarding``). A line it
    ///   refuses is printed nowhere. Without one, the two children share a plain OS pipe, as before.
    @discardableResult
    public static func pipe(_ first: String,
                            _ firstArguments: [String],
                            into second: String,
                            _ secondArguments: [String],
                            producerEnvironment: [String: String] = [:],
                            lineFilter: (any ShellLineFilter)? = nil,
                            echo: Bool = true) async throws -> String {
        if echo {
            let line = "→ \(first) \(firstArguments.joined(separator: " ")) | \(second) \(secondArguments.joined(separator: " "))"
            ArmadorLog.diagnostics.info("\(line)")
        }

        let producer = Configuration(
            executable: executable(for: first),
            arguments: Arguments(firstArguments),
            environment: environment(replacingWith: producerEnvironment),
            platformOptions: boundedPlatformOptions()
        )
        let consumer = Configuration(
            executable: executable(for: second),
            arguments: Arguments(secondArguments),
            environment: .inherit,
            platformOptions: boundedPlatformOptions()
        )
        let outcome = if let lineFilter {
            try await runFiltered(producer, named: first, into: consumer, through: lineFilter)
        } else {
            try await runLinked(producer, named: first, into: consumer)
        }
        let text = String(data: outcome.captured, encoding: .utf8) ?? ""
        guard outcome.producerCode == 0 else {
            throw CommandError(executable: first, arguments: firstArguments, exitCode: outcome.producerCode, output: text)
        }
        guard outcome.consumerCode == 0 else {
            throw CommandError(executable: second, arguments: secondArguments, exitCode: outcome.consumerCode, output: text)
        }
        return text
    }

    /// The two children joined by one OS pipe: the producer's combined output IS the consumer's stdin.
    static func runLinked(_ producer: Configuration,
                          named first: String,
                          into consumer: Configuration) async throws -> ShellPipeOutcome {
        // Each end is handed to its child with `closeAfterSpawningProcess`, so this process keeps
        // neither: the consumer sees end-of-file when the producer exits, and the producer is not left
        // writing into a pipe nobody reads. swift-subprocess closes an end on a failed launch too.
        let link = try FileDescriptor.pipe()
        async let producerExit = exitCode(launching: first) {
            let result = try await Subprocess.run(
                producer,
                input: .currentStandardInput,
                output: .fileDescriptor(link.writeEnd, closeAfterSpawningProcess: true),
                error: .combinedWithOutput
            )
            return result.terminationStatus
        }
        async let consumerRun = consume(consumer, input: .fileDescriptor(link.readEnd, closeAfterSpawningProcess: true))

        let producerCode = try await producerExit
        let (consumerCode, captured) = try await consumerRun
        return ShellPipeOutcome(producerCode: producerCode, consumerCode: consumerCode, captured: captured)
    }

    /// The two children with this process between them: the producer's combined output is read here,
    /// split into lines, and only the lines `filter` admits are written to the consumer's stdin. The
    /// stream between the two ends when the producer's output does — or when it could not be launched —
    /// so the consumer always sees end-of-file.
    static func runFiltered(_ producer: Configuration,
                            named first: String,
                            into consumer: Configuration,
                            through filter: any ShellLineFilter) async throws -> ShellPipeOutcome {
        let (admitted, continuation) = AsyncStream<Data>.makeStream()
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
                await forward(execution.standardOutput, through: filter, into: continuation)
            }
            return result.terminationStatus
        }
        async let consumerRun = consume(consumer, input: .sequence(admitted))

        let producerCode = try await producerExit
        let (consumerCode, captured) = try await consumerRun
        return ShellPipeOutcome(producerCode: producerCode, consumerCode: consumerCode, captured: captured)
    }

    /// Reads `output` to its end — always, so the producer never blocks on a full pipe — and yields the
    /// admitted lines of each chunk, then the admitted last line if the output ended without a terminator.
    static func forward(_ output: SubprocessOutputSequence,
                        through filter: any ShellLineFilter,
                        into continuation: AsyncStream<Data>.Continuation) async {
        var forwarding = ShellLineForwarding(filter: filter)
        do {
            for try await buffer in output {
                let admitted = forwarding.admitted(from: Data(buffer: buffer))
                if !admitted.isEmpty {
                    continuation.yield(admitted)
                }
            }
        } catch {
            // The read ends here, as `readToEnd`'s does; what was admitted so far was already yielded.
        }
        let remainder = forwarding.admittedRemainder()
        if !remainder.isEmpty {
            continuation.yield(remainder)
        }
    }

    /// Runs the pipe's consumer on `input`, streaming and capturing its combined output.
    static func consume(_ consumer: Configuration, input: some InputProtocol) async throws -> (Int32, Data) {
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
            FileHandle.standardError.write(Data("\(program): \(error.description)\n".utf8))
            return code
        }
    }
}
