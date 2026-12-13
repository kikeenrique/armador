//
//  RoadmapCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser

/// `armador roadmap` — the roadmap's two subcommands: `show` (the default, so `armador roadmap
/// [--open]` prints the view) and `rotate`, which moves a board's history into its archive folder at a
/// branch's close-out (specs/build-and-commands.md § Style, docs, housekeeping).
struct RoadmapCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "roadmap",
        abstract: "The roadmap: show the board (default) or rotate a board's history into archive/<board>/.",
        subcommands: [
            RoadmapShowCommand.self,
            RoadmapRotateCommand.self
        ],
        defaultSubcommand: RoadmapShowCommand.self
    )
}
