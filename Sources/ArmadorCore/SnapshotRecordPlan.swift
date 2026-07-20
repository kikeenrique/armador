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
        "-only-testing:\(target)"
    }

    public init(module: String) {
        self.module = module
    }
}
