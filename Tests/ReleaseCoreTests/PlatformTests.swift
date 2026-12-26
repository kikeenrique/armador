//
//  PlatformTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

@Suite("Platform")
struct PlatformTests {
    @Test("parse trims whitespace and maps every platform")
    func parseValid() throws {
        // Given/When/Then: comma-separated names, spaced or repeated, parse in order.
        #expect(try Platform.parse(list: "ios, macos ,visionos, tvos") == [.iOS, .macOS, .visionOS, .tvOS])
        #expect(try Platform.parse(list: "visionos") == [.visionOS])
        #expect(try Platform.parse(list: "ios,ios") == [.iOS, .iOS])
    }

    @Test("parse rejects an all-empty list")
    func parseEmpty() {
        // Given/When/Then: a list of blanks throws.
        #expect(throws: PlatformListError.self) {
            try Platform.parse(list: " , ")
        }
    }

    @Test("parse rejects an unknown platform")
    func parseUnknown() {
        // Given/When/Then: a name armador does not know throws.
        #expect(throws: PlatformListError.self) {
            try Platform.parse(list: "ios,android")
        }
    }

    @Test("archiveDestination + artifactExtension per platform")
    func attributes() {
        // Given/When/Then: each platform's generic archive destination and artifact extension.
        #expect(Platform.iOS.archiveDestination == "generic/platform=iOS")
        #expect(Platform.macOS.archiveDestination == "generic/platform=macOS")
        #expect(Platform.visionOS.archiveDestination == "generic/platform=visionOS")
        #expect(Platform.iOS.artifactExtension == "ipa")
        #expect(Platform.visionOS.artifactExtension == "ipa")
        #expect(Platform.macOS.artifactExtension == "pkg")
        #expect(Platform.tvOS.archiveDestination == "generic/platform=tvOS")
        #expect(Platform.tvOS.artifactExtension == "ipa")
        #expect(Platform.watchOS.archiveDestination == nil)
    }

    @Test("error descriptions name the cause")
    func errorText() {
        // Given/When/Then: the empty error says so; the unknown one names the input and the valid names.
        #expect(PlatformListError.empty.description.contains("No platforms"))
        #expect(PlatformListError.unknown("android").description.contains("android"))
        #expect(PlatformListError.unknown("android").description.contains("ios"))
    }
}
