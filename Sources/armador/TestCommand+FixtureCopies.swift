//
//  TestCommand+FixtureCopies.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `--fixture-copies`: the plan's stop lines, the copying itself, and the variables the test process
//  inherits (`FixtureCopiesPlan`, `TestProcessVariables`; specs/build-and-commands.md § `armador test` —
//  options, banner, exit codes, *Fixture copies*). Internal rather than private only because they live
//  in their own file.
//

import ArmadorCore
import Foundation
import ReleaseCore

extension TestCommand {
    /// What is at `folder`: its top level, or ``FixtureCopiesPlan/Listing/noFolder`` when it is not a
    /// folder.
    private static func fixtureListing(_ folder: URL) -> FixtureCopiesPlan.Listing {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue,
              let urls = try? FileManager.default.contentsOfDirectory(at: folder,
                                                                      includingPropertiesForKeys: [.isDirectoryKey]) else {
            return .noFolder
        }
        return .entries(urls.map { url in
            let isFolder = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            return FixtureCopiesPlan.Entry(name: url.lastPathComponent, isDirectory: isFolder)
        })
    }

    /// The run's fixture copies, `nil` without `--fixture-copies`; a wrong folder or option stops the
    /// run with one `✗` line.
    func resolveFixtureCopies(layout: ReleaseLayout) throws -> FixtureCopiesPlan? {
        let request = FixtureCopiesPlan.Request(folder: fixtureCopies.folder,
                                                each: fixtureCopies.each,
                                                runsTests: resolvedBuildMode(root: layout.root).runsTests)
        let place = FixtureCopiesPlan.Place(root: layout.root, buildDir: layout.buildDir, label: runLabel)
        switch FixtureCopiesPlan.resolve(request, in: place, listing: Self.fixtureListing) {
        case let .success(plan):
            return plan
        case let .failure(error):
            try CheckFailure.stop(["✗ \(error.message)"])
        }
    }

    /// Makes the run's fixture copies, then sets or clears every variable the test process reads.
    ///
    /// Every name is set or cleared on every run, from this invocation's flags only: xcodebuild inherits
    /// armador's environment, so an exported value could otherwise record while the banner says
    /// `recording: off`, snapshot-record's verify pass would inherit its record pass's mode, and a run
    /// would inherit another run's Duo display or copies.
    func prepareTestProcess(fixtureCopies plan: FixtureCopiesPlan?) throws {
        if let plan {
            try makeFixtureCopies(plan)
        }
        TestProcessVariables.apply(TestProcessVariables.environmentPlan(snapshotRecordMode: recordSnapshots,
                                                                        replayRecordMode: recordReplays,
                                                                        duoDisplay: device?.duoDisplay,
                                                                        fixtureCopies: plan?.destination.path))
    }

    /// Empties the run's copies folder, then makes every copy. The folder is left after the run, so its
    /// copies can be looked at until the next run with the same label empties it.
    private func makeFixtureCopies(_ plan: FixtureCopiesPlan) throws {
        let files = FileManager.default
        try? files.removeItem(at: plan.destination)
        try files.createDirectory(at: plan.destination, withIntermediateDirectories: true)
        for copy in plan.copies {
            try files.copyItem(at: copy.source, to: copy.destination)
        }
    }
}
