//
//  ASCCredentialsTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing
@testable import ReleaseCore

@Suite("ASCCredentials")
struct ASCCredentialsTests {
    private func tempHome() throws -> URL {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("asc-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: keyDir(home), withIntermediateDirectories: true)
        return home
    }

    private func keyDir(_ home: URL) -> URL {
        home.appendingPathComponent(".appstoreconnect/private_keys")
    }

    @Test("environment variables win, carrying the .p8 path into altool args")
    func envWithP8() throws {
        // Given/When: the three ASC variables set and a home with no key directory.
        let credentials = try ASCCredentials.resolve(
            environment: ["ASC_KEY_ID": "K", "ASC_ISSUER_ID": "I", "ASC_P8_PATH": "/x.p8"],
            homeDirectory: URL(fileURLWithPath: "/nonexistent")
        )
        // Then: the variables are the credentials, and the .p8 path reaches altool.
        #expect(credentials == ASCCredentials(keyID: "K", issuerID: "I", p8FilePath: "/x.p8"))
        #expect(credentials.altoolKeyArguments == ["--p8-file-path", "/x.p8"])
    }

    @Test("environment without a .p8 path yields no altool key args")
    func envNoP8() throws {
        // Given/When: only the key and issuer variables.
        let credentials = try ASCCredentials.resolve(
            environment: ["ASC_KEY_ID": "K", "ASC_ISSUER_ID": "I"],
            homeDirectory: URL(fileURLWithPath: "/nonexistent")
        )
        // Then: no path, so altool falls back to its own key discovery.
        #expect(credentials.p8FilePath == nil)
        #expect(credentials.altoolKeyArguments.isEmpty)
    }

    @Test("JSON in the key dir resolves the same-name .p8 sibling")
    func jsonSibling() throws {
        // Given: a key JSON and its same-name .p8 in the key directory, no environment.
        let home = try tempHome()
        try Data(#"{"key_id":"KID","issuer_id":"ISS"}"#.utf8)
            .write(to: keyDir(home).appendingPathComponent("AuthKey.json"))
        try Data("p8".utf8).write(to: keyDir(home).appendingPathComponent("AuthKey.p8"))
        // When: resolving.
        let credentials = try ASCCredentials.resolve(environment: [:], homeDirectory: home)
        // Then: the ids come from the JSON and the key is its sibling.
        #expect(credentials.keyID == "KID")
        #expect(credentials.issuerID == "ISS")
        // Suffix compare: macOS temp dirs canonicalize /var → /private/var, so full-path equality is brittle.
        #expect(credentials.p8FilePath?.hasSuffix("/private_keys/AuthKey.p8") == true)
    }

    @Test("ASC_API_KEY_PATH + explicit key_filepath override the defaults")
    func explicitPaths() throws {
        // Given: a JSON at a custom path that names a .p8 elsewhere.
        let home = try tempHome()
        let jsonURL = keyDir(home).appendingPathComponent("custom.json")
        let p8URL = keyDir(home).appendingPathComponent("elsewhere.p8")
        try Data("p8".utf8).write(to: p8URL)
        try Data(#"{"key_id":"K2","issuer_id":"I2","key_filepath":"\#(p8URL.path)"}"#.utf8).write(to: jsonURL)
        // When: resolving with ASC_API_KEY_PATH pointing at it.
        let credentials = try ASCCredentials.resolve(
            environment: ["ASC_API_KEY_PATH": jsonURL.path],
            homeDirectory: home
        )
        // Then: that JSON and its named key are used.
        #expect(credentials.keyID == "K2")
        #expect(credentials.p8FilePath == p8URL.path)
    }

    @Test("no env + empty key dir throws notFound")
    func notFound() throws {
        // Given: an empty key directory and no environment.
        let home = try tempHome()
        // When/Then: resolving throws.
        #expect(throws: CredentialsError.self) {
            try ASCCredentials.resolve(environment: [:], homeDirectory: home)
        }
    }

    @Test("blank key_id throws")
    func blankKey() throws {
        // Given: a key JSON whose key_id is empty.
        let home = try tempHome()
        try Data(#"{"key_id":"","issuer_id":"ISS"}"#.utf8)
            .write(to: keyDir(home).appendingPathComponent("a.json"))
        // When/Then: resolving throws.
        #expect(throws: CredentialsError.self) {
            try ASCCredentials.resolve(environment: [:], homeDirectory: home)
        }
    }

    @Test("JSON present but .p8 sibling missing throws")
    func missingP8() throws {
        // Given: a key JSON with no .p8 beside it.
        let home = try tempHome()
        try Data(#"{"key_id":"K","issuer_id":"I"}"#.utf8)
            .write(to: keyDir(home).appendingPathComponent("a.json"))
        // When/Then: resolving throws.
        #expect(throws: CredentialsError.self) {
            try ASCCredentials.resolve(environment: [:], homeDirectory: home)
        }
    }

    @Test("malformed JSON throws decodeFailed")
    func malformedJSON() throws {
        // Given: a key file that is not JSON.
        let home = try tempHome()
        try Data("{ not valid json".utf8).write(to: keyDir(home).appendingPathComponent("a.json"))
        // When/Then: resolving throws.
        #expect(throws: CredentialsError.self) {
            try ASCCredentials.resolve(environment: [:], homeDirectory: home)
        }
    }

    @Test("the developer file's key is used when no ASC_KEY_ID is set, its key path the .p8")
    func developerFileKey() throws {
        // Given: a developer file naming a key, issuer and key path, no environment, an empty key dir.
        let key = ASCDeveloperKey(keyID: "FK", issuerID: "FI", keyPath: "/f.p8", file: "/c/config.toml")

        // When: resolving.
        let credentials = try ASCCredentials.resolve(environment: [:], homeDirectory: try tempHome(),
                                                     developerKey: key)

        // Then: the file's three values are the credentials.
        #expect(credentials == ASCCredentials(keyID: "FK", issuerID: "FI", p8FilePath: "/f.p8"))
    }

    @Test("ASC_P8_PATH outranks the developer file's key path")
    func developerFileKeyWithEnvironmentPath() throws {
        // Given: the developer file's key and a .p8 path in the environment.
        let key = ASCDeveloperKey(keyID: "FK", issuerID: "FI", keyPath: "/f.p8", file: "/c/config.toml")

        // When: resolving.
        let credentials = try ASCCredentials.resolve(environment: ["ASC_P8_PATH": "/e.p8"],
                                                     homeDirectory: try tempHome(), developerKey: key)

        // Then: the ids are the file's, the path the environment's.
        #expect(credentials == ASCCredentials(keyID: "FK", issuerID: "FI", p8FilePath: "/e.p8"))
    }

    @Test("the environment's key and issuer outrank the developer file")
    func environmentOutranksDeveloperFile() throws {
        // Given: both the environment and the developer file name a key.
        let key = ASCDeveloperKey(keyID: "FK", issuerID: "FI", keyPath: nil, file: "/c/config.toml")

        // When: resolving.
        let credentials = try ASCCredentials.resolve(environment: ["ASC_KEY_ID": "EK", "ASC_ISSUER_ID": "EI"],
                                                     homeDirectory: try tempHome(), developerKey: key)

        // Then: the environment's pair wins.
        #expect(credentials == ASCCredentials(keyID: "EK", issuerID: "EI", p8FilePath: nil))
    }

    @Test("the developer file's issuer never pairs with the environment's key id")
    func noMixedPair() throws {
        // Given: ASC_KEY_ID without ASC_ISSUER_ID, and a developer file with its own key and issuer.
        let key = ASCDeveloperKey(keyID: "FK", issuerID: "FI", keyPath: nil, file: "/c/config.toml")

        // When/Then: the developer file is skipped, and with no JSON either nothing is found.
        #expect(throws: CredentialsError.self) {
            try ASCCredentials.resolve(environment: ["ASC_KEY_ID": "EK"], homeDirectory: try tempHome(),
                                       developerKey: key)
        }
    }

