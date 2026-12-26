//
//  TestMatrixTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore
import Testing
@testable import ArmadorCore

@Suite("TestMatrix — the measured matrix and its inputs")
struct TestMatrixTests {
    private static let plans = [
        "Logic": #"{"testTargets": [{"target": {"name": "KitTests"}, "skippedTags": {"tags": [".live"]}}]}"#,
        "Contract": #"{"testTargets": [{"target": {"name": "KitTests"}, "selectedTags": {"tags": [".live"]}}]}"#,
        "Accessibility": #"{"testTargets": [{"target": {"name": "KitAccessibilityTests"}}]}"#
    ]

    private static let miseToml = """
    SIM_OS_VERSION = "{{ env.SIM_OS_VERSION | default(value='27.0') }}"
    SIM_DEVICE_TYPE_IOS = "{{ env.SIM_DEVICE_TYPE_IOS | default(value='iPhone 17 Pro') }}"
    SIM_DEVICE_TYPE_VISIONOS = "Apple Vision Pro"
    """

    private static let sources = [
        "Projects/Kit/Tests/KitTests.swift": """
        @Suite("Kit")
        struct KitTests {
            @Test func one() {}
            // Platform scope (R1): no such thing on visionOS.
            #if os(iOS) || os(macOS)
                @Test func flat() {}
            #endif
        }
        """,
        "Projects/Kit/Tests/KitLiveTests.swift": """
        @Suite("Live", .tags(.live))
        struct KitLiveTests {
            @Test func live() {}
        }
        """,
        "Projects/Kit/AccessibilityTests/KitAccessibilityTests.swift": """
        @Test func a11y() {}
        """
    ]

    /// Helpers shaped like `Tuist/ProjectDescriptionHelpers`: a default in `func target(name:…)`, unit
    /// destinations through a property, snapshot destinations inline, UI through a property, and the
    /// accessibility destinations through a property carrying `scope`'s comment.
    private static func manifests(accessibilityScope: String) -> [String: String] {
        [
            "Helpers/Module+Target.swift": """
            extension Module {
                func target(name: String,
                            destinations: Destinations = [.iPhone, .iPad],
                            deploymentTargets: DeploymentTargets = .iOS("26.0"),
                            product: Product) -> Target {
                    .target(name: name)
                }
            }
            """,
            "Helpers/Module+UnitTests.swift": """
            extension Module {
                public var unitTestDestinations: Destinations {
                    [.iPhone, .iPad, .mac, .appleVision]
                }

                var unitDeployment: DeploymentTargets {
                    .multiplatform(iOS: "26.0", macOS: "26.0", visionOS: "26.0")
                }

                var unitTestTargets: [Target] {
                    [target(name: unitTestsTargetName,
                            destinations: unitTestDestinations,
                            deploymentTargets: unitDeployment,
                            product: .unitTests)]
                }
            }
            """,
            "Helpers/Module+SnapshotTests.swift": """
            extension Module {
                var snapshotTestTargets: [Target] {
                    [target(name: snapshotTestsTargetName,
                            destinations: [.iPhone, .iPad, .mac, .appleVision],
                            deploymentTargets: .multiplatform(iOS: "26.0", macOS: "26.0", visionOS: "26.0"),
                            product: .unitTests)]
                }
            }
            """,
            "Helpers/Module+UITests.swift": """
            extension Module {
                var uiTestsTargets: [Target] {
                    [target(name: uiTestsTargetName,
                            destinations: unitTestDestinations,
                            deploymentTargets: unitDeployment,
                            product: .uiTests)]
                }
            }
            """,
            "Helpers/Module+AccessibilityTests.swift": """
            extension Module {
                \(accessibilityScope)
                var accessibilityTestDestinations: Destinations {
                    [.iPhone, .iPad]
                }

                var accessibilityTestTargets: [Target] {
                    [target(name: accessibilityTestsTargetName,
                            destinations: accessibilityTestDestinations,
                            product: .unitTests)]
                }
            }
            """
        ]
    }

