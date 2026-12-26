//
//  AppContext.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The facts about the app every command's defaults come from: its name, folders, schemes and tasks.
///
/// armador gathers them into `build/armador.json` (`armador generate`); ArmadorCore turns that file into
/// this value and ``AppContextStore`` holds it for the process. The ``placeholder`` stands in when no file
/// was loaded, so a command that needs no app (and the package's own tests) still runs.
public struct AppContext: Equatable, Sendable {
    /// The values used when no gathered file is loaded: the `ExampleApp` placeholder on iOS, macOS and
    /// visionOS. A platform whose simulator runtime has a pin of its own (watchOS, tvOS) is left out, or
    /// `machine` would ask a checkout with no facts for a pin its app may not need.
    public static let placeholder = AppContext(name: "ExampleApp",
                                               schemePlatforms: ["ExampleApp": [.iOS, .macOS, .visionOS]])

    /// The app's name: the default scheme, the workspace's (else the project's) name.
    public let name: String
    /// The folder holding the Tuist manifests, repository-relative; empty for the root.
    public let tuistDirectory: String
    /// The folder holding the modules, repository-relative.
    public let modulesDirectory: String
    /// The app's own module: the app target the default scheme builds.
    public let appModule: String
    /// The platforms of each scheme, in ``Platform`` order.
    public let schemePlatforms: [String: [Platform]]
    /// The bundle identifier of the app each scheme builds; a scheme that builds no app is absent.
    public let schemeBundleIdentifiers: [String: String]
    /// The names of the schemes the projects hold, sorted, each once; a scheme only the workspace holds is
    /// absent.
    public let projectSchemes: [String]
    /// The app's mise task names.
    public let tasks: [String]
    /// The app's Tuist `organizationName`, when set.
    public let organizationName: String?

    /// The platforms of the default scheme: what "the app's platforms" means when no scheme is named.
    public var platforms: [Platform] {
        schemePlatforms[name] ?? []
    }

    /// The default scheme's platforms plus those of `<name>-Tests`, in ``Platform`` order: the
    /// simulators the app tests on, so the runtimes and simulator pins it needs. A watch UI-test target
    /// sits on the tests scheme only, so the default scheme alone would miss watchOS. Releases still
    /// follow ``platforms``.
    public var testedPlatforms: [Platform] {
        let found = Set(platforms + (schemePlatforms[name + "-Tests"] ?? []))
        return Platform.allCases.filter(found.contains)
    }

    /// The platforms the test matrix has a column for: the default scheme's, plus watchOS and tvOS when the
    /// tests scheme builds them, since their UI-test target may sit on the tests scheme only. No other
    /// platform is added, so an app's columns move only when it gains a watch or a TV.
    public var testMatrixPlatforms: [Platform] {
        let found = Set(platforms + testedPlatforms.filter(Self.joinsMatrixFromTestsScheme))
        return Platform.allCases.filter(found.contains)
    }

    public init(name: String,
                tuistDirectory: String = "",
                modulesDirectory: String = "Projects",
                appModule: String = "Application",
                schemePlatforms: [String: [Platform]] = [:],
                schemeBundleIdentifiers: [String: String] = [:],
                projectSchemes: [String] = [],
                tasks: [String] = [],
                organizationName: String? = nil) {
        self.name = name
        self.tuistDirectory = tuistDirectory
        self.modulesDirectory = modulesDirectory
        self.appModule = appModule
        self.schemePlatforms = schemePlatforms
        self.schemeBundleIdentifiers = schemeBundleIdentifiers
        self.projectSchemes = projectSchemes
        self.tasks = tasks
        self.organizationName = organizationName
    }

    /// Whether the tests scheme alone gives `platform` a column in the test matrix
    /// (``testMatrixPlatforms``). A rule of its own: whether armador releases the platform has no part in it.
    private static func joinsMatrixFromTestsScheme(_ platform: Platform) -> Bool {
        switch platform {
        case .watchOS,
             .tvOS:
            true
        case .iOS,
             .macOS,
             .visionOS:
            false
        }
    }

    /// The platforms of `scheme`; nil for a scheme the facts do not know.
    public func platforms(ofScheme scheme: String) -> [Platform]? {
        // swiftlint:disable:previous discouraged_optional_collection - nil (unknown scheme) is not empty (no platform)
        schemePlatforms[scheme]
    }

    /// Whether the app defines a mise task named `task`.
    public func definesTask(_ task: String) -> Bool {
        tasks.contains(task)
    }
}
