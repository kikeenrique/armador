//
//  AppRunCommand.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The commands that run the app, read what it shows or leaves behind, or boot the device for it.
///
/// ``Platform/supports(_:)`` answers for each one apart, since what a platform needs differs: a picture
/// needs only the simulator's screen, while a crash needs a reader that finds the platform's reports.
public enum AppRunCommand: String, CaseIterable, Sendable {
    /// Builds, installs and launches the app.
    case run
    /// Launches the app and pictures the simulator's screen.
    case shot
    /// Reads the app's crash reports.
    case crashes
    /// Archives the app's unified log.
    case simLogs = "sim-logs"
    /// Boots the platform's simulator.
    case simPrep = "sim-prep"
}
