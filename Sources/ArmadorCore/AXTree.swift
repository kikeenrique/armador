//
//  AXTree.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Parses `manzanero tree --compact` JSON into labelled accessibility elements with their centre in
/// points — the parser behind `mise run axquery`.
public enum AXTree {
    /// Labelled elements in a `manzanero tree --compact` document whose label contains `needle`
    /// (case-insensitive; empty matches all), in the tree's order, with their centres. Throws
    /// ``AXTreeError/invalidJSON`` if the data isn't a JSON object (distinct from a valid tree with no
    /// matches, which is an empty array).
    public static func matches(inTreeJSON data: Data, labelContains needle: String) throws -> [AXMatch] {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw AXTreeError.invalidJSON
        }
        let nodes = root["nodes"] as? [Any] ?? []
        let lowered = needle.lowercased()
        return nodes.compactMap { element in
            guard let node = element as? [String: Any],
                  let label = node["label"] as? String, !label.isEmpty,
                  lowered.isEmpty || label.lowercased().contains(lowered) else {
                return nil
            }
            let frame = (node["frame"] as? [Any] ?? []).compactMap(number)
            guard frame.count == 4 else {
                return nil
            }
            return AXMatch(tapX: Int((frame[0] + frame[2] / 2).rounded()),
                           tapY: Int((frame[1] + frame[3] / 2).rounded()),
                           label: label,
                           frame: "[\(frame.map(format).joined(separator: ", "))]")
        }
    }

    /// A JSON number as a `Double`, through `NSNumber` so it reads the same on Linux's Foundation.
    static func number(_ value: Any) -> Double? {
        (value as? NSNumber)?.doubleValue
    }

    /// A frame number as manzanero prints it: whole points without a fraction.
    static func format(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }
}
