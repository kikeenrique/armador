//
//  ArmadorJSON.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The one JSON shape armador writes its own files in — the run record (`build/TestRun-<label>.json`)
//  and the session files (`build/TestSession.json`, `build/TestSession-passes.json`): pretty-printed with
//  sorted keys, so a file diffs cleanly and two writes of the same value are byte-identical, and dates as
//  UTC ISO-8601 (`2026-09-28T10:15:00Z`). Reading uses the matching date strategy.
//

import Foundation

public enum ArmadorJSON {
    public static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    /// The value as a document ending in a newline.
    public static func data(_ value: some Encodable) throws -> Data {
        try encoder().encode(value) + Data("\n".utf8)
    }
}
