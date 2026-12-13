//
//  CrashReportError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why a `.ips` file could not be read as a crash report; `armador crashes` counts it and goes on.
public enum CrashReportError: Error, Equatable, Sendable {
    /// The file is not the two-part JSON shape, with the reason.
    case unreadable(String)
}
