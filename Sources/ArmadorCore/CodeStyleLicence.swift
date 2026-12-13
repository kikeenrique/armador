//
//  CodeStyleLicence.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The repository's licence file as the Swift header's licence line names it, so a header never
/// contradicts the licence. See `specs/build-and-commands.md` § Style, docs, housekeeping.
public enum CodeStyleLicence: Equatable, Sendable {
    /// A licence file whose text is a licence armador knows (``LicenceSignature/known``).
    case recognised(identifier: String, fileName: String)
    /// A licence file armador does not recognise.
    case unrecognised(fileName: String)
    /// No licence file at the repository root.
    case none

    /// The names a licence file may have at the repository root, in the order they are tried; matching
    /// ignores case, so `license` is `LICENSE`.
    public static let fileNames = [
        "LICENSE", "LICENSE.md", "LICENSE.txt",
        "LICENCE", "LICENCE.md", "LICENCE.txt",
        "COPYING", "COPYING.md", "COPYING.txt"
    ]

    /// The licence line with no licence file.
    public static let noFileLine = "All rights reserved."

    /// How much of a licence file's text is read for its signature: the title and first paragraphs.
    /// A longer read would let a file that quotes another licence further down match it.
    static let openingLength = 2000

    /// The text of the header's licence line, without the comment marker.
    public var line: String {
        switch self {
        case let .recognised(identifier, fileName):
            "SPDX-License-Identifier: \(identifier) · see the \(fileName) file"
        case let .unrecognised(fileName):
            "See the \(fileName) file for the licence."
        case .none:
            Self.noFileLine
        }
    }

    /// The licence of the file `fileName` (nil: none) whose text is `text` (nil: unreadable).
    public init(fileName: String?, text: String?) {
        guard let fileName else {
            self = .none
            return
        }
        guard let text, let identifier = Self.identifier(of: text) else {
            self = .unrecognised(fileName: fileName)
            return
        }
        self = .recognised(identifier: identifier, fileName: fileName)
    }

    /// The first of ``fileNames`` among `names` (a root folder's entries), as `names` spells it.
    public static func fileName(among names: [String]) -> String? {
        for candidate in fileNames {
            if let found = names.first(where: { $0.lowercased() == candidate.lowercased() }) {
                return found
            }
        }
        return nil
    }

    /// The SPDX identifier of the licence whose file reads `text`, or nil when none is recognised.
    public static func identifier(of text: String) -> String? {
        let firstLine = text.split(whereSeparator: \.isNewline)
            .first { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { normalised(String($0)) } ?? ""
        let opening = normalised(String(text.prefix(openingLength)))
        return LicenceSignature.known.first { $0.matches(firstLine: firstLine, opening: opening) }?.identifier
    }

    /// `text` lowercased, with every run of whitespace made one space.
    static func normalised(_ text: String) -> String {
        text.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// The licence of the repository at `root`: its first licence file (``fileName(among:)``), read as UTF-8.
    public static func read(root: URL, fileManager: FileManager = .default) -> CodeStyleLicence {
        let names = (try? fileManager.contentsOfDirectory(atPath: root.path)) ?? []
        guard let fileName = fileName(among: names) else {
            return .none
        }
        let text = try? String(contentsOf: root.appendingPathComponent(fileName), encoding: .utf8)
        return CodeStyleLicence(fileName: fileName, text: text)
    }
}
