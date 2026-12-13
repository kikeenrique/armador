//
//  CodeStyleHeaderFormatter+Year.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension CodeStyleHeaderFormatter {
    /// The text of `captureGroup` in the first match of `pattern`, or `nil`.
    static func firstMatch(in contents: String, pattern: String, captureGroup: Int) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return nil
        }
        let range = NSRange(contents.startIndex..., in: contents)
        guard let match = regex.firstMatch(in: contents, range: range),
              captureGroup < match.numberOfRanges,
              let swiftRange = Range(match.range(at: captureGroup), in: contents) else {
            return nil
        }
        return String(contents[swiftRange])
    }

    /// The year a header keeps: the first `Copyright © <yyyy>`, else the first Xcode
    /// `Created by … on d/m/yy` (a two-digit year is 20yy), else ``currentYear``.
    func headerYear(in contents: String) -> Int {
        if let copyrightYear = Self.firstMatch(in: contents, pattern: #"Copyright\s+©\s+([0-9]{4})"#, captureGroup: 1),
           let year = Int(copyrightYear) {
            return year
        }
        let createdPattern = #"Created by .* on [0-9]{1,2}/[0-9]{1,2}/([0-9]{2,4})"#
        if let createdYear = Self.firstMatch(in: contents, pattern: createdPattern, captureGroup: 1),
           let year = Int(createdYear) {
            return year < 100 ? 2000 + year : year
        }
        return currentYear
    }
}