    private static func matrix(accessibilityScope: String = "// Platform scope (R2): the framework is iOS-only.")
        -> TestMatrix {
        TestMatrix(sources: sources,
                   manifests: manifests(accessibilityScope: accessibilityScope),
                   plans: plans,
                   miseToml: miseToml,
                   referenceImages: [
                       "Projects/Kit/SnapshotTests/__Snapshots__/S/a-ios.png",
                       "Projects/Kit/AccessibilityTests/__Snapshots__/A/b.png"
                   ])
    }

    @Test("the manifests are read through properties, inline literals and the function's defaults")
    func manifestReading() throws {
        // Given: the helpers above.
        let files = Self.manifests(accessibilityScope: "// Platform scope (R2): the framework is iOS-only.")

        // When: each kind's declaration is read.
        let unit = try TestKindManifest(kind: .unit, files: files)
        let snapshot = try TestKindManifest(kind: .snapshot, files: files)
        let accessibility = try TestKindManifest(kind: .accessibility, files: files)

        // Then: the destinations and minimum OS follow the property, the inline literal, and — for the
        // accessibility deployment target the call leaves out — the default; the destinations' site is
        // the property declaring them, whose comment is read.
        #expect(unit.platforms == [.iOS, .macOS, .visionOS])
        #expect(unit.deploymentTargets == [.iOS: "26.0", .macOS: "26.0", .visionOS: "26.0"])
        #expect(unit.destinationsPath == "Helpers/Module+UnitTests.swift" && unit.destinationsLine == 2)
        #expect(snapshot.destinations == ["iPhone", "iPad", "mac", "appleVision"])
        #expect(accessibility.platforms == [.iOS])
        #expect(accessibility.deploymentTargets == [.iOS: "26.0"])
        #expect(accessibility.reading == .scope(PlatformScope(kind: .r2, why: "the framework is iOS-only.")))
    }

    @Test("rows partition the tests: a tag-selected test is its plan's, and runs follow guards, destinations and plans")
    func rowsAndRuns() {
        // Given/When: the matrix over the fixtures.
        let matrix = Self.matrix()

        // Then: nothing is wrong, the live test belongs to the Contract row, the flat test runs on two
        // platforms, and the accessibility test on iOS alone.
        #expect(matrix.problems.isEmpty, "\(matrix.problems)")
        let byName = Dictionary(uniqueKeysWithValues: matrix.tests.map { ($0.declaration.name, $0) })
        #expect(byName["live"]?.row == .taggedPlan("Contract"))
        #expect(byName["one"]?.row == .kind(.unit))
        #expect(byName["flat"]?.runsOn == [.iOS, .macOS])
        #expect(byName["a11y"]?.runsOn == [.iOS])
        #expect(matrix.pins?.osVersion == "27.0" && matrix.pins?.visionOSDeviceType == "Apple Vision Pro")
    }

    @Test("the document's tables count runs over declared, list scoped tests with their class, and file references")
    func documentTables() {
        // Given: the document over the fixtures.
        let document = TestMatrixDocument(matrix: Self.matrix())

        // When: its sections are rendered.
        let runs = document.runsTable
        let scoped = document.scopedTable
        let corpus = document.corpusTable

        // Then: the unit row ran 2 of 2 on iOS and 1 of 2 on visionOS; accessibility builds only for iOS;
        // the flat test and the accessibility target are rows with their classes; the references are filed.
        #expect(runs.contains("| Unit — `Logic` plan | 2 / 2 | 2 / 2 | 1 / 2 |"))
        #expect(runs.contains("| Accessibility — `Accessibility` plan | 1 / 1 | — | — |"))
        #expect(runs.contains("| Contract (`.live`) — `Contract` plan | 1 / 1 | 1 / 1 | 1 / 1 |"))
        #expect(scoped.contains("| Unit | Kit | `KitTests/flat` | ✓ | ✓ | — | R1 | no such thing on visionOS. |"))
        #expect(scoped.contains("| Accessibility | Kit | `KitAccessibilityTests` (1 test) | ✓ | — | — | R2 |"))
        #expect(corpus.contains("| Kit | 1 | 0 | 0 | 0 | 0 | 1 | 2 |"))
    }

