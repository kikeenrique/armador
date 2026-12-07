//
//  ShowcaseFlowInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ReleaseCore

/// The `armador test` line one showcase canvas runs: the one test scheme, the `Showcase` plan, the
/// plan configuration that carries the canvas's orientation, and the flow alone.
///
/// xcodebuild takes no launch argument for a test runner on its command line, so the orientation
/// rides the plan the way the capture switch does: the plan's `Portrait` and `Landscape`
/// configurations each pass `-showcaseOrientation`, and the run selects one with
/// `-only-test-configuration` — the plan offers both and fixes neither.
public enum ShowcaseFlowInvocation {
    /// The one test scheme.
    public static let scheme = AppIdentity.testsScheme
    /// The plan that passes the flow its capture switch and its orientation.
    public static let testPlan = "Showcase"
    /// The flow, as `-only-testing:` names it.
    public static let flow = flow()

    /// The flow inside the UI-test target of the app's module `module`.
    public static func flow(module: String = AppIdentity.moduleName) -> String {
        AppIdentity.uiTestsTarget(module: module) + "/ShowcaseUITests"
    }

    /// The result-bundle label: `build/TestResults-Showcase-<canvas>.xcresult`, and the attachments'
    /// export folder `build/Showcase-<canvas>-attachments/`.
    public static func label(for canvas: ShowcaseCanvas) -> String {
        "Showcase-\(canvas.rawValue)"
    }

    /// The arguments `armador test` is parsed from for `canvas`, `route` being the `--xcodebuild` value.
    public static func testArguments(for canvas: ShowcaseCanvas, route: XcodebuildRoute) -> [String] {
        [
            canvas.platform.rawValue,
            scheme,
            "--label",
            label(for: canvas),
            "--xcodebuild=\(route.rawValue)",
            "-testPlan",
            testPlan,
            "-only-test-configuration",
            canvas.testPlanConfiguration,
            "-only-testing:\(flow)"
        ]
    }
}
