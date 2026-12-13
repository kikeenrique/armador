//
//  SchemeFileFixtures.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation

/// Hand-written `.xcscheme` documents in the shape Tuist generates, for the scheme-reading suites:
/// one per kind of scheme a project with no declared scheme gets.
enum SchemeFileFixtures {
    /// The app target's own scheme: it builds and archives the app, runs it, and tests nothing.
    static let app = scheme(entries: [entry("ExampleApp")], runnable: "ExampleApp")

    /// The scheme named `Example`, after no target: the tests of `ExampleApp` grouped by name.
    static let tests = scheme(entries: [
        entry("ExampleKitTests", archiving: false),
        entry("ExampleUITests", archiving: false)
    ],
    testables: [
        testable("ExampleKitTests"),
        testable("ExampleKitSnapshotTests"),
        testable("ExampleUITests"),
        testable("ExampleSkippedTests", skipped: true)
    ],
    testPlans: ["Plans/Unit.xctestplan"])

    /// The framework's own scheme: it builds the framework and tests nothing.
    static let kit = scheme(entries: [entry("ExampleKit")])

    /// The watch app's own scheme.
    static let watch = scheme(entries: [entry("ExampleWatch")])

    /// The workspace scheme over every target.
    static let workspace = scheme(entries: ["ExampleApp", "ExampleKit", "ExampleWatch"].map { entry($0) },
                                  testables: [
                                      testable("ExampleKitTests"),
                                      testable("ExampleKitSnapshotTests"),
                                      testable("ExampleUITests")
                                  ])

    /// The project's schemes as `armador generate` reads them, the project at the root.
    static var projectSchemes: [GatheredScheme] {
        [("Example", tests), ("ExampleApp", app), ("ExampleKit", kit), ("ExampleWatch", watch)].compactMap { name, data in
            XcodeSchemeFile.parse(data).map { GatheredScheme(name: name, file: $0, containerDirectory: "") }
        }
    }

    /// One build action entry.
    static func entry(_ target: String, archiving: Bool = true) -> String {
        """
              <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES"
                 buildForArchiving = "\(archiving ? "YES" : "NO")" buildForAnalyzing = "YES">
                 <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "1"
                    BuildableName = "\(target)" BlueprintName = "\(target)"
                    ReferencedContainer = "container:Example.xcodeproj">
                 </BuildableReference>
              </BuildActionEntry>
        """
    }

    /// One testable.
    static func testable(_ target: String, skipped: Bool = false) -> String {
        """
              <TestableReference skipped = "\(skipped ? "YES" : "NO")" parallelizable = "YES">
                 <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "2"
                    BuildableName = "\(target).xctest" BlueprintName = "\(target)"
                    ReferencedContainer = "container:Example.xcodeproj">
                 </BuildableReference>
              </TestableReference>
        """
    }

    /// A whole scheme document; `runnable` adds a launch action naming that target, which is neither
    /// built nor tested by the scheme's count.
    static func scheme(entries: [String],
                       testables: [String] = [],
                       testPlans: [String] = [],
                       runnable: String? = nil) -> Data {
        let plans = testPlans.isEmpty ? "" : """
              <TestPlans>
        \(testPlans.map { "         <TestPlanReference reference = \"container:\($0)\" default = \"YES\"/>" }
            .joined(separator: "\n"))
              </TestPlans>
        """
        let launch = runnable.map { name in
            """
               <LaunchAction buildConfiguration = "Debug">
                  <BuildableProductRunnable runnableDebuggingMode = "0">
                     <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "3"
                        BuildableName = "\(name).app" BlueprintName = "\(name)"
                        ReferencedContainer = "container:Example.xcodeproj">
                     </BuildableReference>
                  </BuildableProductRunnable>
               </LaunchAction>
            """
        } ?? ""
        let text = """
        <?xml version="1.0" encoding="UTF-8"?>
        <Scheme LastUpgradeVersion = "1010" version = "1.3">
           <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
              <BuildActionEntries>
        \(entries.joined(separator: "\n"))
              </BuildActionEntries>
           </BuildAction>
           <TestAction buildConfiguration = "Debug" shouldUseLaunchSchemeArgsEnv = "YES">
        \(plans)
              <Testables>
        \(testables.joined(separator: "\n"))
              </Testables>
           </TestAction>
        \(launch)
           <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES">
           </ArchiveAction>
        </Scheme>
        """
        return Data(text.utf8)
    }

    /// The workspace's scheme as `armador generate` reads it.
    static func workspaceSchemes(named name: String) -> [GatheredScheme] {
        XcodeSchemeFile.parse(workspace).map { [GatheredScheme(name: name + "-Workspace", file: $0, containerDirectory: "")] }
            ?? []
    }
}
