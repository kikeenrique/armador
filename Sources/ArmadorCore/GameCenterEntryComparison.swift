//
//  GameCenterEntryComparison.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One achievement or leaderboard, compared.
public struct GameCenterEntryComparison: Equatable, Sendable {
    public let kind: GameCenterKind
    public let vendorIdentifier: String
    /// How the entry's own attributes stand; its localizations have their own.
    public let difference: GameCenterDifference
    /// Each attribute that differs, `name: old → new`.
    public let changes: [String]
    /// The version of App Store Connect's that was compared.
    public let version: GameCenterEntryVersion?
    /// The localizations, by locale; empty when the entry is only in App Store Connect or was not read.
    public let localizations: [GameCenterLocalizationComparison]
    /// The file's entry; nil when only App Store Connect has it or it was not read there.
    let file: GameCenterEntry?
    /// App Store Connect's entry; nil when it has none or it was not compared.
    let stored: GameCenterEntry?

    /// Whether nothing of the entry, its localizations and its pictures is to be told.
    public var isUnchanged: Bool {
        difference == .unchanged && localizations.allSatisfy(\.isUnchanged)
    }

    init(kind: GameCenterKind,
         vendorIdentifier: String,
         difference: GameCenterDifference,
         changes: [String] = [],
         version: GameCenterEntryVersion? = nil,
         localizations: [GameCenterLocalizationComparison] = [],
         file: GameCenterEntry? = nil,
         stored: GameCenterEntry? = nil) {
        self.file = file
        self.stored = stored
        self.kind = kind
        self.vendorIdentifier = vendorIdentifier
        self.difference = difference
        self.changes = changes
        self.version = version
        self.localizations = localizations
    }

    /// Compares an entry of the file with App Store Connect's; nil when it has none.
    init(bundle: GameCenterEntry, remote: GameCenterEntry?) {
        let changes = GameCenterComparison.changes(from: remote?.attributes, to: bundle.attributes)
        let inBundle = Dictionary(bundle.localizations.map { ($0.locale, $0) }) { first, _ in first }
        let inRemote = Dictionary((remote?.localizations ?? []).map { ($0.locale, $0) }) { first, _ in first }
        self.init(kind: bundle.kind,
                  vendorIdentifier: bundle.vendorIdentifier,
                  difference: remote == nil ? .new : changes.isEmpty ? .unchanged : .changed,
                  changes: changes,
                  version: remote?.version,
                  localizations: Set(inBundle.keys).union(inRemote.keys).sorted().map { locale in
                      GameCenterLocalizationComparison(locale: locale, bundle: inBundle[locale], remote: inRemote[locale])
                  },
                  file: bundle,
                  stored: remote)
    }
}
