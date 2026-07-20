//
//  ASCCredentials.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  App Store Connect API credentials (ADR-0020 / spec § Authentication). The single home is a
//  Fastlane-shaped JSON in `~/.appstoreconnect/private_keys/`, outside the repo — holding the key id +
//  issuer id (NOT the key material). The private key stays in its own `.p8`, named the same as the JSON
//  (sibling `<name>.json` + `<name>.p8`); `altool` gets it via `--p8-file-path`, so no key material is
//  read or copied here (`status` reads the `.p8` contents itself to sign a Bagbutik JWT).
//
//    <name>.json  → { "key_id", "issuer_id", "in_house" }
//    <name>.p8    → the private key material (untouched)
//
//  Resolution order (env wins, so CI can inject without a file):
//    1. ASC_KEY_ID + ASC_ISSUER_ID environment variables (+ optional ASC_P8_PATH).
//    2. JSON at ASC_API_KEY_PATH, else the first `*.json` in <home>/.appstoreconnect/private_keys/. The
//       `.p8` is the JSON's same-name sibling, or an explicit `key_filepath` if the JSON names one.
//
//  `resolve(environment:homeDirectory:)` takes both inputs so the order is unit-testable; `load()` wires
//  the process environment + real home.
//

import Foundation

/// The on-disk (Fastlane-shaped) credential file — key id + issuer id, never the key material.
private struct ASCKeyFile: Decodable {
    enum CodingKeys: String, CodingKey {
        case keyID = "key_id"
        case issuerID = "issuer_id"
        case keyFilePath = "key_filepath"
    }

    let keyID: String
    let issuerID: String
    let keyFilePath: String?
}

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

public struct ASCCredentials: Equatable, Sendable {
    public let keyID: String
    public let issuerID: String
    /// Path to the `.p8`, passed to altool as `--p8-file-path`. nil → altool uses its default
    /// `AuthKey_<id>.p8` search dirs (the env-var path, where no file location is known).
    public let p8FilePath: String?

    /// The `--p8-file-path <path>` argument pair for altool, or empty when relying on default discovery.
    public var altoolKeyArguments: [String] {
        guard let p8FilePath else {
            return []
        }
        return ["--p8-file-path", p8FilePath]
    }

    public init(keyID: String, issuerID: String, p8FilePath: String?) {
        self.keyID = keyID
        self.issuerID = issuerID
        self.p8FilePath = p8FilePath
    }

    /// Resolve from the process environment + real home directory.
    public static func load() throws -> ASCCredentials {
        try resolve(
            environment: ProcessInfo.processInfo.environment,
            homeDirectory: FileManager.default.homeDirectoryForCurrentUser
        )
    }

    /// Resolve credentials from an explicit environment + home (injectable for tests).
    public static func resolve(environment: [String: String], homeDirectory: URL) throws -> ASCCredentials {
        // 1. Explicit environment variables win (CI, one-off overrides).
        if let keyID = environment["ASC_KEY_ID"], !keyID.isEmpty,
           let issuerID = environment["ASC_ISSUER_ID"], !issuerID.isEmpty {
            let p8 = environment["ASC_P8_PATH"].flatMap { $0.isEmpty ? nil : $0 }
            return ASCCredentials(keyID: keyID, issuerID: issuerID, p8FilePath: p8)
        }

        // 2. Fastlane-shaped JSON next to the key.
        guard let jsonURL = locateKeyFileJSON(environment: environment, homeDirectory: homeDirectory) else {
            throw CredentialsError.notFound
        }

        let keyFile = try decodeKeyFile(at: jsonURL)
        guard !keyFile.keyID.isEmpty else {
            throw CredentialsError.blankKeyID(jsonURL.path)
        }
        guard !keyFile.issuerID.isEmpty else {
            throw CredentialsError.blankIssuerID(jsonURL.path)
        }

        // The .p8 is the JSON's same-name sibling, unless the JSON names an explicit key_filepath.
        let p8Path = keyFile.keyFilePath ?? jsonURL.deletingPathExtension().appendingPathExtension("p8").path
        guard FileManager.default.fileExists(atPath: p8Path) else {
            throw CredentialsError.keyFileMissing(p8Path)
        }
        return ASCCredentials(keyID: keyFile.keyID, issuerID: keyFile.issuerID, p8FilePath: p8Path)
    }

    private static func locateKeyFileJSON(environment: [String: String], homeDirectory: URL) -> URL? {
        if let explicit = environment["ASC_API_KEY_PATH"], !explicit.isEmpty {
            return URL(fileURLWithPath: explicit)
        }
        let dir = homeDirectory.appendingPathComponent(".appstoreconnect/private_keys")
        let contents = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        return contents.filter { $0.pathExtension == "json" }.min { $0.path < $1.path }
    }

    private static func decodeKeyFile(at url: URL) throws -> ASCKeyFile {
        let data = try Data(contentsOf: url)
        do {
            return try JSONDecoder().decode(ASCKeyFile.self, from: data)
        } catch {
            throw CredentialsError.decodeFailed(path: url.path, underlying: error.localizedDescription)
        }
    }
}
