//
//  CrashReportTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// `armador crashes`: the `.ips` decoder over hand-written reports, the `--since` window, and the
/// grouping and lines of the digest.
@Suite("CrashReport, CrashWindow and CrashDigest")
struct CrashReportTests {
    private static let home = "/home/example"

    /// A synthetic two-part report: one metadata line, then the body.
    private static func ips(process: String = "ExampleApp",
                            bundleID: String? = "com.example.app",
                            timestamp: String = "2026-01-02 10:00:00.00 +0000",
                            platform: Int = 1,
                            path: String = "/Applications/ExampleApp.app/Contents/MacOS/ExampleApp",
                            signal: String = "SIGABRT",
                            topSymbol: String = "ExampleApp.boom()") -> String {
        let bundle = bundleID.map { #""bundleID":"\#($0)","# } ?? ""
        let metadata = #"{"app_name":"\#(process)",\#(bundle)"bug_type":"309","os_version":"macOS 99.1 (99A1)","#
            + #""platform":\#(platform),"timestamp":"\#(timestamp)"}"#
        let body = """
        {
          "procName": "\(process)",
          "procPath": "\(path)",
          "exception": { "type": "EXC_CRASH", "signal": "\(signal)" },
          "faultingThread": 1,
          "threads": [
            { "frames": [ { "imageIndex": 0, "imageOffset": 1 } ] },
            { "frames": [
              { "imageIndex": 1, "imageOffset": 4096 },
              { "imageIndex": 0, "imageOffset": 16, "symbol": "\(topSymbol)" },
              { "imageIndex": 0, "imageOffset": 32, "symbol": "main" }
            ] }
          ],
          "usedImages": [ { "name": "ExampleApp" }, { "name": "libsystem_kernel.dylib" } ]
        }
        """
        return metadata + "\n" + body
    }

    private static func date(_ text: String) -> Date {
        ISO8601DateFormatter().date(from: text) ?? .distantPast
    }

    @Test("a report decodes its process, signature, location and faulting frames")
    func decodes() throws {
        // Given/When: a report of a Mac app.
        let report = try #require(try CrashReport.decode(Self.ips(), homeDirectory: Self.home))

        // Then: the fields, the frames of the faulting thread (an unsymbolicated one by image and offset),
        // and a signature on the first symbolicated frame.
        #expect(report.process == "ExampleApp")
        #expect(report.bundleIdentifier == "com.example.app")
        #expect(report.date == Self.date("2026-01-02T10:00:00Z"))
        #expect(report.location == .mac)
        #expect(report.frames == ["libsystem_kernel.dylib + 4096", "ExampleApp.boom()", "main"])
        #expect(report.signature == "EXC_CRASH (SIGABRT) at ExampleApp.boom()")
    }

    @Test("a simulator process is located by its platform, and its path masks the home folder and the UDID")
    func simulatorPath() throws {
        // Given: a process inside an iOS simulator device.
        let path = Self.home + "/Library/Developer/CoreSimulator/Devices/"
            + "01234567-89AB-CDEF-0123-456789ABCDEF/data/Containers/Bundle/Application/"
            + "FEDCBA98-7654-3210-FEDC-BA9876543210/ExampleApp.app/ExampleApp"

        // When: it is decoded.
        let report = try #require(try CrashReport.decode(Self.ips(platform: 7, path: path), homeDirectory: Self.home))

        // Then: a simulator of iOS, the path with `~`, `<device>` and `<id>`.
        #expect(report.location == .simulator(platform: "iOS"))
        #expect(report.displayPath == "~/Library/Developer/CoreSimulator/Devices/<device>/data/Containers/Bundle/"
            + "Application/<id>/ExampleApp.app/ExampleApp")
    }

