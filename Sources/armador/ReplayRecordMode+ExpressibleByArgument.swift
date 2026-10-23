//
//  ReplayRecordMode+ExpressibleByArgument.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The CLI half of `ReplayRecordMode`. The conformance lives in the executable because ArmadorCore
//  carries no ArgumentParser dependency.
//

import ArgumentParser
import ArmadorCore

extension ReplayRecordMode: ExpressibleByArgument {
}
