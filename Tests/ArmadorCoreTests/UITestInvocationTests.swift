//
//  UITestInvocationTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

@Suite("UITestInvocation")
struct UITestInvocationTests {
    @Test("forces xrOS via SUPPORTED_PLATFORMS + device family 7")
    func xrOSForce() {
        let invocation = UITestInvocation(scheme: "Application-UITests",
                                          destination: "platform=visionOS Simulator,name=Apple Vision Pro,OS=26.5")
        #expect(invocation.tuistArguments == [
            "xcodebuild", "test",
            "-scheme", "Application-UITests",
            "-destination", "platform=visionOS Simulator,name=Apple Vision Pro,OS=26.5",
            "SUPPORTED_PLATFORMS=xrsimulator xros iphonesimulator iphoneos",
            "TARGETED_DEVICE_FAMILY=1,2,7"
        ])
    }
}
