//
//  AppContextStore.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The process's ``AppContext``, loaded once and only when something asks for it.
///
/// The executable installs a loader at start-up; ReleaseCore cannot read `build/armador.json` itself
/// because the gathered facts are ArmadorCore's types. A loader that fails leaves ``AppContext/placeholder``
/// in place and keeps the error, which a command that needs the facts reports through ``require()``.
public enum AppContextStore {
    private final class Box: @unchecked Sendable {
        let lock = NSLock()
        var loader: (@Sendable () throws -> AppContext)?
        var loaded: Result<AppContext, any Error>?
    }

    private static let box = Box()

    /// The loaded facts, or the error loading them raised; `.success(placeholder)` with no loader.
    public static var result: Result<AppContext, any Error> {
        box.lock.lock()
        defer { box.lock.unlock() }
        if let loaded = box.loaded {
            return loaded
        }
        let loaded: Result<AppContext, any Error> = if let loader = box.loader {
            Result { try loader() }
        } else {
            .success(.placeholder)
        }
        box.loaded = loaded
        return loaded
    }

    /// The loaded facts, else the placeholder.
    public static var current: AppContext {
        (try? result.get()) ?? .placeholder
    }

    /// Installs the loader the first access runs; forgets a context already loaded.
    public static func install(_ loader: @escaping @Sendable () throws -> AppContext) {
        box.lock.lock()
        defer { box.lock.unlock() }
        box.loader = loader
        box.loaded = nil
    }

    /// The loaded facts; throws the loader's error.
    public static func require() throws -> AppContext {
        try result.get()
    }
}
