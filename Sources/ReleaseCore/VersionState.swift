//
//  VersionState.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  A tiny, ephemeral record (`build/release-version.json`) of the version the last archive was stamped
//  with — plus the commit it was built from — so a later `export` finds that archive and a later `retain`
//  records exactly what shipped instead of recomputing a drifted (time-based) build number or reading a
//  `HEAD` that has since moved past the build. `armador tag` writes it first, and every archive rewrites
//  it, a lone one with a version of its own, so it does not say which tag to release: `ReleaseTag` reads
//  it only when no release tag points at `HEAD`. It lives in the gitignored `build/` dir, not shared
//  cross-machine.
//

import Foundation

public enum VersionState {
    private struct Stored: Codable {
        let marketing: String
        let build: String
        /// The commit the archive was built from (`git rev-parse HEAD` at archive time). Optional so a
        /// record without it still decodes.
        let commit: String?
    }

    public static func write(_ version: ReleaseVersion, commit: String, layout: ReleaseLayout) throws {
        let data = try JSONEncoder().encode(Stored(marketing: version.marketing, build: version.build, commit: commit))
        try data.write(to: url(layout), options: .atomic)
    }

    /// The recorded version, or nil if no archive has run this cycle.
    public static func read(_ layout: ReleaseLayout) -> ReleaseVersion? {
        guard let stored = readStored(layout) else {
            return nil
        }
        return ReleaseVersion(marketing: stored.marketing, build: stored.build)
    }

    /// The commit the recorded archive was built from, or nil if not recorded (no archive this cycle, or
    /// a record without the field). `retain` prefers this over `HEAD` so it pins the tag to the
    /// build commit even after later commits move `HEAD` forward.
    public static func readCommit(_ layout: ReleaseLayout) -> String? {
        readStored(layout)?.commit
    }

    /// The commit a release tag should pin to, in priority order: the commit recorded at archive time,
    /// else an existing tag's target, else `HEAD`. Blank/nil candidates are skipped. Pure so `retain`'s
    /// resolution order is unit-testable without a git repo (the caller supplies the three candidates).
    public static func resolveBuildCommit(recorded: String?, taggedTarget: String?, head: String) -> String {
        for candidate in [recorded, taggedTarget, head] {
            if let candidate, !candidate.isEmpty {
                return candidate
            }
        }
        return head
    }

    private static func readStored(_ layout: ReleaseLayout) -> Stored? {
        guard let data = try? Data(contentsOf: url(layout)),
              let stored = try? JSONDecoder().decode(Stored.self, from: data)
        else {
            return nil
        }
        return stored
    }

    private static func url(_ layout: ReleaseLayout) -> URL {
        layout.buildDir.appendingPathComponent("release-version.json")
    }
}
