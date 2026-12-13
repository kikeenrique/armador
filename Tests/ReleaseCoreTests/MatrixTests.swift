//
//  MatrixTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

@Suite("Platform × DistributionType matrix")
struct MatrixTests {
    @Test("ad-hoc is unavailable on macOS, available on iOS/visionOS")
    func adHocMatrix() {
        // Given/When/Then: ad-hoc support per platform.
        #expect(!DistributionType.adHoc.supports(.macOS))
        #expect(DistributionType.adHoc.supports(.iOS))
        #expect(DistributionType.adHoc.supports(.visionOS))
    }

    @Test("developer-id is macOS-only")
    func developerIDMatrix() {
        // Given/When/Then: developer-id support per platform.
        #expect(DistributionType.developerID.supports(.macOS))
        #expect(!DistributionType.developerID.supports(.iOS))
        #expect(!DistributionType.developerID.supports(.visionOS))
    }

    @Test("only app-store is uploadable")
    func uploadable() {
        // Given/When/Then: app-store uploads, and every other type does not.
        #expect(DistributionType.appStore.isUploadable)
        for type in DistributionType.allCases where type != .appStore {
            #expect(!type.isUploadable)
        }
    }

    @Test("macOS artifact is a pkg; iOS/visionOS are ipa")
    func artifactExtensions() {
        // Given/When/Then: the artifact extension per platform.
        #expect(Platform.macOS.artifactExtension == "pkg")
        #expect(Platform.iOS.artifactExtension == "ipa")
        #expect(Platform.visionOS.artifactExtension == "ipa")
    }
}
