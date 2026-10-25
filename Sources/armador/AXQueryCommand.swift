//
//  AXQueryCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador axquery` — each labelled element's tap centre as TSV, ready for `axe tap`; it runs
//  `axe describe-ui` itself and parses with `AXTree`, so it is one allowlistable command.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct AXQueryCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "axquery",
        abstract: "Query the booted sim's accessibility tree by label → tap coordinates (TSV)."
    )

    @Argument(help: "Simulator UDID to query (axe describe-ui --udid).")
    var udid: String

    @Argument(help: "Case-insensitive AXLabel substring to filter by (default: all labelled elements).")
    var label: String = ""

    func run() async throws {
        let json = try await Shell.run("axe", ["describe-ui", "--udid", udid], echo: false, stream: false)
        let matches = try AXTree.matches(inDescribeUIJSON: Data(json.utf8), labelContains: label)
        // The TSV is data, so a raw `print`: a timestamp column would break every consumer.
        for match in matches {
            print(match.tsvRow)
        }
        if matches.isEmpty {
            let suffix = label.isEmpty ? "" : " matching \"\(label)\""
            ArmadorLog.diagnostics.warning("axquery: no labelled elements\(suffix)")
        }
    }
}
