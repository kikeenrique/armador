//
//  PlatformListError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Errors from ``Platform/parse(list:)``. `CustomStringConvertible` so the CLI prints a clean message.
//

public enum PlatformListError: Error, CustomStringConvertible {
    case empty
    case unknown(String)

    public var description: String {
        switch self {
        case .empty:
            "No platforms given."
        case let .unknown(raw):
            "Unknown platform '\(raw)'. Valid: \(Platform.allCases.map(\.rawValue).joined(separator: ", "))."
        }
    }
}
