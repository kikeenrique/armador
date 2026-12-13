//
//  ArmadorJSON.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The one JSON shape armador writes its own files in (the run record, the session file): sorted
/// keys, so a file diffs cleanly and two writes of one value are byte-identical, and UTC ISO-8601
/// dates.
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
