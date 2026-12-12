//
//  CodeStyleCopyright.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Who the header's copyright line names and the sentence after the name, from the environment, the
/// developer's armador file and the app's Tuist `organizationName`
/// (``resolve(organizationName:environment:file:app:)``).
///
/// armador is a public tool, so it carries neither: the owner has no default, and a header is never
/// written or accepted with an empty or placeholder owner. The only way to build a value checks it.
public struct CodeStyleCopyright: Equatable, Sendable {
    /// The notice when neither source gives one.
    public static let defaultNotice = "All rights reserved."

    /// The copyright holder, trimmed and never empty.
    public let owner: String
    /// The sentence after the owner, trimmed and never empty.
    public let notice: String

    /// `owner` and `notice`, trimmed; a blank notice is ``defaultNotice``. A blank owner throws
    /// ``CodeStyleHeaderError/missingOwner``.
    public init(owner: String, notice: String = defaultNotice) throws(CodeStyleHeaderError) {
        let trimmedOwner = owner.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedOwner.isEmpty else {
            throw .missingOwner
        }
        let trimmedNotice = notice.trimmingCharacters(in: .whitespacesAndNewlines)
        self.owner = trimmedOwner
        self.notice = trimmedNotice.isEmpty ? Self.defaultNotice : trimmedNotice
    }

    /// The variable that overrides every other source of the owner.
    public static let ownerVariable = DeveloperSetting.copyrightOwner.variable
    /// The variable that overrides every other source of the notice.
    public static let noticeVariable = DeveloperSetting.copyrightNotice.variable

    /// The copyright for the app named `app` (nil: no gathered facts) whose Tuist `organizationName` is
    /// `organizationName`, with the developer's armador `file` (nil: none). The owner is `COPYRIGHT_OWNER`,
    /// else `[app.<app>] copyright_owner`, else `organizationName`, else `[general] copyright_owner`,
    /// required; the notice is `COPYRIGHT_NOTICE`, else the app's table, else `[general]`, else
    /// ``defaultNotice`` (``DeveloperConfig/resolve(_:environment:file:app:organizationName:)``).
    public static func resolve(organizationName: String?,
                               environment: [String: String],
                               file: DeveloperConfigFile? = nil,
                               app: String? = nil) throws(CodeStyleHeaderError) -> CodeStyleCopyright {
        let owner = DeveloperConfig.resolve(.copyrightOwner, environment: environment, file: file, app: app,
                                            organizationName: organizationName)
        let notice = DeveloperConfig.resolve(.copyrightNotice, environment: environment, file: file, app: app)
        return try CodeStyleCopyright(owner: owner?.value ?? "", notice: notice?.value ?? defaultNotice)
    }

    /// The header's copyright line for `year`. An owner that ends in a period ("Example Inc.") closes
    /// the sentence itself, so no second one is added.
    public func line(year: Int) -> String {
        let sentence = owner.hasSuffix(".") ? owner : "\(owner)."
        return "//  Copyright \u{00A9} \(year) \(sentence) \(notice)"
    }
}
