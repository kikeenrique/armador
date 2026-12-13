//
//  ASCCredentialsTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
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

    @Test("error descriptions name the cause")
    func errorText() {
        // Given/When/Then: each error's description names what went wrong; not-found names the variables
        // and the standard key folder.
        #expect(CredentialsError.notFound.description.contains("credentials"))
        #expect(CredentialsError.notFound.description.contains("ASC_KEY_ID"))
        #expect(CredentialsError.notFound.description.contains("~/.appstoreconnect/private_keys/"))
        #expect(CredentialsError.blankKeyID("p").description.contains("key_id"))
        #expect(CredentialsError.blankIssuerID("p").description.contains("Issuer"))
        #expect(CredentialsError.keyFileMissing("p").description.contains("Key file"))
        #expect(CredentialsError.decodeFailed(path: "p", underlying: "boom").description.contains("boom"))
    }
}
