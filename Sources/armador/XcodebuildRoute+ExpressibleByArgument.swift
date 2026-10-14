//
//  XcodebuildRoute+ExpressibleByArgument.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `--xcodebuild direct|via-tuist` — the CLI half of ``XcodebuildRoute``, shared by `armador test`,
//  `snapshot-record`, `build`, `run`, `shot`, `archive` and `release-all`. The enum itself lives in
//  ArmadorCore, which deliberately carries no ArgumentParser dependency so it stays trivially
//  unit-testable; the conformance lives here, as ``ReplayRecordMode``'s does. A value that is not a raw
//  value is refused by ArgumentParser with the accepted values listed.
//

import ArgumentParser
import ArmadorCore

extension XcodebuildRoute: ExpressibleByArgument {
    /// The `--xcodebuild` help of the build family (`armador build`, `run`, `shot`), one text for all three.
    /// Every help below names the value `<route>`.
    static let buildHelp = ArgumentHelp(
        """
        Build through tuist xcodebuild --verbose (via-tuist), or run xcodebuild directly (direct); xcsift \
        reads xcodebuild's raw output either way. Default for build, run and shot: via-tuist (armador \
        test's is direct).
        """,
        valueName: "route"
    )

    /// The `--xcodebuild` help of `armador archive` and `armador release-all`.
    static let archiveHelp = ArgumentHelp(
        "Archive through tuist xcodebuild (via-tuist), or run xcodebuild directly (direct). Default: via-tuist.",
        valueName: "route"
    )

    /// The `--xcodebuild` help of `armador test`.
    static let testHelp = ArgumentHelp(
        """
        Run xcodebuild directly (direct), or through tuist xcodebuild (via-tuist), which uploads the run \
        for Tuist's test insights. Default for test: direct (armador build's is via-tuist).
        """,
        valueName: "route"
    )

    /// The `--xcodebuild` help of `armador snapshot-record`.
    static let snapshotRecordHelp = ArgumentHelp(
        "Run both passes' xcodebuild directly or via tuist, as armador test does. Default: direct.",
        valueName: "route"
    )
}
