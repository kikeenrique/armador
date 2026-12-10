//
//  DeveloperConfigReport.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// What `armador developer-config` prints and writes: each setting with where its value comes from,
/// and the template `--init` writes.
public enum DeveloperConfigReport {
    /// The file `--init` writes: every table and key, each value empty, with a comment saying what it is
    /// and which variable wins over it. Valid TOML that ``DeveloperConfig/validated(_:)`` accepts.
    public static let template = """
    # armador's per-developer settings, outside every repository. A variable of the environment named
    # below wins over its key here, so CI, which has no such file, keeps its secrets.

    [signing]
    # The signing team (DEVELOPMENT_TEAM wins).
    team = ""

    [app_store_connect]
    # The App Store Connect API key id (ASC_KEY_ID wins, and then brings ASC_ISSUER_ID with it).
    key_id = ""
    # The issuer id of that key.
    issuer_id = ""
    # The .p8 key file; `~/` is the home folder (ASC_P8_PATH wins).
    key_path = ""

    [organization]
    # The developer's organisation: the copyright owner when the app's manifest names none.
    name = ""

    [copyright]
    # The name in the Swift file header's copyright line, when the app's Tuist organizationName is unset.
    owner = ""
    # The sentence after the owner (default: All rights reserved.).
    notice = ""

    """

    /// The lines describing `environment` and `fileText` (nil: no file) with the app's
    /// `organizationName`: one per setting, `<name>: <value or "set"> (<source>)`. The team, key id and
    /// issuer id are secrets: their value is never printed, only that it is set.
    public static func lines(environment: [String: String],
                             fileText: String?,
                             organizationName: String?) throws(DeveloperConfigError) -> [String] {
        let file = try fileText.map { text throws(DeveloperConfigError) in try DeveloperConfig.validated(text) }
        let settings = try DeveloperConfig.resolve(environment: environment, fileText: fileText,
                                                   organizationName: organizationName)
        func isSet(_ variable: String) -> Bool {
            !(environment[variable] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        func inFile(_ table: String, _ key: String) -> Bool {
            !(file?.value(table, key) ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        func line(_ name: String, _ value: String?, secret: Bool, source: String) -> String {
            guard let value else {
                return "\(name): unset"
            }
            return "\(name): \(secret ? "set" : value) (\(source))"
        }
        let keyFromEnvironment = isSet("ASC_KEY_ID")
        let ownerSource = organizationName.map { !$0.trimmingCharacters(in: .whitespaces).isEmpty } == true
            ? "the app's organizationName"
            : inFile("copyright", "owner") ? "file" : "file, [organization] name"
        return [
            line("team", settings.team, secret: true, source: isSet("DEVELOPMENT_TEAM") ? "environment" : "file"),
            line("app_store_connect.key_id", settings.ascKeyID, secret: true,
                 source: keyFromEnvironment ? "environment" : "file"),
            line("app_store_connect.issuer_id", settings.ascIssuerID, secret: true,
                 source: keyFromEnvironment ? "environment" : "file"),
            line("app_store_connect.key_path", settings.ascKeyPath, secret: false,
                 source: isSet("ASC_P8_PATH") ? "environment" : "file"),
            line("organization.name", settings.organization, secret: false, source: "file"),
            line("copyright.owner", settings.copyrightOwner, secret: false, source: ownerSource),
            line("copyright.notice", settings.copyrightNotice, secret: false, source: "file")
        ]
    }
}
