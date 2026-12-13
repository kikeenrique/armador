//
//  CrashGroup.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The crashes of one process with one signature (exception type, signal and top frame), as
/// `armador crashes` prints and encodes them.
public struct CrashGroup: Sendable, Equatable, Encodable {
    public let process: String
    public let bundleIdentifier: String?
    public let signature: String
    public let count: Int
    public let first: Date
    public let last: Date
    /// Where the crashes ran ("this Mac", "simulator (iOS)"), sorted, each once.
    public let ranOn: [String]
    /// The OS versions the reports name, sorted, each once.
    public let osVersions: [String]
    /// The latest crash's executable path, home folder and identifiers masked.
    public let path: String
    /// The latest crash's top frames of the faulting thread, at most the `--limit` asked for.
    public let frames: [String]

    /// The group of `reports`, which share a process and a signature, keeping `frameLimit` frames.
    public init(reports: [CrashReport], frameLimit: Int) {
        let sorted = reports.sorted { $0.date < $1.date }
        let latest = sorted.last
        process = latest?.process ?? "unknown"
        bundleIdentifier = latest?.bundleIdentifier
        signature = latest?.signature ?? ""
        count = sorted.count
        first = sorted.first?.date ?? .distantPast
        last = latest?.date ?? .distantPast
        ranOn = Array(Set(sorted.map(\.location.label))).sorted()
        osVersions = Array(Set(sorted.map(\.osVersion).filter { !$0.isEmpty })).sorted()
        path = latest?.displayPath ?? ""
        frames = Array((latest?.frames ?? []).prefix(max(frameLimit, 0)))
    }
}
