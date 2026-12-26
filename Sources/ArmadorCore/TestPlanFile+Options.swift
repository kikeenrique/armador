//
//  TestPlanFile+Options.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public extension TestPlanFile {
    /// The options of a plan's `defaultOptions` or of one configuration that armador's checks read.
    ///
    /// The keys are Xcode's plan model's; an absent key reads as nil (or empty), never as a default,
    /// because a check asks whether the plan says it explicitly.
    struct Options: Equatable, Sendable {
        /// `codeCoverage`.
        public let codeCoverage: Bool?
        /// The `argument` of every `commandLineArgumentEntries` entry the plan does not disable
        /// (`"enabled" : false`), in file order: a disabled one is not passed at launch.
        public let arguments: [String]
        /// `testTimeoutsEnabled`.
        public let testTimeoutsEnabled: Bool?
        /// `defaultTestExecutionTimeAllowance`, in seconds.
        public let defaultTestExecutionTimeAllowance: Double?
        /// `maximumTestExecutionTimeAllowance`, in seconds.
        public let maximumTestExecutionTimeAllowance: Double?
        /// `diagnosticCollectionPolicy`, spelled as the file spells it.
        public let diagnosticCollectionPolicy: String?
        /// `testRepetitionMode`.
        public let testRepetitionMode: String?
        /// `uiTestingScreenshotsLifetime`, XCTest's automatic screen capture policy.
        public let uiTestingScreenshotsLifetime: String?
        /// `testInteropMode`, the Swift Testing and XCTest interoperability mode.
        public let testInteropMode: String?

        /// The options read from an `options` / `defaultOptions` object; nil reads as all absent.
        init(_ value: Any?) {
            let object = value as? [String: Any] ?? [:]
            codeCoverage = object["codeCoverage"] as? Bool
            arguments = (object["commandLineArgumentEntries"] as? [[String: Any]] ?? [])
                .filter { $0["enabled"] as? Bool != false }
                .compactMap { $0["argument"] as? String }
            testTimeoutsEnabled = object["testTimeoutsEnabled"] as? Bool
            defaultTestExecutionTimeAllowance = object["defaultTestExecutionTimeAllowance"] as? Double
            maximumTestExecutionTimeAllowance = object["maximumTestExecutionTimeAllowance"] as? Double
            diagnosticCollectionPolicy = object["diagnosticCollectionPolicy"] as? String
            testRepetitionMode = object["testRepetitionMode"] as? String
            uiTestingScreenshotsLifetime = object[UITestCaptureConfiguration.lifetimeKey] as? String
            testInteropMode = object[TestPlanCheck.interopModeKey] as? String
        }
    }

    /// One entry of a plan's `configurations`.
    struct Configuration: Equatable, Sendable {
        /// The configuration's name; empty when absent.
        public let name: String
        /// Its own options, which replace the plan's defaults key by key.
        public let options: Options

        /// The configuration read from one `configurations` object.
        init(_ object: [String: Any]) {
            name = object["name"] as? String ?? ""
            options = Options(object["options"])
        }
    }
}
