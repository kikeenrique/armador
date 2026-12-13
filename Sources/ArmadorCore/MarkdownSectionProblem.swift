//
//  MarkdownSectionProblem.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why a generated section of a Markdown document cannot be written, or differs from a fresh
/// generation (``MarkdownGeneratedSections``). Every case names the section's heading.
public enum MarkdownSectionProblem: Error, Equatable, CustomStringConvertible {
    /// The heading that owns the section is not in the document.
    case missingHeading(heading: String)
    /// The heading is in the document more than once, so the owner is ambiguous.
    case duplicateHeading(heading: String)
    /// The section does not open with the banner.
    case missingBanner(heading: String)
    /// The section's content differs from a fresh generation, first at the one-based `line`.
    case stale(heading: String, line: Int)

    /// One line naming the section and what to do.
    public var description: String {
        switch self {
        case let .missingHeading(heading):
            "`\(heading)`: heading not found — the generator owns the section under exactly this heading"
        case let .duplicateHeading(heading):
            "`\(heading)`: heading appears more than once — keep one"
        case let .missingBanner(heading):
            "`\(heading)`: the section does not open with the generated banner — it holds hand-written text"
        case let .stale(heading, line):
            "`\(heading)`: differs from a fresh measurement (first at line \(line)) — regenerate it, "
                + "and keep hand-written text out of the section"
        }
    }
}
