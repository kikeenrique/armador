//
//  ShellCaptureStressTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing
@testable import ReleaseCore

/// TC-153: `Shell.run` once returned an EMPTY capture for `echo with-echo` (a push-lane red, and once
/// locally). Each case runs a short command many times, from several threads at once — the load a
/// parallel test run puts on the capture — and requires every capture to hold its token, so a capture
/// that can lose the child's last bytes fails here rather than once a month on CI.
@Suite("Shell capture is complete (TC-153)")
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
        func capture(_ token: String) throws -> String {
            switch self {
            case .runCaptureOnly:
                try Shell.run("echo", [token], echo: false, stream: false)
            case .runStreaming:
                // `%s\r` keeps the streamed copy on one console line instead of hundreds.
                try Shell.run("printf", ["%s\\r", token], echo: false, stream: true)
            case .runSeparatedStandardError:
                try Shell.run("echo", [token], echo: false, stream: false, mergeStandardError: false)
            case .pipe:
                try Shell.pipe("echo", [token], into: "cat", [], echo: false)
            }
        }
    }

    /// Concurrent callers per variant, and runs per caller.
    static let callers = 8
    static let runsPerCaller = 50

    @Test("every capture holds the command's output", arguments: Variant.allCases)
    func everyCaptureIsComplete(variant: Variant) {
        // Given: a distinct token per run, so a capture from one run cannot satisfy another.
        let lost = OutputCollector()

        // When: several callers run the command at once, many times each, through the variant's path.
        DispatchQueue.concurrentPerform(iterations: Self.callers) { caller in
            for run in 0 ..< Self.runsPerCaller {
                let token = "tc153-\(variant.rawValue)-\(caller)-\(run)"
                // A lost run is reported with what came back instead — a thrown error or the capture's
                // byte count — so a failure says whether the output was dropped or the command failed.
                let outcome: String
                do {
                    let output = try variant.capture(token)
                    outcome = output.contains(token) ? "" : "\(token) captured \(output.utf8.count) bytes"
                } catch {
                    outcome = "\(token) threw \(error)"
                }
                if !outcome.isEmpty {
                    lost.append(Data("\(outcome)\n".utf8))
                }
            }
        }

        // Then: no run came back without its own output.
        let lostTokens = (String(bytes: lost.data, encoding: .utf8) ?? "").split(separator: "\n")
        let total = Self.callers * Self.runsPerCaller
        #expect(lostTokens.isEmpty, "\(lostTokens.count) of \(total) captures lost their output: \(lostTokens.prefix(5))")
    }
}
