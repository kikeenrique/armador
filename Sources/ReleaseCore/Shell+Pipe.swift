//
//  Shell+Pipe.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `Shell.pipe`, on swift-subprocess (TC-155). swift-subprocess has no pipeline API, so the link
//  between the two children is a pipe wired by hand, and each child runs in a task of its own. It
//  replaced a synchronous `pipe` built on Foundation's `Process`, keeping its parameters and its
//  `CommandError` contract.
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
    ///   process's. `second` always inherits this process's environment (TC-103).
    /// - `echo` logs `→ <first> … | <second> …` through `ArmadorLog.diagnostics` first.
    /// - A program that cannot be launched counts as exiting 127 (not found) or 126 (not runnable), as
    ///   under `/usr/bin/env`; the launch error's text goes to this process's stderr.
    @discardableResult
    public static func pipe(_ first: String,
                            _ firstArguments: [String],
                            into second: String,
                            _ secondArguments: [String],
                            producerEnvironment: [String: String] = [:],
                            echo: Bool = true) async throws -> String {
        if echo {
            let line = "→ \(first) \(firstArguments.joined(separator: " ")) | \(second) \(secondArguments.joined(separator: " "))"
            ArmadorLog.diagnostics.info("\(line)")
        }

        // Each end is handed to its child with `closeAfterSpawningProcess`, so this process keeps
        // neither: the consumer sees end-of-file when the producer exits, and the producer is not left
        // writing into a pipe nobody reads. swift-subprocess closes an end on a failed launch too.
        let link = try FileDescriptor.pipe()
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

        async let producerExit = exitCode(launching: first) {
            let result = try await Subprocess.run(
                producer,
                input: .currentStandardInput,
                output: .fileDescriptor(link.writeEnd, closeAfterSpawningProcess: true),
                error: .combinedWithOutput
            )
            return result.terminationStatus
        }
        async let consumerRun = consume(consumer, from: link.readEnd)

        let producerCode = try await producerExit
        let (consumerCode, captured) = try await consumerRun
        let text = String(data: captured, encoding: .utf8) ?? ""
        guard producerCode == 0 else {
            throw CommandError(executable: first, arguments: firstArguments, exitCode: producerCode, output: text)
        }
        guard consumerCode == 0 else {
            throw CommandError(executable: second, arguments: secondArguments, exitCode: consumerCode, output: text)
        }
        return text
    }

    /// Runs the pipe's consumer on `readEnd`, streaming and capturing its combined output.
    static func consume(_ consumer: Configuration, from readEnd: FileDescriptor) async throws -> (Int32, Data) {
        var captured = Data()
        let code = try await exitCode(launching: consumer.executable.description) {
            let result = try await Subprocess.run(
                consumer,
                input: .fileDescriptor(readEnd, closeAfterSpawningProcess: true),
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
