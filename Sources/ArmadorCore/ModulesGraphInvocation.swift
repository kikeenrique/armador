//
//  ModulesGraphInvocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador modules-graph`'s `tuist graph` call and where its picture lands. `tuist graph` always
//  names its output `graph.<format>` inside `--output-path`, so the command renames it afterwards.
//  Test targets and external dependencies are skipped, so the picture is the PRODUCT graph: an edge
//  that exists only because a test bundle links a kit never shows there.
//

import ReleaseCore

/// The `tuist graph` invocation behind the modules graph.
public enum ModulesGraphInvocation {
    /// The DocC resources directory the picture is written to, relative to the repo root.
    public static let outputDirectory = outputDirectory()

    /// The file `tuist graph` writes inside the output directory.
    public static let generatedFile = "graph.png"
    /// The name the picture is kept under.
    public static let outputFile = "modules-graph.png"

    /// The output picture, relative to the repo root.
    public static var outputPath: String {
        outputDirectory + "/" + outputFile
    }

    /// The app module's (the default scheme's app target) DocC resources directory inside `modulesDirectory`.
    public static func outputDirectory(modulesDirectory: String = ModulesLocation.directory,
                                       appModule: String = AppIdentity.moduleName) -> String {
        "\(modulesDirectory)/\(appModule)/Sources/\(appModule).docc/Resources"
    }

    /// `tuist`'s arguments for the project at `projectPath`, writing into `outputDirectory` (both as
    /// given: relative paths resolve against the working directory).
    public static func tuistArguments(projectPath: String, outputDirectory: String) -> [String] {
        [
            "graph",
            "--format", "png",
            "--skip-test-targets",
            "--skip-external-dependencies",
            "--no-open",
            "--path", projectPath,
            "--output-path", outputDirectory
        ]
    }
}
