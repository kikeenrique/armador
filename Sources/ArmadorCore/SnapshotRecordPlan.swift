//
//  SnapshotRecordPlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Path/target derivations for `armador snapshot-record <Module>` (ADR-0022, from the shell task):
//  snapshot tests live in the dedicated `<Module>SnapshotTests` target under
//  `Projects/<Module>/SnapshotTests/`, references under its `__Snapshots__/`. Pure and unit-testable.
//

public struct SnapshotRecordPlan: Sendable {
    public let module: String

    /// Optional narrowing inside the module's snapshot target: a suite name (`MacPanelSnapshotTests`)
    /// or a single case (`MacPanelSnapshotTests/places`). `nil` records the whole target.
    ///
    /// This is the module's escape from recording by SCHEME. The app's own scheme (`ExampleApp`) tests
    /// every Application target, XCUITests included — recording two PNGs through it once paid 655 s
    /// and the TC-34 3D-orbit flake for renders neither test touches.
    public let suite: String?

    public var target: String {
        "\(module)SnapshotTests"
    }

    public var testsDirectory: String {
        "Projects/\(module)/SnapshotTests"
    }

    public var snapshotsDirectory: String {
        "\(testsDirectory)/__Snapshots__"
    }

    public var onlyTestingArgument: String {
        guard let suite, !suite.isEmpty else {
            return "-only-testing:\(target)"
        }
        return "-only-testing:\(target)/\(suite)"
    }

    public init(module: String, suite: String? = nil) {
        self.module = module
        self.suite = suite
    }
}
