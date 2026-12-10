//
//  AXTreeError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

public enum AXTreeError: Error, CustomStringConvertible, Equatable {
    case invalidJSON

    public var description: String {
        "input is not a JSON object — `manzanero tree --compact` output expected"
    }
}
