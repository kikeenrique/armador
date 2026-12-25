//
//  UploadCheck.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The app's own check before anything is uploaded (`ReleaseHook.uploadCheckTask`) — for example
//  that a server-side schema the build needs is deployed. For an app without the task nothing runs, and a
//  line says so. It runs on every upload: it is stateless, and an upload cannot be taken back.
//

import ArgumentParser
import Foundation
import Logging
import ReleaseCore

enum UploadCheck {
    static let skipHelp: ArgumentHelp = """
    Upload without running the app's upload check (its `release-upload-check` task), when the check cannot \
    run. Only when what it checks is known to hold.
    """

    /// Runs the check before `platforms` are uploaded, with the variables that describe the upload
    /// (`ReleaseHookEnvironment.uploadCheck(platforms:scheme:builds:recorded:)`); `staged` says whether
    /// the staged app-store artifacts are what is uploaded, so their recorded build applies.
    static func run(skip: Bool, platforms: [Platform], staged: Bool = true) async throws {
        guard let hook = try ReleaseHook(task: ReleaseHook.uploadCheckTask, tasks: FactsAccess.require().tasks) else {
            report(.undefined)
            return
        }
        let name = hook.task
        if skip {
            report(.skipped(flag: "--skip-upload-check"))
            return
        }
        ArmadorLog.output.info("── upload check: \(name) ──")
        do {
            let layout = ReleaseLayout.fromEnvironment()
            let environment = ReleaseHookEnvironment.uploadCheck(
                platforms: platforms,
                scheme: ReleaseConfig.scheme,
                builds: staged ? platforms.map { StagedArtifact.build($0, .appStore, layout: layout) } : [],
                recorded: VersionState.read(layout)
            )
            try await Shell.run("mise", hook.miseArguments(), environment: environment)
        } catch {
            try CheckFailure.stop([
                "The upload check `\(name)` failed (output above). Fix what it reports, or pass "
                    + "--skip-upload-check only when what it checks is known to hold."
            ])
        }
        report(.passed)
    }

    private static func report(_ outcome: ReleaseHook.Outcome) {
        ArmadorLog.output.info("\(ReleaseHook.outcomeLine(task: ReleaseHook.uploadCheckTask, outcome: outcome))")
    }
}
