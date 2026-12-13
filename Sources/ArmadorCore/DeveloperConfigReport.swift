//
//  DeveloperConfigReport.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What `armador config` prints and writes: each setting with where its value comes from, and the
/// template `--init` writes.
public enum DeveloperConfigReport {
    /// The file `--init` writes: every kind of table, every key present and empty, the app's table
    /// commented out. Valid TOML that ``DeveloperConfigFile`` accepts.
    public static let template = """
    # armador's settings of the developer, outside every repository: $XDG_CONFIG_HOME/armador/config.toml,
    # by default ~/.config/armador/config.toml. The variable named beside a key wins over it, so CI, which
    # has no such file, sets the variables instead. A blank value counts as unset. `armador config` shows
    # what applies and where each value comes from; `armador config get <key>` prints one value.

    [general]
    # The signing team of every archive and export (DEVELOPMENT_TEAM wins).
    team = ""
    # The name in the Swift file header's copyright line (COPYRIGHT_OWNER wins, then an app's table, then
    # the app's Tuist organizationName).
    copyright_owner = ""
    # Replaces the header's licence line verbatim; unset, the line follows the repository's licence file
    # (COPYRIGHT_NOTICE wins).
    copyright_notice = ""

    # One app's values, over [general]. The name is the app's default scheme, quoted when a bare key
    # cannot hold it ([app."My App"]). It takes team, copyright_owner and copyright_notice.
    # [app.Example]
    # team = ""
    # copyright_owner = ""
    # copyright_notice = ""

    # armador's own release only, never an app's: it takes sign_identity and notary_profile alone.
    [armador]
    # The Developer ID Application certificate's SHA-1 hash or full name (ARMADOR_SIGN_IDENTITY wins).
    sign_identity = ""
    # The notarytool keychain profile (ARMADOR_NOTARY_PROFILE wins).
    notary_profile = ""

    """

    /// One line per setting, `<key>: <value or "set"> (<source>)`, resolved from `environment`, the file
    /// (nil: none) and the app named `app` (nil: no gathered facts) with its `organizationName`. The team,
    /// sign identity and notary profile are account-specific: only that they are set is printed.
    public static func lines(environment: [String: String],
                             file: DeveloperConfigFile?,
                             app: String?,
                             organizationName: String?) -> [String] {
        DeveloperSetting.allCases.map { setting in
            let resolved = DeveloperConfig.resolve(setting,
                                                   environment: environment,
                                                   file: file,
                                                   app: app,
                                                   organizationName: organizationName)
            guard let resolved else {
                return setting == .copyrightNotice
                    ? "\(setting.key): unset (the licence line follows the repository's licence file)"
                    : "\(setting.key): unset"
            }
            return "\(setting.key): \(setting.isSecret ? "set" : resolved.value) (\(resolved.source))"
        }
    }
}