    @Test("a developer file key without an issuer stops, naming the file and the variables")
    func developerFileWithoutIssuer() throws {
        // Given: a developer file naming a key id but no issuer id.
        let key = ASCDeveloperKey(keyID: "FK", issuerID: nil, keyPath: nil, file: "/c/config.toml")

        // When: resolving.
        let error = #expect(throws: CredentialsError.self) {
            try ASCCredentials.resolve(environment: [:], homeDirectory: try tempHome(), developerKey: key)
        }

        // Then: the message names both places the issuer can be set.
        let text = error?.description ?? ""
        #expect(text.contains("/c/config.toml"))
        #expect(text.contains("issuer_id"))
        #expect(text.contains("ASC_ISSUER_ID"))
    }

    @Test("error descriptions name the cause")
    func errorText() {
        // Given/When/Then: each error's description names what went wrong.
        #expect(CredentialsError.notFound.description.contains("credentials"))
        #expect(CredentialsError.notFound.description.contains("ASC_KEY_ID"))
        #expect(CredentialsError.notFound.description.contains("config.toml"))
        #expect(CredentialsError.blankKeyID("p").description.contains("key_id"))
        #expect(CredentialsError.blankIssuerID("p").description.contains("Issuer"))
        #expect(CredentialsError.keyFileMissing("p").description.contains("Key file"))
        #expect(CredentialsError.decodeFailed(path: "p", underlying: "boom").description.contains("boom"))
    }
}
