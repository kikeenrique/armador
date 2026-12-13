//
//  ManifestCheckCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador manifest-check` — the I/O around ArmadorCore's `TuistManifestCheck`: finds Tuist's
/// `ProjectDescription` module and the toolchain's `PackageDescription`, then type-checks every Tuist
/// manifest with warnings as errors, each step's output read by `xcsift -W -E`
/// (specs/build-and-commands.md § Style, docs, housekeeping).
struct ManifestCheckCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "manifest-check",
        abstract: "Type-check the Tuist manifests against Tuist's ProjectDescription; any compiler warning fails."
    )

    /// Whether `step` compiles with no diagnostic. A compiler that printed anything has its output,
    /// saved to `log`, read by `xcsift -W -E`, which prints the findings; xcsift refuses empty input, so
    /// a silent, successful compile is a pass without it.
    private static func passes(_ step: TuistManifestCheck.Step, log: URL) async throws -> Bool {
        let output: String
        var compiled = true
        do {
            output = try await Shell.run("xcrun", ["swiftc"] + step.arguments, echo: false, stream: false)
        } catch let error as CommandError {
            output = error.output
            compiled = false
        }
        guard TuistManifestCheck.needsXcsift(compiled: compiled, output: output) else {
            return true
        }
        try Data(output.utf8).write(to: log)
        do {
            try await Shell.run("xcsift", TuistManifestCheck.xcsiftArguments, echo: false, input: log)
        } catch is CommandError {
            return false
        }
        return compiled
    }

    /// The check for this checkout: Tuist's and the toolchain's modules located, the manifests listed,
    /// and a fresh, empty module directory, so no earlier helpers module can stand in for a failed one.
    private static func check(root: URL, moduleDirectory: URL) async throws -> TuistManifestCheck {
        let fileManager = FileManager.default
        let files = TuistManifestCheckFiles.locate(root: root, fileManager: fileManager)
        let projectDescription = try TuistManifestCheck.projectDescriptionDirectory(
            tuistExecutable: ExecutableSearchPath.locate("tuist", path: ProcessInfo.processInfo.environment["PATH"])
        )
        let swiftc = try await Shell.run("xcrun", ["--find", "swiftc"], echo: false, stream: false, mergeStandardError: false)
        let packageDescription = try TuistManifestCheck.packageDescriptionDirectory(swiftc: swiftc)
        try? fileManager.removeItem(at: moduleDirectory)
        try fileManager.createDirectory(at: moduleDirectory, withIntermediateDirectories: true)
        var package: TuistManifestCheck.PackageManifest?
        let packagePath = files.packageManifestPath
        if let text = try? String(contentsOfFile: packagePath, encoding: .utf8) {
            guard let toolsVersion = TuistManifestCheck.toolsVersion(in: text) else {
                throw TuistManifestCheckError.toolsVersionMissing(file: packagePath)
            }
            package = TuistManifestCheck.PackageManifest(path: packagePath, toolsVersion: toolsVersion)
        }
        return TuistManifestCheck(
            projectDescriptionDirectory: projectDescription,
            packageDescriptionDirectory: packageDescription,
            moduleDirectory: moduleDirectory.path,
            helpersFolder: files.helpersDirectory,
            helperFiles: helperFiles(in: files.helpersDirectory),
            rootManifests: files.rootManifests,
            packageManifest: package
        )
    }

    /// Every `*.swift` under the helpers `directory`, relative to the repo root.
    private static func helperFiles(in directory: String) -> [String] {
        guard let enumerator = FileManager.default.enumerator(atPath: directory) else {
            return []
        }
        return enumerator.compactMap { $0 as? String }
            .filter { $0.hasSuffix(".swift") }
            .map { "\(directory)/\($0)" }
    }

    func run() async throws {
        let layout = ReleaseLayout.fromEnvironment()
        let root = layout.root
        guard FileManager.default.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("✗ manifest-check: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        let check: TuistManifestCheck
        do {
            check = try await Self.check(root: root,
                                         moduleDirectory: layout.buildDir.appendingPathComponent("manifest-check"))
        } catch let error as TuistManifestCheckError {
            ArmadorLog.diagnostics.error("✗ manifest-check: \(error.description)")
            throw ExitCode(1)
        }
        var failed: [String] = []
        for (index, step) in check.steps.enumerated() {
            if failed.contains(check.helpersFolder) {
                failed.append(step.name)
                ArmadorLog.diagnostics.error("✗ manifest-check: \(step.name) not checked — it imports the helpers, which failed")
                continue
            }
            let log = URL(fileURLWithPath: check.moduleDirectory).appendingPathComponent("step-\(index).log")
            if try await !Self.passes(step, log: log) {
                failed.append(step.name)
                ArmadorLog.diagnostics.error("✗ manifest-check: \(step.name) — a compiler error or warning")
            }
        }
        guard failed.isEmpty else {
            ArmadorLog.diagnostics.error("✗ manifest-check: \(failed.count) of \(check.steps.count) steps failed")
            throw ExitCode(1)
        }
        var checked = ["\(check.helperFiles.count) helpers"] + check.rootManifests
        if let package = check.packageManifest {
            checked.append(package.path)
        }
        let summary = "\(checked.joined(separator: ", ")) — \(check.steps.count) steps, no compiler warning"
        ArmadorLog.output.info("✓ manifest-check: \(summary)")
    }
}
