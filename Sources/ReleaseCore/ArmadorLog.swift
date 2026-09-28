//
//  ArmadorLog.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The two loggers every armador status line goes through, one per stream (``ArmadorLogStream``). Each
//  is built with an explicit ``ArmadorLogHandler`` factory rather than from `LoggingSystem`, so a line
//  logged before ``bootstrap()`` — or from a test, which never bootstraps — still renders armador's
//  format on the right stream. ``bootstrap()`` then points `LoggingSystem` at the same handler, so any
//  library that logs through swift-log reads the same way (on stderr, for an unknown label).
//

import Logging

/// armador's loggers.
public enum ArmadorLog {
    /// stdout: the lines that were a `print` — results and progress a user reads (`✓ build OK: …`).
    public static let output = Logger(label: ArmadorLogStream.standardOutput.label) { _ in
        ArmadorLogHandler(stream: .standardOutput)
    }

    /// stderr: the lines that were a `FileHandle.standardError` write — the `→ <command>` echo, the
    /// `▶ machine:`/`▶ allowances:` banner, warnings and errors.
    public static let diagnostics = Logger(label: ArmadorLogStream.standardError.label) { _ in
        ArmadorLogHandler(stream: .standardError)
    }

    /// Points `LoggingSystem` at ``ArmadorLogHandler``: a label naming a stream gets that stream, any
    /// other label stderr. Called once, from armador's `main()`; swift-log traps a second call.
    public static func bootstrap() {
        LoggingSystem.bootstrap { label in
            ArmadorLogHandler(stream: ArmadorLogStream(rawValue: label) ?? .standardError)
        }
    }
}
