//
//  RemoteTags.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Network/process machinery for `armador deps-outdated` (ADR-0022, from the deps-outdated script):
//  a timeout-guarded command runner and a concurrent, per-URL-cached `git ls-remote` tag fetcher.
//  Kept in the executable target (impure — spawns processes, hits the network); the pure tag/semver
//  parsing lives in `ArmadorCore` (`Semver`). The runner is `ReleaseCore.Shell` with a bound, and it
//  swallows every failure to `nil` ("?" in the report) rather than throwing (TC-155: it launched its
//  own `Process` before).
//

import ArmadorCore
import Foundation
import ReleaseCore

/// Run a command, capturing stdout; returns nil on timeout, a failed launch or a non-zero exit (so a
/// flaky remote degrades to "?" instead of failing the report). The command's stderr passes through to
/// this process's stderr, so a remote that fails says why beside its "?".
func timeoutRun(_ arguments: [String], timeout: TimeInterval) async -> String? {
    guard let program = arguments.first else {
        return nil
    }
    // GIT_TERMINAL_PROMPT=0 so a private/renamed repo can never hang on a credential prompt.
    return try? await Shell.run(program,
                                Array(arguments.dropFirst()),
                                environment: ["GIT_TERMINAL_PROMPT": "0"],
                                echo: false,
                                stream: false,
                                mergeStandardError: false,
                                timeout: timeout)
}

/// Concurrent, per-URL-cached latest-tag lookups. Prefetch resolves ~20 remotes in ~1 round-trip.
actor RemoteTags {
    private var cache: [String: [Semver]] = [:]

    private static func fetch(_ url: String) async -> [Semver] {
        // ls-remote is occasionally flaky under ~15 concurrent spawns — one retry settles it.
        var output = await timeoutRun(["git", "ls-remote", "--tags", url], timeout: 12)
        if output == nil {
            output = await timeoutRun(["git", "ls-remote", "--tags", url], timeout: 12)
        }
        guard let output else {
            return []
        }
        return Semver.tagNames(fromLsRemote: output).compactMap(Semver.init(tag:))
    }

    /// Prefetch every URL concurrently so N remotes cost ~1 round-trip, not N — at most one lookup per
    /// processor at a time, the width `DispatchQueue.concurrentPerform` gave the lookups before TC-155.
    func prefetch(_ urls: [String]) async {
        var pending = Array(Set(urls))
        let width = max(1, ProcessInfo.processInfo.activeProcessorCount)
        await withTaskGroup(of: (String, [Semver]).self) { group in
            for _ in 0 ..< min(width, pending.count) {
                let url = pending.removeLast()
                group.addTask { await (url, Self.fetch(url)) }
            }
            for await (url, tags) in group {
                cache[url] = tags
                if let next = pending.popLast() {
                    group.addTask { await (next, Self.fetch(next)) }
                }
            }
        }
    }

    func latest(_ url: String) async -> Semver? {
        if cache[url] == nil {
            cache[url] = await Self.fetch(url)
        }
        return cache[url]?.max()
    }
}
