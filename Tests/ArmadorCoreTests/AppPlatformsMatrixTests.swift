//
//  AppPlatformsMatrixTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore
import Testing
@testable import ArmadorCore

@Suite("AppPlatforms — the test matrix, the pins and the runtimes of an app on fewer platforms")
struct AppPlatformsMatrixTests {
    private static let twoPlatforms: [Platform] = [.iOS, .macOS]

    private static let plans = [
        "Logic": #"{"testTargets": [{"target": {"name": "KitTests"}}]}"#
    ]

    /// `mise.toml` with no visionOS device type, as an app without visionOS writes it.
    private static let miseToml = """
    SIM_OS_VERSION = "27.0"
    SIM_DEVICE_TYPE_IOS = "iPhone 17 Pro"
    """

    private static let sources = [
        "Projects/Kit/Tests/KitTests.swift": """
        @Suite("Kit")
        struct KitTests {
            @Test func one() {}
            #if os(iOS) || os(macOS)
                @Test func both() {}
            #endif
            #if os(iOS)
                @Test func phone() {}
            #endif
        }
        """
    ]

    /// One reference of each slot but tvOS's, in one module.
    private static let references = ["a-ios", "b", "c-macos", "d-visionos", "e-visionOS"].map {
        "Projects/Kit/SnapshotTests/__Snapshots__/S/\($0).png"
    } + ["Projects/Kit/AccessibilityTests/__Snapshots__/A/f.png"]

    /// Every kind's destinations are `unit` (no scope comment above any of them).
    private static func manifests(unit: String) -> [String: String] {
        var files: [String: String] = [:]
        for (file, name) in [
            ("Unit", "unitTestsTargetName"),
            ("Snapshot", "snapshotTestsTargetName"),
            ("UI", "uiTestsTargetName"),
            ("Accessibility", "accessibilityTestsTargetName")
        ] {
            files["Helpers/Module+\(file)Tests.swift"] = """
            extension Module {
                var targets: [Target] {
                    [target(name: \(name),
                            destinations: \(unit),
                            deploymentTargets: .multiplatform(iOS: "26.0", macOS: "26.0"),
                            product: .unitTests)]
                }
            }
            """
        }
        return files
    }

    private static func matrix(platforms: [Platform],
                               unit: String = "[.iPhone, .iPad, .mac]",
                               miseToml: String = miseToml,
                               referenceImages: [String] = []) -> TestMatrix {
        TestMatrix(sources: sources,
                   manifests: manifests(unit: unit),
                   plans: plans,
                   miseToml: miseToml,
                   referenceImages: referenceImages,
                   modulesDirectory: "Projects",
                   platforms: platforms)
    }

