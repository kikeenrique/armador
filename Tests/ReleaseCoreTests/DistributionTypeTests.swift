//
//  DistributionTypeTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Testing
@testable import ReleaseCore

@Suite("DistributionType attributes")
struct DistributionTypeTests {
    @Test("modern method value per type")
    func methods() {
        #expect(DistributionType.appStore.method == "app-store-connect")
        #expect(DistributionType.adHoc.method == "release-testing")
        #expect(DistributionType.development.method == "debugging")
        #expect(DistributionType.developerID.method == "developer-id")
    }

    @Test("filename tag per type")
    func tags() {
        #expect(DistributionType.appStore.artifactTag == "appstore")
        #expect(DistributionType.adHoc.artifactTag == "adhoc")
        #expect(DistributionType.development.artifactTag == "development")
        #expect(DistributionType.developerID.artifactTag == "developerid")
    }

    @Test("only app-store is uploadable")
    func uploadable() {
        #expect(DistributionType.appStore.isUploadable)
        #expect(!DistributionType.adHoc.isUploadable)
        #expect(!DistributionType.development.isUploadable)
        #expect(!DistributionType.developerID.isUploadable)
    }

    @Test("per-platform support matrix")
    func supports() {
        #expect(DistributionType.adHoc.supports(.iOS))
        #expect(DistributionType.adHoc.supports(.visionOS))
        #expect(!DistributionType.adHoc.supports(.macOS))
        #expect(DistributionType.developerID.supports(.macOS))
        #expect(!DistributionType.developerID.supports(.iOS))
        #expect(DistributionType.appStore.supports(.macOS))
        #expect(DistributionType.development.supports(.visionOS))
    }
}
