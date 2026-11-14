//
//  GitHubCLIRunner.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import ReleaseCore

/// Runs `gh` for ``GitHubCLIClient``, for every armador command that comments on a PR: `test-report
/// --post` and `armador test`'s stall alert.
enum GitHubCLIRunner {
    /// stdout is the data (stderr passes through to the log), a request body goes on stdin from
    /// `build/<requestFile>`, and each call is bounded by `CICommentPoster.perCallTimeout`, sized with the
    /// poster's worst case to fit its own budget.
    ///
    /// - Parameters:
    ///   - buildDir: Where the request body is written.
    ///   - requestFile: The body's file name, one per command, so two commands never share one.
    static func gh(buildDir: URL, requestFile: String) -> GitHubCLIClient.Runner {
        { arguments, input in
            var inputFile: URL?
            if let input {
                let file = buildDir.appendingPathComponent(requestFile)
                try FileManager.default.createDirectory(at: buildDir, withIntermediateDirectories: true)
                try input.write(to: file, options: .atomic)
                inputFile = file
            }
            let output = try await Shell.run("gh",
                                             arguments,
                                             stream: false,
                                             mergeStandardError: false,
                                             input: inputFile,
                                             timeout: CICommentPoster.perCallTimeout)
            return Data(output.utf8)
        }
    }
}
