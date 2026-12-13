//
//  ArmadorSourceFile.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One Swift file of the armador package, as the commands graph reads it.
public struct ArmadorSourceFile: Sendable {
    /// The file name (`TestCommand+BuildMode.swift`).
    public let name: String
    /// The type the file belongs to under the one-entity-per-file rule: the name up to the first
    /// `+` or `.` (`TestCommand+BuildMode.swift` → `TestCommand`).
    public let owner: String
    /// The file's tokens, comments dropped.
    public let tokens: [SwiftToken]

    /// Every identifier in the code, interpolations included; string and comment text excluded.
    public var identifiers: Set<String> {
        Set(tokens.compactMap(\.identifier))
    }

    /// Read the file at `path` (any prefix; only its last component names it) from its `text`.
    public init(path: String, text: String) {
        let name = path.split(separator: "/").last.map(String.init) ?? path
        self.name = name
        let base = name.hasSuffix(".swift") ? String(name.dropLast(".swift".count)) : name
        owner = String(base.prefix { $0 != "+" && $0 != "." })
        tokens = SwiftTokenizer.tokens(in: text)
    }
}
