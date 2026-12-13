//
//  VersionCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador version` — prints the release's marketing and build version (ADR-0002), for a caller to
//  capture.
//

import ArgumentParser
import Foundation
import ReleaseCore

struct VersionCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "version",
        abstract: "Compute the CalVer marketing + date-time build number (UTC)."
    )

    @Option(name: .long, help: "Marketing MICRO counter (default 100).")
    var micro: Int = ReleaseConfig.defaultMicro

    @Flag(name: .long, help: "Print only the build number (CFBundleVersion).")
    var buildOnly = false

    @Flag(name: .long, help: "Print only the marketing version (CFBundleShortVersionString).")
    var marketingOnly = false

    func run() throws {
        let version = ReleaseVersion.resolve(micro: micro)

        guard VersionComputer.isValidVersionField(version.marketing),
              VersionComputer.isValidVersionField(version.build),
              VersionComputer.fitsBuildCeiling(version.build)
        else {
            try CheckFailure.stop(["Computed version failed format/ceiling checks: \(version.marketing) (\(version.build))"])
        }

        // The version is the command's value, so raw `print`s: a timestamp would join the captured number.
        if buildOnly {
            print(version.build)
        } else if marketingOnly {
            print(version.marketing)
        } else {
            print("\(version.marketing) (\(version.build))")
        }
    }
}
