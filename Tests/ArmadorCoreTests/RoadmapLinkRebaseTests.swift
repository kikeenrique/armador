//
//  RoadmapLinkRebaseTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("Roadmap link rebase")
struct RoadmapLinkRebaseTests {
    private static let chunkFolder = "archive/visionos"

    private static func rebase(_ line: String) -> String {
        RoadmapLinkRebase.rebase(line: line, into: chunkFolder)
    }

    @Test("a relative target resolves to the same file from the chunk's folder",
          arguments: [
              ("visionos.md", "../../visionos.md"),
              ("archive/x.md", "../x.md"),
              ("archive/visionos/README.md", "README.md"),
              ("../specs/a.md#b", "../../../specs/a.md#b"),
              ("./plans/../../specs/a.md", "../../../specs/a.md"),
              ("archive/source-comments/", "../source-comments/"),
              ("visionos.log.md?x=1#top", "../../visionos.log.md?x=1#top")
          ])
    func targets(target: String, expected: String) {
        // Given/When/Then: the target is resolved against the roadmap folder, then made relative to the chunk.
        #expect(RoadmapLinkRebase.rebasedTarget(target, into: Self.chunkFolder) == expected)
    }

    @Test("URLs, root-absolute paths and anchors are left as written",
          arguments: ["https://example.com/a.md", "mailto:a@b.c", "/abs/a.md", "#section", ""])
    func untouchedTargets(target: String) {
        // Given/When/Then: none of these is a relative path.
        #expect(RoadmapLinkRebase.rebasedTarget(target, into: Self.chunkFolder) == target)
    }

    @Test("inline links, images, angle-bracket targets and titles are rewritten in a line")
    func inlineForms() {
        // Given: a line with a link, an image, an angle-bracket target and a titled link.
        let line = "See [log](visionos.log.md), ![shot](../img/a.png), [p](<archive/p.md>) and [t](x.md \"Title\")."

        // When/Then: each target is rewritten and the rest of the line kept.
        #expect(Self.rebase(line) ==
            "See [log](../../visionos.log.md), ![shot](../../../img/a.png), [p](<../p.md>) and [t](../../x.md \"Title\").")
    }

    @Test("a reference definition's target is rewritten")
    func referenceDefinition() {
        // Given/When/Then: `[id]: target` keeps its label and gets the rebased target.
        #expect(Self.rebase("[spec]: ../specs/a.md \"Spec\"") == "[spec]: ../../../specs/a.md \"Spec\"")
    }

    @Test("a link inside an inline code span is left untouched, one beside it is not")
    func codeSpan() {
        // Given: the same link written as code and as a link.
        let line = "Write `[a](b.md)` to link [a](b.md)."

        // When/Then: only the real link moves.
        #expect(Self.rebase(line) == "Write `[a](b.md)` to link [a](../../b.md).")
    }

    @Test("a URL target in a line is left untouched")
    func urlInLine() {
        // Given/When/Then: a scheme marks it absolute.
        #expect(Self.rebase("[Apple](https://developer.apple.com/a.md)") == "[Apple](https://developer.apple.com/a.md)")
    }

    @Test("lines inside a fenced block are left untouched")
    func fencedBlock() {
        // Given: a link before, inside and after a fence.
        let lines: [Substring] = ["[a](a.md)", "```", "[b](b.md)", "```", "[c](c.md)"]

        // When: the lines are rebased.
        let rebased = RoadmapLinkRebase.rebase(lines, into: Self.chunkFolder)

        // Then: the fenced link is as written.
        #expect(rebased == ["[a](../../a.md)", "```", "[b](b.md)", "```", "[c](../../c.md)"])
    }

    @Test("a rotation rewrites the links in the moved items and the log, but not on the live board")
    func rotationRebases() throws {
        // Given: a board whose done item and log link into the roadmap folder and its archive.
        let board = "# B\n\n- [x] **Done.** See [old](archive/old.md) and [spec](../specs/a.md#x).\n- [ ] `ready` [open](b.md)\n"
        let log = "# B — log\n\n## 2026-10-24 — FIX-0001: x\n\nSee [board](b.md).\n"

        // When: it is rotated.
        let rotation = try RoadmapRotation(board: "b",
                                           id: "FIX-0001",
                                           date: "2026-10-24",
                                           boardText: board,
                                           logText: log,
                                           readmeText: nil,
                                           existingChunk: nil)

        // Then: the chunk's links reach the same files from archive/b/; the open item is untouched.
        #expect(rotation.chunkText.contains("See [old](../old.md) and [spec](../../../specs/a.md#x)."))
        #expect(rotation.chunkText.contains("See [board](../../b.md)."))
        #expect(rotation.boardText?.contains("- [ ] `ready` [open](b.md)") == true)
    }
}
