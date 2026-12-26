//
//  TestPlanCheck+ScreenCapture.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public extension TestPlanCheck {
    /// The `UITests` and `OnRequest` plans carry both configurations `armador test` selects
    /// (``UITestCaptureConfiguration``), and `NoScreenCapture` keeps no capture; the Showcase plan's
    /// `Window` configuration, the one the Mac's canvas selects, keeps none either.
    ///
    /// Without a configuration, a run that selects it stops on an xcodebuild error about an unknown
    /// configuration; without `keepNever`, a macOS run records the Mac's whole desktop and nothing says
    /// so (`reference/gotchas.md` § *On macOS, XCTest's automatic screen capture records the whole
    /// desktop*).
    static func screenCaptureProblems(uiTests: TestPlanFile?,
                                      showcase: TestPlanFile?,
                                      onRequest: TestPlanFile? = nil) -> [String] {
        var problems: [String] = []
        let key = UITestCaptureConfiguration.lifetimeKey
        let keepNever = UITestCaptureConfiguration.keepNever
        for plan in [uiTests, onRequest].compactMap(\.self) {
            let file = "\(plan.name).xctestplan"
            let byName = Dictionary(plan.configurations.map { ($0.name, $0.options) }) { first, _ in first }
            for configuration in UITestCaptureConfiguration.allCases where byName[configuration.rawValue] == nil {
                problems.append("\(file) has no \(configuration.rawValue) configuration — armador test selects it "
                    + "by platform on every run of the plan")
            }
            if let options = byName[UITestCaptureConfiguration.noScreenCapture.rawValue],
               options.uiTestingScreenshotsLifetime != keepNever {
                problems.append("\(file)'s \(UITestCaptureConfiguration.noScreenCapture.rawValue) configuration does "
                    + "not set \(key) to \(keepNever) — a macOS run would record the Mac's whole desktop")
            }
        }
        let window = UITestCaptureConfiguration.macShowcaseConfiguration
        if let showcase,
           let options = showcase.configurations.first(where: { $0.name == window })?.options,
           options.uiTestingScreenshotsLifetime != keepNever {
            problems.append("the Showcase plan's \(window) configuration does not set \(key) to \(keepNever) — "
                + "a macOS showcase run would record the Mac's whole desktop")
        }
        return problems
    }
}
