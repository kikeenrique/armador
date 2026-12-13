//
//  CodeStyleCopyright.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Who the header's copyright line names, and the notice that may replace its licence line, from the
/// environment, the developer's armador file and the app's Tuist `organizationName`
/// (``resolve(organizationName:environment:file:app:)``).
///
/// armador is a public tool, so it carries no owner: the owner has no default, and a header is never
/// written or accepted with an empty or placeholder owner. The only way to build a value checks it.
public struct CodeStyleCopyright: Equatable, Sendable {
    /// The variable that overrides every other source of the owner.
    public static let ownerVariable = DeveloperSetting.copyrightOwner.variable
    /// The variable that overrides every other source of the notice.
    public static let noticeVariable = DeveloperSetting.copyrightNotice.variable

    /// The copyright holder, trimmed and never empty.
    public let owner: String
    /// The text that replaces the licence line verbatim, trimmed; nil when the line follows the
    /// repository's licence file (``CodeStyleLicence``).
    public let notice: String?

    /// `owner` and `notice`, trimmed; a blank notice is nil. A blank owner throws
    /// ``CodeStyleHeaderError/missingOwner``.
    public init(owner: String, notice: String? = nil) throws(CodeStyleHeaderError) {
        let trimmedOwner = owner.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedOwner.isEmpty else {
            throw .missingOwner
        }
        let trimmedNotice = notice?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.owner = trimmedOwner
        self.notice = trimmedNotice.isEmpty ? nil : trimmedNotice
    }

    /// The copyright for the app named `app` (nil: no gathered facts) whose Tuist `organizationName` is
    /// `organizationName`, with the developer's armador `file` (nil: none). The owner is `COPYRIGHT_OWNER`,
    /// else `[app.<app>] copyright_owner`, else `organizationName`, else `[general] copyright_owner`,
    /// required; the notice is `COPYRIGHT_NOTICE`, else the app's table, else `[general]`, else nil
    /// (``DeveloperConfig/resolve(_:environment:file:app:organizationName:)``).
    public static func resolve(organizationName: String?,
                               environment: [String: String],
                               file: DeveloperConfigFile? = nil,
                               app: String? = nil) throws(CodeStyleHeaderError) -> CodeStyleCopyright {
        let owner = DeveloperConfig.resolve(.copyrightOwner,
                                            environment: environment,
                                            file: file,
                                            app: app,
                                            organizationName: organizationName)
        let notice = DeveloperConfig.resolve(.copyrightNotice, environment: environment, file: file, app: app)
        return try CodeStyleCopyright(owner: owner?.value ?? "", notice: notice?.value)
    }

    /// The header's copyright line for `year`.
    public func line(year: Int) -> String {
        "//  Copyright \u{00A9} \(year) \(owner)"
    }

    /// The header's licence line: the notice when one is set, else the line `licence` gives.
    public func licenceLine(for licence: CodeStyleLicence) -> String {
        "//  " + (notice ?? licence.line)
    }
}
