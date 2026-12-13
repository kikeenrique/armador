//
//  ExecutableSearchPath.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Whether a program is on `PATH`, answered from the file system rather than by running `which`: the
//  first `<directory>/<name>` that is an executable file, in `PATH` order. `armador diagrams` asks it
//  before rendering anything, so a missing mmdr is one clear line instead of a failure per diagram.
//

import Foundation

/// Looks a program up on a `PATH` value.
public enum ExecutableSearchPath {
    /// The first executable `<directory>/<name>` of the colon-separated `path`, or `nil`.
    public static func locate(_ name: String,
                              path: String?,
                              isExecutable: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }) -> String? {
        for directory in (path ?? "").split(separator: ":") where !directory.isEmpty {
            let candidate = "\(directory)/\(name)"
            if isExecutable(candidate) {
                return candidate
            }
        }
        return nil
    }
}
