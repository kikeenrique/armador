//
//  LetThroughWarnings.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The warnings a build let through, gathered while its output streams to xcsift.
///
/// A reference type because the pipe works on its own copy of the line filter, so the filter's state is
/// out of the caller's reach once the build has run.
public final class LetThroughWarnings: @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [String] = []

    /// The recorded lines in the order they were first seen, each once.
    public var lines: [String] {
        lock.withLock { recorded }
    }

    /// An empty record.
    public init() {
    }

    /// Records `line`, unless it is already there.
    public func record(_ line: String) {
        lock.withLock {
            if !recorded.contains(line) {
                recorded.append(line)
            }
        }
    }
}
