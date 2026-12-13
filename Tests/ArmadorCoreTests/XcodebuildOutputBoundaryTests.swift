//
//  XcodebuildOutputBoundaryTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `XcodebuildOutputBoundary`: xcsift reads xcodebuild's output up to and including its terminal marker and
//  nothing after it — Tuist's `--verbose` lines follow the marker on the via-tuist route — and a run with no
//  marker passes whole. The lines below are shaped like a real `tuist xcodebuild build --verbose` stream.
//

import ArmadorCore
import Testing

@Suite("XcodebuildOutputBoundary — xcsift reads xcodebuild's lines only")
struct XcodebuildOutputBoundaryTests {
    /// Tuist's post-build lines, one of them a commit message shaped like a compiler warning.
    private static let tuistTail = [
        "Sending HTTP request to Tuist:",
        "  - Method: POST",
        "  - Path: /api/projects/<account>/<project>/builds",
        "  - Body: {",
        "  \"commit_message\" : \"fix — tidy",
        "Projects/Application/Sources/App.swift:12:3: warning: a commit-message line, not a diagnostic",
        "  }"
    ]

    @Test("a green build passes up to and including BUILD SUCCEEDED, and Tuist's lines after it do not")
    func greenBuild() {
        // Given: xcodebuild's lines ending in its success marker, then Tuist's tail.
        let xcodebuild = ["Build description signature: abc", "CompileSwift normal arm64 App.swift", "** BUILD SUCCEEDED **"]

        // When: the stream is bounded.
        let admitted = XcodebuildOutputBoundary.bounded(xcodebuild + Self.tuistTail)

        // Then: exactly xcodebuild's lines, marker included.
        #expect(admitted == xcodebuild)
    }

    @Test("a red build keeps its error and the BUILD FAILED marker, and drops what follows")
    func redBuild() {
        // Given: a compile error, the failure marker, then Tuist's tail and its reprint of the error.
        let xcodebuild = [
            "Projects/Application/Sources/App.swift:4:1: error: cannot find 'x' in scope",
            "The following build commands failed:",
            "** BUILD FAILED **"
        ]
        let after = Self.tuistTail + ["Projects/Application/Sources/App.swift:4:1: error: cannot find 'x' in scope"]

        // When: the stream is bounded.
        let admitted = XcodebuildOutputBoundary.bounded(xcodebuild + after)

        // Then: the error reaches xcsift once, from xcodebuild, and the marker closes the stream.
        #expect(admitted == xcodebuild)
    }

    @Test("with no marker at all (a killed or crashed run) every line passes, so no failure is hidden")
    func noMarkerPassesEverything() {
        // Given: a stream cut off before xcodebuild could print its marker.
        let lines = ["CompileSwift normal arm64 App.swift", "Projects/App.swift:4:1: error: boom"] + Self.tuistTail

        // When: the stream is bounded.
        let admitted = XcodebuildOutputBoundary.bounded(lines)

        // Then: nothing was dropped.
        #expect(admitted == lines)
    }

    @Test("a commit-message line shaped like a warning after the marker does NOT pass")
    func warningShapedLineAfterMarkerIsDropped() {
        // Given: a clean build followed by a commit message xcsift would read as a warning.
        let warningShaped = "Projects/Application/Sources/App.swift:12:3: warning: unused variable 'x'"
        let lines = ["** BUILD SUCCEEDED **", "  \"commit_message\" : \"", warningShaped]

        // When: the stream is bounded line by line, as the streaming filter does.
        var boundary = XcodebuildOutputBoundary()
        let decisions = lines.map { boundary.admits($0) }

        // Then: the marker passes and closes the boundary; the warning-shaped line is refused.
        #expect(decisions == [true, false, false])
        #expect(boundary.isPastMarker)
    }

    /// The markers are assembled in the test body, never passed whole as arguments: Swift Testing prints a
    /// parameterized case's arguments, and xcsift reading `swift test` would take a printed
    /// `** TEST FAILED **` for a failed run.
    @Test("the test-run markers close the boundary too",
          arguments: [
              ("TEST", "SUCCEEDED"),
              ("TEST", "FAILED"),
              ("TEST EXECUTE", "SUCCEEDED"),
              ("TEST EXECUTE", "FAILED"),
              ("TEST BUILD", "SUCCEEDED"),
              ("ARCHIVE", "SUCCEEDED"),
              ("BUILD", "INTERRUPTED")
          ])
    func runMarker(action: String, outcome: String) {
        // Given: test output, the marker, then Tuist's upload lines.
        let marker = "** \(action) \(outcome) **"
        let xcodebuild = ["Test case 'AppTests/works()' passed on 'My Mac' (0.001 seconds)", marker]

        // When: the stream is bounded.
        let admitted = XcodebuildOutputBoundary.bounded(xcodebuild + Self.tuistTail)

        // Then: the marker is the last line xcsift reads.
        #expect(admitted == xcodebuild)
    }

    @Test("only a whole marker line counts: look-alikes are ordinary lines",
          arguments: [
              "** BUILD SUCCEEDED",
              "BUILD SUCCEEDED **",
              "** build succeeded **",
              "**  **",
              "note: ** BUILD SUCCEEDED **",
              "** BUILD STARTED **",
              "** SUCCEEDED **",
              "** BUILD  SUCCEEDED **"
          ])
    func lookAlikesAreNotMarkers(line: String) {
        // Given/When/Then:none of these is xcodebuild's terminal marker.
        #expect(!XcodebuildOutputBoundary.isTerminalMarker(line), "'\(line)' must not close the boundary")
    }

    @Test("surrounding whitespace and a carriage return do not hide a marker")
    func markerWithWhitespace() {
        // Given/When/Then:the marker as it can appear with a CR or indentation.
        #expect(XcodebuildOutputBoundary.isTerminalMarker("** BUILD SUCCEEDED **\r"))
        #expect(XcodebuildOutputBoundary.isTerminalMarker("  ** TEST FAILED **  "))
    }
}
