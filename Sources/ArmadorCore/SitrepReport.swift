//
//  SitrepReport.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The half of `armador measures` that comes from someone else's tool: `sitrep --format json`
//  (Homebrew `kikeenrique/tap/sitrep`). sitrep knows what a Swift *type* is — structs, classes, enums,
//  protocols, extensions, and which types inherit `SwiftUI.View` — which no amount of `git ls-files`
//  can tell us. It does not know what a *target* is, which is why the production/tests/tooling split
//  is computed natively from git instead (``SwiftFileCategory``).
//
//  EVERY counted field is an Optional, so the synthesized decoder reaches for it with
//  `decodeIfPresent` and a missing key never throws. sitrep is an external tool on a moving version:
//  a key that disappears in a future release must degrade one cell of the report to `?`, not throw
//  away the whole measurement. The same optionality carries the "sitrep is not installed" case, where
//  the report is built from `nil` and every sitrep-sourced cell renders `?`. Only `inheritances`
//  needs a hand-written decoder, to land on an empty array rather than an optional collection.
//

import Foundation

/// One `sitrep --format json` document, decoded defensively.
public struct SitrepReport: Decodable, Sendable, Equatable {
    /// A `{name, value}` pair — sitrep's shape for `longestFile`, `longestType`, and each
    /// `inheritances` entry.
    public struct NamedValue: Decodable, Sendable, Equatable {
        public let name: String?
        public let value: Int?

        public init(name: String?, value: Int?) {
            self.name = name
            self.value = value
        }
    }

    /// sitrep's `scanStats` block: how much code it walked, and the two "longest" superlatives.
    public struct ScanStats: Decodable, Sendable, Equatable {
        /// Files sitrep walked. Includes UNTRACKED files, so it need not equal the split's file sum.
        public let scannedFiles: Int?
        /// Every line in every scanned file, comments and blanks included.
        public let totalLinesOfCode: Int?
        /// Lines with comments and blanks stripped — the "source" cell.
        public let totalStrippedLinesOfCode: Int?
        public let longestFile: NamedValue?
        public let longestType: NamedValue?

        public init(scannedFiles: Int?,
                    totalLinesOfCode: Int?,
                    totalStrippedLinesOfCode: Int?,
                    longestFile: NamedValue?,
                    longestType: NamedValue?) {
            self.scannedFiles = scannedFiles
            self.totalLinesOfCode = totalLinesOfCode
            self.totalStrippedLinesOfCode = totalStrippedLinesOfCode
            self.longestFile = longestFile
            self.longestType = longestType
        }
    }

    /// sitrep's `objects` block: one count per kind of declaration.
    public struct Objects: Decodable, Sendable, Equatable {
        public let structs: Int?
        public let classes: Int?
        public let enums: Int?
        public let protocols: Int?
        public let extensions: Int?

        public init(structs: Int?, classes: Int?, enums: Int?, protocols: Int?, extensions: Int?) {
            self.structs = structs
            self.classes = classes
            self.enums = enums
            self.protocols = protocols
            self.extensions = extensions
        }
    }

    private enum CodingKeys: String, CodingKey {
        case scanStats
        case objects
        case inheritances
    }

    public let scanStats: ScanStats?
    public let objects: Objects?
    /// Every superclass/protocol sitrep counted conformances for, `SwiftUI.View` among them. Empty
    /// when the key was absent — an absent list and an empty one mean the same thing to every reader
    /// of this type, which is why it is not an optional collection.
    public let inheritances: [NamedValue]

    /// How many types conform to `SwiftUI.View` — the one inheritance the report surfaces as a cell.
    /// `nil` when sitrep did not name that conformance at all, which the report renders `?`.
    public var swiftUIViews: Int? {
        inheritances.first { $0.name == "SwiftUI.View" }?.value
    }

    public init(scanStats: ScanStats?, objects: Objects?, inheritances: [NamedValue]) {
        self.scanStats = scanStats
        self.objects = objects
        self.inheritances = inheritances
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        scanStats = try container.decodeIfPresent(ScanStats.self, forKey: .scanStats)
        objects = try container.decodeIfPresent(Objects.self, forKey: .objects)
        inheritances = try container.decodeIfPresent([NamedValue].self, forKey: .inheritances) ?? []
    }

    /// Decode one sitrep JSON document. Throws only when the bytes are not JSON at all — a valid
    /// document missing every key decodes to a report of all-`nil`.
    public static func parse(_ data: Data) throws -> SitrepReport {
        try JSONDecoder().decode(SitrepReport.self, from: data)
    }
}
