//
//  GameCenterRemoteReader.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Reads an app's Game Center resources from App Store Connect. It has no call that writes.
public protocol GameCenterRemoteReader: Sendable {
    /// The app's Game Center record; nil when Game Center is not enabled for the app.
    func detail() async throws -> GameCenterRemoteDetail?

    /// Every entry of `kind` with its newest version and no localizations, all pages read.
    func entries(of kind: GameCenterKind, detailID: String) async throws -> [GameCenterEntry]

    /// The localizations of one version of an entry, each with its picture, all pages read.
    func localizations(of kind: GameCenterKind, versionID: String) async throws -> [GameCenterLocalization]
}
