//
//  LeftoverTestProcessPlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("LeftoverTestProcessPlan — what test-cleanup ends")
struct LeftoverTestProcessPlanTests {
    private let root = "/runner/_work/exampleapp/exampleapp"
    private var workspace: String {
        root + "/ExampleApp.xcworkspace"
    }

    private let products = "/home/DerivedData/ExampleApp-aaa/Build/Products/"

    private var buildDirectory: String {
        root + "/build"
    }

    /// The cleanup's own lineage: launchd → runner → step shell (whose script names the checkout) →
    /// mise → task script → armador (pid 600).
    private var lineage: [ProcessTableEntry] {
        [
            ProcessTableEntry(pid: 1, parentPID: 0, command: "/sbin/launchd"),
            ProcessTableEntry(pid: 100, parentPID: 1, command: "/runner/bin/Runner.Worker spawnclient 1 2"),
            ProcessTableEntry(pid: 300, parentPID: 100, command: "/bin/bash -e \(root)/../_temp/step.sh"),
            ProcessTableEntry(pid: 400, parentPID: 300, command: "mise run test-cleanup"),
            ProcessTableEntry(pid: 500, parentPID: 400, command: "/bin/zsh \(root)/mise/tasks/test-cleanup"),
            ProcessTableEntry(
                pid: 600,
                parentPID: 500,
                command: "\(root)/Projects/tools/Armador/.build/release/armador test-cleanup"
            )
        ]
    }

    private func plan(_ extra: [ProcessTableEntry]) -> LeftoverTestProcessPlan {
        LeftoverTestProcessPlan(table: lineage + extra,
                                workspacePath: workspace,
                                buildDirectory: buildDirectory,
                                productsDirectories: [products],
                                ownPID: 600)
    }

    @Test("an xcodebuild, a tuist and an xcrun naming this workspace are selected for that reason")
    func workspaceTools() {
        // Given: the three launchers of a via-tuist test line, each naming this checkout's workspace.
        let tools = [
            ProcessTableEntry(
                pid: 700,
                parentPID: 1,
                command: "/opt/mise/tuist xcodebuild test -workspace \(workspace) -scheme ExampleApp-Tests"
            ),
            ProcessTableEntry(pid: 701, parentPID: 700, command: "/usr/bin/xcrun xcodebuild test -workspace \(workspace)"),
            ProcessTableEntry(
                pid: 702,
                parentPID: 701,
                command: "/Xcode.app/Contents/Developer/usr/bin/xcodebuild test -workspace \(workspace)"
            )
        ]
        // When: the plan selects from the table.
        let selected = plan(tools).selected
        // Then: all three are selected, in table order, as naming the workspace.
        #expect(selected.map(\.entry.pid) == [700, 701, 702])
        #expect(selected.allSatisfy { $0.reason == .namesWorkspace })
    }

    @Test("the app and the UI-test runner under this checkout's build products are selected")
    func builtProducts() {
        // Given: the macOS app and the UI-test runner, launched by the test service from the products.
        let launched = [
            ProcessTableEntry(
                pid: 800,
                parentPID: 1,
                command: "\(products)Debug/ExampleApp.app/Contents/MacOS/ExampleApp -AppleLanguages (en)"
            ),
            ProcessTableEntry(
                pid: 801,
                parentPID: 1,
                command: "\(products)Debug/ApplicationUITests-Runner.app/Contents/MacOS/ApplicationUITests-Runner"
            )
        ]
        // When: the plan selects from the table.
        let selected = plan(launched).selected
        // Then: both are selected as built products, and the summary names the executable.
        #expect(selected.map(\.entry.pid) == [800, 801])
        #expect(selected.allSatisfy { $0.reason == .builtProduct })
        #expect(selected.first?.summary == "800 ExampleApp — runs from this checkout's build products")
    }

    @Test("an xcodebuild for another checkout's workspace is NOT selected")
    func otherWorkspace() {
        // Given: an xcodebuild of a sibling checkout, whose path starts with this checkout's root.
        let other = ProcessTableEntry(
            pid: 900,
            parentPID: 1,
            command: "xcodebuild test -workspace \(root)-other/ExampleApp.xcworkspace"
        )
        // When/Then: nothing is selected.
        #expect(plan([other]).selected.isEmpty)
    }

