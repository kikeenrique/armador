//
//  Checksum.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  SHA-256 for the retained artifacts (ADR-0002 facet d). Streams the file in chunks so a multi-hundred-MB
//  `.ipa`/`.pkg` never has to be fully resident in memory.
//

// CryptoKit is Apple-only and armador must compile on Linux for the measures lane: there, swift-crypto's
// `Crypto` (a Linux-only dependency in Package.swift) gives the identical `SHA256` API.
#if canImport(CryptoKit)
    import CryptoKit
#else
    import Crypto
#endif
import Foundation

public enum Checksum {
    /// Lowercase hex SHA-256 of the file at `url`, hashed in 1 MiB chunks.
    public static func sha256(ofFileAt url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var hasher = SHA256()
        while case let chunk = try handle.read(upToCount: 1 << 20), let chunk, !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// Lowercase hex SHA-256 of `data`, for inputs already in memory (the manifests `generate` stamps).
    public static func sha256(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
