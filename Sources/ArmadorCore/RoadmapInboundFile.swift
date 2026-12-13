//
//  RoadmapInboundFile.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// A file whose links ``RoadmapInboundLinks`` re-pointed: its new text and what changed.
public struct RoadmapInboundFile: Equatable, Sendable {
    /// The file's path, as it was given.
    public let path: String
    /// The file's text with the targets re-pointed and every other byte as it was.
    public let text: String
    /// The re-pointed targets, in file order.
    public let rewrites: [RoadmapInboundRewrite]

    /// Creates the result for `path`.
    public init(path: String, text: String, rewrites: [RoadmapInboundRewrite]) {
        self.path = path
        self.text = text
        self.rewrites = rewrites
    }
}
