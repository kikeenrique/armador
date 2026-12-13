//
//  GitHubComment.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  An issue comment as the GitHub REST API returns it — the four fields the PR comment's poster
//  (``CICommentPoster``) reads: the id, the body, when it was last updated (compared as the API's own
//  string, so a concurrent edit is seen without parsing a date), and the author's login. Pure.
//

public struct GitHubComment: Sendable, Equatable, Decodable {
    public struct User: Sendable, Equatable, Decodable {
        public let login: String

        public init(login: String) {
            self.login = login
        }
    }

    enum CodingKeys: String, CodingKey {
        case id
        case body
        case updatedAt = "updated_at"
        case user
    }

    /// The login every comment the workflows' `GITHUB_TOKEN` writes carries.
    public static let actionsBot = "github-actions[bot]"

    public let id: Int
    public let body: String
    public let updatedAt: String
    public let user: User

    public init(id: Int, body: String, updatedAt: String, user: User) {
        self.id = id
        self.body = body
        self.updatedAt = updatedAt
        self.user = user
    }

    /// Whether this is the commit's CI comment: written by the Actions bot, its body starting with the
    /// commit's title (``CIComment/titlePrefix(sha:)``).
    public func isCIComment(sha: String) -> Bool {
        user.login == Self.actionsBot && body.hasPrefix(CIComment.titlePrefix(sha: sha))
    }
}
