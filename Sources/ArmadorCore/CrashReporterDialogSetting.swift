//
//  CrashReporterDialogSetting.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// This Mac's crash-dialog mode (`defaults read com.apple.CrashReporter DialogType`), which
/// `armador machine` reports (`specs/build-and-commands.md` § Style, docs, housekeeping).
///
/// In `developer` mode macOS shows a dialog for every crashing process, background services included, so
/// every simulator that closes floods the desktop with one dialog per service it stopped. It is a warning,
/// never a failure: the mode changes nothing a lane builds or tests.
public struct CrashReporterDialogSetting: Sendable, Codable, Equatable {
    /// The mode that shows a dialog for background processes too.
    public static let developerMode = "developer"
    /// The command that returns the Mac to the default mode.
    public static let remedy = "defaults delete com.apple.CrashReporter DialogType"

    /// The value `defaults` printed, trimmed; nil when the key is unset, which is the default and the
    /// normal case (`defaults read` then fails).
    public let dialogType: String?

    /// Whether crashes of background processes raise dialogs.
    public var showsBackgroundCrashes: Bool {
        dialogType?.lowercased() == Self.developerMode
    }

    /// The one line `armador machine` prints: `✓` naming the mode or "unset", or a `⚠︎` with the remedy.
    public var line: String {
        guard showsBackgroundCrashes else {
            return "✓ crash dialogs: \(dialogType ?? "unset") (no dialog for background processes)"
        }
        return "⚠︎ crash dialogs: \(Self.developerMode) — every crashing background process raises a dialog, "
            + "a desktop full of them when simulators close; `\(Self.remedy)` restores the default"
    }

    /// The setting from `defaults read`'s output, nil (unset) when the read failed or printed nothing.
    public init(defaultsOutput: String?) {
        let trimmed = defaultsOutput?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        dialogType = trimmed.isEmpty ? nil : trimmed
    }

    private enum CodingKeys: String, CodingKey {
        case dialogType
        case showsBackgroundCrashes
    }

    /// `dialogType` is `"unset"` rather than absent, so a reader of the JSON need not know the default.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(dialogType ?? "unset", forKey: .dialogType)
        try container.encode(showsBackgroundCrashes, forKey: .showsBackgroundCrashes)
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let value = try container.decode(String.self, forKey: .dialogType)
        dialogType = value == "unset" ? nil : value
    }
}
