//
//  ArmadorSourceFile+Facet.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  A FACET is a `Type+Purpose.swift` file that adds named members to its type and no conformance:
//  `XcodebuildRoute+Build.swift` (`buildDefault`, `buildLaunch(for:)`). Code reaches a facet only by
//  writing one of those names, so the commands graph follows a facet only from code that does — and
//  `armador archive`, which names `archiveCommand(for:)`, does not reach the build facet's xcsift.
//  Every other file of a type (its own `Type.swift`, a conformance such as
//  `XcodebuildRoute+ExpressibleByArgument.swift`, whose members a framework calls without naming them)
//  is reached whenever the type's name is written.
//

extension ArmadorSourceFile {
    /// The keywords whose next identifier names a declared member.
    static let memberKeywords: Set<String> = ["func", "var", "let"]

    /// The names this file declares at the top level of its extension, when it is a facet: a
    /// `Type+Purpose.swift` file whose extension adds no conformance and declares at least one named
    /// member. Empty for every other file.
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
            default:
                break
            }
        }
        return members
    }
}
