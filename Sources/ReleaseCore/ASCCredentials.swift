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
//    2. The developer's config.toml `[app_store_connect]` key_id + issuer_id (+ key_path, which
//       ASC_P8_PATH outranks), only when ASC_KEY_ID is unset: a key id and its issuer come from one place.
//    3. JSON at ASC_API_KEY_PATH, else the first `*.json` in <home>/.appstoreconnect/private_keys/. The
//       `.p8` is the JSON's same-name sibling, or an explicit `key_filepath` if the JSON names one.
//
//  `resolve(environment:homeDirectory:developerKey:)` takes every input so the order is unit-testable;
//  `load(developerKey:)` wires the process environment + real home.
//

import Foundation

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

    /// Resolve from the process environment + real home directory, and the developer file's key.
    public static func load(developerKey: ASCDeveloperKey? = nil) throws -> ASCCredentials {
        try resolve(
            environment: ProcessInfo.processInfo.environment,
            homeDirectory: FileManager.default.homeDirectoryForCurrentUser,
            developerKey: developerKey
        )
    }

    /// Resolve credentials from an explicit environment, home and developer-file key (injectable for tests).
    public static func resolve(environment: [String: String],
                               homeDirectory: URL,
                               developerKey: ASCDeveloperKey? = nil) throws -> ASCCredentials {
        let p8 = environment["ASC_P8_PATH"].flatMap { $0.isEmpty ? nil : $0 }
        let environmentKeyID = environment["ASC_KEY_ID"].flatMap { $0.isEmpty ? nil : $0 }

        // 1. Explicit environment variables win (CI, one-off overrides).
        if let keyID = environmentKeyID,
           let issuerID = environment["ASC_ISSUER_ID"], !issuerID.isEmpty {
            return ASCCredentials(keyID: keyID, issuerID: issuerID, p8FilePath: p8)
        }

        // 2. The developer file, only without an environment key id: its issuer belongs to its key.
        if environmentKeyID == nil, let developerKey, let keyID = developerKey.keyID {
            guard let issuerID = developerKey.issuerID else {
                throw CredentialsError.developerFileIssuerMissing(developerKey.file)
            }
            return ASCCredentials(keyID: keyID, issuerID: issuerID, p8FilePath: p8 ?? developerKey.keyPath)
        }

        // 3. Fastlane-shaped JSON next to the key.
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
