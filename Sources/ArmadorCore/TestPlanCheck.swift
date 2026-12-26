//
//  TestPlanCheck.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// What `armador check-test-plans` verifies in an app repository: its test plans, its `TestParts.json`
/// and its Tuist manifests, already read (`specs/testing-strategy.md` § *The lanes are five test plans
/// on ONE scheme*).
///
/// A plan lists targets, so a target nobody added to one runs nowhere and stays green; and a `-testPlan`
/// run gets its tuning from the plan alone (ADR-0004, ADR-0006), so a plan that loses an option changes
/// its lane silently. Each rule is a static function over decoded data that returns one line per
/// problem; ``problems`` runs them all over the files as read.
public struct TestPlanCheck: Sendable {
    /// The four structural lanes, by plan file name.
    public static let structuralPlanNames = ["Logic", "Snapshot", "Accessibility", "UITests"]
    /// The tag-selected lane.
    public static let contractPlanName = "Contract"
    /// The plan `armador showcase` runs; it gates nothing.
    public static let showcasePlanName = "Showcase"
    /// The plan of the UI tests run only when someone asks for them; it gates nothing.
    public static let onRequestPlanName = "OnRequest"
    /// Every plan the check reads, structural first.
    public static var planNames: [String] {
        structuralPlanNames + [contractPlanName, showcasePlanName, onRequestPlanName]
    }

    /// The parts file `armador test-parts` reads, at the repository root.
    public static let partsFileName = "TestParts.json"

    /// The text of each plan in ``planNames`` that exists, by plan name.
    public let plans: [String: String]
    /// Each directory under the modules folder, by name, with the names of the directories it holds.
    public let modules: [String: Set<String>]
    /// The parts file's text; nil when the repository has none.
    public let partsFile: String?
    /// The Tuist manifests that could generate a scheme (`Project.swift`, `Tuist.swift`, the helpers),
    /// by repository-relative path.
    public let manifests: [String: String]
    /// The generated project's file name, `<app>.xcodeproj`, which every plan's container names when
    /// ``containers`` is nil.
    public let projectName: String
    /// The modules folder, relative to the repository root, the problems name.
    public let modulesDirectory: String
    /// Each plan's repository-relative path, by plan name (``TestPlanLocation``); a plan missing here is
    /// read as sitting at the root.
    public let planPaths: [String: String]
    /// Each gathered project's `.xcodeproj`, repository-relative, with its targets' names; nil to require
    /// the fixed `container:<projectName>` instead.
    public let containers: [String: Set<String>]?
    // swiftlint:disable:previous discouraged_optional_collection - nil (the fixed container) is not empty (no project)
    /// Each test target's Swift sources, by target name, then by repository-relative path; read only for
    /// ``contractCoverageProblems(contract:testSources:)``.
    public let testSources: [String: [String: String]]
    /// The repository-relative path of each plan whose name is not in ``planNames``.
    public let unknownPlans: [String]

    /// Every broken rule, one line each; empty when the repository passes.
    public var problems: [String] {
        var problems: [String] = []
        var decoded: [String: TestPlanFile] = [:]
        for name in Self.planNames {
            guard let text = plans[name] else {
                continue
            }
            do {
                decoded[name] = try TestPlanFile(name: name, json: text)
            } catch {
                problems.append(error.description)
            }
        }
        let expected = Self.expectedTargets(modules: modules)
        if expected.values.allSatisfy(\.isEmpty) {
            problems
                .append(
                    "\(modulesDirectory)/ holds no module with a Sources/ folder and a test folder — is this an app repository?"
                )
        }
        problems += Self.membershipProblems(plans: decoded, expected: expected, modulesDirectory: modulesDirectory)
        for name in Self.planNames {
            guard let plan = decoded[name] else {
                continue
            }
            problems += Self.disabledTargetProblems(plan)
            problems += Self.identifierListProblems(plan)
            if let containers {
                problems += Self.optionsAndContainerProblems(plan,
                                                             planPath: planPaths[name] ?? name + TestPlanLocation.fileExtension,
                                                             containers: containers)
            } else {
                problems += Self.optionsAndContainerProblems(plan, projectName: projectName)
            }
            problems += Self.tuningProblems(plan, parallel: name == "Logic")
        }
        if let contract = decoded[Self.contractPlanName] {
            let known = expected.values.reduce(into: Set<String>()) { $0.formUnion($1) }
            problems += Self.contractProblems(contract: contract,
                                              logic: decoded["Logic"],
                                              knownTargets: known,
                                              modulesDirectory: modulesDirectory)
            problems += Self.contractCoverageProblems(contract: contract, testSources: testSources)
        }
        if let showcase = decoded[Self.showcasePlanName] {
            let others = Self.planNames.filter { $0 != Self.showcasePlanName }.compactMap { decoded[$0] }
            problems += Self.showcaseProblems(showcase: showcase, otherPlans: others)
        }
        if let onRequest = decoded[Self.onRequestPlanName] {
            problems += Self.onRequestProblems(onRequest: onRequest,
                                               uiTests: decoded["UITests"],
                                               uiTargets: expected["UITests"] ?? [],
                                               modulesDirectory: modulesDirectory)
        }
        problems += Self.unknownPlanProblems(paths: unknownPlans)
        problems += Self.screenCaptureProblems(uiTests: decoded["UITests"],
                                               showcase: decoded[Self.showcasePlanName],
                                               onRequest: decoded[Self.onRequestPlanName])
        problems += Self.partsFileProblems(partsFile)
        problems += Self.manifestProblems(manifests)
        return problems
    }

    /// A check over files as read.
    public init(plans: [String: String],
                modules: [String: Set<String>],
                partsFile: String?,
                manifests: [String: String],
                projectName: String,
                modulesDirectory: String = ModulesLocation.directory,
                planPaths: [String: String] = [:],
                // swiftlint:disable:next discouraged_optional_collection - nil (the fixed container) is not empty (no project)
                containers: [String: Set<String>]? = nil,
                testSources: [String: [String: String]] = [:],
                unknownPlans: [String] = []) {
        self.plans = plans
        self.modules = modules
        self.partsFile = partsFile
        self.manifests = manifests
        self.projectName = projectName
        self.modulesDirectory = modulesDirectory
        self.planPaths = planPaths
        self.containers = containers
        self.testSources = testSources
        self.unknownPlans = unknownPlans
    }
}
