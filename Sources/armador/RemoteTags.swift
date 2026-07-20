//
//  RemoteTags.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Network/process machinery for `armador deps-outdated` (ADR-0022, from the deps-outdated script):
//  a timeout-guarded command runner and a concurrent, per-URL-cached `git ls-remote` tag fetcher.
//  Kept in the executable target (impure — spawns processes, hits the network); the pure tag/semver
//  parsing lives in `ArmadorCore` (`Semver`). Not routed through `ReleaseCore.Shell` because these
//  need a hard per-call timeout and must swallow failures to "?" rather than throw.
//

import ArmadorCore
import Foundation

/// Run a command, capturing stdout; returns nil on timeout or non-zero exit (so a flaky remote
/// degrades to "?" instead of failing the report).
func timeoutRun(_ arguments: [String], timeout: TimeInterval) -> String? {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = arguments
    let stdout = Pipe()
    process.standardOutput = stdout
    process.standardError = Pipe() // swallow noise
    // GIT_TERMINAL_PROMPT=0 so a private/renamed repo can never hang on a credential prompt.
    var environment = ProcessInfo.processInfo.environment
    environment["GIT_TERMINAL_PROMPT"] = "0"
    process.environment = environment

    let done = DispatchSemaphore(value: 0)
    process.terminationHandler = { _ in done.signal() }
    do {
        try process.run()
    } catch {
        return nil
    }
    // Drain stdout on a background thread so a large output can't deadlock the pipe.
    let collector = DrainedData()
    let reader = Thread { collector.data = stdout.fileHandleForReading.readDataToEndOfFile() }
    reader.start()
    if done.wait(timeout: .now() + timeout) == .timedOut {
        process.terminate()
        _ = done.wait(timeout: .now() + 2)
        return nil
    }
    while !reader.isFinished {
        usleep(10000)
    }
    guard process.terminationStatus == 0 else {
        return nil
    }
    return String(data: collector.data, encoding: .utf8)
}

/// Box for the reader thread's result (a plain `var` captured by a Thread trips Sendable checking).
private final class DrainedData: @unchecked Sendable {
    var data = Data()
}

/// Concurrent, per-URL-cached latest-tag lookups. Prefetch resolves ~20 remotes in ~1 round-trip.
final class RemoteTags: @unchecked Sendable {
    private var cache: [String: [Semver]] = [:]
    private let lock = NSLock()

    private static func fetch(_ url: String) -> [Semver] {
        // ls-remote is occasionally flaky under ~15 concurrent spawns — one retry settles it.
        var output = timeoutRun(["git", "ls-remote", "--tags", url], timeout: 12)
        if output == nil {
            output = timeoutRun(["git", "ls-remote", "--tags", url], timeout: 12)
        }
        guard let output else {
            return []
        }
        return Semver.tagNames(fromLsRemote: output).compactMap(Semver.init(tag:))
    }

    /// Prefetch every URL concurrently so N remotes cost ~1 round-trip, not N.
    func prefetch(_ urls: [String]) {
        let unique = Array(Set(urls))
        DispatchQueue.concurrentPerform(iterations: unique.count) { index in
            let tags = Self.fetch(unique[index])
            self.lock.lock()
            self.cache[unique[index]] = tags
            self.lock.unlock()
        }
    }

    func latest(_ url: String) -> Semver? {
        lock.lock()
        defer { lock.unlock() }
        if cache[url] == nil {
            cache[url] = Self.fetch(url)
        }
        return cache[url]?.max()
    }
}
