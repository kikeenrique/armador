//
//  CodeSplit.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// A file count and a line count for one bucket of the codebase. The caller does the I/O, so the
/// fold the measures columns rest on is testable without a repository.
public struct CodeSplit: Codable, Equatable, Sendable {
    /// The identity of the fold — the value a bucket with no files reports.
    public static let empty = CodeSplit(files: 0, lines: 0)

    public let files: Int
    public let lines: Int

    public init(files: Int, lines: Int) {
        self.files = files
        self.lines = lines
    }

    /// Bucket every entry by ``SwiftFileCategory/classify(path:modulesDirectory:manifests:package:)``, with the
    /// manifests where `manifests` locates them, and total it.
    ///
    /// Every category is present in the result, `.empty` when nothing landed in it, so a caller never
    /// has to decide whether a missing key means zero or means "not measured".
    /// A Swift package's `package` classifies by its targets instead.
    public static func aggregate(_ entries: [(path: String, lines: Int)],
                                 manifests: TuistManifestPaths = .rootLayout,
                                 package: GatheredPackage? = nil) -> [SwiftFileCategory: CodeSplit] {
        var totals: [SwiftFileCategory: CodeSplit] = [:]
        for category in SwiftFileCategory.allCases {
            totals[category] = .empty
        }
        for entry in entries {
            let category = SwiftFileCategory.classify(path: entry.path, manifests: manifests, package: package)
            let running = totals[category] ?? .empty
            totals[category] = CodeSplit(files: running.files + 1, lines: running.lines + entry.lines)
        }
        return totals
    }
}
