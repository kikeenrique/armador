//
//  XcodebuildClean+Run.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Runs the `--clean` step of `armador build` and `armador test` (specs/build-and-commands.md
//  § Configuration, *Nor is a warning replayed*).
//

import ArmadorCore
import Foundation
import ReleaseCore

extension XcodebuildClean {
    /// Runs `xcodebuild clean` before the build, its output captured rather than streamed: it lists every
    /// removed path and holds no diagnostic. Throws `CommandError` on a failed clean, so no build runs
    /// over a half-cleaned tree.
    func run() async throws {
        let clock = ContinuousClock()
        let start = clock.now
        ArmadorLog.diagnostics.info("▶ clean: \(summary)")
        _ = try await Shell.run("xcodebuild", arguments, echo: false, stream: false)
        let seconds = (clock.now - start).components.seconds
        ArmadorLog.diagnostics.info("✓ clean: done in \(seconds) s")
    }
}
