//
//  BuildLaunch+Run.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Runs a composed `BuildLaunch`, the one place `build`, `run` and `shot` launch their build, so they
//  cannot drift (specs/build-and-commands.md § On `armador build`, `run` and `shot`).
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
