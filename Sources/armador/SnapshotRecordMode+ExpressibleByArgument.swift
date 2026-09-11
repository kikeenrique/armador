//
//  SnapshotRecordMode+ExpressibleByArgument.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `--record-snapshots never|missing|failed|all` — the CLI half of ``SnapshotRecordMode``. The enum itself
//  lives in ArmadorCore, which deliberately carries no ArgumentParser dependency so it stays trivially
//  unit-testable; the conformance lives here, as `Platform`'s does.
//

import ArgumentParser
import ArmadorCore

extension SnapshotRecordMode: ExpressibleByArgument {
}
