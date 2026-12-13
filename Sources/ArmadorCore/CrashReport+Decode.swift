//
//  CrashReport+Decode.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension CrashReport {
    /// The report in `text`, the contents of one `.ips` file; nil when it was written before `notBefore`
    /// (read from the metadata line alone, so an old report's body is never parsed) or is not a crash
    /// (no `exception`).
    ///
    /// - Parameters:
    ///   - text: The whole file.
    ///   - homeDirectory: The home folder, shown as `~` in the path.
    ///   - notBefore: The start of the window, nil for every report.
    /// - Throws: ``CrashReportError`` when the file is not the two-part JSON shape.
    public static func decode(_ text: String, homeDirectory: String, notBefore: Date? = nil) throws(CrashReportError)
        -> CrashReport? {
        let newline = text.firstIndex(of: "\n") ?? text.endIndex
        let metadata = try object(String(text[..<newline]), part: "metadata")
        guard let stamp = metadata["timestamp"] as? String, let date = date(fromTimestamp: stamp) else {
            throw .unreadable("the metadata has no readable timestamp")
        }
        if let notBefore, date < notBefore {
            return nil
        }
        let body = try object(String(text[newline...]), part: "body")
        guard let exception = body["exception"] as? [String: Any] else {
            return nil
        }
        let path = body["procPath"] as? String ?? ""
        let bundleInfo = body["bundleInfo"] as? [String: Any]
        let bundleIdentifier = metadata["bundleID"] as? String ?? bundleInfo?["CFBundleIdentifier"] as? String
        return CrashReport(process: body["procName"] as? String ?? metadata["name"] as? String ?? "unknown",
                           bundleIdentifier: bundleIdentifier,
                           date: date,
                           osVersion: metadata["os_version"] as? String ?? "",
                           exceptionType: exception["type"] as? String ?? "unknown",
                           signal: exception["signal"] as? String ?? "",
                           location: CrashLocation.of(path: path, platform: integer(metadata["platform"])),
                           displayPath: displayPath(path, homeDirectory: homeDirectory),
                           frames: faultingFrames(body))
    }

    /// The date of a metadata `timestamp` (`2026-01-02 03:04:05.67 +0100`): the fraction is dropped, so
    /// any number of its digits reads.
    static func date(fromTimestamp stamp: String) -> Date? {
        let fields = stamp.split(separator: " ")
        guard fields.count == 3, let seconds = fields[1].split(separator: ".").first else {
            return nil
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        return formatter.date(from: "\(fields[0]) \(seconds) \(fields[2])")
    }

    /// `path` with the home folder as `~`, a simulator device's UDID as `<device>`, and any other UUID
    /// (an app's install folder) as `<id>`.
    static func displayPath(_ path: String, homeDirectory: String) -> String {
        var shown = path
        if !homeDirectory.isEmpty, shown.hasPrefix(homeDirectory + "/") {
            shown = "~" + shown.dropFirst(homeDirectory.count)
        }
        let uuid = "[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}"
        shown = shown.replacingOccurrences(of: "/Devices/\(uuid)/", with: "/Devices/<device>/", options: .regularExpression)
        return shown.replacingOccurrences(of: uuid, with: "<id>", options: .regularExpression)
    }

    /// The faulting thread's frames, top first.
    private static func faultingFrames(_ body: [String: Any]) -> [String] {
        guard let threads = body["threads"] as? [[String: Any]] else {
            return []
        }
        let index = integer(body["faultingThread"]) ?? threads.firstIndex { $0["triggered"] as? Bool == true } ?? 0
        guard threads.indices.contains(index), let frames = threads[index]["frames"] as? [[String: Any]] else {
            return []
        }
        let images = body["usedImages"] as? [[String: Any]] ?? []
        return frames.map { frame in
            if let symbol = frame["symbol"] as? String, !symbol.isEmpty {
                return symbol
            }
            let image = integer(frame["imageIndex"]).flatMap { images.indices.contains($0) ? images[$0]["name"] as? String : nil }
            return "\(image ?? "???") + \(integer(frame["imageOffset"]) ?? 0)"
        }
    }

    /// The JSON object in `text`, one of the report's two parts.
    private static func object(_ text: String, part: String) throws(CrashReportError) -> [String: Any] {
        guard let data = text.data(using: .utf8),
              let value = try? JSONSerialization.jsonObject(with: data),
              let object = value as? [String: Any] else {
            throw .unreadable("the \(part) is not a JSON object")
        }
        return object
    }

    /// A JSON number or numeric string as an integer.
    private static func integer(_ value: Any?) -> Int? {
        if let number = value as? Int {
            return number
        }
        if let number = value as? NSNumber {
            return number.intValue
        }
        return (value as? String).flatMap { Int($0) }
    }
}
