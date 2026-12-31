//
//  BuiltCommandLineTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

/// What the built `armador` prints for a command line, which no function of the libraries shows: when
/// ArgumentParser validates, and what it adds to a help. `swift test` builds the executable beside the
/// test bundle.
@Suite("The built armador's help, roadmap and version")
struct BuiltCommandLineTests {
    /// Locates the test bundle.
    private final class Marker {
    }

    /// A finished board and another board that links to it.
    private static let boards = [
        "documentation/roadmap/net.md": "---\nfeature: Net\nbranch: main\n---\n# Net\n\n- [x] **Done**\n",
        "documentation/roadmap/other.md": "---\nfeature: Other\nbranch: main\n---\n# Other\n\n- [ ] `ready` See [net](net.md)\n"
    ]

    /// Runs the built `armador` in a repository that holds only `files` (each text by its path), where
    /// `build/armador.json` does not exist, and returns its two output streams as one text and its exit
    /// code. `<root>` stands for the repository's absolute path, in an argument and in the output. With
    /// `tags` the repository has one commit, which carries them, and is the one armador's git reads.
    private static func armador(_ arguments: [String],
                                files: [String: String] = [:],
                                pictures: [String: Data] = [:],
                                tags: [String] = [],
                                variables: [String: String] = [:]) async throws -> (output: String, exitCode: Int32) {
        let products = Bundle(for: Marker.self).bundleURL
        let candidates = [products, products.deletingLastPathComponent()].map { $0.appendingPathComponent("armador").path }
        let executable = try #require(candidates.first { FileManager.default.isExecutableFile(atPath: $0) },
                                      "no armador beside the test bundle: \(candidates)")
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("armador-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        for (path, data) in files.mapValues({ Data($0.utf8) }).merging(pictures, uniquingKeysWith: { $1 }) {
            let file = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: file)
        }
        if !files.isEmpty {
            // `roadmap rotate` lists the tracked files, which only a git repository can answer.
            try await Shell.run("git", ["-C", root.path, "init", "--quiet"], echo: false, stream: false)
        }
        var environment = ["MISE_PROJECT_ROOT": root.path, "ARMADOR_FACTS": ""].merging(variables) { $1 }
        if !tags.isEmpty {
            // armador runs git in the working directory, which is the test process's own.
            environment["GIT_DIR"] = root.appendingPathComponent(".git").path
            // The developer's git configuration may sign commits and tags, or name no author.
            let settings = ["user.name=Test", "user.email=test@example.com", "commit.gpgSign=false", "tag.gpgSign=false"]
            let git = ["-C", root.path] + settings.flatMap { ["-c", $0] }
            let commit = ["commit", "--quiet", "--allow-empty", "--message", "One"]
            for arguments in [commit] + tags.map({ ["tag", $0] }) {
                try await Shell.run("git", git + arguments, echo: false, stream: false)
            }
        }
        do {
            let output = try await Shell.run(executable,
                                             arguments.map { $0.replacingOccurrences(of: "<root>", with: root.path) },
                                             environment: environment,
                                             echo: false,
                                             stream: false)
            return (output.replacingOccurrences(of: root.path, with: "<root>"), 0)
        } catch let error as CommandError {
            return (error.output.replacingOccurrences(of: root.path, with: "<root>"), error.exitCode)
        }
    }

    @Test("a help prints with no error where the facts are missing, a platform typed or not", arguments: [
        ["sim-logs", "--help"], ["build", "ios", "--help"], ["status", "ios", "-h"], ["snapshot-record", "Kit", "--help"]
    ])
    func helpWithoutFacts(arguments: [String]) async throws {
        // Given/When: the help asked for where no command could run.
        let result = try await Self.armador(arguments)

        // Then: the help is the whole output.
        #expect(result.output.hasPrefix("OVERVIEW: "), "\(result.output.prefix(200))")
        #expect(result.exitCode == 0)
    }

    @Test("each command's help lists the platforms it takes and no other list", arguments: PlatformCommand.allCases)
    func helpListsOwnPlatforms(command: PlatformCommand) async throws {
        // Given/When: the command's help, its wrapped lines joined.
        let result = try await Self.armador([command.rawValue, "--help"])
        let help = result.output.split(whereSeparator: \.isWhitespace).joined(separator: " ")

        // Then: its own platforms, and not the values ArgumentParser would list for the whole type.
        #expect(help.contains(command.platforms.map(\.rawValue).joined(separator: " | ") + "."), "\(help)")
        #expect(!help.contains("(values: ios"), "\(help)")
    }

    @Test("release is refused in an agent session before any other check, and its help is not")
    func releaseRefusesAnAgentSession() async throws {
        // Given: a repository with no remote, no commit and no gathered facts, so nothing can be tagged or
        // pushed, and the line an agent session is refused with.
        let refusal = "Run the release from the owner's own terminal, not from an agent session."
        let files = ["README.md": "An app.\n"]

        // When: the built command runs with the variable an agent session sets, without it, and for its help.
        let agent = try await Self.armador(["release"], files: files, variables: ["CLAUDECODE": "1"])
        let owner = try await Self.armador(["release"], files: files, variables: ["CLAUDECODE": ""])
        let help = try await Self.armador(["release", "--help"], files: files, variables: ["CLAUDECODE": "1"])

        // Then: the agent session gets that line alone and exit 1; the owner's terminal gets past it to the
        // next check, the missing facts; and the help prints.
        #expect(agent.output.trimmingCharacters(in: .newlines) == refusal)
        #expect(agent.exitCode == 1)
        #expect(!owner.output.contains(refusal))
        #expect(owner.exitCode == 1)
        #expect(help.output.contains("USAGE: armador release"))
        #expect(help.exitCode == 0)
    }

    @Test("release takes the options of tag and release-all, and neither a trial nor a tag")
    func releaseOptions() async throws {
        // Given/When: the usage line of each command, its options read from it. An option a command does
        // not declare is an error to ArgumentParser.
        func usage(_ command: String) async throws -> (options: Set<String>, takesTag: Bool) {
            let help = try await Self.armador([command, "--help"]).output
            let start = try #require(help.range(of: "USAGE: "))
            let end = try #require(help.range(of: "\n\n", range: start.upperBound ..< help.endIndex))
            let line = help[start.upperBound ..< end.lowerBound]
            return (Set(line.matches(of: /--[a-z-]+/).map { String($0.output) }), line.contains("tag-override"))
        }
        let release = try await usage("release")
        let tag = try await usage("tag")
        let releaseAll = try await usage("release-all")

        // Then: release passes on every option of its steps but the trial, which stays release-all's.
        #expect(releaseAll.options.contains("--trial"))
        #expect(releaseAll.takesTag)
        #expect(!release.options.contains("--trial"))
        #expect(!release.takesTag)
        #expect(release.options == tag.options.union(releaseAll.options).subtracting(["--trial"]))
    }

    @Test("roadmap show fails on a folder that does not exist and names it")
    func missingRoadmap() async throws {
        // Given/When: a repository without the folder.
        let result = try await Self.armador(["roadmap", "show", "--directory", "documentation/nope"])

        // Then: one line and exit 1, never an empty board.
        #expect(result.output == "✗ roadmap: the folder documentation/nope does not exist\n")
        #expect(result.exitCode == 1)
    }

    @Test("roadmap show names in its heading the folder it reads",
          arguments: ["documentation/roadmap", "<root>/documentation/roadmap/"])
    func headingNamesTheFolder(directory: String) async throws {
        // Given/When: the boards read from a folder typed relative, and absolute with a closing slash.
        let result = try await Self.armador(["roadmap", "show", "--directory", directory], files: Self.boards)

        // Then: the heading is that folder, as typed, with one closing slash.
        let folder = directory.hasSuffix("/") ? directory : directory + "/"
        #expect(result.output.hasPrefix("ROADMAP  —  \(folder)  (generated"), "\(result.output)")
        #expect(result.exitCode == 0)
    }

    @Test("roadmap rotate plans the same rotation for an absolute folder as for the relative one")
    func rotateTakesAnAbsoluteFolder() async throws {
        // Given: a finished board another board links to.
        let rotate = ["roadmap", "rotate", "net", "TASK-0001", "--dry-run", "--directory"]

        // When: its rotation is planned with the folder typed both ways.
        let relative = try await Self.armador(rotate + ["documentation/roadmap"], files: Self.boards)
        let absolute = try await Self.armador(rotate + ["<root>/documentation/roadmap"], files: Self.boards)

        // Then: both find the board, and re-point the link by its path from the repository root.
        #expect(relative.exitCode == 0, "\(relative.output)")
        #expect(relative.output.contains("relink  documentation/roadmap/other.md:7: net.md → "), "\(relative.output)")
        // Each line opens with the second it was printed in, which may differ between the runs.
        let plans = [relative, absolute].map { result in
            result.output.split(separator: "\n").map { $0.drop { $0 != " " } }
        }
        #expect(plans[1] == plans[0])
        #expect(absolute.exitCode == 0)
    }

    @Test("version --next prints the version alone, in a Swift package with no gathered facts")
    func nextVersion() async throws {
        // Given: a package with one release of the old numbering.
        let package = ["Package.swift": "// swift-tools-version: 6.2\n"]
        let command = ["version", "--next"]

        // When: its next version is asked for, then again with that version tagged at HEAD, declared or not.
        let first = try await Self.armador(command, files: package, tags: ["v0.1.9"])
        let version = first.output.trimmingCharacters(in: .newlines)
        let tags = ["v0.1.9", "v\(version)"]
        let past = try await Self.armador(command, files: package, tags: tags)
        let rerun = try await Self.armador(command + ["--declared", version], files: package, tags: tags)

        // Then: the month's first release, the one after it, and the unfinished one again.
        #expect(first.output.wholeMatch(of: /[0-9]{4}\.[0-9]{2}\.100\n/) != nil, "\(first.output)")
        #expect(past.output == "\(version.dropLast(3))101\n")
        #expect(rerun.output == first.output)
        #expect([first, past, rerun].allSatisfy { $0.exitCode == 0 })
    }

    @Test("version refuses the options it would not read", arguments: [
        ["--next", "--micro", "101"], ["--next", "--build-only"], ["--next", "--marketing-only"], ["--declared", "2026.12.100"]
    ])
    func nextVersionRefusals(options: [String]) async throws {
        // Given/When: an option that would be ignored.
        let result = try await Self.armador(["version"] + options)

        // Then: a usage error, not a version.
        #expect(result.output.hasPrefix("Error: --"), "\(result.output)")
        #expect(result.exitCode == 64)
    }

    @Test("game-center --offline needs no facts, and tells a missing bundle, a bad one and a good one apart")
    func gameCenterOffline() async throws {
        // Given: an app's repository without a bundle, with a bundle whose pictures are missing, and with a
        // whole one, named or found.
        let command = ["game-center", "--offline"]
        let document = "Resources/Game.gamekit/\(GameCenterBundle.documentName)"
        let bare = [document: GameCenterFixture.json]
        let pictures = GameCenterFixture.pictures.keys.reduce(into: [String: Data]()) { files, picture in
            files["Resources/Game.gamekit/\(picture)"] = GameCenterFixture.picture(picture)
        }
        let named = command + ["--bundle", "<root>/Resources/Game.gamekit"]

        // When: each is checked.
        let none = try await Self.armador(command, files: ["README.md": "An app.\n"])
        let wrongPath = try await Self.armador(command + ["--bundle", "Resources"], files: bare, pictures: pictures)
        let bad = try await Self.armador(command, files: bare)
        let good = try await Self.armador(command, files: bare, pictures: pictures)
        let goodByPath = try await Self.armador(named, files: bare, pictures: pictures)

        // Then: a usage error, every problem with exit 1, and what the bundle holds.
        #expect(none.output.contains("no .gamekit bundle found in the repository"), "\(none.output)")
        #expect(none.exitCode == 64)
        #expect(wrongPath.exitCode == 64)
        #expect(
            bad.output.hasSuffix("3 problem(s) in Resources/Game.gamekit; App Store Connect was not asked.\n"),
            "\(bad.output)"
        )
        #expect(bad.exitCode == 1)
        #expect(good.output.contains("Resources/Game.gamekit: 2 achievements, 1 leaderboards, 4 localizations"), "\(good.output)")
        #expect(good.exitCode == 0)
        #expect(goodByPath.exitCode == 0)
    }

    @Test("game-center --offline refuses a text named as a picture, and a small picture")
    func gameCenterPictures() async throws {
        // Given: a bundle whose first picture, which two languages share, is a text, and one where it is small.
        let folder = "Resources/Game.gamekit"
        let files = ["\(folder)/\(GameCenterBundle.documentName)": GameCenterFixture.json]
        let pictures = GameCenterFixture.pictures.keys.reduce(into: [String: Data]()) { files, picture in
            files["\(folder)/\(picture)"] = GameCenterFixture.picture(picture)
        }
        let first = "\(folder)/en-GB/first.png"
        let text = pictures.merging([first: Data("No picture.".utf8)]) { $1 }
        let small = pictures.merging([first: GameCenterFixture.png(width: 100, height: 100)]) { $1 }

        // When: each is checked.
        let refused = try await Self.armador(["game-center", "--offline"], files: files, pictures: text)
        let noted = try await Self.armador(["game-center", "--offline"], files: files, pictures: small)

        // Then: each is one problem.
        #expect(refused.output.contains("✗ the picture en-GB/first.png is no PNG or JPEG file"), "\(refused.output)")
        #expect(refused.output.contains("1 problem(s)"))
        #expect(refused.exitCode == 1)
        #expect(noted.output.contains("✗ the picture en-GB/first.png is 100 × 100 pixels"), "\(noted.output)")
        #expect(noted.exitCode == 1)
    }

    @Test("game-center --offline takes a bundle with an activity, and refuses one with a bad link")
    func gameCenterActivities() async throws {
        // Given: a bundle with an activity linked to its leaderboards, and one whose link leads nowhere.
        let folder = "Resources/Game.gamekit"
        let document = "\(folder)/\(GameCenterBundle.documentName)"
        let bad = GameCenterActivityFixture.replacing([
            (GameCenterActivityFixture.links,
             "[ \"Leaderboard\", { \"\(GameCenterActivityFixture.play)\" : [ \"com.example.game.gone\" ] } ]")
        ], in: GameCenterActivityFixture.json)
        let pictures = GameCenterActivityFixture.pictures.keys.reduce(into: [String: Data]()) { files, picture in
            files["\(folder)/\(picture)"] = GameCenterActivityFixture.picture(picture)
        }

        // When: each is checked.
        let good = try await Self.armador(["game-center", "--offline"],
                                          files: [document: GameCenterActivityFixture.json],
                                          pictures: pictures)
        let refused = try await Self.armador(["game-center", "--offline"], files: [document: bad], pictures: pictures)

        // Then: the first is counted with its activity, and the second names the link.
        #expect(
            good.output.contains("\(folder): 2 achievements, 2 leaderboards, 1 activities, 6 localizations"),
            "\(good.output)"
        )
        #expect(good.exitCode == 0)
        #expect(refused.output.contains("no leaderboard has the vendorIdentifier com.example.game.gone"), "\(refused.output)")
        #expect(refused.output.contains("1 problem(s)"), "\(refused.output)")
        #expect(refused.exitCode == 1)
    }

    @Test("roadmap rotate fails on a folder that does not exist and names it")
    func rotateMissingFolder() async throws {
        // Given/When: a repository without the folder.
        let result = try await Self.armador(["roadmap", "rotate", "net", "TASK-0001", "--directory", "/nope"])

        // Then: the line `roadmap show` prints, and exit 1.
        #expect(result.output == "✗ roadmap: the folder /nope does not exist\n")
        #expect(result.exitCode == 1)
    }
}
