//
//  ToolchainEnvironment.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The ONE preamble every command that spawns a toolchain child runs first: read the REQUIRED
//  `DEVELOPER_DIR`, say which Xcode this run belongs to, and hand back the environment to thread
//  onward with that Xcode merged in.
//
//  It exists so the answer is written once. There is no option to parse and no fallback to choose:
//  `mise.toml` `[env]` pins `XCODE_VERSION` and derives `DEVELOPER_DIR` from it, and armador is
//  downstream of that pin like every task. Both earlier shapes — an `xcode-select -p` shell-out, then
//  a per-command `--developer-dir` flag — were rejected for leaving the Xcode undetermined, so
//  neither the shell-out nor the option exists any more (``DeveloperDirectory``).
//

import ArmadorCore
import Foundation

enum ToolchainEnvironment {
    /// The Xcode this run is pinned to, plus the environment to thread onward.
    ///
    /// Announces the Xcode on stderr, once, before anything is spawned: a CI log then states which
    /// toolchain ran the lane beside the machine shape, rather than leaving it to be inferred.
    static func resolve() throws -> (developerDirectory: DeveloperDirectory, environment: [String: String]) {
        let processEnvironment = ProcessInfo.processInfo.environment
        let developerDirectory = try DeveloperDirectory.required(environment: processEnvironment)
        FileHandle.standardError.write(Data("▶ xcode: \(developerDirectory.attribution)\n".utf8))
        return (developerDirectory, developerDirectory.merged(into: processEnvironment))
    }
}
