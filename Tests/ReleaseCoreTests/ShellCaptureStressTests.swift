//
//  ShellCaptureStressTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing
@testable import ReleaseCore

/// TC-153: the `Process`-based `Shell.run` once returned an EMPTY capture for `echo with-echo` (a
/// push-lane red, and once locally). Through `Shell.run` / `Shell.pipe` on swift-subprocess (TC-155):
/// several concurrent callers, many runs each, and every capture must hold its own token — a capture
/// that can lose the child's last bytes fails here rather than once a month on CI.
@Suite("Shell capture is complete (TC-153, TC-155)")
struct ShellCaptureStressTests {
    /// How the capture is read — the `Shell.run` flag combinations a caller uses, plus `Shell.pipe`.
    enum Variant: String, CaseIterable, CustomTestStringConvertible {
        case runCaptureOnly
        case runStreaming
        case runSeparatedStandardError
        case pipe

        var testDescription: String {
            rawValue
        }

        /// Runs the variant's command for `token` and returns what the capture holds.
        func capture(_ token: String) async throws -> String {
            switch self {
            case .runCaptureOnly:
                try await Shell.run("echo", [token], echo: false, stream: false)
            case .runStreaming:
                // `%s\r` keeps the streamed copy on one console line instead of hundreds.
                try await Shell.run("printf", ["%s\\r", token], echo: false, stream: true)
            case .runSeparatedStandardError:
                try await Shell.run("echo", [token], echo: false, stream: false, mergeStandardError: false)
            case .pipe:
                try await Shell.pipe("echo", [token], into: "cat", [], echo: false)
            }
        }
    }

    /// Concurrent callers per variant, and runs per caller.
    static let callers = 8
    static let runsPerCaller = 50

    @Test("every capture holds the command's output", arguments: Variant.allCases)
    func everyCaptureIsComplete(variant: Variant) async {
        // Given: a distinct token per run, so a capture from one run cannot satisfy another.
        // When: several callers run the command at once, many times each, through the variant's path.
        let lost = await withTaskGroup(of: [String].self) { group in
            for caller in 0 ..< Self.callers {
                group.addTask {
                    var lost: [String] = []
                    for run in 0 ..< Self.runsPerCaller {
                        let token = "tc155-\(variant.rawValue)-\(caller)-\(run)"
                        // A lost run is reported with what came back instead — a thrown error or the
                        // capture's byte count — so a failure says whether the output was dropped or
                        // the command failed.
                        do {
                            let output = try await variant.capture(token)
                            if !output.contains(token) {
                                lost.append("\(token) captured \(output.utf8.count) bytes")
                            }
                        } catch {
                            lost.append("\(token) threw \(error)")
                        }
                    }
                    return lost
                }
            }
            return await group.reduce(into: []) { $0 += $1 }
        }

        // Then: no run came back without its own output.
        let total = Self.callers * Self.runsPerCaller
        #expect(lost.isEmpty, "\(lost.count) of \(total) captures lost their output: \(lost.prefix(5))")
    }
}
