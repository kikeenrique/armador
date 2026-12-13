//
//  CheckFailure.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import Foundation

/// A failure of the thing a command checks — an app's check, the release gate, a parts file — rather
/// than of its command line.
///
/// Not a `ValidationError`: ArgumentParser would follow it with the usage text and exit 64, as if the
/// command line were at fault.
enum CheckFailure {
    /// Writes `lines` raw on stderr, one per line, and exits 1.
    static func stop(_ lines: [String]) throws -> Never {
        FileHandle.standardError.write(Data(lines.map { $0 + "\n" }.joined().utf8))
        throw ExitCode(1)
    }
}
