//
//  ASCKeyFile.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// The on-disk (Fastlane-shaped) credential file — key id + issuer id, never the key material.
///
/// Widened from `private` to `internal` when it moved out of `ASCCredentials.swift`
/// (one entity per file); it stays module-internal.
struct ASCKeyFile: Decodable {
    enum CodingKeys: String, CodingKey {
        case keyID = "key_id"
        case issuerID = "issuer_id"
        case keyFilePath = "key_filepath"
    }

    let keyID: String
    let issuerID: String
    let keyFilePath: String?
}
