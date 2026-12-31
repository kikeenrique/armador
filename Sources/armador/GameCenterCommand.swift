//
//  GameCenterCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import BagbutikCore
import Foundation
import Logging
import ReleaseCore

// On Linux `URLError`'s and `URLResponse`'s module is FoundationNetworking.
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// `armador game-center` — the app's Game Center resources file against App Store Connect, read only.
///
/// Reading, checking, comparing and wording are ArmadorCore's; this holds the options, the credentials and
/// the exit codes (specs/testflight-delivery.md § Game Center resources).
struct GameCenterCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "game-center",
        abstract: "Compare the app's Game Center resources file with App Store Connect; writes nothing.",
        discussion: """
        Reads the .gamekit bundle Xcode's Game Center editor writes, checks it, and tells which \
        achievements, leaderboards, localizations and pictures are new, changed, unchanged or only in App \
        Store Connect. Activities, challenges and leaderboard sets are not supported: a bundle that holds \
        one is refused.

        It only compares. The form that would send the file to App Store Connect does not exist yet.

        Exit status: 0 when the comparison ran, whatever it found (a difference is not a failure); 1 for a \
        bundle with a problem or a failed read; 64 for a wrong command line, no bundle or several.
        """
    )

    @Option(name: .long, help: """
    The .gamekit bundle, relative to the repository root or absolute (default: the only one in the repository).
    """)
    var bundle: String?

    @Flag(name: .long, help: "Check the bundle and stop, without asking App Store Connect.")
    var offline: Bool = false

    @Flag(name: .long, help: "Show what is unchanged too, and each localization of a new entry.")
    var verbose: Bool = false

    func run() async throws {
        if !offline {
            try FactsAccess.require()
        }
        let (path, bundle) = try readBundle()
        let achievements = bundle.entries.count { $0.kind == .achievement }
        let localizations = bundle.entries.map(\.localizations.count).reduce(0, +)
        ArmadorLog.output.info("""
        ✓ \(path): \(achievements) achievements, \(bundle.entries.count - achievements) leaderboards, \
        \(localizations) localizations
        """)
        guard !offline else {
            print(lines: bundle.notes.map { "note: \($0)" } + ["App Store Connect was not asked (--offline)."])
            return
        }
        let log = ReadOnlyRequestLog()
        let remote = try await readRemote(comparing: bundle, log: log)
        let comparison = GameCenterComparison(bundle: bundle, remote: remote)
        let details = GameCenterReport.details(comparison, verbose: verbose)
        print(lines: GameCenterReport.summary(comparison))
        if !details.isEmpty {
            print(lines: ["", "Each change reads App Store Connect → the file:"] + details)
        }
        await print(lines: ["", GameCenterReport.closing(requests: log.count)])
    }

    /// The bundle `--bundle` names, else the only one in the repository, read and checked, with its path.
    private func readBundle() throws -> (path: String, bundle: GameCenterBundle) {
        let root = ReleaseLayout.fromEnvironment().root
        let path: String
        do {
            path = try bundle ?? GameCenterBundleLocator.single(GameCenterBundleLocator.bundles(under: root))
        } catch let error as GameCenterBundleLocatorError {
            throw ValidationError(error.description)
        }
        let folder = RepositoryPath.url(path, root: root)
        var isFolder: ObjCBool = false
        guard folder.pathExtension == GameCenterBundle.folderExtension,
              FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder), isFolder.boolValue else {
            throw ValidationError("\(path) is not a .gamekit folder")
        }
        do {
            return try (path, GameCenterBundle.read(folder: folder))
        } catch let error as GameCenterBundleError {
            try CheckFailure.stop(error.problems.map { "✗ \($0)" }
                + ["✗ game-center: \(error.problems.count) problem(s) in \(path); App Store Connect was not asked."])
        }
    }

    /// What App Store Connect holds. There is no retry: a failed read ends the command with one line.
    private func readRemote(comparing bundle: GameCenterBundle,
                            log: ReadOnlyRequestLog) async throws -> GameCenterRemoteState {
        let credentials = try ASCCredentials.load()
        let service = try AppStoreConnect.service(credentials: credentials, command: "game-center") { request, delegate in
            try await log.admit(method: request.httpMethod)
            let answer = try await AppStoreConnect.send(request, delegate: delegate)
            await log.answered(status: (answer.1 as? HTTPURLResponse)?.statusCode)
            return answer
        }
        do {
            let appID = try await AppStoreConnect.resolveAppID(service: service, keyID: credentials.keyID)
            let reader = AppStoreConnectGameCenterReader(service: service, appID: appID)
            return try await GameCenterRemoteState.read(from: reader, comparing: bundle)
        } catch let error as ServiceError {
            try await stop(log, detail: error.errorResponse?.errors?.first?.detail)
        } catch let error as DecodingError {
            try await stop(log, detail: "\(error)")
        } catch let error as URLError {
            try await stop(log, detail: error.localizedDescription)
        }
    }

    private func stop(_ log: ReadOnlyRequestLog, detail: String?) async throws -> Never {
        try await CheckFailure.stop([GameCenterReadFailure.line(status: log.lastStatus, detail: detail)])
    }

    private func print(lines: [String]) {
        ArmadorLogStream.write(.standardOutput, lines.map { $0 + "\n" }.joined())
    }
}