    @Test("a report older than the window is skipped, and a file that is not the shape throws")
    func windowAndUnreadable() throws {
        // Given/When/Then: a report before the window's start reads as nil; plain text throws.
        #expect(try CrashReport.decode(Self.ips(),
                                       homeDirectory: Self.home,
                                       notBefore: Self.date("2026-01-03T00:00:00Z")) == nil)
        #expect(throws: CrashReportError.self) {
            try CrashReport.decode("not a report", homeDirectory: Self.home)
        }
    }

    @Test("--since reads minutes, hours and days, and refuses anything else", arguments: [
        ("90m", 5400.0 as Double?), ("24h", 86400), ("7d", 604_800), ("0h", nil), ("1w", nil), ("h", nil)
    ])
    func window(text: String, seconds: Double?) {
        // Given/When/Then: the window's length, or nil.
        #expect(CrashWindow(text)?.seconds == seconds)
    }

    @Test("the digest groups the app's crashes by signature and lists other simulator processes apart")
    func digest() throws {
        // Given: two identical crashes of the app, one of another signature, a simulator service and a
        // Mac process that is neither.
        let reports = try [
            Self.ips(timestamp: "2026-01-02 10:00:00.00 +0000"),
            Self.ips(timestamp: "2026-01-02 11:30:00.00 +0000"),
            Self.ips(timestamp: "2026-01-02 12:00:00.00 +0000", signal: "SIGSEGV", topSymbol: "ExampleApp.other()"),
            Self.ips(process: "exampled", bundleID: nil, platform: 7, path: "/usr/libexec/exampled", topSymbol: "serve"),
            Self.ips(process: "Unrelated", bundleID: "com.example.unrelated", topSymbol: "run")
        ].compactMap { try CrashReport.decode($0, homeDirectory: Self.home) }
        let window = try #require(CrashWindow("24h"))

        // When: the digest is made for the app, with the simulator services.
        let digest = CrashDigest(reports: reports,
                                 bundleIdentifiers: ["com.example.app"],
                                 processes: [],
                                 window: window,
                                 since: Self.date("2026-01-02T00:00:00Z"),
                                 includeSimulatorServices: true,
                                 frameLimit: 2,
                                 unreadable: 1,
                                 notRead: 3)
        let lines = digest.lines(timeZone: TimeZone(identifier: "UTC") ?? .current)

        // Then: the larger group first with its span, the frames cut to the limit, the service apart,
        // and the totals; the unrelated Mac process appears nowhere.
        #expect(digest.appCrashCount == 3)
        #expect(digest.appCrashes.map(\.count) == [2, 1])
        #expect(digest.simulatorServices?.map(\.process) == ["exampled"])
        #expect(lines.contains("✗ ExampleApp — EXC_CRASH (SIGABRT) at ExampleApp.boom() ×2, 2026-01-02 10:00 → 2026-01-02 11:30"))
        #expect(lines.contains("    1 ExampleApp.boom()") && !lines.contains("    2 main"))
        #expect(lines.contains { $0.hasPrefix("· exampled — EXC_CRASH (SIGABRT) at serve ×1") })
        #expect(!lines.contains { $0.contains("Unrelated") })
        #expect(lines.last == "totals: 3 crash(es) of the app in 2 group(s), 1 of other simulator processes; "
            + "5 report(s) in the window, 1 unreadable, 3 .crash not read")
    }

    @Test("no crash of the app says so, and the JSON carries the empty list")
    func noCrash() throws {
        // Given/When: a digest with no report.
        let window = try #require(CrashWindow("90m"))
        let digest = CrashDigest(reports: [],
                                 bundleIdentifiers: [],
                                 processes: ["ExampleApp"],
                                 window: window,
                                 since: Self.date("2026-01-02T00:00:00Z"),
                                 includeSimulatorServices: false,
                                 frameLimit: 5,
                                 unreadable: 0,
                                 notRead: 0)

        // Then: the closing line, and a JSON report without the simulator key.
        #expect(digest.lines(timeZone: TimeZone(identifier: "UTC") ?? .current)
            .contains("✓ no crash of ExampleApp since 2026-01-02 00:00"))
        let json = try digest.jsonReport()
        #expect(json.contains(#""appCrashes" : ["#) && !json.contains("simulatorServices"))
    }
}
