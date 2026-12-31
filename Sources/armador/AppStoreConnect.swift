//
//  AppStoreConnect.swift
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

/// What every command that queries the App Store Connect API shares: the signed service and the app's id.
enum AppStoreConnect {
    /// Sends one request over the network.
    ///
    /// Bagbutik's default, the partially applied method `URLSession.shared.data(for:delegate:)` as an async
    /// default argument, corrupts the task allocator (`swift_task_dealloc`: "freed pointer was not the last
    /// allocation"), so a service is always given a closure or a function.
    @Sendable
    static func send(_ request: URLRequest, delegate: (any URLSessionTaskDelegate)?) async throws -> (Data, URLResponse) {
        try await URLSession.shared.data(for: request, delegate: delegate)
    }

    /// A Bagbutik service whose JWT is signed from the `.p8` contents, for `command`.
    static func service(credentials: ASCCredentials,
                        command: String,
                        fetchData: @escaping FetchData) throws -> BagbutikService {
        guard let p8Path = credentials.p8FilePath else {
            throw ValidationError(
                "`\(command)` needs the .p8 key contents to sign an ASC API token — set ASC_P8_PATH, or use the "
                    + "JSON + .p8 sibling in ~/.appstoreconnect/private_keys/ (altool-only env vars aren't enough)."
            )
        }
        let privateKey = try String(contentsOfFile: p8Path, encoding: .utf8)
        let jwt = try JWT(keyId: credentials.keyID, issuerId: credentials.issuerID, privateKey: privateKey)
        return BagbutikService(jwt: jwt, fetchData: fetchData)
    }

    /// The app id to query: the `ASC_APP_ID` override as-is, else the one app the key's team lists under
    /// default scheme's bundle id from the gathered facts.
    static func resolveAppID(service: BagbutikService, keyID: String) async throws -> String {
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
}
