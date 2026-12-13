//
//  AXTreeError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public enum AXTreeError: Error, CustomStringConvertible, Equatable {
    case invalidJSON

    public var description: String {
        "input is not a JSON object — `manzanero tree --compact` output expected"
    }
}
