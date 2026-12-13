//
//  ToolchainPinCheck+Xcode.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

extension ToolchainPinCheck {
    /// The Xcode part of ``failures(pins:reportedXcodeVersion:developerDirectory:missingRuntimeHeadings:serviceSelectedXcodeVersion:)``
    /// alone, for a command that builds or signs (`archive`, `export`, `release-all`): it needs the
    /// pinned Xcode, not the simulator runtimes or a CI selector.
    ///
    /// - Parameters:
    ///   - pinnedXcodeVersion: `XCODE_VERSION`; `nil` or blank means no pin, and the command goes on
    ///     unchecked, as it did before the check existed.
    ///   - versionOutput: what `xcodebuild -version` under `DEVELOPER_DIR` printed.
    ///   - developerDirectory: the directory `xcodebuild` was run from, named in the message.
    /// - Returns: the failure `armador machine` reports for the same drift, or `nil` to go on.
    public static func xcodeFailure(pinnedXcodeVersion: String?,
                                    versionOutput: String,
                                    developerDirectory: String) -> Failure? {
        guard let pinned = pinnedXcodeVersion?.trimmingCharacters(in: .whitespacesAndNewlines), !pinned.isEmpty else {
            return nil
        }
        return failures(pins: Pins(xcodeVersion: pinned, runtimeVersion: ""),
                        reportedXcodeVersion: xcodeVersion(fromVersionOutput: versionOutput),
                        developerDirectory: developerDirectory,
                        missingRuntimeHeadings: [],
                        serviceSelectedXcodeVersion: nil).first
    }
}