    @Test("a suite scoped by its target and by its own guard is one row, ticking the target's platforms its guard keeps")
    func suiteScopedTwiceIsOneRow() {
        // Given: accessibility targets that build for iOS and macOS, and a suite whose own guard admits
        // iOS and visionOS — so it runs on iOS alone — beside one unguarded test.
        var manifests = Self.manifests(accessibilityScope: "// Platform scope (R2): the framework has no visionOS.")
        let accessibility = "Helpers/Module+AccessibilityTests.swift"
        manifests[accessibility] = manifests[accessibility]?.replacingOccurrences(of: "[.iPhone, .iPad]",
                                                                                  with: "[.iPhone, .iPad, .mac]")
        var sources = Self.sources
        sources["Projects/Kit/AccessibilityTests/KitTouchAccessibilityTests.swift"] = """
        // Platform scope (R1): touch input only.
        #if os(iOS) || os(visionOS)
            @Suite struct KitTouchAccessibilityTests {
                @Test func tap() {}
                @Test func swipe() {}
            }
        #endif
        """
        let matrix = TestMatrix(sources: sources,
                                manifests: manifests,
                                plans: Self.plans,
                                miseToml: Self.miseToml,
                                referenceImages: [])

        // When: the scoped-tests table is rendered.
        let scoped = TestMatrixDocument(matrix: matrix).scopedTable

        // Then: the target's row counts only the unguarded test, and the suite's own row ticks iOS
        // alone — not macOS, which its guard denies, nor visionOS, which its target never builds for.
        #expect(matrix.problems.isEmpty, "\(matrix.problems)")
        #expect(scoped.contains("| Accessibility | Kit | `KitAccessibilityTests` (1 test) | ✓ | ✓ | — | R2 |"))
        let suiteRow = "| Accessibility | Kit | `KitTouchAccessibilityTests` (2 tests) | ✓ | — | — | R1 | touch input only. |"
        #expect(scoped.contains(suiteRow))
        #expect(scoped.components(separatedBy: "KitTouchAccessibilityTests").count == 2)
    }

    @Test("a guard that narrows no further than its target adds no row of its own")
    func guardWithinTargetScopeIsNoRow() {
        // Given: the iOS-only accessibility targets, and a suite guarded to iOS and visionOS.
        var sources = Self.sources
        sources["Projects/Kit/AccessibilityTests/KitTouchAccessibilityTests.swift"] = """
        // Platform scope (R1): touch input only.
        #if os(iOS) || os(visionOS)
            @Suite struct KitTouchAccessibilityTests {
                @Test func tap() {}
            }
        #endif
        """
        let manifests = Self.manifests(accessibilityScope: "// Platform scope (R2): the framework is iOS-only.")
        let matrix = TestMatrix(sources: sources,
                                manifests: manifests,
                                plans: Self.plans,
                                miseToml: Self.miseToml,
                                referenceImages: [])

        // When: the scoped-tests table is rendered.
        let scoped = TestMatrixDocument(matrix: matrix).scopedTable

        // Then: the suite runs where its target does, so the target's row holds it and it has none.
        #expect(scoped.contains("| Accessibility | Kit | `KitAccessibilityTests` (2 tests) | ✓ | — | — | R2 |"))
        #expect(!scoped.contains("KitTouchAccessibilityTests"))
    }

