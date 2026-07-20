//
//  BuildStatusTableTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing
@testable import ReleaseCore

@Suite("BuildStatusTable")
struct BuildStatusTableTests {
    @Test("header lists the column titles")
    func header() {
        let header = BuildStatusTable.header()
        #expect(header.hasPrefix("PLATFORM"))
        #expect(header.contains("MARKETING"))
        #expect(header.contains("EXPIRED"))
    }

    @Test("row pads columns to fixed widths; last column unpadded")
    func rowPadding() {
        let row = BuildStatusTable.row(["IOS", "2026.07.100", "2607190836", "VALID", "x", "no"])
        #expect(row.hasPrefix("IOS       ")) // "IOS" + 7 spaces → width 10
        #expect(row.hasSuffix("no")) // EXPIRED column has no trailing padding
    }

    @Test("leftPadded pads short strings and truncates long ones with a trailing space")
    func padding() {
        #expect("AB".leftPadded(to: 5) == "AB   ")
        #expect("ABCDEFGH".leftPadded(to: 5) == "ABCD ")
        #expect("ABCDE".leftPadded(to: 5) == "ABCD ")
    }

    @Test("formatDate renders an em dash for nil and a UTC timestamp otherwise")
    func dates() {
        #expect(BuildStatusTable.formatDate(nil) == "—")
        let formatted = BuildStatusTable.formatDate(Date(timeIntervalSince1970: 0))
        #expect(formatted.hasPrefix("1970-01-01T00:00:00"))
    }
}
