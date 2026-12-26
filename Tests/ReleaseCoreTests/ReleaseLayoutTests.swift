//
//  ReleaseLayoutTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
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
        // Given/When/Then: a layout rooted at /repo puts its working dirs under build/.
        #expect(layout.buildDir.path == "/repo/build")
        #expect(layout.exportOptionsDir.path == "/repo/build/export-options")
    }

    @Test("type-tagged artifact + dSYM + export dir + export-options names")
    func artifacts() {
        // Given/When/Then: every per-platform, per-type name carries both.
        #expect(layout.artifactURL(.iOS, .appStore).lastPathComponent == "ExampleApp-ios-appstore.ipa")
        #expect(layout.artifactURL(.macOS, .appStore).lastPathComponent == "ExampleApp-macos-appstore.pkg")
        #expect(layout.artifactURL(.visionOS, .adHoc).lastPathComponent == "ExampleApp-visionos-adhoc.ipa")
        #expect(layout.dSYMsZipURL(.visionOS).lastPathComponent == "dSYMs-visionos.zip")
        #expect(layout.exportDir(.iOS, .development).lastPathComponent == "export-ios-development")
        #expect(layout.exportOptionsURL(.macOS, .appStore).lastPathComponent == "ExportOptions-macos-appstore.plist")
    }

    @Test("tvOS has paths of its own beside iOS's, in a release and in a trial")
    func tvPaths() {
        // Given/When/Then: the names a GitHub Release carries, and the archive named by the platform.
        #expect(layout.artifactURL(.tvOS, .appStore).path == "/repo/build/ExampleApp-tvos-appstore.ipa")
        #expect(layout.dSYMsZipURL(.tvOS).lastPathComponent == "dSYMs-tvos.zip")
        #expect(layout.exportDir(.tvOS, .appStore).lastPathComponent == "export-tvos-appstore")
        #expect(layout.exportOptionsURL(.tvOS, .appStore).lastPathComponent == "ExportOptions-tvos-appstore.plist")
        #expect(layout.archiveURL(.tvOS, version: version).lastPathComponent == "ExampleApp-tvos 2607190836.xcarchive")
        #expect(layout.trial.archiveURL(.tvOS, version: version).path
            == "/repo/build/trial/ExampleApp-tvos 2607190836.xcarchive")
    }

    @Test("archiveURL lives under the build-dated Organizer folder with a per-build name")
    func archive() {
        // Given/When: the iOS archive path for a recorded version.
        let url = layout.archiveURL(.iOS, version: version)
        // Then: it sits in the Organizer's folder for the build's date, named by the build.
        #expect(url.lastPathComponent == "ExampleApp-ios 2607190836.xcarchive")
        #expect(url.deletingLastPathComponent().lastPathComponent == "2026-07-19")
        #expect(url.path.hasSuffix("Library/Developer/Xcode/Archives/2026-07-19/ExampleApp-ios 2607190836.xcarchive"))
    }

    @Test("fromEnvironment resolves a non-empty root")
    func fromEnvironment() {
        // Given/When/Then: the layout built from the process environment has a root.
        #expect(!ReleaseLayout.fromEnvironment().root.path.isEmpty)
    }
}
