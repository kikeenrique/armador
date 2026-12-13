//
//  TuistLaunchEnvironment.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The variables every `tuist` launch of this process adds (the signing team the manifests read),
/// resolved once and only when a `tuist` starts.
///
/// The executable installs the resolver; ReleaseCore cannot resolve the team itself because the
/// developer's file is ArmadorCore's. ``Shell`` applies the result where it launches a child, so
/// `tuist install`, `tuist generate`, `tuist dump`, `tuist graph` and `tuist xcodebuild` all get it. With
/// no resolver installed a launch adds nothing.
public enum TuistLaunchEnvironment {
    private final class Box: @unchecked Sendable {
        let lock = NSLock()
        var resolver: (@Sendable () throws -> [String: String])?
        var resolved: Result<[String: String], any Error>?
    }

    private static let box = Box()

    /// The program whose launches receive the variables, matched on the executable's last path component.
    public static let program = "tuist"

    /// Installs the resolver the first `tuist` launch runs; forgets variables already resolved.
    public static func install(_ resolver: @escaping @Sendable () throws -> [String: String]) {
        box.lock.lock()
        defer { box.lock.unlock() }
        box.resolver = resolver
        box.resolved = nil
    }

    /// Whether a launch of `executable` (a name or a path) receives the variables.
    public static func applies(to executable: String) -> Bool {
        (executable as NSString).lastPathComponent == program
    }

    /// The variables a launch of `executable` adds: the resolver's, for `tuist` alone; empty with no
    /// resolver. A resolver that throws throws again at every later launch.
    public static func additions(for executable: String) throws -> [String: String] {
        guard applies(to: executable) else {
            return [:]
        }
        box.lock.lock()
        defer { box.lock.unlock() }
        if let resolved = box.resolved {
            return try resolved.get()
        }
        guard let resolver = box.resolver else {
            return [:]
        }
        let resolved = Result { try resolver() }
        box.resolved = resolved
        return try resolved.get()
    }
}
