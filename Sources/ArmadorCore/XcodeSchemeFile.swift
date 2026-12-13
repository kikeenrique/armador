//
//  XcodeSchemeFile.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
#if canImport(FoundationXML)
    import FoundationXML
#endif

/// What armador reads from one `.xcscheme` file Tuist generated: only the actions' target names and
/// test plans. Every other element and attribute is ignored.
public struct XcodeSchemeFile: Equatable, Sendable {
    /// The `BlueprintName` of every build action entry, in order.
    public let buildTargets: [String]
    /// The build action entries marked `buildForArchiving="YES"`, in order.
    public let archivedTargets: [String]
    /// The test action's testables not marked `skipped="YES"`, in order.
    public let testTargets: [String]
    /// The test action's test plan references with their `container:` prefix removed: paths relative to
    /// the folder holding the `.xcodeproj` or `.xcworkspace`.
    public let testPlans: [String]

    public init(buildTargets: [String] = [],
                archivedTargets: [String] = [],
                testTargets: [String] = [],
                testPlans: [String] = []) {
        self.buildTargets = buildTargets
        self.archivedTargets = archivedTargets
        self.testTargets = testTargets
        self.testPlans = testPlans
    }

    /// The scheme in `data`, an `.xcscheme` document; nil when it is not XML or has no `Scheme` root.
    public static func parse(_ data: Data) -> XcodeSchemeFile? {
        let reader = XcodeSchemeParser()
        let parser = XMLParser(data: data)
        parser.delegate = reader
        guard parser.parse(), reader.sawScheme else {
            return nil
        }
        return XcodeSchemeFile(buildTargets: reader.buildTargets,
                               archivedTargets: reader.archivedTargets,
                               testTargets: reader.testTargets,
                               testPlans: reader.testPlans)
    }
}
