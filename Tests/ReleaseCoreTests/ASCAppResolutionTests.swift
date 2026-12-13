//
//  ASCAppResolutionTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

@Suite("ASCAppResolution")
struct ASCAppResolutionTests {
    // MARK: - resolve(appID:bundleID:)

    @Test("a set ASC_APP_ID wins over the bundle id and is taken trimmed")
    func explicitOverridesBundleID() throws {
        // Given: both variables set, the app id padded with whitespace.
        // When: resolving the route.
        let resolution = try ASCAppResolution.resolve(appID: " <app_id> ", bundleID: "com.example.app")
        // Then: the override is used as-is, with no lookup.
        #expect(resolution == .explicit(appID: "<app_id>"), "ASC_APP_ID should override the lookup")
    }

    @Test("without ASC_APP_ID the app is looked up by the bundle id")
    func missingAppIDLooksUpBundleID() throws {
        // Given: no app id, a bundle id padded with whitespace.
        // When: resolving the route.
        let resolution = try ASCAppResolution.resolve(appID: nil, bundleID: " com.example.app\n")
        // Then: the lookup route carries the trimmed bundle id.
        #expect(resolution == .lookup(bundleID: "com.example.app"))
    }

    @Test("a blank ASC_APP_ID counts as unset and falls through to the lookup")
    func blankAppIDLooksUpBundleID() throws {
        // Given: an app id of only whitespace, and a bundle id.
        // When: resolving the route.
        let resolution = try ASCAppResolution.resolve(appID: "  \n", bundleID: "com.example.app")
        // Then: the blank override is ignored.
        #expect(resolution == .lookup(bundleID: "com.example.app"))
    }

    @Test("neither variable set fails before any request", arguments: [
        (String?.none, String?.none),
        ("", ""),
        ("  ", "\n")
    ])
    func neitherSetThrows(appID: String?, bundleID: String?) {
        // Given/When/Then: with nothing to find the app by, resolving throws the missing error.
        #expect(throws: ASCAppIDError.missing) {
            try ASCAppResolution.resolve(appID: appID, bundleID: bundleID)
        }
    }

    @Test("the missing message names the variable, the gathered bundle id and where each comes from")
    func missingMessageNamesBothVariables() {
        // Given: the missing-id error.
        let message = ASCAppIDError.missing.description
        // Then: it names both sources.
        #expect(message.contains("ASC_APP_ID"))
        #expect(message.contains("build/armador.json"))
        #expect(message.contains("mise run generate"))
        #expect(message.contains(".env.local"))
    }

    // MARK: - singleMatch(_:bundleID:keyID:)

    @Test("exactly one app for the bundle id is the app")
    func oneMatchIsTheApp() throws {
        // Given: a lookup that returned one app.
        // When: picking the match.
        let appID = try ASCAppResolution.singleMatch(["<app_id>"], bundleID: "com.example.app", keyID: "<key_id>")
        // Then: its id comes back.
        #expect(appID == "<app_id>")
    }

    @Test("no app for the bundle id fails naming the bundle id and the key")
    func noMatchThrows() {
        // Given: a lookup that returned nothing.
        // When/Then: picking the match throws the error naming what was searched and with which key.
        #expect(throws: ASCAppIDError.noAppForBundleID(bundleID: "com.example.app", keyID: "<key_id>")) {
            try ASCAppResolution.singleMatch([], bundleID: "com.example.app", keyID: "<key_id>")
        }
        let message = ASCAppIDError.noAppForBundleID(bundleID: "com.example.app", keyID: "<key_id>").description
        #expect(message.contains("com.example.app") && message.contains("<key_id>"))
    }

    @Test("two apps for one bundle id is refused rather than guessed")
    func severalMatchesThrow() {
        // Given: a lookup that returned two apps.
        let appIDs = ["<app_id_1>", "<app_id_2>"]
        // When/Then: picking the match throws, listing both ids.
        #expect(throws: ASCAppIDError.ambiguousBundleID(bundleID: "com.example.app", appIDs: appIDs)) {
            try ASCAppResolution.singleMatch(appIDs, bundleID: "com.example.app", keyID: "<key_id>")
        }
        let message = ASCAppIDError.ambiguousBundleID(bundleID: "com.example.app", appIDs: appIDs).description
        #expect(message.contains("<app_id_1>") && message.contains("ASC_APP_ID"))
    }
}
