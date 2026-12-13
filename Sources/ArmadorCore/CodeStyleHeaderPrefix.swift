//
//  CodeStyleHeaderPrefix.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The lines kept above a file's header — a `#!` line and leading `// swiftlint:` directives — and
/// the index of the first line after them (and the blank lines that follow them).
struct CodeStyleHeaderPrefix {
    let lines: [String]
    let bodyStart: Int
}
