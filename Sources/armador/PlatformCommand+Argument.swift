//
//  PlatformCommand+Argument.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ReleaseCore

/// What a command's platform `@Argument` is declared with. `Platform` is not `ExpressibleByArgument`,
/// because ArgumentParser would then list every platform in the help of every command.
extension PlatformCommand {
    /// The shell completion: the command's own platforms.
    var completion: CompletionKind {
        .list(platforms.map(\.rawValue))
    }

    /// The conversion of the typed name.
    var parse: @Sendable (String) throws -> ReleaseCore.Platform {
        { try platform(named: $0) }
    }

    /// The argument's help, which lists the command's own platforms.
    func help(_ purpose: String, note: String? = nil) -> ArgumentHelp {
        ArgumentHelp(stringLiteral: argumentHelp(purpose, note: note))
    }
}

extension Argument where Value == ReleaseCore.Platform {
    /// The required platform argument of `command`.
    init(_ command: PlatformCommand, _ purpose: String, note: String? = nil) {
        self.init(help: command.help(purpose, note: note), completion: command.completion, transform: command.parse)
    }
}
