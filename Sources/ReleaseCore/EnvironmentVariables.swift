//
//  EnvironmentVariables.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Pure transforms over a process environment, for the rare child process that must NOT inherit a
//  variable armador itself runs with. No armador command calls it today: its one user, the build path's
//  `tuist xcodebuild` producer run without `GITHUB_ACTIONS` (TC-103), was retired when the via-tuist
//  build took `--verbose` (`specs/build-and-commands.md` § *The xcodebuild route*).
//

import Foundation

public enum EnvironmentVariables {
    /// `environment` with every name in `keys` REMOVED — absent, not set to an empty or false value.
    ///
    /// Removal is the only form that works for a reader that tests for presence: Tuist's CI detection
    /// keys GitHub on `GITHUB_ACTIONS != nil`, and its renderer choice on a truthy value, so an empty or
    /// `false` value would still read as "GitHub" to the first of them.
    public static func removing(_ keys: Set<String>, from environment: [String: String]) -> [String: String] {
        environment.filter { !keys.contains($0.key) }
    }
}
