//
//  LogStallDetectorTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("LogStallDetector — when a silent test log alerts")
struct LogStallDetectorTests {
    private func minutes(_ value: Int) -> Duration {
        .seconds(value * 60)
    }

    @Test("The threshold is ten minutes")
    func thresholdIsTenMinutes() {
        // Given / When / Then: the fixed bound the spec documents.
        #expect(LogStallDetector.threshold == .seconds(600), "the stall alert fires after ten minutes of silence")
    }

    @Test("No alert before ten minutes of silence")
    func noAlertBeforeThreshold() {
        // Given: a watch whose last line arrived at minute 1.
        var detector = LogStallDetector()
        _ = detector.lineArrived("Test Case 'A' started", at: minutes(1))

        // When: the log is checked just short of ten minutes later.
        let event = detector.check(at: minutes(11) - .seconds(1))

        // Then: nothing is reported.
        #expect(event == nil, "9 min 59 s of silence must not alert")
        #expect(!detector.isStalled)
    }

    @Test("One alert at ten minutes, carrying the silence and the last line")
    func alertAtThreshold() {
        // Given: a watch whose last line arrived at minute 1.
        var detector = LogStallDetector()
        _ = detector.lineArrived("Test Case 'A' started", at: minutes(1))

        // When: the log is checked exactly ten minutes later.
        let event = detector.check(at: minutes(11))

        // Then: the stall is reported once, with the line the log stopped on.
        #expect(event == .stalled(silence: minutes(10), lastLine: "Test Case 'A' started"))
        #expect(detector.isStalled)
    }

    @Test("A run that never writes a line alerts with no last line")
    func silentFromStart() {
        // Given: a watch that has seen no line.
        var detector = LogStallDetector()

        // When: ten minutes pass.
        let event = detector.check(at: minutes(10))

        // Then: the alert says the run has written nothing.
        #expect(event == .stalled(silence: minutes(10), lastLine: nil))
    }

    @Test("The same silence never alerts twice")
    func noRepeatDuringSameSilence() {
        // Given: a log that has already alerted.
        var detector = LogStallDetector()
        _ = detector.check(at: minutes(10))

        // When: the silence goes on, checked again and again.
        let later = [minutes(11), minutes(20), minutes(60)].map { detector.check(at: $0) }

        // Then: none of those checks alerts again.
        #expect(later == [nil, nil, nil], "one stall, one alert")
    }

    @Test("A line after a stall reports the recovery and re-arms the alert")
    func recoveryReArms() {
        // Given: a log that went silent at minute 0 and alerted at minute 10.
        var detector = LogStallDetector()
        _ = detector.check(at: minutes(10))

        // When: a line arrives at minute 14.
        let resumed = detector.lineArrived("Test Case 'B' passed", at: minutes(14))

        // Then: the recovery is reported with the silence it ended, and the detector is armed again.
        #expect(resumed == .resumed(silence: minutes(14)))
        #expect(!detector.isStalled)
        // And: a new ten-minute silence alerts again, quoting the new line.
        #expect(detector.check(at: minutes(23)) == nil)
        #expect(detector.check(at: minutes(24)) == .stalled(silence: minutes(10), lastLine: "Test Case 'B' passed"))
    }

    @Test("A line with no stall reports nothing")
    func lineWithoutStall() {
        // Given: a fresh watch.
        var detector = LogStallDetector()

        // When: lines keep arriving.
        let events = [detector.lineArrived("a", at: minutes(1)), detector.lineArrived("b", at: minutes(9))]

        // Then: no event, and the last line is the newest.
        #expect(events == [nil, nil])
        #expect(detector.lastLine == "b")
    }

    @Test("A poll treats a changed log size as a line and an unchanged one as silence")
    func observeBySize() {
        // Given: a watch, and a log that grows once and then stops.
        var detector = LogStallDetector()
        let tail = Data("Testing started\nTest Case 'C' started\n".utf8)

        // When: polled at minute 1 with new bytes, then at minutes 10 and 11 with the same size.
        let grown = detector.observe(logSize: 40, tail: tail, at: minutes(1))
        let quiet = detector.observe(logSize: 40, tail: tail, at: minutes(10))
        let stalled = detector.observe(logSize: 40, tail: tail, at: minutes(11))
        let resumed = detector.observe(logSize: 90, tail: Data("Test Case 'C' passed\n".utf8), at: minutes(12))

        // Then: the growth is a line, the silence alerts at ten minutes, and new bytes end it.
        #expect(grown == nil && quiet == nil)
        #expect(stalled == .stalled(silence: minutes(10), lastLine: "Test Case 'C' started"))
        #expect(resumed == .resumed(silence: minutes(11)))
        #expect(detector.lastLine == "Test Case 'C' passed")
    }

    @Test("The last line is the last non-blank one, trimmed and cut to the limit")
    func lastLineOfTail() {
        // Given: tails with trailing blank lines, CR line ends, nothing readable, and an over-long line.
        let blankEnd = Data("first\n  second line  \n\n   \n".utf8)
        let crlf = Data("one\r\ntwo\r\n".utf8)
        let empty = Data("\n \n".utf8)
        let long = Data(String(repeating: "x", count: LogStallDetector.lastLineLimit + 5).utf8)

        // When / Then: each reads as the alert would quote it.
        #expect(LogStallDetector.lastLine(inTail: blankEnd) == "second line")
        #expect(LogStallDetector.lastLine(inTail: crlf) == "two")
        #expect(LogStallDetector.lastLine(inTail: empty) == nil)
        let cut = LogStallDetector.lastLine(inTail: long)
        #expect(cut?.count == LogStallDetector.lastLineLimit + 1 && cut?.hasSuffix("…") == true)
    }

    @Test("A tail that starts inside a character still yields its last line")
    func tailCutInsideCharacter() {
        // Given: a tail whose first byte is the second half of "é", the read having cut it.
        let tail = Data([0xA9]) + Data("t\nTest Case 'D' started\n".utf8)

        // When: its last line is read.
        let line = LogStallDetector.lastLine(inTail: tail)

        // Then: the partial first line is dropped and the last line reads whole.
        #expect(line == "Test Case 'D' started")
    }
}
