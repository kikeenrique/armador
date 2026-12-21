//
//  GeneratedFactsStampTaskFileTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("GeneratedFactsStamp — what of a task file can make the facts stale")
struct GeneratedFactsStampTaskFileTests {
    /// The inputs as gathered: a task script and a TOML file that defines tasks, both on the mise side.
    private static let gathered = [
        "mise.toml": "[env]",
        "mise/tasks/build": "#!/usr/bin/env bash\nswift build",
        "mise/tasks.toml": "[tasks.lint]\nrun = \"swiftlint\""
    ]

    @Test("an edit of a task script's body, comments or headers changes no fact", arguments: [
        "#!/usr/bin/env bash\nswift build -c release",
        "#!/usr/bin/env bash\n# Builds the package.\nswift build",
        "#!/usr/bin/env zsh\n#MISE description = \"Build\"\nswift build"
    ])
    func scriptEditIsCurrent(script: String) {
        // Given: the stamp of the gathered inputs.
        let miseSide = GeneratedFactsStamp.miseSide(taskFiles: ["mise/tasks/build", "mise/tasks.toml"])
        let stamp = GeneratedFactsStamp(contents: Self.gathered.mapValues { Data($0.utf8) }, miseSide: miseSide)

        // When: the script is edited and nothing else is.
        var edited = Self.gathered
        edited["mise/tasks/build"] = script
        let now = GeneratedFactsStamp(contents: edited.mapValues { Data($0.utf8) }, miseSide: miseSide)

        // Then: the facts are current, since a script's task is named by its path, not by what it holds.
        #expect(stamp.freshness(against: now) == .current)
    }

    @Test("a removed task script or an edited task-defining TOML file is still a note", arguments: [
        ("mise/tasks/build", nil),
        ("mise/tasks.toml", "[tasks.format]\nrun = \"swift-format\""),
        ("mise.toml", "[tasks.lint]\nrun = \"swiftlint\"")
    ] as [(String, String?)])
    func factBearingChangeIsNoted(path: String, text: String?) {
        // Given: the stamp of the gathered inputs.
        let miseSide = GeneratedFactsStamp.miseSide(taskFiles: ["mise/tasks/build", "mise/tasks.toml"])
        let stamp = GeneratedFactsStamp(contents: Self.gathered.mapValues { Data($0.utf8) }, miseSide: miseSide)

        // When: the script is gone, or a TOML file that names tasks reads differently.
        var edited = Self.gathered
        edited[path] = text
        let now = GeneratedFactsStamp(contents: edited.mapValues { Data($0.utf8) }, miseSide: miseSide)

        // Then: the task names may differ, so the change is noted.
        #expect(stamp.freshness(against: now) == .miseChanged)
    }
}
