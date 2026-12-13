//
//  RoadmapCheckbox.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// A checkbox line of a roadmap board, as ``RoadmapBoard/checkbox(in:)`` reads it.
enum RoadmapCheckbox: Equatable {
    /// `- [ ]`, with the text after the checkbox.
    case open(Substring)
    /// `- [x]` or `- [X]`.
    case done
}
