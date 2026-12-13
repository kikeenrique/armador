//
//  TuistVersionFloor.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The lowest Tuist armador supports, and the check of `tuist version` against it that `machine`
/// reports and `generate` stops on.
public enum TuistVersionFloor {
    /// The lowest supported Tuist. Before it, `tuist xcodebuild build --verbose` still prints formatted
    /// output, which armador's filter cannot read, so a successful build reports as incomplete (seen
    /// with 4.213.0). 4.217.0 prints raw output and works; the versions between are untested.
    public static let lowest = "4.217.0"

    /// The version `tuist version` printed: the last line that starts with a digit, trimmed; nil when
    /// no line does.
    public static func version(fromOutput output: String) -> String? {
        output.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .last { $0.first?.isNumber == true }
    }

    /// Whether `found` is at least `needed`, comparing the dotted numbers only: a suffix such as
    /// `-canary.5` or `+build` is ignored and a missing component counts as 0. A version with no
    /// leading number is never enough.
    public static func isSupported(_ found: String, lowest needed: String = lowest) -> Bool {
        guard let have = numbers(found), let want = numbers(needed) else {
            return false
        }
        for index in 0 ..< max(have.count, want.count) {
            let left = index < have.count ? have[index] : 0
            let right = index < want.count ? want[index] : 0
            if left != right {
                return left > right
            }
        }
        return true
    }

    /// The `machine` check's failure for `found` (nil when `tuist version` printed none), nil when the
    /// version is supported.
    public static func failure(found: String?) -> ToolchainPinCheck.Failure? {
        if let found, isSupported(found) {
            return nil
        }
        return ToolchainPinCheck.Failure(subject: "Tuist version", message: message(found: found))
    }

    /// The lines `generate` stops with when `found` is below the floor.
    public static func stopLines(found: String?) -> [String] {
        ["✗ \(message(found: found))"]
    }

    private static func message(found: String?) -> String {
        let shown = found.map { "Tuist \($0)" } ?? "no Tuist version"
        return "`tuist version` reports \(shown); armador needs Tuist \(lowest) or later. "
            + "Pin it in the app's mise.toml ([tools] tuist = \"\(lowest)\")."
    }

    private static func numbers(_ version: String) -> [Int]? {
        // swiftlint:disable:previous discouraged_optional_collection - nil marks a version that does not parse
        let core = version.split { $0 == "-" || $0 == "+" || $0 == " " }.first ?? ""
        let parts = core.split(separator: ".").map { Int($0) }
        guard !parts.isEmpty, parts.allSatisfy({ $0 != nil }) else {
            return nil
        }
        return parts.compactMap(\.self)
    }
}