    @Test("a process under another checkout's DerivedData folder is NOT selected")
    func otherDerivedData() {
        // Given: the app of another checkout, built into a different DerivedData folder.
        let other = ProcessTableEntry(
            pid: 901,
            parentPID: 1,
            command: "/home/DerivedData/ExampleApp-bbb/Build/Products/Debug/ExampleApp.app/Contents/MacOS/ExampleApp"
        )
        // When/Then: nothing is selected.
        #expect(plan([other]).selected.isEmpty)
    }

    @Test("the cleanup's own ancestors are spared even when their command line names the workspace")
    func ancestorsSpared() {
        // Given: a parent xcrun that names the workspace and launched the cleanup itself.
        let table = [
            ProcessTableEntry(pid: 10, parentPID: 1, command: "xcrun xcodebuild -workspace \(workspace)"),
            ProcessTableEntry(pid: 11, parentPID: 10, command: "\(products)Debug/armador test-cleanup")
        ]
        // When: the plan selects for the cleanup running as pid 11.
        let selected = LeftoverTestProcessPlan(
            table: table,
            workspacePath: workspace,
            buildDirectory: buildDirectory,
            productsDirectories: [products],
            ownPID: 11
        ).selected
        // Then: neither the cleanup nor its parent is selected.
        #expect(selected.isEmpty)
    }

    @Test("a test-without-building run, which names no workspace, is selected by its build-directory paths")
    func withoutBuildingRun() {
        // Given: a via-tuist test-without-building line naming only the products and result bundles in
        // this checkout's build/, the app it launched from that products bundle, and another checkout's run.
        let bundle = "\(buildDirectory)/ios-test-products/iOS.xctestproducts"
        let table = [
            ProcessTableEntry(
                pid: 800,
                parentPID: 1,
                command: "/opt/mise/tuist xcodebuild test-without-building -testProductsPath \(bundle)"
            ),
            ProcessTableEntry(
                pid: 801,
                parentPID: 800,
                command: "/Xcode.app/Contents/Developer/usr/bin/xcodebuild test-without-building "
                    + "-testProductsPath \(bundle) -resultBundlePath \(buildDirectory)/TestResults-Snapshot.xcresult"
            ),
            ProcessTableEntry(
                pid: 802,
                parentPID: 1,
                command: "\(bundle)/Binaries/0/Debug/ExampleApp.app/Contents/MacOS/ExampleApp"
            ),
            ProcessTableEntry(
                pid: 803,
                parentPID: 1,
                command: "xcodebuild test-without-building -testProductsPath \(root)-other/build/iOS.xctestproducts"
            )
        ]

        // When: the plan selects.
        let selected = plan(table).selected

        // Then: this checkout's two tools and its app are selected, each for its reason; the other checkout's is not.
        #expect(selected.map(\.entry.pid) == [800, 801, 802])
        #expect(selected.map(\.reason) == [.namesBuildDirectory, .namesBuildDirectory, .builtProduct])
    }

    @Test("every part of a test-parts group that outlived its step is selected, each by its build-directory paths")
    func partsRuns() {
        // Given: three parts run at once out of one bundle (iPhone, iPad, the Duo's cover), each a
        // tuist → xcodebuild pair with its own result bundle, plus one UI-test runner launched from it.
        let bundle = "\(buildDirectory)/ios-test-products/iOS.xctestproducts"
        let labels = ["UITests-iOS", "UITests-iOS-iPad", "UITests-iOS-DuoCover"]
        var table: [ProcessTableEntry] = []
        for (index, label) in labels.enumerated() {
            let pid = Int32(900 + index * 10)
            table.append(ProcessTableEntry(
                pid: pid,
                parentPID: 1,
                command: "/opt/mise/tuist xcodebuild test-without-building -testProductsPath \(bundle)"
            ))
            table.append(ProcessTableEntry(
                pid: pid + 1,
                parentPID: pid,
                command: "/Xcode.app/Contents/Developer/usr/bin/xcodebuild test-without-building -testProductsPath "
                    + "\(bundle) -resultBundlePath \(buildDirectory)/TestResults-\(label).xcresult"
            ))
        }
        table.append(ProcessTableEntry(
            pid: 950,
            parentPID: 1,
            command: "\(bundle)/Binaries/0/Debug/ApplicationUITests-Runner.app/ApplicationUITests-Runner"
        ))

        // When: the plan selects.
        let selected = plan(table).selected

        // Then: all three parts' tools and the runner are selected, none left behind.
        #expect(selected.map(\.entry.pid) == [900, 901, 910, 911, 920, 921, 950])
    }

