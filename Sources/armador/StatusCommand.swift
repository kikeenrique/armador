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

    /// Only a platform filter given is checked: without one, `status` lists every build the app record
    /// has, whatever the default scheme's platforms are.
    func validate() throws {
        try platform?.requireReleaseSupport(by: "status")
        try platform?.requireDeclared()
    }

    func run() async throws {
        let credentials = try ASCCredentials.load()
        let service = try AppStoreConnect.service(credentials: credentials,
                                                  command: "status",
                                                  fetchData: AppStoreConnect.send)
        let appID = try await AppStoreConnect.resolveAppID(service: service, keyID: credentials.keyID)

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
