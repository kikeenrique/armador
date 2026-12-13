//
//  CrashReport.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One crash, read from a macOS `.ips` report by `armador crashes` (`reference/commands.md`).
///
/// An `.ips` file is a first line of JSON metadata (`bug_type`, `timestamp`, `os_version`, `platform`,
/// `bundleID` for an app) and then a JSON document (`procName`, `procPath`, `bundleInfo`, `exception`
/// with `type` and `signal`, `faultingThread`, `threads[].frames[]` with `symbol` / `imageIndex` /
/// `imageOffset`, `usedImages[]` with `name`). Only the fields below are kept; paths are shown with the
/// home folder as `~` and a simulator's UDID as `<device>`, never as written.
public struct CrashReport: Sendable, Equatable {
    /// The crashed process's name (`procName`).
    public let process: String
    /// Its bundle identifier, nil for a process without one.
    public let bundleIdentifier: String?
    /// When the crash was written (the metadata's `timestamp`).
    public let date: Date
    /// The OS the metadata names (`os_version`): the Mac's, also for a process inside a simulator.
    public let osVersion: String
    /// The exception type (`EXC_CRASH`, `EXC_BAD_ACCESS`, …).
    public let exceptionType: String
    /// The signal (`SIGABRT`, `SIGKILL`, …), empty when the report gives none.
    public let signal: String
    /// Where the process ran.
    public let location: CrashLocation
    /// The executable's path, with the home folder as `~` and identifiers masked.
    public let displayPath: String
    /// The faulting thread's frames, top first: the symbol, else `<image> + <offset>`.
    public let frames: [String]

    public init(process: String,
                bundleIdentifier: String?,
                date: Date,
                osVersion: String,
                exceptionType: String,
                signal: String,
                location: CrashLocation,
                displayPath: String,
                frames: [String]) {
        self.process = process
        self.bundleIdentifier = bundleIdentifier
        self.date = date
        self.osVersion = osVersion
        self.exceptionType = exceptionType
        self.signal = signal
        self.location = location
        self.displayPath = displayPath
        self.frames = frames
    }

    /// The first frame that has a symbol, else the first frame, else "no frame": the part of the
    /// signature that tells two crashes of one process apart.
    public var topFrame: String {
        frames.first { !$0.contains(" + ") } ?? frames.first ?? "no frame"
    }

    /// The exception type, the signal and the top frame, which group crashes of one process.
    public var signature: String {
        let signalPart = signal.isEmpty ? "" : " (\(signal))"
        return "\(exceptionType)\(signalPart) at \(topFrame)"
    }
}
