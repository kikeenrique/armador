//
//  TagOptions.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ReleaseCore

/// The options that name a new release tag, shared by `tag` and `release`.
struct TagOptions: ParsableArguments {
    @Option(name: .long, help: "Marketing MICRO counter (default \(ReleaseConfig.defaultMicro)).")
    var micro: Int = ReleaseConfig.defaultMicro

    @Option(name: .long, help: "Pin the build number (default: computed UTC YYMMDDHHMM).")
    var build: String?

    /// The version a tag made now gets.
    func version() -> ReleaseVersion {
        ReleaseVersion.resolve(micro: micro, buildOverride: build)
    }
}
