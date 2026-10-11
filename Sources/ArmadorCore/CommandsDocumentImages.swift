//
//  CommandsDocumentImages.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Each `##` section of `documentation/reference/commands.md` that has a commands-graph diagram opens
//  with it: the first content line under the heading is exactly
//  `![<title> — how the commands depend on each other](commands-graph/<slug>.svg)`. The page is
//  hand-maintained, so `armador commands-graph` does not write that line; it verifies it, and this
//  is the pure part of the verification. A diagram linked from another section, or a link to a
//  diagram no group draws, is a problem too, so a renamed section cannot leave a dead image behind.
//  Fenced code is not read.
//

/// Whether every section of the commands index shows its own diagram, first, and only its own.
public struct CommandsDocumentImages: Sendable {
    /// What is wrong, in document order; empty when every section is right.
    public let problems: [CommandsGraphImageProblem]

    /// Check `document` against `diagrams`; `directory` is the diagrams' directory as the page links
    /// it (relative to the page, no trailing slash).
    public init(document: String, diagrams: [CommandsGraphDiagram], directory: String) {
        let drawn = Dictionary(diagrams.map { ($0.title, $0.slug) }) { first, _ in first }
        let slugs = Set(diagrams.map(\.slug))
        problems = Self.parts(of: document).flatMap { part in
            Self.problems(in: part, own: part.title.flatMap { drawn[$0] }, slugs: slugs, directory: directory)
        }
    }

    /// The image line a section titled `title` opens with when its diagram is `slug`.
    public static func imageLine(title: String, slug: String, directory: String) -> String {
        "![\(title) — how the commands depend on each other](\(directory)/\(slug).svg)"
    }

    /// One section's problems; `own` is the slug of the diagram it has, if any.
    static func problems(in part: (title: String?, lines: [String]),
                         own: String?,
                         slugs: Set<String>,
                         directory: String) -> [CommandsGraphImageProblem] {
        var problems: [CommandsGraphImageProblem] = []
        if let title = part.title, let own {
            let expected = imageLine(title: title, slug: own, directory: directory)
            let lines = part.lines.map { String($0.reversed().drop(while: \.isWhitespace).reversed()) }
            if lines.first(where: { !$0.isEmpty }) != expected {
                problems.append(lines.contains(expected)
                    ? .imageNotFirst(section: title, expected: expected)
                    : .missingImage(section: title, expected: expected))
            }
        }
        var ownLinks = 0
        for slug in part.lines.flatMap({ linkedSlugs(in: $0, directory: directory) }) {
            if !slugs.contains(slug) {
                problems.append(.unknownImage(section: part.title, slug: slug))
            } else if slug != own {
                problems.append(.foreignImage(section: part.title, slug: slug))
            } else {
                ownLinks += 1
                if ownLinks == 2, let title = part.title {
                    problems.append(.duplicateImage(section: title, slug: slug))
                }
            }
        }
        return problems
    }

    /// The page split at its `##` headings: the introduction (title `nil`) then each section, with
    /// the lines outside fenced code.
    static func parts(of document: String) -> [(title: String?, lines: [String])] {
        var parts: [(title: String?, lines: [String])] = [(title: nil, lines: [])]
        var inFence = false
        for line in document.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                inFence.toggle()
                // The fence line itself is content: a section opening with code does not open with its image.
                parts[parts.count - 1].lines.append(line)
            } else if !inFence, line.hasPrefix("## ") {
                parts.append((title: String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces), lines: []))
            } else if !inFence {
                parts[parts.count - 1].lines.append(line)
            }
        }
        return parts
    }

    /// The slugs of the `<directory>/<slug>.svg` link targets on `line`.
    static func linkedSlugs(in line: String, directory: String) -> [String] {
        let marker = "](\(directory)/"
        var slugs: [String] = []
        var rest = line[...]
        while let start = rest.range(of: marker) {
            rest = rest[start.upperBound...]
            guard let end = rest.firstIndex(of: ")") else {
                break
            }
            let target = rest[..<end]
            if target.hasSuffix(".svg") {
                slugs.append(String(target.dropLast(4)))
            }
            rest = rest[end...]
        }
        return slugs
    }
}
