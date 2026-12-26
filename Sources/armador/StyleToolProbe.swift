//
//  StyleToolProbe.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore

/// Asks the SwiftFormat and SwiftLint on `PATH`, the copies the style commands run, for their versions.
/// The verdict on each answer is ArmadorCore's `StyleTool`.
enum StyleToolProbe {
    /// The failure of each of `tools` that is not at the version armador names, in order.
    static func failures(of tools: [StyleTool] = StyleTool.allCases) async -> [ToolchainPinCheck.Failure] {
        var failures: [ToolchainPinCheck.Failure] = []
        for tool in tools {
            if let failure = await tool.failure(for: answer(of: tool)) {
                failures.append(failure)
            }
        }
        return failures
    }

    /// The failure of each tool that is not on `PATH`, without running any.
    static func missing() -> [ToolchainPinCheck.Failure] {
        StyleTool.allCases.compactMap { path(of: $0) == nil ? $0.failure(for: .notOnPath) : nil }
    }

    private static func path(of tool: StyleTool) -> String? {
        ExecutableSearchPath.locate(tool.rawValue, path: ProcessInfo.processInfo.environment["PATH"])
    }

    private static func answer(of tool: StyleTool) async -> StyleTool.Answer {
        guard let path = path(of: tool) else {
            return .notOnPath
        }
        let output = try? await Shell.run(path,
                                          tool.versionArguments,
                                          echo: false,
                                          stream: false,
                                          mergeStandardError: false)
        guard let version = output.flatMap(StyleTool.version(fromOutput:)) else {
            return .noVersion(path: path)
        }
        return .version(version, path: path)
    }
}
