//
//  GitHubCLIClient.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  ``GitHubClient`` over the `gh` CLI, which authenticates from `GH_TOKEN` (the workflow step sets it to
//  the job's token). This type builds each `gh` argument list and reads what comes back; running the
//  process is the injected ``Runner`` — `Shell.run` in the executable, a recorded fake in the tests.
//
//  A listing is paginated (`--paginate`) and printed as ONE JSON document per line with `--jq '… | @json'`:
//  `@json` makes each item a string, which gh prints raw, so a body's own newlines stay escaped inside its
//  line and the pages never run together. A request body goes on stdin (`--input -`) as JSON, so no
//  comment text is ever passed as an argument.
//

import Foundation

public struct GitHubCLIClient: GitHubClient {
    /// Runs `gh <arguments>` with `input` on stdin (or none) and returns its stdout.
    public typealias Runner = (_ arguments: [String], _ input: Data?) async throws -> Data

    /// `owner/name`.
    public let repository: String
    let runner: Runner

    public init(repository: String, runner: @escaping Runner) {
        self.repository = repository
        self.runner = runner
    }

    public func jobs(runID: String, attempt: Int) async throws -> [GitHubJob] {
        try await lines([
            "api",
            "repos/\(repository)/actions/runs/\(runID)/attempts/\(attempt)/jobs",
            "--paginate",
            "--jq",
            ".jobs[] | {name, html_url} | @json"
        ])
        .map { try decode(GitHubJob.self, $0) }
    }

    public func openPullRequests(head branch: String) async throws -> [Int] {
        try await lines([
            "pr",
            "list",
            "--repo",
            repository,
            "--head",
            branch,
            "--state",
            "open",
            "--json",
            "number",
            "--jq",
            ".[].number"
        ])
        .map { line in
            guard let number = Int(line) else {
                throw CICommentError.github("gh pr list printed \(line), not a PR number")
            }
            return number
        }
        .sorted()
    }

    public func comments(issue: Int) async throws -> [GitHubComment] {
        try await lines([
            "api",
            "repos/\(repository)/issues/\(issue)/comments",
            "--paginate",
            "--jq",
            ".[] | {id, body, updated_at, user: {login: .user.login}} | @json"
        ])
        .map { try decode(GitHubComment.self, $0) }
    }

    public func comment(id: Int) async throws -> GitHubComment {
        try await decode(GitHubComment.self, run(["api", "repos/\(repository)/issues/comments/\(id)"]))
    }

    public func createComment(issue: Int, body: String) async throws -> GitHubComment {
        let arguments = ["api", "--method", "POST", "repos/\(repository)/issues/\(issue)/comments", "--input", "-"]
        let output = try await run(arguments, input: requestBody(body))
        return try decode(GitHubComment.self, output)
    }

    public func updateComment(id: Int, body: String) async throws -> GitHubComment {
        let arguments = ["api", "--method", "PATCH", "repos/\(repository)/issues/comments/\(id)", "--input", "-"]
        let output = try await run(arguments, input: requestBody(body))
        return try decode(GitHubComment.self, output)
    }

    public func deleteComment(id: Int) async throws {
        _ = try await run(["api", "--method", "DELETE", "repos/\(repository)/issues/comments/\(id)"])
    }

    /// `{"body": …}`.
    func requestBody(_ body: String) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["body": body])
    }

    func run(_ arguments: [String], input: Data? = nil) async throws -> Data {
        do {
            return try await runner(arguments, input)
        } catch let error as CICommentError {
            throw error
        } catch {
            throw CICommentError.github("gh \(arguments.prefix(3).joined(separator: " ")) failed: \(error)")
        }
    }

    /// The non-empty lines of a call's output. Split on `\n` alone: a body may carry a raw U+2028, which
    /// `Character.isNewline` would also split on, cutting a JSON document in two.
    func lines(_ arguments: [String]) async throws -> [String] {
        let text = try await String(data: run(arguments), encoding: .utf8) ?? ""
        return text.components(separatedBy: "\n")
            .map { $0.hasSuffix("\r") ? String($0.dropLast()) : $0 }
            .filter { !$0.isEmpty }
    }

    func decode<T: Decodable>(_ type: T.Type, _ line: String) throws -> T {
        try decode(type, Data(line.utf8))
    }

    func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw CICommentError.github("gh returned a \(type) that did not read: \(error)")
        }
    }
}
