//
//  HelpRequest.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Whether a command line asks for the help or the version, which print in any checkout.
///
/// ArgumentParser validates a command whose arguments parse before it looks for these flags, and prints
/// the help whatever the validation threw. What the validation wrote would stay above the help, so the
/// checks that write ask here first.
public enum HelpRequest {
    /// The flags ArgumentParser answers itself, the one-dash long forms included.
    private static let flags: Set<String> = [
        "-h", "-help", "--help", "-help-hidden", "--help-hidden", "--version", "--experimental-dump-help"
    ]

    /// Whether `arguments` holds one of the flags before a `--`, after which every argument is a value.
    public static func isTyped(in arguments: [String]) -> Bool {
        arguments.prefix { $0 != "--" }.contains { flags.contains($0) }
    }
}
