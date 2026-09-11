//
//  CommandError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

public struct CommandError: Error, CustomStringConvertible {
    public let executable: String
    public let arguments: [String]
    public let exitCode: Int32
    public let output: String

    public var description: String {
        "`\(executable) \(arguments.joined(separator: " "))` failed (exit \(exitCode))\n\(output)"
    }
}
