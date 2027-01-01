//
//  MacUITestPreflightOtherRunnersTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("MacUITestPreflight — another checkout's UI-test runners")
struct MacUITestPreflightOtherRunnersTests {
    private let root = "/work/exampleapp"
    private let products = "/home/DerivedData/ExampleApp-aaa/Build/Products/"
    private let otherProducts = "/home/DerivedData/OtherApp-bbb/Build/Products/"

    private func runner(_ name: String, in folder: String, pid: Int32) -> ProcessTableEntry {
        ProcessTableEntry(pid: pid, parentPID: 1, command: folder + "Debug/\(name).app/Contents/MacOS/\(name)")
    }

    private func plan(_ table: [ProcessTableEntry]) -> LeftoverTestProcessPlan {
        LeftoverTestProcessPlan(table: table,
                                workspacePath: root + "/ExampleApp.xcworkspace",
                                buildDirectory: root + "/build",
                                productsDirectories: [products],
                                ownPID: 600)
    }

    @Test("a runner of another checkout stops the run, named by name and pid, and is not called left over")
    func otherCheckoutRunnerStops() throws {
        // Given: a UI-test runner from another checkout's build products, alive.
        let table = [runner("OtherAppUITests-Runner", in: otherProducts, pid: 901)]

        // When: the preflight looks for runners that are not this checkout's.
        let others = MacUITestPreflight.otherRunners(in: table, besides: MacUITestPreflight.leftoverRunners(in: plan(table)))
        let verdict = try #require(MacUITestPreflight.otherRunnersVerdict(for: others))

        // Then: the run stops and says whose run it is, why two cannot go at once and what to do.
        #expect(!verdict.proceeds)
        #expect(verdict.line == "preflight: a macOS UI-test run of another checkout is under way — "
            + "OtherAppUITests-Runner (pid 901). Two macOS UI runs at once fail each other's tests, since both "
            + "drive the one pointer and front window; wait for it to end, or end it if its run is over, "
            + "then run again. Nothing was built or run")
    }

    @Test("this checkout's own left-over runner is not counted as another checkout's")
    func ownRunnerIsNotAnothers() {
        // Given: a runner left by this checkout and one of another checkout.
        let table = [
            runner("ExampleAppUITests-Runner", in: products, pid: 4321),
            runner("OtherAppUITests-Runner", in: otherProducts, pid: 901)
        ]

        // When: the preflight separates them.
        let own = MacUITestPreflight.leftoverRunners(in: plan(table))
        let others = MacUITestPreflight.otherRunners(in: table, besides: own)

        // Then: each is found once, under its own stop.
        #expect(own.map(\.entry.pid) == [4321])
        #expect(others.map(\.pid) == [901])
    }

    @Test("a process that is no macOS UI-test runner stops nothing")
    func othersThatAreNotRunners() {
        // Given: another checkout's app, its xcodebuild and a simulator's runner, which has no Contents/MacOS.
        let table = [
            ProcessTableEntry(pid: 10, parentPID: 1, command: otherProducts + "Debug/OtherApp.app/Contents/MacOS/OtherApp"),
            ProcessTableEntry(pid: 11, parentPID: 1, command: "xcodebuild test -workspace /work/other/OtherApp.xcworkspace"),
            ProcessTableEntry(pid: 12, parentPID: 1, command: "/sim/OtherAppUITests-Runner.app/OtherAppUITests-Runner")
        ]

        // When / Then: none is a runner of another checkout, and there is no stop.
        let others = MacUITestPreflight.otherRunners(in: table, besides: [])
        #expect(others.isEmpty)
        #expect(MacUITestPreflight.otherRunnersVerdict(for: others) == nil)
    }

    @Test("past three runners of other checkouts the line counts the rest")
    func boundedList() throws {
        // Given: four runners of other checkouts.
        let table = (1 ... 4).map { runner("Suite\($0)UITests-Runner", in: otherProducts, pid: Int32(1000 + $0)) }

        // When: the preflight reads them.
        let verdict = try #require(MacUITestPreflight.otherRunnersVerdict(for: MacUITestPreflight.otherRunners(in: table,
                                                                                                               besides: [])))

        // Then: three are named and one counted.
        #expect(verdict.line.contains("Suite3UITests-Runner (pid 1003), and 1 more. "))
        #expect(verdict.line.hasPrefix("preflight: macOS UI-test runs of other checkouts are under way — "))
    }
}
