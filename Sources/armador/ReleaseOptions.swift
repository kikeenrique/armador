//
//  ReleaseOptions.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore

/// The options of the build and the upload, shared by `release-all` and `release`.
struct ReleaseOptions: ParsableArguments {
    @Option(name: .long, help: "Comma-separated platforms (default: the default scheme's).")
    var platforms: String?

    /// How every platform's archive reaches xcodebuild — forwarded to each `armador archive` run.
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.archiveHelp)
    var route: XcodebuildRoute = .archiveDefault

    @Flag(name: .long, help: "Skip altool validation (e.g. before the App Store Connect app record exists).")
    var skipValidate = false

    @Flag(name: .long, help: "Stop after the GitHub Release; upload later with `mise run upload-all`.")
    var noUpload = false

    @Flag(name: .long, help: UploadCheck.skipHelp)
    var skipUploadCheck = false
}
