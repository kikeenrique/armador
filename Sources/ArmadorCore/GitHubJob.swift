//
//  GitHubJob.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  A workflow job as the GitHub REST API's run-attempt jobs list returns it — its display name and the
//  URL of its log page, which the PR comment links from the job's status line. Pure.
//

public struct GitHubJob: Sendable, Equatable, Decodable {
    enum CodingKeys: String, CodingKey {
        case name
        case htmlURL = "html_url"
    }

    public let name: String
    public let htmlURL: String?

    public init(name: String, htmlURL: String?) {
        self.name = name
        self.htmlURL = htmlURL
    }
}
