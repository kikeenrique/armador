//
//  ShowcaseFlowInvocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The `armador test` line one showcase canvas runs: the one test scheme, the `Showcase` plan, the
/// plan configuration that carries the canvas's orientation, and the flow alone.
///
/// xcodebuild takes no launch argument for a test runner on its command line, so the orientation
/// rides the plan the way the capture switch does: the plan's `Portrait` and `Landscape`
/// configurations each pass `-showcaseOrientation`, and the run selects one with
/// `-only-test-configuration` — the plan offers both and fixes neither. An iPhone Duo canvas also
/// passes its display as `--device`, which tells the flow the display to make active with
/// `XCUIDevice.hinge` (``TestProcessVariables/duoDisplayVariable``).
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

    /// The `--label` the canvas's run is given: `Showcase-<canvas>`.
    public static func label(for canvas: ShowcaseCanvas) -> String {
        "Showcase-\(canvas.rawValue)"
    }

    /// The `--device` a canvas passes: only an iPhone Duo display's, whose hinge the flow sets; nil for
    /// every other canvas, whose device the run's environment already names.
    public static func device(for canvas: ShowcaseCanvas) -> TestDevice? {
        canvas.duoDisplay == nil ? nil : canvas.display.testDevice
    }

    /// The label the run's files are written under: ``label(for:)`` with the `--device` suffix
    /// (``TestDevice/label(base:)``) — `build/TestResults-<label>.xcresult`, and the attachments' export
    /// folder `build/<label>-attachments/`.
    public static func resultLabel(for canvas: ShowcaseCanvas) -> String {
        device(for: canvas)?.label(base: label(for: canvas)) ?? label(for: canvas)
    }

    /// The arguments `armador test` is parsed from for `canvas`, `route` being the `--xcodebuild` value.
    public static func testArguments(for canvas: ShowcaseCanvas, route: XcodebuildRoute) -> [String] {
        let device = device(for: canvas).map { ["--device", $0.rawValue] } ?? []
        return [
            canvas.platform.rawValue,
            scheme,
            "--label",
            label(for: canvas)
        ] + device + [
            "--xcodebuild=\(route.rawValue)",
            "-testPlan",
            testPlan,
            "-only-test-configuration",
            canvas.testPlanConfiguration,
            "-only-testing:\(flow)"
        ]
    }
}
