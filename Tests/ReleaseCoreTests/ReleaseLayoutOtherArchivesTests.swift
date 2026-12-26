//
//  ReleaseLayoutOtherArchivesTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

/// Which archive `export` names when the recorded build has none for its platform.
@Suite("ReleaseLayout, archives of other builds")
struct ReleaseLayoutOtherArchivesTests {
    private let layout = ReleaseLayout(root: URL(fileURLWithPath: "/repo"))
    /// The version the record holds: the last lone archive's.
    private let recorded = ReleaseVersion(marketing: "2026.07.100", build: "2607190840")

    private func archive(_ platform: Platform, _ build: String, in layout: ReleaseLayout) -> URL {
        layout.archiveURL(platform, version: ReleaseVersion(marketing: "2026.07.100", build: build))
    }

    @Test("after lone archives of two platforms, the export of the first names its archive and the recorded build")
    func foundUnderAnotherBuild() {
        // Given: iOS archived first, then macOS, whose build the record now holds.
        let iOSArchive = archive(.iOS, "2607190836", in: layout)
        let macOSArchive = archive(.macOS, recorded.build, in: layout)

        // When: iOS has no archive under the recorded build.
        let error = layout.missingArchiveError(.iOS, version: recorded, archives: [macOSArchive, iOSArchive])

        // Then: the error carries the iOS archive and the build to archive under.
        #expect(error == .archiveOfAnotherBuild(
            .iOS,
            path: archive(.iOS, recorded.build, in: layout).path,
            found: iOSArchive.path,
            recordedBuild: recorded.build
        ))
    }

    @Test("of several other builds the highest is named, by number and not by text")
    func highestBuild() {
        // Given: a short build typed by hand, which sorts last as text, and two computed ones.
        let archives = ["99", "2607190836", "2607180900"].map { archive(.iOS, $0, in: layout) }

        // When: the error is made.
        let error = layout.missingArchiveError(.iOS, version: recorded, archives: archives)

        // Then: it names the highest build's archive.
        #expect(error.description.contains("ExampleApp-ios 2607190836.xcarchive"))
    }

    @Test("with no other archive of the platform the message stays the plain one")
    func noneFound() {
        // Given: another platform's archive, another app's, and a file that is no archive.
        let folder = URL(fileURLWithPath: "/archives")
        let others = [
            archive(.macOS, "2607190836", in: layout),
            folder.appendingPathComponent("OtherApp-ios 2607190836.xcarchive"),
            folder.appendingPathComponent("ExampleApp-ios 2607190836.zip")
        ]
        let plain = MissingBuildFileError.archive(.iOS, path: archive(.iOS, recorded.build, in: layout).path)

        // When / Then: neither those nor an empty list give an archive to name.
        #expect(layout.missingArchiveError(.iOS, version: recorded, archives: others) == plain)
        #expect(layout.missingArchiveError(.iOS, version: recorded, archives: []) == plain)
    }

    @Test("a trial looks in its own folder only")
    func trialFolder() throws {
        // Given: a trial's folder with an iOS archive, and one beside it in `build/`.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("archives-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let trial = ReleaseLayout(root: root).trial
        let inTrial = archive(.iOS, "2607190836", in: trial)
        let outside = root.appendingPathComponent("build/ExampleApp-ios 2607190838.xcarchive")
        for folder in [inTrial, outside] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }

        // When: the trial lists its archives.
        let names = trial.archivesOnDisk().map(\.lastPathComponent)

        // Then: only its own is there.
        #expect(names == [inTrial.lastPathComponent])
    }

    @Test("archives are found in the Organizer's dated folders, and a missing folder has none")
    func datedFolders() throws {
        // Given: two dated folders with an archive each, one of which has a folder inside.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("archives-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        for path in ["2026-07-18/ExampleApp-ios 1.xcarchive/Products", "2026-07-19/ExampleApp-ios 2.xcarchive"] {
            try FileManager.default.createDirectory(
                at: root.appendingPathComponent(path), withIntermediateDirectories: true
            )
        }

        // When: the folder is searched, and one that does not exist.
        let names = ReleaseLayout.archives(under: root).map(\.lastPathComponent).sorted()
        let none = ReleaseLayout.archives(under: root.appendingPathComponent("missing"))

        // Then: both archives are found, and nothing in the missing folder.
        #expect(names == ["ExampleApp-ios 1.xcarchive", "ExampleApp-ios 2.xcarchive"])
        #expect(none.isEmpty)
    }
}
