//
//  TestDevice+ExpressibleByArgument.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The CLI half of `TestDevice`, for `--device` on `armador test`, `sim-erase` and `sim-prep`. The
//  conformance lives in the executable because ArmadorCore carries no ArgumentParser dependency.
//

import ArgumentParser
import ArmadorCore

extension TestDevice: ExpressibleByArgument {
}
