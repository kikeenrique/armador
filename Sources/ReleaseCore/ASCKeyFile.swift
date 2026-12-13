//
//  ASCKeyFile.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The on-disk (Fastlane-shaped) credential file — key id + issuer id, never the key material.
/// Internal, not private, only because it lives in its own file.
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
