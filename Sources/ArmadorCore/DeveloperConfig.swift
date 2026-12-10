//
//  DeveloperConfig.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// The developer's own configuration, outside every repository: `$XDG_CONFIG_HOME/armador/config.toml`,
/// by default `~/.config/armador/config.toml`. It holds what belongs to the developer, not to an app:
///
/// ```toml
/// [signing]
/// team = "ABCDE12345"
///
/// [app_store_connect]
/// key_id = "KEY1234567"
/// issuer_id = "00000000-0000-0000-0000-000000000000"
/// key_path = "~/.appstoreconnect/private_keys/AuthKey_KEY1234567.p8"
///
/// [organization]
/// name = "Example Ltd"
///
/// [copyright]
/// owner = "Example Ltd"
/// notice = "All rights reserved."
/// ```
///
/// A variable of the environment wins over the file, so CI, which has no such file, keeps its secrets.
public enum DeveloperConfig {
    /// The variable that moves the configuration folder.
    public static let configHomeVariable = "XDG_CONFIG_HOME"
    /// The variable holding the home folder, for the default location and `~/` in `key_path`.
    public static let homeVariable = "HOME"

    /// Every table and key the file may hold.
    public static let keys: [String: Set<String>] = [
        "signing": ["team"],
        "app_store_connect": ["key_id", "issuer_id", "key_path"],
        "organization": ["name"],
        "copyright": ["owner", "notice"]
    ]

    /// The file's path in `environment`; nil when neither `XDG_CONFIG_HOME` nor `HOME` is set.
    public static func path(environment: [String: String]) -> String? {
        if let configHome = nonBlank(environment[configHomeVariable]) {
            return configHome + "/armador/config.toml"
        }
        return nonBlank(environment[homeVariable]).map { $0 + "/.config/armador/config.toml" }
    }

    /// The developer's settings: each from `environment` when set and not blank, else from `fileText`
    /// (nil when there is no file). The API key id and issuer id travel together: when `ASC_KEY_ID` is
    /// set both come from the environment, so a file's issuer never pairs with another key. The copyright
    /// owner is `COPYRIGHT_OWNER`, else the app's Tuist `organizationName`, else the file's owner, else
    /// the file's organisation.
    public static func resolve(environment: [String: String],
                               fileText: String?,
                               organizationName: String? = nil) throws(DeveloperConfigError) -> DeveloperSettings {
        let file = try fileText.map { text throws(DeveloperConfigError) in try validated(text) }
        func fromFile(_ table: String, _ key: String) -> String? {
            nonBlank(file?.value(table, key))
        }
        let home = nonBlank(environment[homeVariable])
        var settings = DeveloperSettings()
        settings.team = nonBlank(environment["DEVELOPMENT_TEAM"]) ?? fromFile("signing", "team")
        if let keyID = nonBlank(environment["ASC_KEY_ID"]) {
            settings.ascKeyID = keyID
            settings.ascIssuerID = nonBlank(environment["ASC_ISSUER_ID"])
        } else {
            settings.ascKeyID = fromFile("app_store_connect", "key_id")
            settings.ascIssuerID = fromFile("app_store_connect", "issuer_id")
        }
        settings.ascKeyPath = nonBlank(environment["ASC_P8_PATH"])
            ?? fromFile("app_store_connect", "key_path").map { expandingHome($0, home: home) }
        settings.organization = fromFile("organization", "name")
        settings.copyrightOwner = nonBlank(environment["COPYRIGHT_OWNER"])
            ?? nonBlank(organizationName)
            ?? fromFile("copyright", "owner")
            ?? settings.organization
        settings.copyrightNotice = nonBlank(environment["COPYRIGHT_NOTICE"]) ?? fromFile("copyright", "notice")
        return settings
    }

    /// The file `text` holds, refused when it names a table or key armador does not read.
    public static func validated(_ text: String) throws(DeveloperConfigError) -> DeveloperConfigFile {
        let file = try DeveloperConfigFile(text: text)
        for entry in file.entries {
            guard let known = keys[entry.table] else {
                throw .unknown(line: entry.line, name: entry.table.isEmpty ? entry.key : "[\(entry.table)]")
            }
            guard known.contains(entry.key) else {
                throw .unknown(line: entry.line, name: entry.table + "." + entry.key)
            }
        }
        return file
    }

    /// `path` with a leading `~/` replaced by `home`; unchanged without a home.
    static func expandingHome(_ path: String, home: String?) -> String {
        guard path.hasPrefix("~/"), let home else {
            return path
        }
        return home + path.dropFirst(1)
    }

    private static func nonBlank(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        return value
    }
}
