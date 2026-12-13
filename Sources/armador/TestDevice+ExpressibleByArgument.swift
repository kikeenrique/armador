//
//  TestDevice+ExpressibleByArgument.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The CLI half of `TestDevice`, for `--device` on `armador test`, `sim-erase` and `sim-prep`. The
//  conformance lives in the executable because ArmadorCore carries no ArgumentParser dependency.
//

import ArgumentParser
import ArmadorCore

extension TestDevice: ExpressibleByArgument {
}
