//
//  CodeStyleCheckPart.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One part of `code-style-check`, in the order the command runs them: the settings first, since every
/// later part rests on them, then the cheapest.
public enum CodeStyleCheckPart: String, CaseIterable, Sendable {
    case supportFiles = "support files"
    case lintConfiguration = "lint and format settings"
    case headers = "file headers"
    case markdown = "Markdown"
    case roadmap
    case testMatrix = "test matrix"
    case format = "SwiftFormat"
    case sourceLint = "SwiftLint, sources"
    case manifestLint = "SwiftLint, manifests"

    /// Whether the part reads the Swift paths, so that a run over typed paths still makes it.
    public var readsSwiftPaths: Bool {
        switch self {
        case .headers,
             .format,
             .sourceLint,
             .manifestLint:
            true
        case .supportFiles,
             .lintConfiguration,
             .markdown,
             .roadmap,
             .testMatrix:
            false
        }
    }

    /// What to do about a failure, for the closing summary.
    public var remedy: String {
        switch self {
        case .supportFiles:
            "run `mise install` and commit the result"
        case .lintConfiguration:
            "correct .swiftlint.yml or .swift-format; `armador swiftlint-config-check` runs this part alone"
        case .headers,
             .format:
            "run `mise run code-style-fix`"
        case .markdown:
            "correct the pages; `armador markdown-check` runs this part alone, the archive included"
        case .roadmap:
            "correct the board; `armador roadmap` runs this part alone"
        case .testMatrix:
            "run `armador test-matrix`, or correct the test it names"
        case .sourceLint,
             .manifestLint:
            "correct the code; `code-style-fix` fixes no SwiftLint finding"
        }
    }

    /// The parts of one run, in order.
    ///
    /// - Parameters:
    ///   - pathsTyped: whether the caller named paths, which leaves only the parts that read them.
    ///   - hasRoadmap: whether the repository has a roadmap folder.
    ///   - hasTestMatrix: whether the repository is an app with a test-matrix page.
    ///   - hasSources: whether the paths hold a Swift file that is no manifest. SwiftLint with no path
    ///     would read the whole folder.
    ///   - hasManifests: whether the paths hold a manifest.
    public static func parts(pathsTyped: Bool,
                             hasRoadmap: Bool,
                             hasTestMatrix: Bool,
                             hasSources: Bool,
                             hasManifests: Bool) -> [Self] {
        allCases.filter { part in
            guard !pathsTyped || part.readsSwiftPaths else {
                return false
            }
            return switch part {
            case .roadmap:
                hasRoadmap
            case .testMatrix:
                hasTestMatrix
            case .sourceLint:
                hasSources
            case .manifestLint:
                hasManifests
            case .supportFiles,
                 .lintConfiguration,
                 .headers,
                 .markdown,
                 .format:
                true
            }
        }
    }
}
