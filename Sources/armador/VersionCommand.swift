//
//  VersionCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador version` — prints the release's marketing and build version (ADR-0002), or with `--next` the
//  version a repository tagged `v<version>` releases next, for a caller to capture.
//

import ArgumentParser
import Foundation
import ReleaseCore

struct VersionCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "version",
        abstract: "Compute the CalVer marketing + date-time build number (UTC)."
    )

    @Option(name: .long, help: "Marketing MICRO counter (default \(ReleaseConfig.defaultMicro)).")
    var micro: Int?

    @Flag(name: .long, help: "Print only the build number (CFBundleVersion).")
    var buildOnly = false

    @Flag(name: .long, help: "Print only the marketing version (CFBundleShortVersionString).")
    var marketingOnly = false

    @Flag(name: .long, help: """
    Print only the version to release next where releases are tagged v<version>, with no build number: \
    one past this month's highest tag, or the month's first.
    """)
    var next = false

    @Option(name: .long, help: """
    With --next: the version the sources declare, printed again while its release is unfinished (of this \
    month, and untagged or tagged at HEAD).
    """)
    var declared: String?

    func validate() throws {
        if next, micro != nil || buildOnly || marketingOnly {
            throw ValidationError("--next computes the whole version: drop --micro, --build-only and --marketing-only.")
        }
        if declared != nil, !next {
            throw ValidationError("--declared is read only with --next.")
        }
    }

    func run() async throws {
        if next {
            let version = try await ReleaseVersion.next(tags: ReleaseGit.tags(),
                                                        tagsAtHead: ReleaseGit.tagsAtHead(),
                                                        declared: declared)
            print(version)
            return
        }
        let version = ReleaseVersion.resolve(micro: micro ?? ReleaseConfig.defaultMicro)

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
