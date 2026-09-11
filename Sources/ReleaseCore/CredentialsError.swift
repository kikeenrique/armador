//
//  CredentialsError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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
            No App Store Connect credentials found. Either export ASC_KEY_ID + ASC_ISSUER_ID, or drop a \
            Fastlane-style JSON (key_id, issuer_id) beside its .p8 in ~/.appstoreconnect/private_keys/ \
            (see documentation/specs/testflight-delivery.md § Authentication).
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
