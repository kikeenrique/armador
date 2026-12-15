//
//  FixtureCopiesPlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("FixtureCopiesPlan — which fresh copies a run makes, and when it stops")
struct FixtureCopiesPlanTests {
    private let root = URL(fileURLWithPath: "/repo", isDirectory: true)
    private let buildDir = URL(fileURLWithPath: "/repo/build", isDirectory: true)

    /// A fixtures folder with two fixtures, a hidden folder, a top-level file and a hidden file.
    private let profiles: [FixtureCopiesPlan.Entry] = [
        .init(name: "Second", isDirectory: true),
        .init(name: "First", isDirectory: true),
        .init(name: ".cache", isDirectory: true),
        .init(name: "README.md", isDirectory: false),
        .init(name: ".hidden", isDirectory: false)
    ]

    /// Resolves against a repository whose only folder is `Fixtures/Profiles`, holding `entries`
    /// (``profiles`` when empty).
    private func resolve(folder: String? = "Fixtures/Profiles",
                         each: Int? = nil,
                         runsTests: Bool = true,
                         entries: [FixtureCopiesPlan.Entry] = []) -> Result<FixtureCopiesPlan?, FixtureCopiesError> {
        let listed = entries.isEmpty ? profiles : entries
        return FixtureCopiesPlan.resolve(.init(folder: folder, each: each, runsTests: runsTests),
                                         in: .init(root: root, buildDir: buildDir, label: "UITests")) { url in
            url.path == "/repo/Fixtures/Profiles" ? .entries(listed) : .noFolder
        }
    }

    @Test("without the flag there is no plan, and the variable is cleared")
    func noFlagNoPlan() throws {
        // Given/When: neither option was passed.
        let plan = try resolve(folder: nil).get()

        // Then: no copies are made.
        #expect(plan == nil)
    }

    @Test("one copy of each subfolder by default, sorted, dot-folders and files left out")
    func oneCopyOfEachFixture() throws {
        // Given/When: `--fixture-copies Fixtures/Profiles` on a run labelled `UITests`.
        let plan = try #require(try resolve().get())

        // Then: the two fixtures, in name order, each copied once into the run's own folder.
        #expect(plan.fixtureNames == ["First", "Second"])
        #expect(plan.destination.path == "/repo/build/TestFixtures-UITests")
        #expect(plan.copies.map(\.destination.lastPathComponent) == ["First-1", "Second-1"])
        #expect(plan.copies.first?.source.path == "/repo/Fixtures/Profiles/First")
        #expect(plan.summary == "2 copies (1 each of First, Second) → /repo/build/TestFixtures-UITests")
    }

    @Test("--fixture-copies-each numbers the copies of each fixture from 1")
    func severalCopiesEach() throws {
        // Given/When: three copies of each fixture.
        let plan = try #require(try resolve(each: 3).get())

        // Then: six copies, fixture by fixture.
        #expect(plan.copies.map(\.destination.lastPathComponent)
            == ["First-1", "First-2", "First-3", "Second-1", "Second-2", "Second-3"])
    }

    @Test("the folder is named by the run's label, like its result bundle")
    func folderFollowsTheLabel() {
        // Given/When/Then: an unlabelled run, and a labelled run with a device suffix.
        #expect(FixtureCopiesPlan.destination(label: "", buildDir: buildDir).lastPathComponent == "TestFixtures")
        #expect(FixtureCopiesPlan.destination(label: "UITests-iPad", buildDir: buildDir).lastPathComponent
            == "TestFixtures-UITests-iPad")
    }

    @Test("each stop has its own line", arguments: [
        (nil as String?, 2 as Int?, true, "--fixture-copies-each needs --fixture-copies <folder>"),
        ("Fixtures/Profiles", 0, true, "--fixture-copies-each must be 1 or more, not 0"),
        ("Fixtures/Profiles", nil, false, "--fixture-copies needs a run that runs tests; --build-for-testing runs none"),
        ("Fixtures/Missing", nil, true, "--fixture-copies: no folder at Fixtures/Missing (relative to the repository root)")
    ])
    func stops(folder: String?, each: Int?, runsTests: Bool, message: String) {
        // Given/When: an invocation the run cannot honour.
        let result = resolve(folder: folder, each: each, runsTests: runsTests)

        // Then: it stops, with the line naming what is wrong.
        guard case let .failure(error) = result else {
            Issue.record("expected a stop, got \(result)")
            return
        }
        #expect(error.message == message)
    }

    @Test("a folder holding only files and dot-folders has no fixture")
    func noFixtureStops() {
        // Given/When: the folder exists, but holds a dot-folder and a file only.
        let result = resolve(entries: [.init(name: ".cache", isDirectory: true), .init(name: "a", isDirectory: false)])

        // Then: it stops, saying what counts as a fixture.
        #expect(result == .failure(.noFixture("Fixtures/Profiles")))
        #expect(FixtureCopiesError.noFixture("Fixtures/Profiles").message
            == "--fixture-copies: Fixtures/Profiles holds no fixture (its subfolders are the fixtures; dot-folders do not count)")
    }
}
