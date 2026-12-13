//
//  TestResultsSummary.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Reads the total test count out of `xcrun xcresulttool get test-results summary` JSON — the 0-test
//  tripwire's data source (an `-only-testing` filter that matches nothing "succeeds" vacuously; the
//  Swift-Testing nested-suite identifier trap). Parsing is pure and unit-testable.
//

import Foundation

public enum TestResultsSummary {
    /// The `totalTestCount` field of an xcresulttool summary, or `nil` if the JSON is unreadable.
    public static func totalTestCount(fromJSON data: Data) -> Int? {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let dictionary = object as? [String: Any] else {
            return nil
        }
        return dictionary["totalTestCount"] as? Int
    }
}
