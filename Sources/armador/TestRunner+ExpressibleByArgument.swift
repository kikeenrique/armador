//
//  TestRunner+ExpressibleByArgument.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `--runner xcodebuild|tuist` — the CLI half of ``TestRunner``. The enum itself lives in ArmadorCore,
//  which deliberately carries no ArgumentParser dependency so it stays trivially unit-testable; the
//  conformance lives here, as ``ReplayRecordMode``'s does. A value that is not a raw value is refused by
//  ArgumentParser with the accepted values listed.
//

import ArgumentParser
import ArmadorCore

extension TestRunner: ExpressibleByArgument {
}
