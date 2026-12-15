//
//  PlatformListError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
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
            "Unknown platform '\(raw)'. Valid: \(Platform.releasable.map(\.rawValue).joined(separator: ", "))."
        }
    }
}
