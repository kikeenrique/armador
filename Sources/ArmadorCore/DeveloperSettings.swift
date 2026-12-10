//
//  DeveloperSettings.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// The developer's own facts, each from the environment or the developer's `config.toml`
/// (``DeveloperConfig/resolve(environment:fileText:organizationName:)``). Never written to
/// `build/armador.json`.
public struct DeveloperSettings: Equatable, Sendable {
    /// The signing team.
    public var team: String?
    /// The App Store Connect API key id.
    public var ascKeyID: String?
    /// The App Store Connect issuer id, which belongs to ``ascKeyID``.
    public var ascIssuerID: String?
    /// The App Store Connect `.p8` key, `~/` expanded.
    public var ascKeyPath: String?
    /// The developer's organisation.
    public var organization: String?
    /// The name in the Swift file header's copyright line.
    public var copyrightOwner: String?
    /// The sentence after the owner in that line.
    public var copyrightNotice: String?

    public init(team: String? = nil,
                ascKeyID: String? = nil,
                ascIssuerID: String? = nil,
                ascKeyPath: String? = nil,
                organization: String? = nil,
                copyrightOwner: String? = nil,
                copyrightNotice: String? = nil) {
        self.team = team
        self.ascKeyID = ascKeyID
        self.ascIssuerID = ascIssuerID
        self.ascKeyPath = ascKeyPath
        self.organization = organization
        self.copyrightOwner = copyrightOwner
        self.copyrightNotice = copyrightNotice
    }
}
