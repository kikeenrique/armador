//
//  Shell.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The one place the CLI shells out to external tools (`tuist`/`xcodebuild`/`altool`/`gh`) — arguments
//  are passed as an array (no shell-string interpolation), so the "no inline xcodebuild, one source of
//  truth" rule holds while the orchestration stays Swift, not string munging (ADR-0020 facet e).
//

import Foundation

public enum Shell {
    /// Run `executable` (resolved via `/usr/bin/env` on `PATH`) with `arguments`, returning the
    /// captured combined stdout+stderr. Throws `CommandError` on a non-zero exit. By default the
    /// output also streams to this process's stderr live (so long builds aren't silent); pass
    /// `stream: false` to capture only — for commands whose output is *data* to parse, not progress
    /// to watch (e.g. `axe describe-ui` JSON), so it doesn't flood the console.
    ///
    /// Pass `mergeStandardError: false` when the captured text is written somewhere that must hold
    /// **only** the command's stdout — `log show`'s "Filtering the log data using …" banner used to
    /// land as the first line of the sim-logs NDJSON archive, which is not valid JSON and inflated
    /// the entry count past its own "nothing matched" hint (B4 P80). The command's stderr is passed
    /// through to this process's stderr instead of being swallowed.
    ///
    /// Pass `input` to feed a file to the command's stdin — `armador test`'s second xcsift pass reads
    /// the saved raw log this way and keeps its JSON as data (`stream: false`), where ``pipe(_:_:into:_:echo:)``
    /// would echo the whole document into the lane's log. `nil` (the default) leaves stdin inherited,
    /// exactly as before the parameter existed.
    ///
    /// Pass `timeout` (seconds) to bound a best-effort read: a command still running at the deadline is
    /// sent SIGTERM (SIGKILL if it is still alive 5 s later) and the call throws `CommandError` with
    /// ``CommandError/timedOutAfter`` set. `nil` (the default) waits for as long as the command runs.
    /// The first user is the timing line's `.xcresult` read, which must never hold up — or change the
    /// colour of — a finished test lane (TC-75); the simulator boot wait is bounded the same way (TC-114).
    @discardableResult
    public static func run(_ executable: String,
                           _ arguments: [String],
                           environment: [String: String] = [:],
                           echo: Bool = true,
                           stream: Bool = true,
                           mergeStandardError: Bool = true,
                           input: URL? = nil,
                           timeout: TimeInterval? = nil) throws -> String {
        if echo {
            FileHandle.standardError.write(Data("→ \(executable) \(arguments.joined(separator: " "))\n".utf8))
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [executable] + arguments
        if !environment.isEmpty {
            process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }
        }

        if let input {
            process.standardInput = try FileHandle(forReadingFrom: input)
        }

        let pipe = Pipe()
        process.standardOutput = pipe
        // Separated only on request: every other caller reads the combined text, and a command's
        // error message is usually the most useful part of what it printed.
        let errorPipe = mergeStandardError ? pipe : Pipe()
        process.standardError = errorPipe
        if !mergeStandardError {
            errorPipe.fileHandleForReading.readabilityHandler = { fileHandle in
                let data = fileHandle.availableData
                guard !data.isEmpty else {
                    return
                }
                FileHandle.standardError.write(data)
            }
        }

        // The readability callback runs on a background queue, so the buffer it appends to must be
        // thread-safe (Swift 6 concurrency checking enforces this).
        let collector = OutputCollector()
        let handle = pipe.fileHandleForReading
        handle.readabilityHandler = { fileHandle in
            let data = fileHandle.availableData
            guard !data.isEmpty else {
                return
            }
            collector.append(data)
            if stream {
                FileHandle.standardError.write(data)
            }
        }

        try process.run()
        var timedOut = false
        if let timeout {
            timedOut = stop(process, after: timeout)
        }
        process.waitUntilExit()
        handle.readabilityHandler = nil
        if !mergeStandardError {
            errorPipe.fileHandleForReading.readabilityHandler = nil
        }
        // Drain anything buffered after the last readability callback.
        let remainder = handle.readDataToEndOfFile()
        if !remainder.isEmpty {
            collector.append(remainder)
            if stream {
                FileHandle.standardError.write(remainder)
            }
        }

        let output = String(data: collector.data, encoding: .utf8) ?? ""
        guard process.terminationStatus == 0, !timedOut else {
            throw CommandError(
                executable: executable,
                arguments: arguments,
                exitCode: process.terminationStatus,
                output: output,
                timedOutAfter: timedOut ? timeout : nil
            )
        }
        return output
    }

