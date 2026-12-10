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
    /// The developer's config.toml names a key id but no issuer id.
    case developerFileIssuerMissing(String)

    public var description: String {
        switch self {
        case .notFound:
            """
            No App Store Connect credentials found. Export ASC_KEY_ID + ASC_ISSUER_ID, or set key_id and \
            issuer_id under [app_store_connect] in the developer's config.toml (`armador developer-config` \
            prints its path), or drop a Fastlane-style JSON (key_id, issuer_id) beside its .p8 in \
            ~/.appstoreconnect/private_keys/ (see documentation/specs/testflight-delivery.md § Authentication).
            """
        case let .developerFileIssuerMissing(path):
            """
            \(path) sets [app_store_connect] key_id but no issuer_id. Set issuer_id there, or export \
            ASC_KEY_ID together with ASC_ISSUER_ID.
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
