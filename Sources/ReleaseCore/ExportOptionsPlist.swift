//
//  ExportOptionsPlist.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The `-exportOptionsPlist` for `xcodebuild -exportArchive`, generated from the `DistributionType`
//  rather than kept as a static file per platform (ADR-0002 facet b / plan § ExportOptions). Only
//  `method` — and, for the macOS `.pkg`, the installer certificate — varies; everything else is
//  constant; the keys are the ones `xcodebuild -help` lists. `manageAppVersionAndBuildNumber = false`
//  keeps App Store Connect from clobbering our date-time build number (ADR-0002 facet c).
//

import Foundation

public enum ExportOptionsPlist {
    /// The default App Store installer identity for the macOS `.pkg`. A `developer-id` export needs
    /// "Developer ID Installer" instead, supplied by the caller.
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
        case (.macOS, .adHoc),
             (.macOS, .development),
             (.macOS, .developerID),
             (.iOS, _),
             (.visionOS, _),
             (.watchOS, _),
             (.tvOS, _):
            nil
        }
    }
}
