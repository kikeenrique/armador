//
//  ControllingTerminal.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The terminal the process was started from, reached through `/dev/tty` as ssh does to ask for a
/// passphrase: standard input and output may be redirected and say nothing about it.
enum ControllingTerminal {
    /// Whether there is one.
    static var isPresent: Bool {
        let terminal = open()
        defer { try? terminal?.close() }
        return terminal != nil
    }

    /// Asks `question` there and returns the line typed; nil with no terminal or no line.
    static func ask(_ question: String) -> String? {
        guard let terminal = open() else {
            return nil
        }
        defer { try? terminal.close() }
        guard (try? terminal.write(contentsOf: Data(question.utf8))) != nil else {
            return nil
        }
        // A terminal hands over its input a line at a time.
        let line = terminal.availableData
        return line.isEmpty ? nil : String(bytes: line, encoding: .utf8)
    }

    private static func open() -> FileHandle? {
        FileHandle(forUpdatingAtPath: "/dev/tty")
    }
}