    @Test("a program that only mentions the workspace is not a test tool")
    func otherProgramsIgnored() {
        // Given: an editor and a grep naming the workspace path.
        let others = [
            ProcessTableEntry(pid: 950, parentPID: 1, command: "vim \(workspace)/contents.xcworkspacedata"),
            ProcessTableEntry(pid: 951, parentPID: 1, command: "grep -r xcodebuild \(workspace)")
        ]
        // When/Then: nothing is selected.
        #expect(plan(others).selected.isEmpty)
    }

    @Test("with no products directory only the argument rule applies")
    func noProducts() {
        // Given: an app under some products folder and an xcodebuild naming the workspace.
        let table = [
            ProcessTableEntry(pid: 20, parentPID: 1, command: "\(products)Debug/ExampleApp.app/Contents/MacOS/ExampleApp"),
            ProcessTableEntry(pid: 21, parentPID: 1, command: "xcodebuild -workspace \(workspace)")
        ]
        // When: the plan has no DerivedData folder for this workspace.
        let selected = LeftoverTestProcessPlan(
            table: table,
            workspacePath: workspace,
            buildDirectory: buildDirectory,
            productsDirectories: [],
            ownPID: 999
        ).selected
        // Then: only the xcodebuild is selected.
        #expect(selected.map(\.entry.pid) == [21])
    }

    @Test("an argument matches only as a whole path", arguments: [
        ("xcodebuild -workspace /w/x/ExampleApp.xcworkspace -scheme S", true),
        ("xcodebuild -workspace=/w/x/ExampleApp.xcworkspace", true),
        ("xcodebuild -workspace /w/x/ExampleApp.xcworkspace", true),
        ("xcodebuild -workspace /w/x/ExampleApp.xcworkspace/contents.xcworkspacedata", true),
        ("xcodebuild -workspace /w/x-other/ExampleApp.xcworkspace", false),
        ("xcodebuild -workspace /z/w/x/ExampleApp.xcworkspace", false),
        ("xcodebuild -workspace /w/x/ExampleApp.xcworkspace.bak", false),
        ("xcodebuild -workspace /z/w/x/ExampleApp.xcworkspace /w/x/ExampleApp.xcworkspace", true)
    ])
    func wholeArgument(command: String, expected: Bool) {
        // Given/When: whether the command carries the workspace path as a whole argument.
        let named = LeftoverTestProcessPlan.namesArgument("/w/x/ExampleApp.xcworkspace", in: command)
        // Then: only a bounded occurrence counts.
        #expect(named == expected, "\(command)")
    }

    @Test("the lineage walks parents to the root and stops at a loop")
    func lineageWalk() {
        // Given: a chain 3 → 2 → 1 → 0 and a two-process loop 8 ↔ 9.
        let table = [
            ProcessTableEntry(pid: 1, parentPID: 0, command: "launchd"),
            ProcessTableEntry(pid: 2, parentPID: 1, command: "a"),
            ProcessTableEntry(pid: 3, parentPID: 2, command: "b"),
            ProcessTableEntry(pid: 8, parentPID: 9, command: "c"),
            ProcessTableEntry(pid: 9, parentPID: 8, command: "d")
        ]
        // When/Then: the chain is walked to pid 1, and the loop terminates.
        #expect(LeftoverTestProcessPlan.lineage(of: 3, in: table) == [1, 2, 3])
        #expect(LeftoverTestProcessPlan.lineage(of: 8, in: table) == [8, 9])
    }

    @Test("a survivor is the same pid running the same command; a reused pid is not one")
    func survivorsMatchCommand() {
        // Given: two ended processes; one is still listed, the other's pid now runs another program.
        let app = LeftoverTestProcess(entry: ProcessTableEntry(pid: 30, parentPID: 1, command: "\(products)A"),
                                      reason: .builtProduct)
        let tool = LeftoverTestProcess(
            entry: ProcessTableEntry(pid: 31, parentPID: 1, command: "xcodebuild -workspace \(workspace)"),
            reason: .namesWorkspace
        )
        let table = [
            ProcessTableEntry(pid: 30, parentPID: 1, command: "\(products)A"),
            ProcessTableEntry(pid: 31, parentPID: 1, command: "/bin/sleep 5")
        ]
        // When: the survivors are taken from the new listing.
        let survivors = LeftoverTestProcessPlan.survivors(of: [app, tool], in: table)
        // Then: only the app survives.
        #expect(survivors == [app])
    }
}
