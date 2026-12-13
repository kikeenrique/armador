//
//  ExportOptionsPlistTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

@Suite("ExportOptionsPlist")
struct ExportOptionsPlistTests {
    private func parse(_ xml: String) throws -> [String: Any] {
        let data = Data(xml.utf8)
        let object = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        return try #require(object as? [String: Any])
    }

    @Test("app-store maps to the modern method and is a valid plist")
    func appStoreMethod() throws {
        // Given/When: the app-store plist, parsed as a real property list.
        let plist = try parse(ExportOptionsPlist.make(distributionType: .appStore, teamID: "ABCDE12345"))
        // Then: it carries the modern method, the team and a local export.
        #expect(plist["method"] as? String == "app-store-connect")
        #expect(plist["teamID"] as? String == "ABCDE12345")
        #expect(plist["destination"] as? String == "export")
    }

    @Test("manageAppVersionAndBuildNumber is always false")
    func doesNotManageBuildNumber() throws {
        // Given: every distribution type.
        for type in DistributionType.allCases {
            // When: making its plist.
            let plist = try parse(ExportOptionsPlist.make(distributionType: type, teamID: "T"))
            // Then: App Store Connect is told not to rewrite the version, so our build number stands.
            #expect(plist["manageAppVersionAndBuildNumber"] as? Bool == false)
        }
    }

    @Test("method values match the DistributionType matrix", arguments: [
        (DistributionType.appStore, "app-store-connect"),
        (.adHoc, "release-testing"),
        (.development, "debugging"),
        (.developerID, "developer-id")
    ])
    func allMethods(_ pair: (DistributionType, String)) throws {
        // Given/When: the plist for one type.
        let plist = try parse(ExportOptionsPlist.make(distributionType: pair.0, teamID: "T"))
        // Then: its method is that type's.
        #expect(plist["method"] as? String == pair.1)
    }

    @Test("installer certificate is present only for the macOS app-store pkg")
    func installerCertificate() throws {
        // Given/When: the installer certificate per platform and type.
        let mac = ExportOptionsPlist.installerCertificate(for: .macOS, distributionType: .appStore)
        // Then: only the macOS App Store export has one.
        #expect(mac == "Mac Installer Distribution")
        #expect(ExportOptionsPlist.installerCertificate(for: .iOS, distributionType: .appStore) == nil)
        #expect(ExportOptionsPlist.installerCertificate(for: .macOS, distributionType: .development) == nil)

        // When: making the plist with that certificate.
        let withCert = try parse(ExportOptionsPlist.make(
            distributionType: .appStore,
            teamID: "T",
            installerSigningCertificate: mac
        ))
        // Then: the plist names it.
        #expect(withCert["installerSigningCertificate"] as? String == "Mac Installer Distribution")
    }

    @Test("no bitcode key — dropped in Xcode 14+")
    func noBitcode() {
        // Given/When: the app-store plist's text.
        let xml = ExportOptionsPlist.make(distributionType: .appStore, teamID: "T")
        // Then: it carries no bitcode key, which current Xcode does not accept.
        #expect(!xml.contains("uploadBitcode"))
    }
}
