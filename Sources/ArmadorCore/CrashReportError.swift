//
//  CrashReportError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// Why a `.ips` file could not be read as a crash report; `armador crashes` counts it and goes on.
public enum CrashReportError: Error, Equatable, Sendable {
    /// The file is not the two-part JSON shape, with the reason.
    case unreadable(String)
}