    /// Wait up to `timeout` seconds for `process` to exit; if it is still running then, send SIGTERM,
    /// and SIGKILL if it outlives a short grace period — a command that ignores SIGTERM must not turn
    /// the bound back into an unbounded `waitUntilExit()`. Returns whether the bound was hit.
    /// Internal to `Shell`; split out of ``run(_:_:environment:echo:stream:mergeStandardError:input:timeout:)``
    /// only to keep that body readable.
    static func stop(_ process: Process, after timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning, Date() < deadline {
            Thread.sleep(forTimeInterval: 0.05)
        }
        guard process.isRunning else {
            return false
        }
        process.terminate()
        let grace = Date().addingTimeInterval(5)
        while process.isRunning, Date() < grace {
            Thread.sleep(forTimeInterval: 0.05)
        }
        if process.isRunning {
            kill(process.processIdentifier, SIGKILL)
        }
        return true
    }

    /// Run `first 2>&1 | second` with pipefail semantics: `first`'s combined stdout+stderr feeds
    /// `second`'s stdin; `second`'s combined output streams to this process's stderr and is returned.
    /// Throws `CommandError` for whichever process exits non-zero (`first` checked first). This is the
    /// `tuist xcodebuild … | xcsift` contract the build/test tasks rely on (ADR-0022).
    ///
    /// A non-empty `producerEnvironment` REPLACES `first`'s whole environment (build it from
    /// ``EnvironmentVariables/removing(_:from:)``); empty, the default, inherits this process's, as
    /// before the parameter existed (the empty-means-inherit convention of `run`'s `environment`).
    /// `second` always inherits this process's environment — the build path strips `GITHUB_ACTIONS`
    /// from the Tuist producer only, and xcsift keeps it (TC-103).
    @discardableResult
    public static func pipe(_ first: String,
                            _ firstArguments: [String],
                            into second: String,
                            _ secondArguments: [String],
                            producerEnvironment: [String: String] = [:],
                            echo: Bool = true) throws -> String {
        if echo {
            let line = "→ \(first) \(firstArguments.joined(separator: " ")) | \(second) \(secondArguments.joined(separator: " "))\n"
            FileHandle.standardError.write(Data(line.utf8))
        }

        let producer = Process()
        producer.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        producer.arguments = [first] + firstArguments
        if !producerEnvironment.isEmpty {
            producer.environment = producerEnvironment
        }

        let consumer = Process()
        consumer.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        consumer.arguments = [second] + secondArguments

        let link = Pipe()
        producer.standardOutput = link
        producer.standardError = link
        consumer.standardInput = link

        let output = Pipe()
        consumer.standardOutput = output
        consumer.standardError = output

        let collector = OutputCollector()
        let handle = output.fileHandleForReading
        handle.readabilityHandler = { fileHandle in
            let data = fileHandle.availableData
            guard !data.isEmpty else {
                return
            }
            collector.append(data)
            FileHandle.standardError.write(data)
        }

        try producer.run()
        try consumer.run()
        // Both children now hold their own descriptors; close the parent's write end so the consumer
        // sees EOF when the producer exits (otherwise the pipe never closes and the consumer hangs).
        try? link.fileHandleForWriting.close()

        producer.waitUntilExit()
        consumer.waitUntilExit()
        handle.readabilityHandler = nil
        let remainder = handle.readDataToEndOfFile()
        if !remainder.isEmpty {
            collector.append(remainder)
            FileHandle.standardError.write(remainder)
        }

        let text = String(data: collector.data, encoding: .utf8) ?? ""
        guard producer.terminationStatus == 0 else {
            throw CommandError(
                executable: first,
                arguments: firstArguments,
                exitCode: producer.terminationStatus,
                output: text
            )
        }
        guard consumer.terminationStatus == 0 else {
            throw CommandError(
                executable: second,
                arguments: secondArguments,
                exitCode: consumer.terminationStatus,
                output: text
            )
        }
        return text
    }
}
