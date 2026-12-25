//
//  BuildStatusTableTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

@Suite("BuildStatusTable")
struct BuildStatusTableTests {
    @Test("header lists the column titles")
    func header() {
        // Given/When: the table's header row.
        let header = BuildStatusTable.header()
        // Then: it opens with PLATFORM and names the other columns.
        #expect(header.hasPrefix("PLATFORM"))
        #expect(header.contains("MARKETING"))
        #expect(header.contains("EXPIRED"))
    }

    @Test("no build listed says that a fresh upload takes minutes to be listed")
    func noBuilds() {
        // Given / When: an empty answer for one build of one app.
        let message = BuildStatusTable.noBuildsMessage(appID: "42", filters: " (build 2607190836)")
        // Then: what was asked, and to ask again before concluding.
        #expect(message == """
        No builds found for app 42 (build 2607190836).
          A build uploaded moments ago can take a few minutes to be listed: run `status` again before concluding.
        """)
    }

    @Test("row pads columns to fixed widths; last column unpadded")
    func rowPadding() {
        // Given/When: one row of six cells.
        let row = BuildStatusTable.row(["IOS", "2026.07.100", "2607190836", "VALID", "x", "no"])
        // Then: the first cell is padded to its width and the last is not padded.
        #expect(row.hasPrefix("IOS       ")) // "IOS" + 7 spaces → width 10
        #expect(row.hasSuffix("no")) // EXPIRED column has no trailing padding
    }

    @Test("leftPadded pads short strings and truncates long ones with a trailing space")
    func padding() {
        // Given/When/Then: a short value is padded; one at or over the width is cut, keeping a space.
        #expect("AB".leftPadded(to: 5) == "AB   ")
        #expect("ABCDEFGH".leftPadded(to: 5) == "ABCD ")
        #expect("ABCDE".leftPadded(to: 5) == "ABCD ")
    }

    @Test("formatDate renders an em dash for nil and a UTC timestamp otherwise")
    func dates() {
        // Given/When/Then: no date renders as an em dash.
        #expect(BuildStatusTable.formatDate(nil) == "—")
        // Given/When: the epoch.
        let formatted = BuildStatusTable.formatDate(Date(timeIntervalSince1970: 0))
        // Then: it renders in UTC.
        #expect(formatted.hasPrefix("1970-01-01T00:00:00"))
    }
}
