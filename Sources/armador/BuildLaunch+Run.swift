//
//  BuildLaunch+Run.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Runs a composed ``BuildLaunch``: `<program> … 2>&1 | xcsift …`, pipefail semantics, the producer
//  inheriting armador's environment, and — for via-tuist — xcsift fed only up to xcodebuild's terminal
//  marker (`XcodebuildOutputBoundary`, as a `Shell.pipe` line filter; the lines after it are printed
//  nowhere). The one place `armador build` and the build inside `armador run` / `armador shot` launch
//  their build, so both always run the same composition for the same `--xcodebuild` route.
//

import ArmadorCore
import ReleaseCore

extension BuildLaunch {
    /// Runs the build. Throws `CommandError` for the producer's non-zero exit (a compile error), or for
    /// xcsift's (a warning under `-W`, an error under `-E`) — the boundary decides only what xcsift reads.
    func run() async throws {
        try await Shell.pipe(program,
                             arguments,
                             into: "xcsift",
                             xcsiftArguments,
                             lineFilter: boundsOutputAtMarker ? XcodebuildOutputBoundary() : nil)
    }
}
