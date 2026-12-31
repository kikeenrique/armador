//
//  GameCenterEntryComparison.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One achievement, leaderboard or activity, compared.
public struct GameCenterEntryComparison: Equatable, Sendable {
    public let kind: GameCenterKind
    public let vendorIdentifier: String
    /// How the entry's own attributes stand; its localizations, its picture and its links have their own.
    public let difference: GameCenterDifference
    /// Each attribute that differs, `name: old → new`.
    public let changes: [String]
    /// The version of App Store Connect's that was compared.
    public let version: GameCenterEntryVersion?
    /// The localizations, by locale; empty when the entry is only in App Store Connect or was not read.
    public let localizations: [GameCenterLocalizationComparison]
    /// The default picture, which an activity alone has.
    public let picture: GameCenterPictureComparison
    /// The links to leaderboards, which an activity alone has, by the leaderboard's identifier.
    public let links: [GameCenterLinkComparison]
    /// The file's entry; nil when only App Store Connect has it or it was not read there.
    let file: GameCenterEntry?
    /// App Store Connect's entry; nil when it has none or it was not compared.
    let stored: GameCenterEntry?

    /// Whether nothing of the entry, its localizations, its pictures and its links is to be told.
    public var isUnchanged: Bool {
        difference == .unchanged && localizations.allSatisfy(\.isUnchanged)
            && picture.isUnchanged && links.allSatisfy { $0.difference == .unchanged }
    }

    /// Whether App Store Connect holds everything the file does of it, every picture processed.
    var isSettled: Bool {
        difference == .unchanged
            && localizations.filter { $0.difference != .onlyRemote }.allSatisfy(\.isUnchanged)
            && picture.isUnchanged
            && links.allSatisfy { [.unchanged, .onlyRemote].contains($0.difference) }
    }

    init(kind: GameCenterKind,
         vendorIdentifier: String,
         difference: GameCenterDifference,
         changes: [String] = [],
         version: GameCenterEntryVersion? = nil,
         localizations: [GameCenterLocalizationComparison] = [],
         links: [GameCenterLinkComparison] = [],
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
        self.links = links
        picture = GameCenterPictureComparison(file: file?.picture, stored: stored?.picture)
    }

    /// Compares an entry of the file with App Store Connect's; nil when it has none.
    ///
    /// `linkedElsewhere` names, by leaderboard, the other activity App Store Connect links it to.
    init(bundle: GameCenterEntry, remote: GameCenterEntry?, linkedElsewhere: [String: String] = [:]) {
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
                  links: GameCenterLinkComparison.all(file: bundle.links, stored: remote, others: linkedElsewhere),
                  file: bundle,
                  stored: remote)
    }
}
