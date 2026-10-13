//
//  StatusCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  App Store Connect build status — the read side altool can't do. `altool` only uploads; it can't tell
//  you whether ASC finished PROCESSING a build or rejected it. This queries the ASC API (via Bagbutik,
//  generated from Apple's OpenAPI spec) for the app's builds and prints their processing state per
//  platform — so "confirm the build in TestFlight" becomes a command instead of opening the ASC UI.
//
//  Auth reuses `ASCCredentials`: Bagbutik signs its own JWT from the same key id + issuer id + `.p8`
//  contents (read from the path altool is given), so there's one credential source for the whole CLI.
//  The fixed-width table formatting lives in `ReleaseCore.BuildStatusTable` (pure, unit-tested).
//

import ArgumentParser
import Bagbutik_AppStore
import Bagbutik_Core
import Bagbutik_Models
import Foundation
import Logging

// On Linux `URLSession` lives in FoundationNetworking, not Foundation; the package compiles there for
// the measures CI lane (.github/workflows/measures.yml). `status` itself only ever runs on macOS.
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif
import ReleaseCore

struct StatusCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "status",
        abstract: "Query App Store Connect for build processing state (PROCESSING / VALID / INVALID)."
    )

    @Argument(help: "Platform filter: ios | macos | visionos (default: all).")
    var platform: ReleaseCore.Platform?

    @Option(name: .long, help: "Filter to one build number (CFBundleVersion), e.g. 2607190836.")
    var build: String?

    @Option(name: .long, help: "Max builds to show (default 10).")
    var limit: Int = 10

    private var filterSuffix: String {
        var parts: [String] = []
        if let build {
            parts.append("build \(build)")
        }
        if let platform {
            parts.append("on \(platform.rawValue)")
        }
        return parts.isEmpty ? "" : " (" + parts.joined(separator: ", ") + ")"
    }

    /// Build a Bagbutik service from the shared `ASCCredentials`, signing a JWT from the `.p8` contents.
    private static func makeService() throws -> BagbutikService {
        let credentials = try ASCCredentials.load()
        guard let p8Path = credentials.p8FilePath else {
            throw ValidationError(
                "`status` needs the .p8 key contents to sign an ASC API token — set ASC_P8_PATH, or use the "
                    + "JSON + .p8 sibling in ~/.appstoreconnect/private_keys/ (altool-only env vars aren't enough)."
            )
        }
        let privateKey = try String(contentsOfFile: p8Path, encoding: .utf8)
        let jwt = try JWT(keyId: credentials.keyID, issuerId: credentials.issuerID, privateKey: privateKey)
        // Pass an explicit transport closure. Bagbutik's default `fetchData` is the method reference
        // `URLSession.shared.data(for:delegate:)`, and passing that partially-applied method as the async
        // default argument corrupts the concurrency task allocator (`swift_task_dealloc` fatal: "freed
        // pointer was not the last allocation"). Wrapping the same call in an explicit closure avoids it.
        return BagbutikService(jwt: jwt) { request, delegate in
            try await URLSession.shared.data(for: request, delegate: delegate)
        }
    }

    func run() async throws {
        let service = try Self.makeService()

        var filters: [ListBuildsV1.Filter] = [.app([ReleaseConfig.appID])]
        if let build {
            filters.append(.version([build]))
        }
        if let platform {
            filters.append(.preReleaseVersion_platform([platform.ascPlatform]))
        }

        let response = try await service.request(.listBuildsV1(
            filters: filters,
            includes: [.preReleaseVersion],
            sorts: [.uploadedDateDescending],
            limits: [.limit(limit)]
        ))

        guard !response.data.isEmpty else {
            ArmadorLog.output.info("No builds found for app \(ReleaseConfig.appID)\(filterSuffix).")
            return
        }

        // The table goes through the logger too: the timestamp prefix is fixed-width, so the columns
        // stay aligned.
        ArmadorLog.output.info("App Store Connect builds — app \(ReleaseConfig.appID)\(filterSuffix):\n")
        ArmadorLog.output.info("\(BuildStatusTable.header())")
        for build in response.data {
            let pre = response.getPreReleaseVersion(for: build)?.attributes
            let row = BuildStatusTable.row([
                pre?.platform?.rawValue ?? "—",
                pre?.version ?? "—",
                build.attributes?.version ?? "—",
                build.attributes?.processingState?.rawValue ?? "—",
                BuildStatusTable.formatDate(build.attributes?.uploadedDate),
                build.attributes?.expired == true ? "yes" : "no"
            ])
            ArmadorLog.output.info("\(row)")
        }
    }
}

private extension ReleaseCore.Platform {
    /// Map the CLI's platform to the App Store Connect API platform.
    var ascPlatform: Bagbutik_Core.Platform {
        switch self {
        case .iOS:
            .iOS
        case .macOS:
            .macOS
        case .visionOS:
            .visionOS
        }
    }
}
