//
//  RePressedTest.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One test whose run recorded TC-89 re-press activities (``RePressActivities``), and the line
//  `armador test` prints for it.
//

import Foundation

public struct RePressedTest: Sendable, Equatable {
    /// xcsift's spelling, `Target.Class method` (``XcresultTestCase/displayName``).
    public let test: String
    /// How many extra presses were recorded, over all of the test's attempts.
    public let extraPresses: Int

    /// `N extra press(es)`.
    public var pressText: String {
        "\(extraPresses) extra press\(extraPresses == 1 ? "" : "es")"
    }

    /// `⚠︎ re-pressed: <test> — N extra press(es) (TC-89)`.
    public var line: String {
        "⚠︎ re-pressed: \(test) — \(pressText) (TC-89)"
    }

    public init(test: String, extraPresses: Int) {
        self.test = test
        self.extraPresses = extraPresses
    }
}
