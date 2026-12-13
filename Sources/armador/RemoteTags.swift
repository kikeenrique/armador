//
//  RemoteTags.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The network and process work of `armador deps-outdated`, kept in the executable because it spawns
//  processes and reaches the network; the pure tag parsing is ArmadorCore's `Semver`.
//

import ArmadorCore
import Foundation
import ReleaseCore

/// Runs a command and returns its stdout, or `nil` on a timeout, a failed launch or a non-zero exit, so
/// a flaky remote reads `?` instead of failing the report. Its stderr passes through, so a failing
/// remote says why beside its `?`.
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

/// Concurrent latest-tag lookups, cached per URL.
actor RemoteTags {
    private var cache: [String: [Semver]] = [:]

    private static func fetch(_ url: String) async -> [Semver] {
        // `ls-remote` is occasionally flaky under many concurrent spawns; one retry settles it.
        var output = await timeoutRun(["git", "ls-remote", "--tags", url], timeout: 12)
        if output == nil {
            output = await timeoutRun(["git", "ls-remote", "--tags", url], timeout: 12)
        }
        guard let output else {
            return []
        }
        return Semver.tagNames(fromLsRemote: output).compactMap(Semver.init(tag:))
    }

    /// Prefetches every URL concurrently, at most one lookup per processor at a time, so N remotes
    /// cost about one round trip rather than N.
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
