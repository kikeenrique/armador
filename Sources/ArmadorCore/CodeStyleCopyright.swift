//
//  CodeStyleCopyright.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Who the header's copyright line names and the sentence after the name, from the app's `mise.toml`
/// `[env]`.
///
/// armador is a public tool, so it carries neither: the owner has no default, and a header is never
/// written or accepted with an empty or placeholder owner. The only way to build a value checks it.
public struct CodeStyleCopyright: Equatable, Sendable {
    /// The variable that names the copyright holder.
    public static let ownerVariable = "COPYRIGHT_OWNER"
    /// The variable that holds the sentence after the owner.
    public static let noticeVariable = "COPYRIGHT_NOTICE"
    /// The notice when `COPYRIGHT_NOTICE` is unset or blank.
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

    /// The copyright in `environment`: `COPYRIGHT_OWNER`, required, and `COPYRIGHT_NOTICE`, else
    /// ``defaultNotice``.
    public static func fromEnvironment(_ environment: [String: String] = ProcessInfo.processInfo.environment)
        throws(CodeStyleHeaderError) -> CodeStyleCopyright {
        try CodeStyleCopyright(owner: environment[ownerVariable] ?? "",
                               notice: environment[noticeVariable] ?? defaultNotice)
    }

    /// The header's copyright line for `year`. An owner that ends in a period ("Example Inc.") closes
    /// the sentence itself, so no second one is added.
    public func line(year: Int) -> String {
        let sentence = owner.hasSuffix(".") ? owner : "\(owner)."
        return "//  Copyright \u{00A9} \(year) \(sentence) \(notice)"
    }
}
