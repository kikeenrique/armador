//
//  SnapshotRecordSliceTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import ReleaseCore
import Testing

@Suite("SnapshotRecordSlice — the platform one snapshot-record works on")
struct SnapshotRecordSliceTests {
    @Test("no flag is the iOS slice, and each flag is its own platform's")
    func selection() throws {
        // Given/When: the slice of no flag, and of each flag alone.
        let none = try SnapshotRecordSlice.selected(visionOS: false, macOS: false, tvOS: false)
        let vision = try SnapshotRecordSlice.selected(visionOS: true, macOS: false, tvOS: false)
        let mac = try SnapshotRecordSlice.selected(visionOS: false, macOS: true, tvOS: false)
        let television = try SnapshotRecordSlice.selected(visionOS: false, macOS: false, tvOS: true)

        // Then: both passes run on the platform the flag names.
        #expect(none.platform == .iOS)
        #expect(vision.platform == .visionOS)
        #expect(mac.platform == .macOS)
        #expect(television.platform == .tvOS)
    }

    @Test("each slice's labels are its own, and the iOS ones carry no suffix")
    func labelSuffixes() {
        // Given/When: the suffix of every slice.
        let suffixes = SnapshotRecordSlice.allCases.map(\.labelSuffix)

        // Then: no two slices write the same result bundle or log.
        #expect(suffixes == ["", "-macOS", "-visionOS", "-tvOS"])
    }

    @Test("a platform only the tests scheme builds has a slice there, which the default scheme would refuse")
    func platformOfTheTestsSchemeAlone() throws {
        // Given: an app whose tests scheme alone builds for tvOS, and the tvOS slice.
        let context = AppContext(name: "Sample", schemePlatforms: ["Sample": [.iOS], "Sample-Tests": [.iOS, .tvOS]])
        let platform = try SnapshotRecordSlice.selected(visionOS: false, macOS: false, tvOS: true).platform

        // When/Then: the scheme both passes run accepts it, and the default scheme does not.
        let tested = try AppPlatforms.platforms(ofScheme: "Sample-Tests", in: context)
        #expect(try AppPlatforms.require([platform], scheme: "Sample-Tests", declared: tested) == [.tvOS])
        #expect(throws: AppPlatformsError.undeclared([.tvOS], scheme: "Sample", declared: [.iOS])) {
            try AppPlatforms.require([platform], scheme: "Sample", declared: context.platforms)
        }
    }

    @Test("two or three flags are refused, in a line that names all of them", arguments: [
        (true, true, false), (true, false, true), (false, true, true), (true, true, true)
    ])
    func exclusivity(visionOS: Bool, macOS: Bool, tvOS: Bool) {
        // Given: more than one flag. When: the slice is chosen. Then: it is refused.
        #expect(throws: SnapshotRecordSliceError.severalPlatforms) {
            try SnapshotRecordSlice.selected(visionOS: visionOS, macOS: macOS, tvOS: tvOS)
        }
        let refusal = SnapshotRecordSliceError.severalPlatforms.description
        #expect(refusal == "pass at most one of --visionos / --macos / --tvos.")
    }
}