    @Test("the OnRequest plan is a note of its own, never named as what runs the UI row")
    func onRequestPlanIsANote() {
        // Given: an app with one UI test, listed by the UITests plan and by the OnRequest plan.
        let plan = #"{"testTargets": [{"target": {"name": "KitUITests"}}]}"#
        let matrix = TestMatrix(sources: ["Projects/Kit/UITests/KitUITests.swift": "@Test func tap() {}"],
                                manifests: Self.manifests(accessibilityScope: "// Platform scope (R2): iOS-only."),
                                plans: ["UITests": plan, "OnRequest": plan],
                                miseToml: Self.miseToml,
                                referenceImages: [])

        // When: the two tables that name plans are rendered.
        let document = TestMatrixDocument(matrix: matrix)

        // Then: both name the lane's plan alone, and the runs section ends with the note.
        #expect(matrix.problems.isEmpty, "\(matrix.problems)")
        #expect(document.runsTable.contains("| UI — `UITests` plan | 1 / 1 | 1 / 1 | 1 / 1 |"))
        #expect(!document.targetsTable.contains("OnRequest"))
        #expect(document.runsTable.hasSuffix("""
        The `OnRequest` plan gates nothing: it runs `KitUITests` when someone asks for it, with a launch argument \
        some of their tests skip without. The sources do not say which, so the UI row counts those tests too.
        """))
        #expect(TestMatrixDocument(matrix: Self.matrix()).onRequestNote == nil)
    }

    @Test("a page that does not exist is named, with where to write it and every heading it needs")
    func missingPage() {
        // Given/When: the lines for the default page.
        let lines = TestMatrixDocument.missingPageLines(path: "documentation/reference/test-matrix.md")

        // Then: the place, the flag that moves it, the command, and the headings the sections are written under.
        #expect(lines.first == "✗ documentation/reference/test-matrix.md does not exist: test-matrix fills sections of a "
            + "page the app writes by hand first, and never creates it.")
        #expect(lines[1].contains("`--document`") && lines[1].contains("`armador test-matrix`"))
        #expect(lines.dropFirst(2).map { $0.trimmingCharacters(in: .whitespaces) }
            == TestMatrixDocument(matrix: Self.matrix()).sections.map(\.heading))
    }

    @Test("the banner names armador's own command and the runs note cites nothing the page lacks")
    func bannerAndRunsNote() {
        // Given/When: the generated text.
        let runs = TestMatrixDocument(matrix: Self.matrix()).runsTable

        // Then: the command always exists, and no section number dangles.
        #expect(TestMatrixDocument.command == "armador test-matrix")
        #expect(!runs.contains("§"))
        #expect(runs.contains("is the app's CI configuration's to say, not this table's."))
    }

    @Test("a kind whose destinations leave a platform out must state its scope at the declaration")
    func targetScopeRequired() {
        // Given/When: the matrix with the accessibility destinations' scope comment removed.
        let matrix = Self.matrix(accessibilityScope: "// Just a note.")

        // Then: the problem names the helper and the declaration's line.
        let expected = TestMatrixProblem.missingTargetScope(
            path: "Helpers/Module+AccessibilityTests.swift",
            line: 3,
            kind: "Accessibility"
        )
        #expect(matrix.problems == [expected])
    }

    @Test("reference images are filed by trailing slug, case-sensitively", arguments: [
        ("chrome-ios.png", ReferenceImageCorpus.Slot.iOSComponent),
        ("searchBarButtonVisionOSGlass-scheme.visionOS-light-macos.png", .macOS),
        ("card-visionos.png", .visionOSComponent),
        ("loaded.visionOS-main.png", .visionOSWindow),
        ("panel-dark.visionOS.png", .visionOSWindow),
        ("loadedState-_.light.png", .iOSDevice)
    ])
    func referenceSlots(name: String, slot: ReferenceImageCorpus.Slot) {
        // Given: a reference file name. When: it is filed. Then: it lands in its platform's slot.
        #expect(ReferenceImageCorpus.slot(ofName: name) == slot, "\(name)")
    }
}
