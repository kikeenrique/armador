//
//  MacUITestPreflightLeftoverRunnersTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("MacUITestPreflight — left-over UI-test runners")
struct MacUITestPreflightLeftoverRunnersTests {
    private let root = "/work/exampleapp"
    private let products = "/home/DerivedData/ExampleApp-aaa/Build/Products/"

    private var workspace: String {
        root + "/ExampleApp.xcworkspace"
    }

    /// A UI-test runner's main executable, relative to its configuration folder.
    private let runnerBundle = "ExampleAppUITests-Runner.app/Contents/MacOS/ExampleAppUITests-Runner"

    private var runnerPath: String {
        products + "Debug/" + runnerBundle
    }

    /// The run's own lineage: launchd → shell in the checkout → mise → task script → armador (pid 600).
    private var lineage: [ProcessTableEntry] {
        [
            ProcessTableEntry(pid: 1, parentPID: 0, command: "/sbin/launchd"),
            ProcessTableEntry(pid: 300, parentPID: 1, command: "-zsh"),
            ProcessTableEntry(pid: 400, parentPID: 300, command: "mise run test macos -testPlan UITests"),
            ProcessTableEntry(pid: 500, parentPID: 400, command: "/bin/zsh \(root)/mise/tasks/test macos"),
            ProcessTableEntry(pid: 600, parentPID: 500, command: "\(root)/.build/debug/armador test macos -testPlan UITests")
        ]
    }

    private func runners(_ extra: [ProcessTableEntry], ownPID: Int32 = 600) -> [LeftoverTestProcess] {
        let plan = LeftoverTestProcessPlan(table: lineage + extra,
                                           workspacePath: workspace,
                                           buildDirectory: root + "/build",
                                           productsDirectories: [products],
                                           ownPID: ownPID)
        return MacUITestPreflight.leftoverRunners(in: plan)
    }

    @Test("a runner an earlier run left in the build products stops the run, named by name and pid")
    func leftoverRunnerStops() throws {
        // Given: an earlier run's UI-test runner, still alive, beside the run's own lineage.
        let found = runners([ProcessTableEntry(pid: 4321, parentPID: 1, command: runnerPath)])

        // When: the preflight reads it.
        let verdict = try #require(MacUITestPreflight.leftoverVerdict(for: found))

        // Then: the run stops, naming the runner and the command that ends it.
        #expect(!verdict.proceeds)
        #expect(verdict.line.contains("ExampleAppUITests-Runner (pid 4321)"))
        #expect(verdict.line.contains("run armador test-cleanup, then run again"))
        #expect(verdict.line.hasSuffix("Nothing was built or run"))
    }

    @Test("the run's own lineage alone is no left-over: no stop")
    func ownLineageIsNotLeftover() {
        // Given: nothing but the run's own parents, which name the checkout.
        let found = runners([])

        // When/Then: no runner, no verdict.
        #expect(found.isEmpty)
        #expect(MacUITestPreflight.leftoverVerdict(for: found) == nil)
    }

    @Test("a runner in the run's own lineage is spared")
    func runnerAncestorIsSpared() {
        // Given: a runner that is an ancestor of the process doing the check.
        let runner = ProcessTableEntry(pid: 700, parentPID: 1, command: runnerPath)
        let child = ProcessTableEntry(pid: 701, parentPID: 700, command: "\(root)/.build/debug/armador test macos")

        // When: the check runs as that child.
        let found = runners([runner, child], ownPID: 701)

        // Then: the plan's lineage rule keeps it out.
        #expect(found.isEmpty)
    }

    @Test("a live xcodebuild, the app, a helper app and an app extension of this checkout do not stop the run")
    func otherSelectedProcessesDoNotStop() {
        // Given: what test-cleanup would end but a UI run must not stop on: another platform's live
        // xcodebuild, the app opened from the products, a login-item helper and a widget extension.
        let app = products + "Debug/ExampleApp.app/Contents"
        let xcodebuild = "/usr/bin/xcodebuild test -workspace \(workspace) -scheme ExampleApp-Tests"
        let found = runners([
            ProcessTableEntry(pid: 800, parentPID: 1, command: xcodebuild),
            ProcessTableEntry(pid: 801, parentPID: 1, command: app + "/MacOS/ExampleApp"),
            ProcessTableEntry(pid: 802, parentPID: 1, command: app + "/Library/LoginItems/Helper.app/Contents/MacOS/Helper"),
            ProcessTableEntry(pid: 803, parentPID: 1, command: app + "/PlugIns/Widget.appex/Contents/MacOS/Widget")
        ])

        // When/Then: none is a runner.
        #expect(found.isEmpty)
    }

    @Test("a runner from a test-products bundle in build/ stops the run")
    func runnerFromTestProductsStops() {
        // Given: a test-without-building run's runner, left in the checkout's build/.
        let command = root + "/build/ExampleApp.xctestproducts/Tests/0/Debug/" + runnerBundle

        // When: the plan selects from it.
        let found = runners([ProcessTableEntry(pid: 900, parentPID: 1, command: command)])

        // Then: it is a left-over runner.
        #expect(found.map(\.entry.pid) == [900])
    }

    @Test("another checkout's runner is not one this checkout left over")
    func otherCheckoutRunnerIgnored() {
        // Given: a runner from another checkout's DerivedData folder.
        let command = "/home/DerivedData/ExampleApp-bbb/Build/Products/Debug/" + runnerBundle

        // When/Then: the plan does not select it.
        #expect(runners([ProcessTableEntry(pid: 901, parentPID: 1, command: command)]).isEmpty)
    }

    @Test("a runner path with a space and arguments is still read as a runner")
    func runnerExecutableShapes() {
        // Given/When/Then: the executable is read from the command line, not its first word.
        #expect(MacUITestPreflight.isRunnerExecutable("/a b/Debug/X-Runner.app/Contents/MacOS/X-Runner -NSTreat YES"))
        #expect(!MacUITestPreflight.isRunnerExecutable("/a/Debug/X-Runner.app/Contents/MacOS/"))
        #expect(!MacUITestPreflight.isRunnerExecutable("/a/Debug/X-Runner.app/Contents/MacOS/Sub/Tool"))
        #expect(!MacUITestPreflight.isRunnerExecutable("/a/Debug/X.app/Contents/MacOS/X"))
    }

    @Test("past three runners the line counts the rest")
    func boundedList() throws {
        // Given: five left-over runners.
        let entries = (1 ... 5).map { index in
            let runner = "Suite\(index)UITests-Runner"
            return ProcessTableEntry(pid: Int32(1000 + index),
                                     parentPID: 1,
                                     command: products + "Debug/\(runner).app/Contents/MacOS/\(runner)")
        }

        // When: the preflight reads them.
        let verdict = try #require(MacUITestPreflight.leftoverVerdict(for: runners(entries)))

        // Then: three are named, the other two counted.
        #expect(verdict.line.contains("Suite3UITests-Runner (pid 1003), and 2 more"))
        #expect(!verdict.line.contains("Suite4UITests-Runner"))
        #expect(verdict.line.contains("UI-test runners of an earlier run are still running"))
    }
}
