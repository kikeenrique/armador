//
//  PatientGameCenterReader.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A reader that waits out App Store Connect's request limit, for the reads around some hundreds of writes.
public struct PatientGameCenterReader<Reader: GameCenterRemoteReader>: GameCenterRemoteReader {
    private let reader: Reader
    private let patience: RequestPatience

    public init(reader: Reader, patience: RequestPatience) {
        self.reader = reader
        self.patience = patience
    }

    public func detail() async throws -> GameCenterRemoteDetail? {
        try await patience.run { try await reader.detail() }
    }

    public func entries(of kind: GameCenterKind, detailID: String) async throws -> [GameCenterEntry] {
        try await patience.run { try await reader.entries(of: kind, detailID: detailID) }
    }

    public func localizations(of kind: GameCenterKind, versionID: String) async throws -> [GameCenterLocalization] {
        try await patience.run { try await reader.localizations(of: kind, versionID: versionID) }
    }
}
