//
//  SimulatorTargetError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

public enum SimulatorTargetError: Error, CustomStringConvertible, Equatable {
    case noSimulator(platform: String)

    public var description: String {
        switch self {
        case let .noSimulator(platform):
            "\(platform) has no simulator"
        }
    }
}
