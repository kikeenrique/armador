//
//  DeveloperSetting+ExpressibleByArgument.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The CLI half of `DeveloperSetting`, so `armador config get` lists the keys. The conformance lives in
//  the executable because ArmadorCore carries no ArgumentParser dependency.
//

import ArgumentParser
import ArmadorCore

extension DeveloperSetting: ExpressibleByArgument {
}
