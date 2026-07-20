//
//  ExportOptionsPlistTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The generated ExportOptions.plist must parse as a real plist, carry the modern `method` value, keep
//  `manageAppVersionAndBuildNumber=false` (so ASC can't clobber our build number), and add the installer
//  certificate only for the macOS App Store `.pkg`.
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
        let plist = try parse(ExportOptionsPlist.make(distributionType: .appStore, teamID: "ABCDE12345"))
        #expect(plist["method"] as? String == "app-store-connect")
        #expect(plist["teamID"] as? String == "ABCDE12345")
        #expect(plist["destination"] as? String == "export")
    }

    @Test("manageAppVersionAndBuildNumber is always false")
    func doesNotManageBuildNumber() throws {
        for type in DistributionType.allCases {
            let plist = try parse(ExportOptionsPlist.make(distributionType: type, teamID: "T"))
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
        let plist = try parse(ExportOptionsPlist.make(distributionType: pair.0, teamID: "T"))
        #expect(plist["method"] as? String == pair.1)
    }

    @Test("installer certificate is present only for the macOS app-store pkg")
    func installerCertificate() throws {
        let mac = ExportOptionsPlist.installerCertificate(for: .macOS, distributionType: .appStore)
        #expect(mac == "Mac Installer Distribution")
        #expect(ExportOptionsPlist.installerCertificate(for: .iOS, distributionType: .appStore) == nil)
        #expect(ExportOptionsPlist.installerCertificate(for: .macOS, distributionType: .development) == nil)

        let withCert = try parse(ExportOptionsPlist.make(
            distributionType: .appStore,
            teamID: "T",
            installerSigningCertificate: mac
        ))
        #expect(withCert["installerSigningCertificate"] as? String == "Mac Installer Distribution")
    }

    @Test("no bitcode key — dropped in Xcode 14+")
    func noBitcode() {
        let xml = ExportOptionsPlist.make(distributionType: .appStore, teamID: "T")
        #expect(!xml.contains("uploadBitcode"))
    }
}
