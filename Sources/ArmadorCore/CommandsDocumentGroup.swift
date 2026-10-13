//
//  CommandsDocumentGroup.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The commands graph is drawn one diagram per section of `documentation/reference/commands.md`, so
//  it reads beside the index it illustrates. A task belongs to the `##` section whose index entry —
//  a line starting `mise run <task>` — names it, or else to the first section that mentions
//  `mise run <task>` anywhere (code blocks included, text before the first `##` ignored). An armador
//  subcommand is placed the same way by its `armador <subcommand>` lines, so the ones no task wraps
//  (`armador xcode-pin`) are drawn too. Whatever the page never mentions goes to a last group,
//  "Other" — itself a finding: the page promises a line for every task.
//

/// One diagram's worth of commands: a `##` section of the commands index and what it indexes.
public struct CommandsDocumentGroup: Equatable, Sendable {
    /// The title of the group for commands the page never mentions.
    public static let otherTitle = "Other"

    /// The section's heading text.
    public let title: String
    /// The heading as a file name: lowercase, `&` spelled `and`, every other run of non-alphanumerics `-`.
    public let slug: String
    /// The tasks this section indexes, sorted by name.
    public let tasks: [String]
    /// The armador subcommands this section indexes, sorted by name.
    public let subcommands: [String]

    /// A group titled `title` holding `tasks` and `subcommands`.
    public init(title: String, tasks: [String], subcommands: [String] = []) {
        self.title = title
        slug = Self.slug(title)
        self.tasks = tasks
        self.subcommands = subcommands
    }

    /// Group `tasks` and armador `subcommands` by the `##` section of `document` that indexes each,
    /// in section order. A section's index entry for a command is a line STARTING with
    /// `mise run <task>` / `armador <subcommand>`; a command with no entry goes to the first section
    /// that mentions it, so a chained example (`tuist generate && mise run build …`) in an earlier
    /// section does not pull a task away from its own entry. Sections that place nothing are dropped;
    /// unmentioned commands form a last "Other" group.
    public static func groups(in document: String, tasks: [String], subcommands: [String] = []) -> [CommandsDocumentGroup] {
        let sections = sections(of: document)
        let taskPlaces = places(of: tasks, after: "mise run ", in: sections)
        let subcommandPlaces = places(of: subcommands, after: "armador ", in: sections)
        var groups = sections.enumerated().compactMap { position, section -> CommandsDocumentGroup? in
            let placedTasks = tasks.filter { taskPlaces[$0] == position }.sorted()
            let placedSubcommands = subcommands.filter { subcommandPlaces[$0] == position }.sorted()
            guard !placedTasks.isEmpty || !placedSubcommands.isEmpty else {
                return nil
            }
            return CommandsDocumentGroup(title: section.title, tasks: placedTasks, subcommands: placedSubcommands)
        }
        let otherTasks = tasks.filter { taskPlaces[$0] == nil }.sorted()
        let otherSubcommands = subcommands.filter { subcommandPlaces[$0] == nil }.sorted()
        if !otherTasks.isEmpty || !otherSubcommands.isEmpty {
            groups.append(CommandsDocumentGroup(title: otherTitle, tasks: otherTasks, subcommands: otherSubcommands))
        }
        return groups
    }

    /// The section index each of `names` is placed in: index entries first, then any mention.
    static func places(of names: [String],
                       after marker: String,
                       in sections: [(title: String, lines: [String])]) -> [String: Int] {
        var placed: [String: Int] = [:]
        for entriesOnly in [true, false] {
            for (position, section) in sections.enumerated() {
                for line in section.lines {
                    let text = line.trimmingCharacters(in: .whitespaces)
                    let mentioned = mentions(of: names, after: marker, in: text)
                    let candidates = entriesOnly ? (text.hasPrefix(marker) ? Array(mentioned.prefix(1)) : []) : mentioned
                    for name in candidates where placed[name] == nil {
                        placed[name] = position
                    }
                }
            }
        }
        return placed
    }

    /// The `##` sections of `document` (a `##` inside a fenced block is not a heading), each with its
    /// lines; text before the first heading belongs to none.
    static func sections(of document: String) -> [(title: String, lines: [String])] {
        var sections: [(title: String, lines: [String])] = []
        var inFence = false
        for line in document.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                inFence.toggle()
            } else if !inFence, line.hasPrefix("## ") {
                sections.append((title: String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces), lines: []))
                continue
            }
            if !sections.isEmpty {
                sections[sections.count - 1].lines.append(line)
            }
        }
        return sections
    }

    /// The names that follow each `marker` on `line`, in order: at each occurrence, the longest of
    /// `names` the text starts with that is not followed by another name character (so `test` is not
    /// read out of `test-unit`, and `test-session start` is read whole).
    static func mentions(of names: [String], after marker: String, in line: String) -> [String] {
        let byLength = names.sorted { $0.count > $1.count }
        var found: [String] = []
        var rest = line[...]
        while let range = rest.range(of: marker) {
            rest = rest[range.upperBound...]
            let match = byLength.first { name in
                guard rest.hasPrefix(name) else {
                    return false
                }
                let next = rest.dropFirst(name.count).first
                return next.map { !($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") } ?? true
            }
            if let match {
                found.append(match)
            }
        }
        return found
    }

    /// `title` as a file name.
    static func slug(_ title: String) -> String {
        var slug = ""
        for char in title.lowercased().replacingOccurrences(of: "&", with: " and ") {
            if char.isASCII, char.isLetter || char.isNumber {
                slug.append(char)
            } else if !slug.isEmpty, !slug.hasSuffix("-") {
                slug.append("-")
            }
        }
        while slug.hasSuffix("-") {
            slug.removeLast()
        }
        return slug
    }
}
