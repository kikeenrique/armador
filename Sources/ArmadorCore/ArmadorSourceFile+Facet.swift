//
//  ArmadorSourceFile+Facet.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

extension ArmadorSourceFile {
    /// The keywords whose next identifier names a declared member.
    static let memberKeywords: Set<String> = ["func", "var", "let"]

    /// The names this file declares at the top level of its extension, when it is a facet: a
    /// `Type+Purpose.swift` file whose extension adds no conformance and declares at least one named
    /// member. Empty for every other file.
    ///
    /// The commands graph follows a facet only from code that names one of these members. A
    /// conformance file is never a facet, because a framework calls its members without naming them.
    public var facetMembers: Set<String> {
        guard name.dropFirst(owner.count).hasPrefix("+") else {
            return []
        }
        var members: Set<String> = []
        var depth = 0
        for (index, token) in tokens.enumerated() {
            switch token {
            case .punctuation("{"):
                depth += 1
            case .punctuation("}"):
                depth -= 1
            case .identifier("extension") where depth == 0:
                if index + 2 < tokens.count, tokens[index + 2] == .punctuation(":") {
                    return []
                }
            case let .identifier(keyword) where depth == 1 && Self.memberKeywords.contains(keyword):
                if index + 1 < tokens.count, let member = tokens[index + 1].identifier {
                    members.insert(member)
                }
            case .identifier,
                 .string,
                 .punctuation:
                break
            }
        }
        return members
    }
}
