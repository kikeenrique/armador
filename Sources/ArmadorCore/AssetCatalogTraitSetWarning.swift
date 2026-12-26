//
//  AssetCatalogTraitSetWarning.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The one warning a build lets through: Apple's asset catalog tool (`actool`) saying that it knows no
/// trait set for the device it thins for.
///
/// The tool prints it while it compiles a phone app's catalog with another device as the thinning device:
/// a watch, a TV or a headset. The device's model and version are arguments xcodebuild gives the tool, not
/// values an app sets, so armador takes it that an app cannot act on the line. That is a reading of the
/// tool's arguments, not something proven. Every other warning of the tool, such as a missing image, still
/// fails the build.
/// `specs/build-and-commands.md` § Build once, test elsewhere.
public enum AssetCatalogTraitSetWarning {
    /// Why the line is let through, as the console and the run summary say it.
    static let reason = "Apple's asset catalog tool; no change in the app is known to remove it"

    /// Whether the whole of `line` is the warning:
    /// `warning: Could not get trait set for device <model> with version <version>`, alone or after
    /// `<absolute path>.xcassets: `. An app reported the form without the path from a call of the tool that
    /// compiles two catalogs.
    ///
    /// The path holds no colon and the model and the version no space, so a diagnostic that quotes the
    /// text, and the text with anything else before or after it, are not the warning.
    public static func matches(_ line: String) -> Bool {
        line.wholeMatch(
            of: /(?:\/[^:]*\.xcassets: )?warning: Could not get trait set for device \S+ with version \S+/
        ) != nil
    }

    /// What a run prints for the `lines` it let through, all in one message; `nil` when there are none.
    public static func notice(for lines: [String]) -> String? {
        guard !lines.isEmpty else {
            return nil
        }
        return (["⚠︎ warning let through (\(reason)):"] + lines.map { "    \($0)" }).joined(separator: "\n")
    }
}
