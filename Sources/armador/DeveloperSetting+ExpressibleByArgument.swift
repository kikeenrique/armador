//
//  DeveloperSetting+ExpressibleByArgument.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The CLI half of `DeveloperSetting`, so `armador config get` lists the keys. The conformance lives in
//  the executable because ArmadorCore carries no ArgumentParser dependency.
//

import ArgumentParser
import ArmadorCore

extension DeveloperSetting: ExpressibleByArgument {
}
