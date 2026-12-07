//
//  DiagramModule.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// A module under the modules folder (`Projects` by default) with Mermaid diagram sources (`*.mmd`) in its `Sources/`.
public struct DiagramModule: Equatable, Sendable {
    /// The module's directory name.
    public let name: String
    /// Its `.mmd` files, sorted by path.
    public let sources: [URL]

    public init(name: String, sources: [URL]) {
        self.name = name
        self.sources = sources
    }
}
