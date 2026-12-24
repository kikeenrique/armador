//
//  LeftoverTestProcessListing.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore

/// What `LeftoverTestProcessPlan` selects from: this checkout's workspace, its build products in
/// Xcode's default DerivedData, and the machine's process list. `armador test-cleanup` ends the plan's
/// selection; the macOS UI preflight (``MacUIPreflightCheck``) only reads it.
struct LeftoverTestProcessListing {
    /// The checkout's workspace path.
    let workspace: String
    /// The checkout's `build/`.
    let buildDirectory: String
    /// The workspace's build-products directories, each ending in `/`; none when DerivedData names
    /// no folder for it.
    let productsDirectories: [String]

    /// The listing for the checkout at `root`.
    init(root: String) {
        workspace = (root as NSString).appendingPathComponent(WorkspaceLocation.workspacePath())
        buildDirectory = (root as NSString).appendingPathComponent("build")
        productsDirectories = Self.productsDirectories(for: workspace)
    }

    /// Every process on the machine, as `ps` lists it.
    static func processTable() async throws -> [ProcessTableEntry] {
        let output = try await Shell.run(
            "ps",
            ProcessTableEntry.psArguments,
            echo: false,
            stream: false,
            mergeStandardError: false
        )
        return ProcessTableEntry.parse(output)
    }

    /// The build-products directories of this workspace's folders in Xcode's default DerivedData; none
    /// when the directory cannot be read.
    private static func productsDirectories(for workspace: String) -> [String] {
        let fileManager = FileManager.default
        let derivedData = XcodeDerivedData.defaultDirectory(home: fileManager.homeDirectoryForCurrentUser.path)
        guard let names = try? fileManager.contentsOfDirectory(atPath: derivedData) else {
            return []
        }
        var infoPlists: [String: Data] = [:]
        for name in names where XcodeDerivedData.isCandidateFolder(name) {
            let folder = (derivedData as NSString).appendingPathComponent(name)
            if let data = fileManager.contents(atPath: (folder as NSString).appendingPathComponent("info.plist")) {
                infoPlists[folder] = data
            }
        }
        return XcodeDerivedData.productsDirectories(for: workspace, infoPlists: infoPlists)
    }

    /// The plan over `table`, sparing this process and its ancestors.
    func plan(table: [ProcessTableEntry]) -> LeftoverTestProcessPlan {
        LeftoverTestProcessPlan(table: table,
                                workspacePath: workspace,
                                buildDirectory: buildDirectory,
                                productsDirectories: productsDirectories,
                                ownPID: ProcessInfo.processInfo.processIdentifier)
    }
}
