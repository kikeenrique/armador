//
//  RoadmapCheckbox.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// A checkbox line of a roadmap board, as ``RoadmapBoard/checkbox(in:)`` reads it.
enum RoadmapCheckbox: Equatable {
    /// `- [ ]`, with the text after the checkbox.
    case open(Substring)
    /// `- [x]` or `- [X]`.
    case done
}
