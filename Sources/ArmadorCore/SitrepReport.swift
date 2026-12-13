//
//  SitrepReport.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One `sitrep --format json` document, decoded defensively — the type counts of `armador measures`.
///
/// sitrep knows Swift types but not targets, so the production / tests / tooling split comes from git
/// instead (``SwiftFileCategory``). Every counted field is optional, so a key a sitrep release drops
/// degrades one cell to `?` rather than the whole measurement, and a missing sitrep renders every
/// sitrep cell `?`.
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
    /// when the key was absent, which means the same as an empty list to every reader.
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
