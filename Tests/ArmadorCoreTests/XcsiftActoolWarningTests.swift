//
//  XcsiftActoolWarningTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  TC-160: the xcsift half of TC-157's asset-catalog net, run for real. A recorded actool warning line —
//  the `…/Assets.xcassets:./X.imageset/[universal][]…: warning: …` shape TC-157 quotes, at a placeholder
//  path — followed by xcodebuild's `** BUILD SUCCEEDED **` marker is fed to the xcsift on PATH exactly
//  the way the build pipe feeds it: `BuildInvocation.xcsiftArguments`, through `XcodebuildOutputBoundary`.
//  A change in xcsift's `-W` match, in its reading of actool's path shape, or in armador's flags turns
//  these red. What they cannot see: actool's own output changing shape, or Tuist's `--verbose` output —
//  that needs a real build of a fixture catalog (TC-160's second option).
//
//  xcsift is found the way `Shell.run` finds it: by name on `PATH`. `mise run test-armador` puts the
//  pinned binary there (`mise.toml` `[tools]`), and the first test checks the one found IS that pin. Run
//  outside mise with no xcsift on PATH — a bare `swift test`, a host without the tool — the suite is
//  skipped with that reason rather than failed, because the absence is the environment's, not armador's.
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

/// The first executable `xcsift` on this process's `PATH`, or `nil` when there is none — file scope, not
/// a member, because the suite's own trait reads it and a member there is a circular macro reference.
private let xcsiftOnPath: String? = (ProcessInfo.processInfo.environment["PATH"] ?? "")
    .split(separator: ":")
    .map { "\($0)/xcsift" }
    .first { FileManager.default.isExecutableFile(atPath: $0) }

@Suite("xcsift reads an actool warning as a build failure under armador's flags (TC-160)",
       .enabled(if: xcsiftOnPath != nil,
                "xcsift is not on PATH — run `mise run test-armador`, which puts the pinned xcsift there"))
struct XcsiftActoolWarningTests {

    /// A recorded actool warning (TC-157's probe, at a placeholder path), then xcodebuild's success
    /// marker — without the marker xcsift reports the run "incomplete" and exits 1 with or without `-W`,
    /// which would make the flag's effect unobservable.
    private static let recordedOutput = """
        /repo/Projects/Application/Resources/Assets.xcassets:./ProbeImage.imageset/[universal][][][][][][][][][][][][][]: \
        warning: The file "ProbeImage.png" for the image set "ProbeImage" does not exist.
        ** BUILD SUCCEEDED **

        """

    /// `mise.toml` at the repository root, climbed from this file.
    private static let miseToml = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // this file
        .deletingLastPathComponent() // ArmadorCoreTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // Armador
        .deletingLastPathComponent() // tools
        .deletingLastPathComponent() // Projects
        .appendingPathComponent("mise.toml")

    /// Runs xcsift with `arguments` over ``recordedOutput``, through the build pipe's boundary filter.
    /// Returns the exit code and the captured TOON.
    private static func runXcsift(_ arguments: [String]) async throws -> (exitCode: Int32, output: String) {
        let input = FileManager.default.temporaryDirectory
            .appendingPathComponent("xcsift-actool-\(UUID().uuidString).log")
        try Data(recordedOutput.utf8).write(to: input)
        defer {
            try? FileManager.default.removeItem(at: input)
        }
        do {
            let output = try await Shell.run("xcsift",
                                             arguments,
                                             echo: false,
                                             stream: false,
                                             input: input,
                                             inputLineFilter: XcodebuildOutputBoundary(),
                                             timeout: 30)
            return (0, output)
        } catch let error as CommandError {
            return (error.exitCode, error.output)
        }
    }

    @Test("the xcsift on PATH is the version mise.toml pins")
    func xcsiftOnPathIsThePin() async throws {
        // Given: the pin in mise.toml's [tools] table.
        let toml = try String(contentsOf: Self.miseToml, encoding: .utf8)
        let pinLine = try #require(toml.split(separator: "\n").first { $0.hasPrefix("\"github:ldomaradzki/xcsift\"") },
                                   "mise.toml pins xcsift")
        let pin = try #require(pinLine.split(separator: "\"").last.map(String.init), "the pin line carries a version")

        // When: the xcsift on PATH reports its version.
        let version = try await Shell.run("xcsift", ["--version"], echo: false, stream: false, timeout: 30)

        // Then: they agree — the tests below exercise the binary every lane runs.
        #expect(version.trimmingCharacters(in: .whitespacesAndNewlines) == pin,
                "xcsift on PATH (\(xcsiftOnPath ?? "none")) is not mise.toml's pin")
    }

    @Test("armador's build flags turn the actool warning into an error and a non-zero exit")
    func buildFlagsFailOnActoolWarning() async throws {
        // Given / When: the recorded actool output read with the flags every build/run/shot passes.
        let result = try await Self.runXcsift(BuildInvocation.xcsiftArguments)

        // Then: xcsift fails the run and reports the actool line as its one error.
        #expect(result.exitCode != 0, "an asset-catalog warning must fail the build (TC-157)")
        #expect(result.output.contains("errors: 1"), "the warning is promoted to an error: \(result.output)")
        #expect(result.output.contains("for the image set \\\"ProbeImage\\\" does not exist"),
                "the error is the actool line: \(result.output)")
    }

    @Test("without -W the same output is a success with one warning — the flag is what makes it fatal")
    func withoutPromotionTheWarningPasses() async throws {
        // Given: armador's flags with only -W removed.
        let arguments = BuildInvocation.xcsiftArguments.filter { $0 != "-W" }
        #expect(arguments.count == BuildInvocation.xcsiftArguments.count - 1, "the build flags carry -W")

        // When: the same recorded output is read with them.
        let result = try await Self.runXcsift(arguments)

        // Then: xcsift parses the actool line as a warning and the run passes — so the test above
        // depends on -W, not on xcsift misreading the line or the output.
        #expect(result.exitCode == 0, "\(result.output)")
        #expect(result.output.contains("warnings: 1"), "xcsift recognises actool's line as a warning: \(result.output)")
        #expect(result.output.contains("errors: 0"))
    }
}
