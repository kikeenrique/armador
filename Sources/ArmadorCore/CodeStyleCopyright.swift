//
//  CodeStyleCopyright.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Who the header's copyright line names and the sentence after the name: the app's Tuist
/// `organizationName`, else `COPYRIGHT_OWNER`; the notice `COPYRIGHT_NOTICE`, else the default.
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

    /// The variable naming the owner when the app's manifest names none; per developer, so it is set in
    /// the developer's own mise configuration, never in an app's `mise.toml`.
    public static let ownerVariable = "COPYRIGHT_OWNER"
    /// The variable holding the notice; blank or unset is ``defaultNotice``.
    public static let noticeVariable = "COPYRIGHT_NOTICE"

    /// The copyright for an app whose Tuist `organizationName` is `organizationName`: the owner is that
    /// name when set and not blank, else `COPYRIGHT_OWNER` in `environment`, required; the notice is
    /// `COPYRIGHT_NOTICE`, else ``defaultNotice``.
    public static func resolve(organizationName: String?,
                               environment: [String: String]) throws(CodeStyleHeaderError) -> CodeStyleCopyright {
        let fromApp = organizationName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let owner = fromApp.isEmpty ? environment[ownerVariable] ?? "" : fromApp
        return try CodeStyleCopyright(owner: owner, notice: environment[noticeVariable] ?? defaultNotice)
    }

    /// The header's copyright line for `year`. An owner that ends in a period ("Example Inc.") closes
    /// the sentence itself, so no second one is added.
    public func line(year: Int) -> String {
        let sentence = owner.hasSuffix(".") ? owner : "\(owner)."
        return "//  Copyright \u{00A9} \(year) \(sentence) \(notice)"
    }
}
