//
//  TestPlanCheck+Showcase.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public extension TestPlanCheck {
    /// The launch argument only the Showcase plan passes; the showcase flow skips without it.
    static let showcaseSwitch = "-showcaseCaptures YES"

    /// The UI-test target the showcase flow lives in, the target half of
    /// ``ShowcaseFlowInvocation/flow``.
    static var showcaseTarget: String {
        String(ShowcaseFlowInvocation.flow.prefix { $0 != "/" })
    }

    /// The Showcase plan lists the flow's target alone and passes the capture switch; no other plan
    /// passes it, so the UITests lane skips the flow instead of photographing; and its configurations
    /// are exactly the canvases' (``ShowcaseCanvas/testPlanConfiguration``).
    ///
    /// A configuration's arguments REPLACE the plan's defaults, so each orientation repeats the capture
    /// switch beside its own `-showcaseOrientation`; `Window`, which every canvas without an orientation
    /// selects (the Mac, tvOS and visionOS), passes nothing and inherits the switch.
    static func showcaseProblems(showcase: TestPlanFile, otherPlans: [TestPlanFile]) -> [String] {
        var problems: [String] = []
        if showcase.targetNames != [showcaseTarget] {
            problems.append("the Showcase plan lists \(showcase.targetNames), not just \(showcaseTarget)")
        }
        let arguments = showcase.defaultOptions.arguments
        if arguments != [showcaseSwitch] {
            problems.append("the Showcase plan passes \(arguments), not [\(showcaseSwitch)]")
        }
        for plan in otherPlans where plan.defaultOptions.arguments.contains(showcaseSwitch) {
            problems.append("\(plan.name).xctestplan passes the showcase switch — the lane would photograph")
        }
        var byName: [String: [String]] = [:]
        for configuration in showcase.configurations {
            byName[configuration.name] = configuration.options.arguments
        }
        for orientation in ShowcaseOrientation.allCases {
            let name = orientation.testPlanConfiguration
            let want = [showcaseSwitch, "-showcaseOrientation \(orientation.rawValue)"]
            if let got = byName[name], got != want {
                problems.append("the Showcase plan's \(name) configuration passes \(got), not \(want)")
            }
        }
        if let window = byName["Window"], !window.isEmpty {
            problems.append("the Showcase plan's Window configuration passes \(window) — it must pass no argument of its own")
        }
        let canvasConfigurations = Set(ShowcaseCanvas.allCases.map(\.testPlanConfiguration))
        if Set(byName.keys) != canvasConfigurations {
            problems.append("the Showcase plan's configurations are \(byName.keys.sorted()), not "
                + "\(canvasConfigurations.sorted()) — every configuration is some canvas's, and every canvas's exists")
        }
        return problems
    }
}
