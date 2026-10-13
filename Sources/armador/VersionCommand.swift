//
//  VersionCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Computes the marketing + build version for a release (ADR-0020 facet c). Other subcommands reuse
//  `ReleaseVersion.resolve(...)` (see ReleaseVersion+Resolve); on its own this prints the values (e.g.
//  for CI's `ci_pre_xcodebuild.sh` to stamp with `agvtool`).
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
            throw ValidationError("Computed version failed format/ceiling checks: \(version.marketing) (\(version.build))")
        }

        // The version is the command's VALUE (`--build-only` exists to be captured), so these stay raw
        // `print`s: a timestamp would become part of the captured number.
        if buildOnly {
            print(version.build)
        } else if marketingOnly {
            print(version.marketing)
        } else {
            print("\(version.marketing) (\(version.build))")
        }
    }
}
