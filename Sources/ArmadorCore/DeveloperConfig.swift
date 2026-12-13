//
//  DeveloperConfig.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// The developer's one configuration file, outside every repository: `$XDG_CONFIG_HOME/armador/config.toml`,
/// by default `~/.config/armador/config.toml` (``DeveloperConfigFile``):
///
/// ```toml
/// [general]
/// team = "ABCDE12345"
/// copyright_owner = "Example Ltd"
/// copyright_notice = ""
///
/// [app.Example]
/// team = "FGHIJ67890"
/// copyright_owner = "Example Studio"
///
/// [armador]
/// sign_identity = "Developer ID Application: Example Ltd (ABCDE12345)"
/// notary_profile = "example-notary"
/// ```
///
/// `[general]` holds the values for every app; `[app.<name>]` the same keys for the app whose default
/// scheme is `<name>`, over `[general]`; `[armador]` the values of armador's own release alone. The
/// variable of each ``DeveloperSetting`` wins over the file, so CI, which has no such file, sets the
/// variables instead. A blank value counts as unset everywhere.
public enum DeveloperConfig {
    /// The variable that moves the configuration folder.
    public static let configHomeVariable = "XDG_CONFIG_HOME"
    /// The variable holding the home folder, for the default location.
    public static let homeVariable = "HOME"
    /// The file's default location, as messages name it.
    public static let displayPath = "~/.config/armador/config.toml"

    /// The file's path in `environment`; nil when neither `XDG_CONFIG_HOME` nor `HOME` is set.
    public static func path(environment: [String: String]) -> String? {
        if let configHome = nonBlank(environment[configHomeVariable]) {
            return configHome + "/armador/config.toml"
        }
        return nonBlank(environment[homeVariable]).map { $0 + "/.config/armador/config.toml" }
    }

    /// `setting` resolved from `environment`, the file (nil: none) and the app named `app` (nil: no
    /// gathered facts, so only `[general]` applies): its variable, then, for a release key, `[armador]`
    /// alone; for the others `[app.<app>]`, then, for the copyright owner, the app's Tuist
    /// `organizationName`, then `[general]`. Nil when none gives a value that is not blank.
    public static func resolve(_ setting: DeveloperSetting,
                               environment: [String: String],
                               file: DeveloperConfigFile?,
                               app: String?,
                               organizationName: String? = nil) -> DeveloperSettingValue? {
        if let value = nonBlank(environment[setting.variable]) {
            return DeveloperSettingValue(value: value, source: .environment(setting.variable))
        }
        if setting.isArmadorOnly {
            return file?.value(setting, in: .armador).map { DeveloperSettingValue(value: $0, source: .armadorSection) }
        }
        if let app, let value = file?.value(setting, in: .app(app)) {
            return DeveloperSettingValue(value: value, source: .appSection(app))
        }
        if setting == .copyrightOwner, let value = nonBlank(organizationName) {
            return DeveloperSettingValue(value: value, source: .organizationName)
        }
        if let value = file?.value(setting, in: .general) {
            return DeveloperSettingValue(value: value, source: .generalSection)
        }
        return nil
    }

    /// The signing team of the app named `app` (``resolve(_:environment:file:app:organizationName:)``);
    /// unset throws ``SigningTeamError``, which names the file and the variable.
    public static func team(environment: [String: String],
                            file: DeveloperConfigFile?,
                            app: String?) throws(SigningTeamError) -> String {
        guard let team = resolve(.team, environment: environment, file: file, app: app) else {
            throw SigningTeamError()
        }
        return team.value
    }

    private static func nonBlank(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        return value
    }
}
