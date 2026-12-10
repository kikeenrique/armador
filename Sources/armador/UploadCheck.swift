//
//  UploadCheck.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The app's own check before anything is uploaded (`ReleaseHook.uploadCheckVariable`) — for example
//  that a server-side schema the build needs is deployed. An app without one leaves the variable unset
//  and nothing runs. It runs on every upload: it is stateless, and an upload cannot be taken back.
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

    static func run(skip: Bool) async throws {
        guard let hook = try ReleaseHook(task: ReleaseHook.uploadCheckTask, tasks: FactsAccess.require().tasks) else {
            return
        }
        let name = hook.task
        if skip {
            ArmadorLog.output.info("⚠︎ upload check SKIPPED (--skip-upload-check): \(name)")
            return
        }
        ArmadorLog.output.info("── upload check: \(name) ──")
        do {
            try await Shell.run("mise", hook.miseArguments())
        } catch {
            try CheckFailure.stop([
                "The upload check `\(name)` failed (output above). Fix what it reports, or pass "
                    + "--skip-upload-check only when what it checks is known to hold."
            ])
        }
    }
}
