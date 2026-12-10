//
//  ASCDeveloperKey.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// The App Store Connect key the developer's own `config.toml` names (`[app_store_connect]`), the file's
/// values alone: ``ASCCredentials`` decides whether the environment outranks them, so the file's issuer is
/// never paired with the environment's key id.
public struct ASCDeveloperKey: Equatable, Sendable {
    /// `key_id`; nil when the file leaves it out.
    public let keyID: String?
    /// `issuer_id`; nil when the file leaves it out.
    public let issuerID: String?
    /// `key_path`, a leading `~/` already expanded; nil when the file leaves it out.
    public let keyPath: String?
    /// Where the file is, for a message that names it.
    public let file: String

    public init(keyID: String?, issuerID: String?, keyPath: String?, file: String) {
        self.keyID = keyID
        self.issuerID = issuerID
        self.keyPath = keyPath
        self.file = file
    }
}
