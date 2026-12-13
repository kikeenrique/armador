//
//  GitHubCLIClientTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("GitHubCLIClient")
struct GitHubCLIClientTests {
    /// The calls a client made, and the canned stdout it gets back.
    final class Recorder {
        var calls: [(arguments: [String], input: Data?)] = []
        var output = Data()
        var failure: Error?
    }

    private func client(_ recorder: Recorder) -> GitHubCLIClient {
        GitHubCLIClient(repository: "owner/repo") { arguments, input in
            recorder.calls.append((arguments, input))
            if let failure = recorder.failure {
                throw failure
            }
            return recorder.output
        }
    }

    @Test("A comment listing is paginated, one JSON document per line, and a raw U+2028 in a body does not split it")
    func listComments() async throws {
        // Given: two comments as `--jq '… | @json'` prints them, the second body carrying a line separator.
        let recorder = Recorder()
        recorder.output = Data(
            ("{\"id\":1,\"body\":\"a\\nb\",\"updated_at\":\"t1\",\"user\":{\"login\":\"github-actions[bot]\"}}\n"
                + "{\"id\":2,\"body\":\"c\u{2028}d\",\"updated_at\":\"t2\",\"user\":{\"login\":\"x\"}}\n").utf8
        )

        // When: the PR's comments are listed.
        let comments = try await client(recorder).comments(issue: 12)

        // Then: both are read, and the call is the paginated issue-comments endpoint.
        #expect(comments.map(\.id) == [1, 2] && comments[0].body == "a\nb" && comments[1].body == "c\u{2028}d")
        #expect(recorder.calls.first?.arguments.prefix(3) == ["api", "repos/owner/repo/issues/12/comments", "--paginate"])
    }

    @Test("A create sends the body as JSON on stdin, never as an argument")
    func create() async throws {
        // Given: the API's answer to the POST.
        let recorder = Recorder()
        recorder.output = Data(#"{"id":9,"body":"hi","updated_at":"t","user":{"login":"github-actions[bot]"}}"#.utf8)

        // When: a comment is created.
        let comment = try await client(recorder).createComment(issue: 12, body: "## CI results — x\n`code`")

        // Then: POST with `--input -`, and the stdin document holds the body.
        let call = try #require(recorder.calls.first)
        #expect(call.arguments == ["api", "--method", "POST", "repos/owner/repo/issues/12/comments", "--input", "-"])
        let sent = try #require(call.input.flatMap { try JSONSerialization.jsonObject(with: $0) as? [String: String] })
        #expect(sent == ["body": "## CI results — x\n`code`"])
        #expect(comment.id == 9)
    }

    @Test("Open PRs are listed by head branch in the repository, lowest number first")
    func pullRequests() async throws {
        // Given: gh printing two numbers.
        let recorder = Recorder()
        recorder.output = Data("40\n7\n".utf8)

        // When: the branch's PRs are listed.
        let numbers = try await client(recorder).openPullRequests(head: "feature/x")

        // Then: sorted, from `gh pr list --repo … --head … --state open`.
        #expect(numbers == [7, 40])
        #expect(recorder.calls.first?.arguments.prefix(8) == [
            "pr",
            "list",
            "--repo",
            "owner/repo",
            "--head",
            "feature/x",
            "--state",
            "open"
        ])
    }

    @Test("A failing gh call is a CICommentError naming the call")
    func failure() async {
        // Given: a runner that fails.
        let recorder = Recorder()
        recorder.failure = CocoaError(.fileNoSuchFile)

        // When/Then: the jobs list throws a CICommentError.
        await #expect(throws: CICommentError.self) { try await client(recorder).jobs(runID: "1", attempt: 1) }
    }
}
