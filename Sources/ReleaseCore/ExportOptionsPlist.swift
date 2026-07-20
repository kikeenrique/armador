//
//  ExportOptionsPlist.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The `-exportOptionsPlist` for `xcodebuild -exportArchive`, generated from the `DistributionType`
//  rather than kept as a static file per platform (ADR-0020 facet b / plan § ExportOptions). Only
//  `method` — and, for the macOS `.pkg`, the installer certificate — varies; everything else is
//  constant. Keys verified from `xcodebuild -help` (Xcode 26); `uploadBitcode` is gone (dropped in
//  Xcode 14+). `manageAppVersionAndBuildNumber = false` keeps App Store Connect from clobbering our
//  date-time build number (ADR-0020 facet c).
//

import Foundation

public enum ExportOptionsPlist {
    /// The default App Store installer identity for the macOS `.pkg`. (`developer-id` uses
    /// "Developer ID Installer" instead — supplied by the caller when that sub-flow lands.)
    public static let macAppStoreInstallerCertificate = "Mac Installer Distribution"

    public static func make(distributionType: DistributionType,
                            teamID: String,
                            installerSigningCertificate: String? = nil) -> String {
        var body = """
            <key>method</key>
            <string>\(distributionType.method)</string>
            <key>teamID</key>
            <string>\(teamID)</string>
            <key>uploadSymbols</key>
            <true/>
            <key>destination</key>
            <string>export</string>
            <key>signingStyle</key>
            <string>automatic</string>
            <key>manageAppVersionAndBuildNumber</key>
            <false/>
        """

        if let installerSigningCertificate {
            body += """

                <key>installerSigningCertificate</key>
                <string>\(installerSigningCertificate)</string>
            """
        }

        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
        \(body)
        </dict>
        </plist>

        """
    }

    /// The installer certificate an App Store `.pkg` export needs, if any. Only macOS App Store export
    /// requires one; everything else signs the app bundle alone.
    public static func installerCertificate(for platform: Platform,
                                            distributionType: DistributionType) -> String? {
        switch (platform, distributionType) {
        case (.macOS, .appStore):
            macAppStoreInstallerCertificate
        default:
            nil
        }
    }
}
