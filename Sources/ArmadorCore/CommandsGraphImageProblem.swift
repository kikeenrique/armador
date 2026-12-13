//
//  CommandsGraphImageProblem.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why a section of the commands index does not show its own diagram where it should. Every case
/// names the `##` section to fix (``CommandsDocumentImages`` reports them).
public enum CommandsGraphImageProblem: Error, Equatable, CustomStringConvertible {
    /// A section that has a diagram does not link it anywhere; `expected` is the line it needs.
    case missingImage(section: String, expected: String)
    /// A section links its own diagram, but not as exactly `expected` on its first content line.
    case imageNotFirst(section: String, expected: String)
    /// A section links its own diagram more than once.
    case duplicateImage(section: String, slug: String)
    /// A section links the diagram of another section (`section` is `nil` for the introduction).
    case foreignImage(section: String?, slug: String)
    /// A section links a diagram no group draws (`section` is `nil` for the introduction).
    case unknownImage(section: String?, slug: String)

    /// One line naming the section and what to do.
    public var description: String {
        switch self {
        case let .missingImage(section, expected):
            "§ \(section): has a diagram but does not show it — make its first line under the heading `\(expected)`"
        case let .imageNotFirst(section, expected):
            "§ \(section): its diagram must be exactly `\(expected)`, on the first line under the heading"
        case let .duplicateImage(section, slug):
            "§ \(section): links its diagram \(slug).svg more than once — keep only the line under the heading"
        case let .foreignImage(section, slug):
            "\(Self.place(section)): links \(slug).svg, another section's diagram — each section shows only its own"
        case let .unknownImage(section, slug):
            "\(Self.place(section)): links \(slug).svg, which no section's diagram is written to — remove or fix the link"
        }
    }

    /// `§ <section>`, or the introduction when there is none.
    static func place(_ section: String?) -> String {
        section.map { "§ \($0)" } ?? "the introduction"
    }
}
