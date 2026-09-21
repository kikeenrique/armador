//
//  Checksum.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  SHA-256 for the retained artifacts (ADR-0020 facet d). Streams the file in chunks so a multi-hundred-MB
//  `.ipa`/`.pkg` never has to be fully resident in memory.
//

// CryptoKit is Apple-only. `armador measures` has to build on Linux (the measures CI lane runs in a
// Swift container — .github/workflows/measures.yml), and ReleaseCore is linked by the one executable,
// so this file compiles there too. swift-crypto's `Crypto` module exposes the identical `SHA256` API
// and is a Linux-only package dependency (Package.swift), so macOS builds are byte-identical and pay
// nothing. The retention path that calls this is macOS-bound in practice; only the compile must work.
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
}
