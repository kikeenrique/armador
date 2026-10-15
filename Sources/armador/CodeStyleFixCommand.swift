//
//  CodeStyleFixCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador code-style-fix [paths…]` — apply the repository's Swift code style: the module-aware
//  file headers (ArmadorCore `CodeStyleHeaders`, in process), then SwiftFormat. The paths and the
//  SwiftFormat argv are ArmadorCore (`CodeStyleFixInvocation`); this command moves to the repo root
//  (paths are relative to it, as in the shell task's `cd`) and runs the two steps in order. A missing
//  path or an unwritable file stops the run with exit 1; a SwiftFormat failure with its own exit code.
//  It fixes no SwiftLint, Markdown or workflow finding.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct CodeStyleFixCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "code-style-fix",
        abstract: "Apply module-aware Swift headers + SwiftFormat (default: Projects Tuist Project.swift Tuist.swift scripts)."
    )

    @Argument(help: "Paths to fix, relative to the repo root.")
    var paths: [String] = []

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        guard FileManager.default.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("✗ code-style-fix: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        let paths = CodeStyleFixInvocation.paths(paths)
        do {
            _ = try CodeStyleHeaders.run(mode: .fix,
                                         paths: paths,
                                         root: root,
                                         formatter: CodeStyleHeaderFormatter(currentYear: CodeStyleHeaders.currentYear()))
        } catch let error as CodeStyleHeaderError {
            FileHandle.standardError.write(Data("\(error.message)\n".utf8))
            throw ExitCode(1)
        } catch {
            FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
            throw ExitCode(1)
        }
        do {
            try await Shell.run("swiftformat", CodeStyleFixInvocation.swiftFormatArguments(paths: paths))
        } catch let error as CommandError {
            ArmadorLog.diagnostics.error("✗ `\(error.executable)` failed (exit \(error.exitCode))")
            throw ExitCode(error.exitCode)
        }
    }
}
