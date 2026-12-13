//
//  AXQueryCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador axquery` — each labelled element's centre and frame as TSV; it runs `manzanero tree`
//  itself and parses with `AXTree`, so it is one allowlistable command.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct AXQueryCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "axquery",
        abstract: "Query the booted sim's accessibility tree by label → element centres in points (TSV)."
    )

    @Argument(help: "Simulator UDID to query (manzanero tree --simulator).")
    var udid: String

    @Argument(help: "Case-insensitive label substring to filter by (default: all labelled elements).")
    var label: String = ""

    func run() async throws {
        // The largest tree manzanero reads, so an element far down a long screen is still listed.
        let json = try await Shell.run("manzanero",
                                       ["tree", "--simulator", udid, "--compact", "--max-nodes", "2048"],
                                       echo: false,
                                       stream: false,
                                       mergeStandardError: false)
        let matches = try AXTree.matches(inTreeJSON: Data(json.utf8), labelContains: label)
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
