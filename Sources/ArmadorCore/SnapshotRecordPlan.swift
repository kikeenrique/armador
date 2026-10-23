//
//  SnapshotRecordPlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// The target and paths `armador snapshot-record <Module>` works on: the module's dedicated
/// `<Module>SnapshotTests` target under `Projects/<Module>/SnapshotTests/`, references in its
/// `__Snapshots__/`.
public struct SnapshotRecordPlan: Sendable {
    public let module: String

    /// Optional narrowing inside the module's snapshot target: a suite name (`MacPanelSnapshotTests`)
    /// or a single case (`MacPanelSnapshotTests/places`). `nil` records the whole target.
    ///
    /// It spares recording by scheme: the app's scheme also runs every XCUITest, which costs minutes and
    /// the 3D UI tests' flakiness for renders the recorded suite never touches.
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
