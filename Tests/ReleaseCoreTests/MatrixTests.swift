//
//  MatrixTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The platform × distribution-type matrix rules: ad-hoc not on Mac, developer-id Mac-only, only
//  app-store uploads, and the per-platform artifact extension.
//

import Testing
@testable import ReleaseCore

@Suite("Platform × DistributionType matrix")
struct MatrixTests {
    @Test("ad-hoc is unavailable on macOS, available on iOS/visionOS")
    func adHocMatrix() {
        #expect(!DistributionType.adHoc.supports(.macOS))
        #expect(DistributionType.adHoc.supports(.iOS))
        #expect(DistributionType.adHoc.supports(.visionOS))
    }

    @Test("developer-id is macOS-only")
    func developerIDMatrix() {
        #expect(DistributionType.developerID.supports(.macOS))
        #expect(!DistributionType.developerID.supports(.iOS))
        #expect(!DistributionType.developerID.supports(.visionOS))
    }

    @Test("only app-store is uploadable")
    func uploadable() {
        #expect(DistributionType.appStore.isUploadable)
        for type in DistributionType.allCases where type != .appStore {
            #expect(!type.isUploadable)
        }
    }

    @Test("macOS artifact is a pkg; iOS/visionOS are ipa")
    func artifactExtensions() {
        #expect(Platform.macOS.artifactExtension == "pkg")
        #expect(Platform.iOS.artifactExtension == "ipa")
        #expect(Platform.visionOS.artifactExtension == "ipa")
    }
}
