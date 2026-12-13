//
//  CredentialsError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Errors resolving ASC credentials. `CustomStringConvertible` so the CLI prints a clean message.
public enum CredentialsError: Error, CustomStringConvertible {
    case notFound
    case blankKeyID(String)
    case blankIssuerID(String)
    case decodeFailed(path: String, underlying: String)
    case keyFileMissing(String)

    public var description: String {
        switch self {
        case .notFound:
            """
            No App Store Connect credentials found. Export ASC_KEY_ID + ASC_ISSUER_ID (+ ASC_P8_PATH), or \
            put the key's Fastlane-style JSON beside its .p8 in the standard folder, \
            ~/.appstoreconnect/private_keys/ (see documentation/specs/testflight-delivery.md § Authentication).
            """
        case let .blankKeyID(path):
            "key_id is blank in \(path)."
        case let .blankIssuerID(path):
            "issuer_id is blank in \(path) — paste your App Store Connect Issuer ID."
        case let .decodeFailed(path, underlying):
            "Could not read key_id/issuer_id from \(path): \(underlying)"
        case let .keyFileMissing(path):
            "Key file not found at \(path) (expected the .p8 sibling of the JSON)."
        }
    }
}
