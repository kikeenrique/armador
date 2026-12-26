//
//  DistributionTypeTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

@Suite("DistributionType attributes")
struct DistributionTypeTests {
    @Test("modern method value per type")
    func methods() {
        // Given/When/Then: each type maps to Xcode's current ExportOptions method name.
        #expect(DistributionType.appStore.method == "app-store-connect")
        #expect(DistributionType.adHoc.method == "release-testing")
        #expect(DistributionType.development.method == "debugging")
        #expect(DistributionType.developerID.method == "developer-id")
    }

    @Test("filename tag per type")
    func tags() {
        // Given/When/Then: each type has its artifact filename tag.
        #expect(DistributionType.appStore.artifactTag == "appstore")
        #expect(DistributionType.adHoc.artifactTag == "adhoc")
        #expect(DistributionType.development.artifactTag == "development")
        #expect(DistributionType.developerID.artifactTag == "developerid")
    }

    @Test("only app-store is uploadable")
    func uploadable() {
        // Given/When/Then: only the app-store artifact goes to App Store Connect.
        #expect(DistributionType.appStore.isUploadable)
        #expect(!DistributionType.adHoc.isUploadable)
        #expect(!DistributionType.development.isUploadable)
        #expect(!DistributionType.developerID.isUploadable)
    }

    @Test("per-platform support matrix")
    func supports() {
        // Given/When/Then: ad-hoc is not on macOS, developer-id is macOS only, the rest go everywhere.
        #expect(DistributionType.adHoc.supports(.iOS))
        #expect(DistributionType.adHoc.supports(.visionOS))
        #expect(!DistributionType.adHoc.supports(.macOS))
        #expect(DistributionType.developerID.supports(.macOS))
        #expect(!DistributionType.developerID.supports(.iOS))
        #expect(DistributionType.appStore.supports(.macOS))
        #expect(DistributionType.development.supports(.visionOS))
    }

    @Test("tvOS has the types iOS has", arguments: DistributionType.allCases)
    func tvSupport(type: DistributionType) {
        // Given/When/Then: each type answers for the TV as for the iPhone, and neither needs an installer
        // certificate.
        #expect(type.supports(.tvOS) == type.supports(.iOS))
        #expect(ExportOptionsPlist.installerCertificate(for: .tvOS, distributionType: type) == nil)
    }
}
