//
//  ArmadorLaunchDeclarations.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How armador launches programs, where the code alone does not say.
///
/// Every entry is checked against the sources on every run — an unlisted unreadable launch site
/// fails, and so does an entry that matches nothing — so the table can neither hide a new launch nor
/// outlive an old one.
public enum ArmadorLaunchDeclarations {
    /// Programs that only dispatch to the tool named by their first argument; the graph draws that
    /// tool (`xcrun simctl …` is `simctl`).
    public static let dispatchers: Set<String> = ["xcrun"]

    /// Programs armador runs only as pipe plumbing (`cat <log> | xcsift`, `xcodebuild | tee <log>`);
    /// left out of the graph like the shell utilities in ``ShellCommandWords/ignored``.
    public static let plumbing: Set<String> = ["cat", "tee"]

    /// Free functions besides `Shell.run` / `Shell.pipe` that launch the program named by the first
    /// element of their first argument (`timeoutRun(["git", …], timeout:)`).
    public static let argvLaunchers: Set<String> = ["timeoutRun"]

    /// The files that start programs themselves — swift-subprocess's `Subprocess.run` inside `Shell`.
    /// A direct launch (``ArmadorLaunchScanner/launchesDirectly(_:)``) anywhere else fails
    /// the scan, and so does a file listed here that no longer launches anything.
    public static let launcherImplementations: Set<String> = ["Shell+Run.swift", "Shell+Pipe.swift"]

    /// Launch sites whose executable is not a literal, keyed `<file>: <expression>`, with the tools
    /// they run. An empty list marks a site that forwards a program named — and scanned — elsewhere:
    /// a `Step(executable: "…")` in another type, or an argv launcher's call sites.
    public static let nonLiteralSites: [String: [String]] = [
        // `xcodebuild -version` through the pinned DEVELOPER_DIR's own binary path.
        "MachineCommand.swift: xcodebuild": ["xcodebuild"],
        // `armador test`'s run, through `--xcodebuild` (`XcodebuildRoute.program`): `xcodebuild` directly,
        // or `tuist xcodebuild` (`XcodebuildRoute.teeTestLine`, called by `TestCommand+TestLine.swift`).
        "XcodebuildRoute+TestLine.swift: launch.program": ["xcodebuild", "tuist"],
        // `armador build`'s build and `run`/`shot`'s, through `--xcodebuild` (`XcodebuildRoute.buildLaunch`):
        // `tuist xcodebuild build` by default, or `xcodebuild build` directly.
        "BuildLaunch+Run.swift: program": ["tuist", "xcodebuild"],
        // `armador archive` (and `release-all`'s archives), through `--xcodebuild`
        // (`XcodebuildRoute.archiveCommand`): `tuist xcodebuild archive` by default, or `xcodebuild archive`.
        "ArchiveCommand.swift: launch.program": ["tuist", "xcodebuild"],
        // `armador test-parts` runs this armador binary once per run (`armador test …`); the graph draws
        // that as the `test-parts` → `test` edge its reference to `TestCommand` already gives.
        "TestPartsCommand+Part.swift: context.program": [],
        // `timeoutRun`'s own body: runs `arguments[0]`, which its calls name as literals (``argvLaunchers``).
        "RemoteTags.swift: program": [],
        // Runs `SimulatorHostResetPlan.steps`, whose `Step(executable:arguments:)` literals are scanned.
        "SimRestartCoreCommand.swift: step.executable": []
    ]
}
