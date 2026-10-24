//
//  ASCAppIDTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Testing
@testable import ReleaseCore

@Suite("ASCAppID")
struct ASCAppIDTests {
    @Test("an empty app id fails with the error that names ASC_APP_ID")
    func emptyThrows() {
        // Given/When/Then: an unset id (the empty default) is refused before any request.
        #expect(throws: ASCAppIDError.missing) {
            try ASCAppID.require("")
        }
    }

    @Test("a whitespace-only app id counts as unset")
    func blankThrows() {
        // Given/When/Then: only spaces and a newline are refused the same way.
        #expect(throws: ASCAppIDError.missing) {
            try ASCAppID.require("  \n")
        }
    }

    @Test("a set app id is returned trimmed")
    func setReturnsValue() throws {
        // Given: a placeholder id padded with whitespace.
        // When: requiring it.
        let appID = try ASCAppID.require(" <app_id> ")
        // Then: the id itself comes back.
        #expect(appID == "<app_id>", "the value should be returned without its padding")
    }

    @Test("the missing-id message names ASC_APP_ID and where it comes from")
    func messageNamesTheVariable() {
        // Given: the missing-id error.
        let message = ASCAppIDError.missing.description
        // Then: it names the variable and both of its sources.
        #expect(message.contains("ASC_APP_ID"))
        #expect(message.contains(".env.local"))
        #expect(message.contains("CI"))
    }
}
