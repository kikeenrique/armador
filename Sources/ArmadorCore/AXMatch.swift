//
//  AXMatch.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public struct AXMatch: Equatable, Sendable {
    public let tapX: Int
    public let tapY: Int
    public let label: String
    public let frame: String

    /// The TSV row the axquery task prints: `<tapX>\t<tapY>\t<label>\t<frame>`, the centre and the
    /// frame in points.
    public var tsvRow: String {
        "\(tapX)\t\(tapY)\t\(label)\t\(frame)"
    }

    public init(tapX: Int, tapY: Int, label: String, frame: String) {
        self.tapX = tapX
        self.tapY = tapY
        self.label = label
        self.frame = frame
    }
}
