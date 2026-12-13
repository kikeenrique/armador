//
//  ConfigCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import ReleaseCore

/// `armador config` — the developer's armador file (``DeveloperConfig``): `show` (the default, so
/// `armador config [--init]` prints the settings or writes the template) and `get`, which prints one
/// resolved value for a shell task. It needs no gathered facts; when they exist, the app's table applies.
struct ConfigCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "config",
        abstract: "The developer's armador file: show each setting and its source (default), or get one value.",
        subcommands: [
            ConfigShowCommand.self,
            ConfigGetCommand.self
        ],
        defaultSubcommand: ConfigShowCommand.self
    )

    /// The app whose table applies: the default scheme and its Tuist `organizationName`, when the
    /// gathered facts load; nil outside an app, or with missing or stale facts, so only `[general]`
    /// applies.
    static func currentApp() -> AppContext? {
        try? AppContextStore.require()
    }
}
