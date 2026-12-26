//
//  TestMatrixDocument.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Renders the generated sections of the test-matrix page from a ``TestMatrix``.
///
/// Each section is owned by its heading (``MarkdownGeneratedSections``); the rest of the page is
/// hand-written. Full module names and plain ✓ / — marks keep the page readable without a glossary.
public struct TestMatrixDocument: Sendable {
    /// The command that writes the sections, as the banner names it: armador's own, which every app has,
    /// rather than a mise task an app may not define.
    public static let command = "armador test-matrix"
    /// The heading of the per-kind targets table.
    public static let targetsHeading = "### Test targets by kind"
    /// The heading of the per-module counts table.
    public static let modulesHeading = "### Tests per module"
    /// The heading of the runs-per-platform table.
    public static let runsHeading = "### What runs where"
    /// The heading of the scoped-tests table.
    public static let scopedHeading = "### Tests that don't run on every platform"
    /// The heading of the reference-image table.
    public static let corpusHeading = "### Reference images by platform"
    /// Every heading the page must hold, in page order.
    public static let headings = [targetsHeading, modulesHeading, runsHeading, scopedHeading, corpusHeading]

    /// The measured matrix.
    public let matrix: TestMatrix

    /// Every generated section, in page order.
    public var sections: [MarkdownGeneratedSections.Section] {
        [
            .init(heading: Self.targetsHeading, body: targetsTable),
            .init(heading: Self.modulesHeading, body: modulesTable),
            .init(heading: Self.runsHeading, body: runsTable),
            .init(heading: Self.scopedHeading, body: scopedTable),
            .init(heading: Self.corpusHeading, body: corpusTable)
        ]
    }

    /// The rows of the "what runs where" table: each kind with tests, then each tag-selecting plan.
    var rows: [TestMatrix.Row] {
        let present = Set(matrix.tests.map(\.row))
        let kinds = TestKind.allCases.map(TestMatrix.Row.kind).filter(present.contains)
        let tagged = matrix.plans.filter(\.selectsByTag).map { TestMatrix.Row.taggedPlan($0.name) }
        return kinds + tagged.filter(present.contains)
    }

    /// What the page says of the OnRequest plan; nil without one, or when it selects by tag and so has a
    /// row of its own.
    var onRequestNote: String? {
        guard let plan = matrix.plans.first(where: { $0.name == TestPlanCheck.onRequestPlanName }), !plan.selectsByTag else {
            return nil
        }
        let targets = plan.targetNames.map { "`\($0)`" }.joined(separator: ", ")
        return "The `\(plan.name)` plan gates nothing: it runs \(targets) when someone asks for it, with a launch "
            + "argument some of their tests skip without. The sources do not say which, so the "
            + "\(TestKind.ui.title) row counts those tests too."
    }

    /// The document sections for `matrix`.
    public init(matrix: TestMatrix) {
        self.matrix = matrix
    }

    /// The lines that stop the command when the page at the repository-relative `path` does not exist.
    public static func missingPageLines(path: String) -> [String] {
        [
            "✗ \(path) does not exist: test-matrix fills sections of a page the app writes by hand first, and "
                + "never creates it.",
            "  Write it there (`--document` names another place) with these headings, each on its own line, "
                + "and run `\(command)`:"
        ] + headings.map { "    \($0)" }
    }

    /// The tags a plan selects, as code spans.
    static func tags(selected plan: TestPlanFile) -> String {
        Array(Set(plan.entries.flatMap(\.selectedTags))).sorted().map { "`\($0)`" }.joined(separator: ", ")
    }

    /// The tags a plan skips, as code spans.
    static func tags(skipped plan: TestPlanFile) -> String {
        Array(Set(plan.entries.flatMap(\.skippedTags))).sorted().map { "`\($0)`" }.joined(separator: ", ")
    }

    /// A Markdown table row.
    static func row(_ cells: [String]) -> String {
        "| " + cells.joined(separator: " | ") + " |"
    }

    /// A Markdown table's header and delimiter rows.
    static func header(_ cells: [String]) -> [String] {
        [row(cells), row(cells.map { _ in "---" })]
    }

    /// A cell's text with its pipes escaped.
    static func cell(_ text: String) -> String {
        text.replacingOccurrences(of: "|", with: "\\|")
    }

    /// The display name of a destination.
    static func destinationName(_ name: String) -> String {
        switch name {
        case "mac":
            "Mac"
        case "appleVision":
            "Apple Vision"
        case "appleWatch":
            "Apple Watch"
        case "appleTv":
            "Apple TV"
        default:
            name
        }
    }

    /// ✓ or —.
    static func mark(_ present: Bool) -> String {
        present ? "✓" : "—"
    }

    /// The platform's name as the page prints it.
    static func name(of platform: Platform) -> String {
        switch platform {
        case .iOS:
            "iOS"
        case .macOS:
            "macOS"
        case .visionOS:
            "visionOS"
        case .watchOS:
            "watchOS"
        case .tvOS:
            "tvOS"
        }
    }

    /// The kind of a row's tests (a tag-selecting plan's: the kind of its first target).
    func kind(of row: TestMatrix.Row) -> TestKind {
        switch row {
        case let .kind(kind):
            return kind
        case let .taggedPlan(name):
            let target = matrix.plans.first { $0.name == name }?.entries.first?.target ?? ""
            return TestKind.of(target: target)?.kind ?? .unit
        }
    }

    /// The row's name: the kind and the plans that run it.
    func title(of row: TestMatrix.Row) -> String {
        switch row {
        case let .kind(kind):
            let names = plans(running: kind).map { "`\($0.name)`" }
            return names.isEmpty ? kind.title : "\(kind.title) — \(names.joined(separator: ", ")) plan"
        case let .taggedPlan(name):
            let tags = matrix.plans.first { $0.name == name }.map { Self.tags(selected: $0) } ?? ""
            return "\(name) (\(tags)) — `\(name)` plan"
        }
    }

    /// The plans that list targets of `kind` without selecting by tag, the OnRequest plan left out: it
    /// gates nothing, so the table must not show it as what runs the kind (``onRequestNote``).
    func plans(running kind: TestKind) -> [TestPlanFile] {
        matrix.plans.filter { plan in
            plan.name != TestPlanCheck.onRequestPlanName && !plan.selectsByTag
                && plan.entries.contains { TestKind.of(target: $0.target)?.kind == kind }
        }
    }
}
