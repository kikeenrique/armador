//
//  TestDeviceBootPolicyTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import ReleaseCore
import Testing

@Suite("TestDeviceBootPolicy")
struct TestDeviceBootPolicyTests {
    @Test("a direct iOS run boots its device before xcodebuild starts")
    func iOSDirectPreBoots() {
        // Given/When: an iOS run on the device itself (`--no-parallel`, or a cap of one worker).
        // Then: armador boots it, so xcodebuild finds it booted and leaves it running.
        #expect(TestDeviceBootPolicy.preBoots(platform: .iOS, parallel: false))
    }

    @Test("a direct visionOS run boots its device before xcodebuild starts")
    func visionOSDirectPreBoots() {
        // Given/When: a visionOS run on the device itself — the UI lanes' `--no-parallel` shape.
        // Then: the same pre-boot as iOS.
        #expect(TestDeviceBootPolicy.preBoots(platform: .visionOS, parallel: false))
    }

    @Test("a parallel run leaves the boot to xcodebuild, which owns its clones")
    func parallelDoesNotPreBoot() {
        // Given/When: an iOS run on 2+ clones. Then: nothing is booted by armador.
        #expect(!TestDeviceBootPolicy.preBoots(platform: .iOS, parallel: true))
        #expect(!TestDeviceBootPolicy.preBoots(platform: .visionOS, parallel: true))
    }

    @Test("native macOS has no simulator to boot")
    func macOSDoesNotPreBoot() {
        // Given/When: a macOS run, which is never parallel. Then: no boot.
        #expect(!TestDeviceBootPolicy.preBoots(platform: .macOS, parallel: false))
    }
}
