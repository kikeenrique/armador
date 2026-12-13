//
//  ShowcaseAttachmentManifest.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Reads the `manifest.json` that `xcresulttool export attachments` writes beside the files, and picks
/// the Showcase flow's state screenshots out of it.
///
/// An attachment the flow names `NN-state` is exported with that name as the prefix of its
/// `suggestedHumanReadableName` (`03-item-detail_0_<uuid>.png`); anything not shaped `NN-word[-word…]`
/// (a failure screenshot, an `app.debugDescription` dump) is not a state and is left out.
public enum ShowcaseAttachmentManifest {
    private struct TestEntry: Decodable {
        var attachments: [Attachment]
    }

    private struct Attachment: Decodable {
        var exportedFileName: String
        var suggestedHumanReadableName: String
        var timestamp: Double?
    }

    /// The state screenshots in `json`, one per state, ordered by state name (so `NN` orders them).
    /// When a state was attached twice, the later attachment wins.
    public static func screenshots(fromManifest json: Data) throws -> [ShowcaseScreenshot] {
        let entries = try JSONDecoder().decode([TestEntry].self, from: json)
        var latest: [String: (screenshot: ShowcaseScreenshot, timestamp: Double)] = [:]
        for attachment in entries.flatMap(\.attachments) {
            guard attachment.exportedFileName.lowercased().hasSuffix(".png"),
                  let state = stateName(in: attachment.suggestedHumanReadableName) else {
                continue
            }
            let timestamp = attachment.timestamp ?? 0
            if let existing = latest[state], existing.timestamp > timestamp {
                continue
            }
            latest[state] = (ShowcaseScreenshot(state: state, exportedFileName: attachment.exportedFileName), timestamp)
        }
        return latest.values.map(\.screenshot).sorted { $0.state < $1.state }
    }

    /// The `NN-state` prefix of an attachment's human-readable name, or nil when it has none.
    static func stateName(in name: String) -> String? {
        guard let range = name.range(of: #"^\d{2}(-[a-z0-9]+)+"#, options: .regularExpression) else {
            return nil
        }
        return String(name[range])
    }
}
