//
//  XcodeSchemeParser.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
#if canImport(FoundationXML)
    import FoundationXML
#endif

/// The `XMLParser` delegate behind ``XcodeSchemeFile/parse(_:)``: it collects target names by the
/// element path they sit under, so the launch and profile actions' `BuildableReference`s, which name
/// the same targets, are not mistaken for built or tested ones.
final class XcodeSchemeParser: NSObject, XMLParserDelegate {
    private(set) var sawScheme = false
    private(set) var buildTargets: [String] = []
    private(set) var archivedTargets: [String] = []
    private(set) var testTargets: [String] = []
    private(set) var testPlans: [String] = []

    private var path: [String] = []
    private var entryArchives = false
    private var testableSkipped = false

    func parser(_ parser: XMLParser,
                didStartElement elementName: String,
                namespaceURI: String?,
                qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        let parent = path.last
        switch (parent, elementName) {
        case (nil, "Scheme"):
            sawScheme = true
        case ("BuildActionEntries", "BuildActionEntry") where path.contains("BuildAction"):
            entryArchives = attributeDict["buildForArchiving"] == "YES"
        case ("BuildActionEntry", "BuildableReference") where path.contains("BuildAction"):
            if let name = attributeDict["BlueprintName"] {
                buildTargets.append(name)
                if entryArchives {
                    archivedTargets.append(name)
                }
            }
        case ("Testables", "TestableReference") where path.contains("TestAction"):
            testableSkipped = attributeDict["skipped"] == "YES"
        case ("TestableReference", "BuildableReference") where path.contains("TestAction"):
            if !testableSkipped, let name = attributeDict["BlueprintName"] {
                testTargets.append(name)
            }
        case ("TestPlans", "TestPlanReference") where path.contains("TestAction"):
            if let reference = attributeDict["reference"] {
                let prefix = "container:"
                testPlans.append(reference.hasPrefix(prefix) ? String(reference.dropFirst(prefix.count)) : reference)
            }
        default:
            break
        }
        path.append(elementName)
    }

    func parser(_ parser: XMLParser,
                didEndElement elementName: String,
                namespaceURI: String?,
                qualifiedName qName: String?) {
        _ = path.popLast()
    }
}
