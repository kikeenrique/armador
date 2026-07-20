//
//  AXTree.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Parses `axe describe-ui` JSON into accessibility elements with their **tap-center** coordinates,
//  optionally filtered to those whose AXLabel contains a substring (case-insensitive). Formerly the
//  standalone `scripts/ax-query.swift` (ADR-0022 moved it in-package so it's tested); replaces the
//  ad-hoc `python3 -c` one-liners used during simulator UI verification. tapX/tapY are ready to paste
//  into `axe tap -x <tapX> -y <tapY>`.
//

import Foundation

public struct AXMatch: Equatable, Sendable {
    public let tapX: Int
    public let tapY: Int
    public let label: String
    public let frame: String

    /// The TSV row the axquery task prints: `<tapX>\t<tapY>\t<label>\t<frame>`.
    public var tsvRow: String {
        "\(tapX)\t\(tapY)\t\(label)\t\(frame)"
    }

    public init(tapX: Int, tapY: Int, label: String, frame: String) {
        self.tapX = tapX
        self.tapY = tapY
        self.label = label
        self.frame = frame
    }
}

public enum AXTreeError: Error, CustomStringConvertible, Equatable {
    case invalidJSON

    public var description: String {
        "input is not valid JSON — pipe `axe describe-ui` output in"
    }
}

public enum AXTree {
    /// AXe's `"{{x, y}, {w, h}}"` frame rectangle.
    struct Frame: Equatable {
        let minX: Double
        let minY: Double
        let width: Double
        let height: Double

        var tapCenterX: Int {
            Int((minX + width / 2).rounded())
        }

        var tapCenterY: Int {
            Int((minY + height / 2).rounded())
        }
    }

    /// Labelled elements in `axe describe-ui` JSON whose AXLabel contains `needle` (case-insensitive;
    /// empty matches all), with tap-center coordinates. Throws ``AXTreeError/invalidJSON`` if the data
    /// isn't valid JSON (distinct from a valid tree with no matches, which is an empty array).
    public static func matches(inDescribeUIJSON data: Data, labelContains needle: String) throws -> [AXMatch] {
        guard let root = try? JSONSerialization.jsonObject(with: data) else {
            throw AXTreeError.invalidJSON
        }
        var matches: [AXMatch] = []
        walk(root, needle: needle.lowercased(), into: &matches)
        return matches
    }

    /// AXe's `"{{x, y}, {w, h}}"` frame string → a ``Frame``.
    static func parseFrame(_ string: String) -> Frame? {
        let numbers = string
            .split { !"-0123456789.".contains($0) }
            .compactMap { Double($0) }
        guard numbers.count == 4 else {
            return nil
        }
        return Frame(minX: numbers[0], minY: numbers[1], width: numbers[2], height: numbers[3])
    }

    private static func walk(_ node: Any, needle: String, into matches: inout [AXMatch]) {
        if let array = node as? [Any] {
            for element in array {
                walk(element, needle: needle, into: &matches)
            }
            return
        }
        guard let dictionary = node as? [String: Any] else {
            return
        }
        if let label = dictionary["AXLabel"] as? String, !label.isEmpty,
           needle.isEmpty || label.lowercased().contains(needle),
           let frameString = dictionary["AXFrame"] as? String,
           let frame = parseFrame(frameString) {
            matches.append(AXMatch(tapX: frame.tapCenterX, tapY: frame.tapCenterY, label: label, frame: frameString))
        }
        for key in ["children", "AXChildren"] {
            if let child = dictionary[key] {
                walk(child, needle: needle, into: &matches)
            }
        }
    }
}
