//
//  PlatformTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Testing
@testable import ReleaseCore

@Suite("Platform")
struct PlatformTests {
    @Test("parse trims whitespace and maps every platform")
    func parseValid() throws {
        #expect(try Platform.parse(list: "ios, macos ,visionos") == [.iOS, .macOS, .visionOS])
        #expect(try Platform.parse(list: "visionos") == [.visionOS])
        #expect(try Platform.parse(list: "ios,ios") == [.iOS, .iOS])
    }

    @Test("parse rejects an all-empty list")
    func parseEmpty() {
        #expect(throws: PlatformListError.self) {
            try Platform.parse(list: " , ")
        }
    }

    @Test("parse rejects an unknown platform")
    func parseUnknown() {
        #expect(throws: PlatformListError.self) {
            try Platform.parse(list: "ios,tvos")
        }
    }

    @Test("archiveDestination + artifactExtension per platform")
    func attributes() {
        #expect(Platform.iOS.archiveDestination == "generic/platform=iOS")
        #expect(Platform.macOS.archiveDestination == "generic/platform=macOS")
        #expect(Platform.visionOS.archiveDestination == "generic/platform=visionOS")
        #expect(Platform.iOS.artifactExtension == "ipa")
        #expect(Platform.visionOS.artifactExtension == "ipa")
        #expect(Platform.macOS.artifactExtension == "pkg")
    }

    @Test("error descriptions name the cause")
    func errorText() {
        #expect(PlatformListError.empty.description.contains("No platforms"))
        #expect(PlatformListError.unknown("tvos").description.contains("tvos"))
        #expect(PlatformListError.unknown("tvos").description.contains("ios"))
    }
}
