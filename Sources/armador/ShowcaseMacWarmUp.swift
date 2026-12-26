//
//  ShowcaseMacWarmUp.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore
#if canImport(AppKit)
    import AppKit
#endif

/// Launches the freshly built Mac app once before the Showcase flow runs, then quits it.
///
/// The first activation of a newly built Mac app can fail under XCUITest — "Failed to activate
/// application … (current state: Running Background)" — while every later launch in the same run
/// activates; the warm-up spends that first activation outside the flow. The build is the workspace's
/// own, the one `armador run macos` makes and the flow's test build then finds up to date.
enum ShowcaseMacWarmUp {
    /// How long the app is left up, so it finishes launching and comes to the front before it is quit.
    private static let settleSeconds = 5

    /// Builds the app, opens it as `armador run macos` does, waits, and quits it. A failed open is
    /// logged, not thrown: the flow's own launch still decides the run.
    static func perform(route: XcodebuildRoute,
                        environment: [String: String],
                        developerDirectory: DeveloperDirectory) async throws {
        let flow = try await AppRunFlow.make(platform: .macOS,
                                             scheme: ReleaseConfig.scheme,
                                             layout: ReleaseLayout.fromEnvironment(),
                                             environment: environment,
                                             developerDirectory: developerDirectory)
        try await flow.build(route: route)
        let app = try await flow.appURL()
        let bundleIDs = try FactsAccess.facts()
            .apps(ofScheme: ReleaseConfig.scheme, platform: .macOS)
            .compactMap(\.bundleId)
        do {
            try await Shell.run("open", [app.path])
        } catch {
            ArmadorLog.diagnostics.warning("⚠︎ warm-up: could not open \(app.path): \(error)")
            return
        }
        try await Task.sleep(for: .seconds(settleSeconds))
        let quit = await MainActor.run { quitRunningInstances(of: bundleIDs) }
        ArmadorLog.output.info("✓ warm-up: \(ReleaseConfig.scheme) launched and quit (\(quit) instance(s))")
        // The quit is asynchronous; the flow's launch must not meet the instance still closing.
        try await Task.sleep(for: .seconds(2))
    }

    /// Asks every running instance of the apps `bundleIDs` names to quit and returns how many were asked.
    @MainActor
    private static func quitRunningInstances(of bundleIDs: [String]) -> Int {
        #if canImport(AppKit)
            let running = bundleIDs.flatMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0) }
            for instance in running {
                instance.terminate()
            }
            return running.count
        #else
            return 0
        #endif
    }
}
