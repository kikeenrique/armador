//
//  ReleaseLayoutTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing
@testable import ReleaseCore

@Suite("ReleaseLayout")
struct ReleaseLayoutTests {
    private let layout = ReleaseLayout(root: URL(fileURLWithPath: "/repo"))
    private let version = ReleaseVersion(marketing: "2026.07.100", build: "2607190836")

    @Test("build + export-options dirs derive from the root")
    func dirs() {
        #expect(layout.buildDir.path == "/repo/build")
        #expect(layout.exportOptionsDir.path == "/repo/build/export-options")
    }

    @Test("type-tagged artifact + dSYM + export dir + export-options names")
    func artifacts() {
        #expect(layout.artifactURL(.iOS, .appStore).lastPathComponent == "ExampleApp-ios-appstore.ipa")
        #expect(layout.artifactURL(.macOS, .appStore).lastPathComponent == "ExampleApp-macos-appstore.pkg")
        #expect(layout.artifactURL(.visionOS, .adHoc).lastPathComponent == "ExampleApp-visionos-adhoc.ipa")
        #expect(layout.dSYMsZipURL(.visionOS).lastPathComponent == "dSYMs-visionos.zip")
        #expect(layout.exportDir(.iOS, .development).lastPathComponent == "export-ios-development")
        #expect(layout.exportOptionsURL(.macOS, .appStore).lastPathComponent == "ExportOptions-macos-appstore.plist")
    }

    @Test("archiveURL lives under the build-dated Organizer folder with a per-build name")
    func archive() {
        let url = layout.archiveURL(.iOS, version: version)
        #expect(url.lastPathComponent == "ExampleApp-ios 2607190836.xcarchive")
        #expect(url.deletingLastPathComponent().lastPathComponent == "2026-07-19")
        #expect(url.path.hasSuffix("Library/Developer/Xcode/Archives/2026-07-19/ExampleApp-ios 2607190836.xcarchive"))
    }

    @Test("fromEnvironment resolves a non-empty root")
    func fromEnvironment() {
        #expect(!ReleaseLayout.fromEnvironment().root.path.isEmpty)
    }
}
