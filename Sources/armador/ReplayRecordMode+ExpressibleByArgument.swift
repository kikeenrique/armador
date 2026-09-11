//
//  ReplayRecordMode+ExpressibleByArgument.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `--record-replays none|once|rewrite` — the CLI half of ``ReplayRecordMode``. The enum itself lives in
//  ArmadorCore, which deliberately carries no ArgumentParser dependency so it stays trivially
//  unit-testable; the conformance lives here, as ``SnapshotRecordMode``'s does.
//

import ArgumentParser
import ArmadorCore

extension ReplayRecordMode: ExpressibleByArgument {
}
