//
//  TestSessionPass.Verdict+ExpressibleByArgument.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test-session note-pass <label> passed|failed|inconclusive …` — the CLI half of
//  ``TestSessionPass/Verdict``; the enum lives in ArmadorCore, which carries no ArgumentParser dependency.
//

import ArgumentParser
import ArmadorCore

extension TestSessionPass.Verdict: ExpressibleByArgument {
}
