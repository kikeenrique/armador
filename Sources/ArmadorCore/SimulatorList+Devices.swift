//
//  SimulatorList+Devices.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// The structured parse of `simctl list devices [available]` into ``SimulatorDevice`` values.
///
/// The text form, not `simctl list -j`: the JSON keys devices by runtime identifier
/// (`…SimRuntime.xrOS-26-5`), which the `[env]` heading and version do not give, while the text
/// sections are exactly `-- <heading> <version> --`.
public extension SimulatorList {
    /// Every device in the `-- <heading> <osVersion> --` section of `simctl list devices` output
    /// (filtered or not), in listed order.
    static func devices(heading: String, osVersion: String, inListOutput output: String) -> [SimulatorDevice] {
        let runtime = "\(heading) \(osVersion)"
        var inSection = false
        var devices: [SimulatorDevice] = []
        for line in output.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("-- ") {
                inSection = line.hasPrefix("-- \(runtime) --")
                continue
            }
            guard inSection, let device = device(fromLine: String(line), runtime: runtime) else {
                continue
            }
            devices.append(device)
        }
        return devices
    }

    /// One device line → ``SimulatorDevice``, or nil for anything that isn't one (headers, blanks).
    static func device(fromLine line: String, runtime: String) -> SimulatorDevice? {
        let udidGroup = " \\([0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}\\)"
        guard let range = line.range(of: udidGroup, options: .regularExpression) else {
            return nil
        }
        let name = line[line.startIndex ..< range.lowerBound].trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else {
            return nil
        }
        // " (" + 36 + ")" — the UDID sits between the first two and the last character.
        let udid = String(line[range].dropFirst(2).dropLast())

        var rest = line[range.upperBound...].trimmingCharacters(in: .whitespaces)
        var state = ""
        if rest.hasPrefix("("), let close = rest.firstIndex(of: ")") {
            state = String(rest[rest.index(after: rest.startIndex) ..< close])
            rest = rest[rest.index(after: close)...].trimmingCharacters(in: .whitespaces)
        }
        var note: String?
        if rest.hasPrefix("("), rest.hasSuffix(")"), rest.count >= 2 {
            note = String(rest.dropFirst().dropLast())
        } else if !rest.isEmpty {
            note = rest
        }
        return SimulatorDevice(name: name, udid: udid, state: state, runtime: runtime, availabilityNote: note)
    }
}
