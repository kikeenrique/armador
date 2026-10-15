//
//  RoadmapCheckbox.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The two kinds of checkbox line a roadmap board holds (``RoadmapBoard/checkbox(in:)``).
//

import Foundation

/// A checkbox line of a roadmap board.
enum RoadmapCheckbox: Equatable {
    /// `- [ ]`, with the text after the checkbox.
    case open(Substring)
    /// `- [x]` or `- [X]`.
    case done
}