    @Test("an app on iOS and macOS needs no scope comment for the visionOS it does not ship on")
    func baselineIsTheAppsPlatforms() {
        // Given: destinations and a guard that cover iOS and macOS, with no scope comment, and no
        // visionOS device type pinned
        // When: the matrix is measured for an app on iOS and macOS
        let matrix = Self.matrix(platforms: Self.twoPlatforms)

        // Then: only the iOS-only guard, which leaves out macOS, needs a scope comment
        #expect(matrix.problems == [
            .missingScope(path: "Projects/Kit/Tests/KitTests.swift", line: 7, condition: "os(iOS)")
        ])
        let byName = Dictionary(uniqueKeysWithValues: matrix.tests.map { ($0.declaration.name, $0) })
        #expect(byName["both"]?.runsOn == [.iOS, .macOS])
        #expect(byName["phone"]?.runsOn == [.iOS])
    }

    @Test("the same tree in an app on every platform still requires the scope comments")
    func baselineUnsetIsEveryPlatform() {
        // Given/When: the same tree measured for an app on every known platform
        let matrix = Self.matrix(platforms: Platform.allCases,
                                 miseToml: Self.miseToml + """

                                 SIM_DEVICE_TYPE_VISIONOS = "Apple Vision Pro"
                                 SIM_OS_VERSION_WATCHOS = "12.0"
                                 SIM_DEVICE_TYPE_WATCHOS = "Apple Watch"
                                 SIM_OS_VERSION_TVOS = "27.0"
                                 SIM_DEVICE_TYPE_TVOS = "Apple TV 4K (3rd generation)"
                                 """)

        // Then: every kind's destinations and the iOS-and-macOS guard leave out visionOS without saying why
        #expect(matrix.problems.contains(.missingScope(path: "Projects/Kit/Tests/KitTests.swift",
                                                       line: 4,
                                                       condition: "os(iOS) || os(macOS)")))
        #expect(matrix.problems.count {
            if case .missingTargetScope = $0 {
                true
            } else {
                false
            }
        } == 4)
    }

    @Test("a destination outside the default scheme's platforms is a problem that names the scheme's targets")
    func undeclaredDestination() {
        // Given/When: unit destinations that include visionOS, in an app on iOS and macOS
        let matrix = Self.matrix(platforms: Self.twoPlatforms, unit: "[.iPhone, .iPad, .mac, .appleVision]")

        // Then: each kind reports the platform the app leaves out
        let expected = TestMatrixProblem.undeclaredDestination(path: "Helpers/Module+UnitTests.swift",
                                                               line: 4,
                                                               kind: "Unit",
                                                               platforms: ["visionos"])
        #expect(matrix.problems.contains(expected), "\(matrix.problems)")
        #expect(expected.description.contains("the default scheme's targets leave out"))
    }

    @Test("the page's platform columns list the app's platforms only")
    func columns() {
        // Given: the matrix of an app on iOS and macOS
        let document = TestMatrixDocument(matrix: Self.matrix(platforms: Self.twoPlatforms))

        // When/Then: the runs and scoped tables carry an iOS and a macOS column and no visionOS one
        #expect(document.runsTable.hasPrefix("| Tests (plan) | iOS | macOS |\n"))
        #expect(document.runsTable.contains("| Unit — `Logic` plan | 3 / 3 | 2 / 3 |"))
        #expect(document.scopedTable.hasPrefix("| Kind | Module | Test | iOS | macOS | Class | Why |\n"))
        #expect(document.scopedTable.contains("| Unit | Kit | `KitTests/phone` | ✓ | — | ? |"))
        #expect(!document.targetsTable.contains("visionOS"))
        #expect(!document.sections.contains { $0.body.contains("tvOS") })
    }

    @Test("an app without visionOS needs no visionOS device type; an app without a simulator needs no pin")
    func pins() throws {
        // Given: a mise.toml with only the iOS pins
        // When: read for an app on iOS and macOS, and for a macOS-only app with nothing pinned
        let pins = try SimulatorPins(miseToml: Self.miseToml, platforms: Self.twoPlatforms)
        let macOnly = try SimulatorPins(miseToml: "", platforms: [.macOS])

        // Then: the visionOS device type is not required, and a macOS-only app needs no simulator pin
        #expect(pins.osVersion == "27.0" && pins.iOSDeviceType == "iPhone 17 Pro" && pins.visionOSDeviceType == nil)
        #expect(macOnly.osVersion == nil && macOnly.iOSDeviceType == nil)
        // An app on every platform still requires the visionOS device type.
        #expect(throws: TestMatrixProblem.self) {
            try SimulatorPins(miseToml: Self.miseToml, platforms: Platform.allCases)
        }
    }

    @Test("armador machine requires the runtimes of the app's simulator platforms only")
    func runtimeHeadings() {
        // Given/When/Then: the headings follow the app's simulator platforms
        #expect(ToolchainPinCheck.runtimeHeadings(for: Platform.allCases) == ["iOS", "visionOS"])
        #expect(ToolchainPinCheck.runtimeHeadings(for: [.iOS, .macOS]) == ["iOS"])
        #expect(ToolchainPinCheck.runtimeHeadings(for: [.macOS]).isEmpty)
        // watchOS and tvOS have a pin of their own, so neither is a SIM_OS_VERSION heading.
        #expect(ToolchainPinCheck.runtimeHeadings(for: [.iOS, .watchOS]) == ["iOS"])
        #expect(ToolchainPinCheck.runtimeHeadings(for: [.iOS, .tvOS]) == ["iOS"])
    }

    @Test("an app with a watch gets a watchOS column, and its kinds' .appleWatch destinations count")
    func watchColumn() {
        // Given: an app on iOS and watchOS, every kind built for the iPhone and the watch, and the watch
        // pins in mise.toml.
        let miseToml = Self.miseToml + "\nSIM_OS_VERSION_WATCHOS = \"12.0\"\nSIM_DEVICE_TYPE_WATCHOS = \"Apple Watch\""

        // When: the matrix is measured.
        let matrix = Self.matrix(platforms: [.iOS, .watchOS], unit: "[.iPhone, .appleWatch]", miseToml: miseToml)
        let document = TestMatrixDocument(matrix: matrix)

        // Then: a watchOS column; no kind leaves a platform out, and the guards that leave out the watch
        // must say why, as for any platform.
        #expect(matrix.platforms == [.iOS, .watchOS])
        #expect(document.runsTable.hasPrefix("| Tests (plan) | iOS | watchOS |\n"))
        #expect(!matrix.problems.contains {
            if case .missingTargetScope = $0 {
                true
            } else {
                false
            }
        })
        #expect(matrix.problems.contains(.missingScope(path: "Projects/Kit/Tests/KitTests.swift",
                                                       line: 4,
                                                       condition: "os(iOS) || os(macOS)")))
        #expect(matrix.pins?.testedOn(.watchOS) == "watchOS 12.0 simulator (Apple Watch), paired with an iPhone")
    }

    @Test("an app with a watch must pin the watch runtime and model")
    func watchPins() {
        // Given/When/Then: a mise.toml with only the iOS pins, read for an app with a watch.
        #expect(throws: TestMatrixProblem.self) {
            try SimulatorPins(miseToml: Self.miseToml, platforms: [.iOS, .watchOS])
        }
    }

    @Test("an app with tvOS gets a tvOS column, and its kinds' .appleTv destinations count")
    func tvColumn() {
        // Given: an app on iOS and tvOS, every kind built for the iPhone and the TV, and the TV's pins.
        let miseToml = Self.miseToml
            + "\nSIM_OS_VERSION_TVOS = \"26.4\"\nSIM_DEVICE_TYPE_TVOS = \"Apple TV 4K (3rd generation)\""

        // When: the matrix is measured.
        let matrix = Self.matrix(platforms: [.iOS, .tvOS], unit: "[.iPhone, .appleTv]", miseToml: miseToml)
        let document = TestMatrixDocument(matrix: matrix)

        // Then: a tvOS column; no kind leaves a platform out, and the guards that leave out the TV must say
        // why, as for any platform; the page names the TV's own runtime and model.
        #expect(matrix.platforms == [.iOS, .tvOS])
        #expect(document.runsTable.hasPrefix("| Tests (plan) | iOS | tvOS |\n"))
        #expect(document.targetsTable.contains("Apple TV"))
        #expect(!matrix.problems.contains {
            if case .missingTargetScope = $0 {
                true
            } else {
                false
            }
        })
        #expect(matrix.problems.contains(.missingScope(path: "Projects/Kit/Tests/KitTests.swift",
                                                       line: 4,
                                                       condition: "os(iOS) || os(macOS)")))
        #expect(matrix.pins?.testedOn(.tvOS) == "tvOS 26.4 simulator (Apple TV 4K (3rd generation))")
    }

    @Test("the reference table of an app on iOS alone, or with a watch, has the iOS columns only",
          arguments: [[.iOS], [.iOS, .watchOS]] as [[Platform]])
    func referenceTableOfIOS(platforms: [Platform]) {
        // Given: an app without macOS, visionOS or tvOS, with one iOS reference of each slot.
        let matrix = Self.matrix(platforms: platforms, referenceImages: [
            "Projects/Kit/SnapshotTests/__Snapshots__/S/a-ios.png",
            "Projects/Kit/SnapshotTests/__Snapshots__/S/b.png",
            "Projects/Kit/AccessibilityTests/__Snapshots__/S/c.png"
        ])

        // When/Then: no column and no count of a platform the app does not have, and no line of slugs.
        #expect(TestMatrixDocument(matrix: matrix).corpusTable == """
        | Module | iOS `-ios` | iOS device canvas (no slug) | Accessibility (iOS) | Total |
        | --- | --- | --- | --- | --- |
        | Kit | 1 | 1 | 1 | 3 |
        | **Total** | **1** | **1** | **1** | **3** |

        By platform: iOS 3 (accessibility included).
        """)
    }

    @Test("the reference table of an app on iOS and the Mac has a macOS column and no visionOS one")
    func referenceTableWithMac() {
        // Given: such an app, with one macOS reference.
        let matrix = Self.matrix(platforms: [.iOS, .macOS],
                                 referenceImages: ["Projects/Kit/SnapshotTests/__Snapshots__/S/a-macos.png"])

        // When/Then: the Mac's column and count, beside iOS's.
        let end = "**0** | **0** | **1** | **0** | **1** |\n\nBy platform: iOS 0 (accessibility included) · macOS 1."
        #expect(TestMatrixDocument(matrix: matrix).corpusTable.hasSuffix(end))
    }

    @Test("the reference table of an app on iOS, macOS and visionOS has every column but tvOS's")
    func referenceTableWithoutTV() {
        // Given: an app without tvOS, with one reference of every other slot.
        let matrix = Self.matrix(platforms: [.iOS, .macOS, .visionOS], referenceImages: Self.references)

        // When/Then: the committed page of such an app stays current, column for column.
        #expect(TestMatrixDocument(matrix: matrix).corpusTable == """
        | Module | iOS `-ios` | iOS device canvas (no slug) | macOS `-macos` | visionOS `-visionos` \
        | visionOS window (`-visionOS`) | Accessibility (iOS) | Total |
        | --- | --- | --- | --- | --- | --- | --- | --- |
        | Kit | 1 | 1 | 1 | 1 | 1 | 1 | 6 |
        | **Total** | **1** | **1** | **1** | **1** | **1** | **1** | **6** |

        By platform: iOS 3 (accessibility included) · macOS 1 · visionOS 2.
        """)
    }

    @Test("the reference table of an app with tvOS gains a tvOS column and count")
    func referenceTableWithTV() {
        // Given: an app on four platforms, with two tvOS references beside one of every other slot.
        let television = ["g-tvos", "h.tvos"].map { "Projects/Kit/SnapshotTests/__Snapshots__/S/\($0).png" }
        let matrix = Self.matrix(platforms: [.iOS, .macOS, .visionOS, .tvOS], referenceImages: Self.references + television)

        // When/Then: they are counted as tvOS, not among the iOS device canvases.
        #expect(TestMatrixDocument(matrix: matrix).corpusTable == """
        | Module | iOS `-ios` | iOS device canvas (no slug) | macOS `-macos` | visionOS `-visionos` \
        | visionOS window (`-visionOS`) | tvOS `-tvos` | Accessibility (iOS) | Total |
        | --- | --- | --- | --- | --- | --- | --- | --- | --- |
        | Kit | 1 | 1 | 1 | 1 | 1 | 2 | 1 | 8 |
        | **Total** | **1** | **1** | **1** | **1** | **1** | **2** | **1** | **8** |

        By platform: iOS 3 (accessibility included) · macOS 1 · visionOS 2 · tvOS 2.
        """)
    }

    @Test("a slug no platform of the app explains counts as an iOS device canvas and is named under the table")
    func unknownSlugs() {
        // Given: an app on iOS alone, with references for the TV and the Mac, two misspelled, and a plain one.
        let names = ["a-tvos", "b-macos", "c-visonos", "d-visonos", "e"]
        let matrix = Self.matrix(platforms: [.iOS],
                                 referenceImages: names.map { "Projects/Kit/SnapshotTests/__Snapshots__/S/\($0).png" })

        // When/Then: the row's counts still make its total, and each slug is named with its module and count.
        #expect(TestMatrixDocument(matrix: matrix).corpusTable == """
        | Module | iOS `-ios` | iOS device canvas (no slug) | Accessibility (iOS) | Total |
        | --- | --- | --- | --- | --- |
        | Kit | 0 | 5 | 0 | 5 |
        | **Total** | **0** | **5** | **0** | **5** |

        By platform: iOS 5 (accessibility included).

        Unknown slugs, counted as iOS device canvases: `macos` in Kit (1), `tvos` in Kit (1), `visonos` in Kit (2). \
        Each is misspelled, or of a platform this table has no column for.
        """)
    }

    @Test("an app with tvOS must pin the tvOS runtime and model; one without it need not")
    func tvPins() throws {
        // Given: a mise.toml with only the iOS pins.
        // When/Then: refused for an app with tvOS, read for an app without it.
        #expect(throws: TestMatrixProblem.self) {
            try SimulatorPins(miseToml: Self.miseToml, platforms: [.iOS, .tvOS])
        }
        let pins = try SimulatorPins(miseToml: Self.miseToml, platforms: [.iOS])
        #expect(pins.tvOSVersion == nil && pins.tvOSDeviceType == nil)
    }
}
