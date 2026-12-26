//
//  StatusCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import BagbutikAppStore
import BagbutikAppStoreModels
import BagbutikCore
import Foundation
import Logging
import ReleaseCore

// On Linux `URLSession` lives in FoundationNetworking; the package compiles there for the measures lane.
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// `armador status` — App Store Connect's processing state per build, the read side `altool` lacks.
///
/// Queries the ASC API through Bagbutik, which signs its JWT from the same `ASCCredentials` altool uses.
struct StatusCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "status",
        abstract: "Query App Store Connect for build processing state (PROCESSING / VALID / INVALID)."
    )

    @Argument(help: PlatformCommand.status.help("Platform filter", note: "Default: all."),
              completion: PlatformCommand.status.completion,
              transform: PlatformCommand.status.parse)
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

    /// A Bagbutik service whose JWT is signed from the `.p8` contents.
    private static func makeService(credentials: ASCCredentials) throws -> BagbutikService {
        guard let p8Path = credentials.p8FilePath else {
            throw ValidationError(
                "`status` needs the .p8 key contents to sign an ASC API token — set ASC_P8_PATH, or use the "
                    + "JSON + .p8 sibling in ~/.appstoreconnect/private_keys/ (altool-only env vars aren't enough)."
            )
        }
        let privateKey = try String(contentsOfFile: p8Path, encoding: .utf8)
        let jwt = try JWT(keyId: credentials.keyID, issuerId: credentials.issuerID, privateKey: privateKey)
        // An explicit closure: Bagbutik's default, the partially applied method
        // `URLSession.shared.data(for:delegate:)` as an async default argument, corrupts the task
        // allocator (`swift_task_dealloc`: "freed pointer was not the last allocation").
        return BagbutikService(jwt: jwt) { request, delegate in
            try await URLSession.shared.data(for: request, delegate: delegate)
        }
    }

    /// The app id to query: the `ASC_APP_ID` override as-is, else the one app the key's team lists under
    /// default scheme's bundle id from the gathered facts.
    private static func resolveAppID(service: BagbutikService, keyID: String) async throws -> String {
        switch try ASCAppResolution.resolve(appID: ReleaseConfig.appID, bundleID: ReleaseConfig.bundleID) {
        case let .explicit(appID):
            ArmadorLog.output.info("App id \(appID) from ASC_APP_ID.")
            return appID
        case let .lookup(bundleID):
            let response = try await service.request(.listAppsV1(
                fields: [.apps([.bundleId])],
                filters: [.bundleId([bundleID])],
                limits: [.limit(10)]
            ))
            // Compared exactly: the server-side filter is not documented as an exact match.
            let matches = response.data.filter { $0.attributes?.bundleId == bundleID }.map(\.id)
            let appID = try ASCAppResolution.singleMatch(matches, bundleID: bundleID, keyID: keyID)
            ArmadorLog.output.info("App id \(appID) found by bundle id \(bundleID) (ASC_APP_ID unset).")
            return appID
        }
    }

    /// Only a platform filter given is checked: without one, `status` lists every build the app record
    /// has, whatever the default scheme's platforms are.
    func validate() throws {
        try platform?.requireReleaseSupport(by: "status")
        try platform?.requireDeclared()
    }

    func run() async throws {
        let credentials = try ASCCredentials.load()
        let service = try Self.makeService(credentials: credentials)
        let appID = try await Self.resolveAppID(service: service, keyID: credentials.keyID)

        var filters: [ListBuildsV1.Filter] = [.app([appID])]
        if let build {
            filters.append(.version([build]))
        }
        if let ascPlatform = platform?.ascPlatform {
            filters.append(.preReleaseVersion_platform([ascPlatform]))
        }

        let response = try await service.request(.listBuildsV1(
            filters: filters,
            includes: [.preReleaseVersion],
            sorts: [.uploadedDateDescending],
            limits: [.limit(limit)]
        ))

        guard !response.data.isEmpty else {
            ArmadorLog.output.info("\(BuildStatusTable.noBuildsMessage(appID: appID, filters: filterSuffix))")
            return
        }

        // Through the logger too: its prefix is fixed-width, so the columns stay aligned.
        ArmadorLog.output.info("App Store Connect builds — app \(appID)\(filterSuffix):\n")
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
