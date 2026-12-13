//
//  XcodeInstallations.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Find the installed Xcode whose `CFBundleShortVersionString` is EXACTLY a requested version, and
/// report its developer directory — what `armador xcode-locate` and `armador xcode-pin` run.
///
/// A directory walk, because Apple ships no command that finds an Xcode by version. A match is a
/// distinct bundle after symbolic links are resolved, so a hosted image's aliases of one Xcode are one
/// match; zero matches and two real bundles are both errors, because picking one silently runs a lane on
/// an Xcode nobody chose. Pure: the lister, plist reader and link resolver are injected.
/// `specs/build-and-commands.md` § The Xcode pin: `xcode-pin` and `xcode-locate`.
public enum XcodeInstallations {
    /// What `Contents/Info.plist` says about a candidate bundle.
    public struct BundleInfo: Sendable, Equatable {
        /// `CFBundleIdentifier`.
        public let identifier: String

        /// `CFBundleShortVersionString`, matched in FULL against the pin.
        public let shortVersion: String

        public init(identifier: String, shortVersion: String) {
            self.identifier = identifier
            self.shortVersion = shortVersion
        }
    }

    /// The only bundle identifier that counts as an Xcode — an `.app` carrying a developer directory
    /// but a different identifier (a beta installer, a renamed copy of something else) is ignored.
    public static let bundleIdentifier = "com.apple.dt.Xcode"

    /// The `Info.plist` key holding the marketing version this locator matches, in full.
    public static let shortVersionKey = "CFBundleShortVersionString"

    /// The `Info.plist` key holding the bundle identifier.
    public static let identifierKey = "CFBundleIdentifier"

    /// The three places an Xcode is installed: the ordinary one, the Xcodes.app layout, and a per-user
    /// install. A root that does not exist contributes nothing, which is the ordinary case.
    ///
    /// - Parameter home: the user's home directory, injected so the per-user root is describable on
    ///   any machine.
    public static func roots(home: String) -> [String] {
        ["/Applications", "/Applications/Xcode", "\(home)/Applications"]
    }

    /// The developer directory of the one installed Xcode reporting `version`.
    ///
    /// - Parameters:
    ///   - version: the `XCODE_VERSION` pin, matched against `CFBundleShortVersionString` in FULL —
    ///     `27.0` does **not** match `27.0.1`.
    ///   - home: the user's home directory, for the third root.
    ///   - bundlesInRoot: every `.app` bundle path directly inside a root, in any order; a root that
    ///     does not exist answers empty.
    ///   - infoForBundle: the identifier + short version of a bundle, or `nil` when it is not an Xcode
    ///     (no developer directory, no readable `Info.plist`, missing keys).
    ///   - canonicalBundle: the bundle's path with every symbolic link resolved, so that the aliases of
    ///     one bundle compare equal. Matches are de-duplicated on this value, and it is what is returned.
    /// - Returns: `<canonical bundle>/Contents/Developer` — the resolved real path, whichever alias led
    ///   to it.
    /// - Throws: ``XcodeInstallationsError/notInstalled(version:roots:)`` when nothing matches, and
    ///   ``XcodeInstallationsError/ambiguous(version:paths:)`` when several distinct canonical bundles
    ///   do (named by their canonical paths).
    public static func developerDirectory(version: String,
                                          home: String,
                                          bundlesInRoot: (String) -> [String],
                                          infoForBundle: (String) -> BundleInfo?,
                                          canonicalBundle: (String) -> String) throws -> String {
        let searched = roots(home: home)
        var matches: [String] = []
        for root in searched {
            for bundle in bundlesInRoot(root) {
                guard let info = infoForBundle(bundle),
                      info.identifier == bundleIdentifier,
                      info.shortVersion == version else {
                    continue
                }
                // One bundle reachable through two roots, or under several alias names, is one Xcode,
                // not an ambiguity: compare where the path LEADS, not how it is spelled.
                let canonical = canonicalBundle(bundle)
                if !matches.contains(canonical) {
                    matches.append(canonical)
                }
            }
        }
        guard let only = matches.first else {
            throw XcodeInstallationsError.notInstalled(version: version, roots: searched)
        }
        guard matches.count == 1 else {
            throw XcodeInstallationsError.ambiguous(version: version, paths: matches)
        }
        return "\(only)/\(DeveloperDirectory.bundleSuffix)"
    }

    /// Search the real file system, reading `Info.plist` only for bundles that carry `xcodebuild`.
    public static func developerDirectory(version: String,
                                          home: String = NSHomeDirectory()) throws -> String {
        try developerDirectory(version: version,
                               home: home,
                               bundlesInRoot: appBundles(in:),
                               infoForBundle: bundleInfo(ofBundle:),
                               canonicalBundle: canonicalPath(ofBundle:))
    }

    /// `bundle` with every symbolic link in its path resolved (Foundation's
    /// `resolvingSymlinksInPath()`, available on Linux too). A path that is not a link, or does not
    /// exist, comes back as itself, standardised.
    public static func canonicalPath(ofBundle bundle: String) -> String {
        URL(fileURLWithPath: bundle).resolvingSymlinksInPath().path
    }

    /// Every `.app` directly inside `root`, sorted so a listing is stable; a missing root answers
    /// empty rather than throwing.
    public static func appBundles(in root: String) -> [String] {
        let entries = (try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []
        return entries
            .filter { $0.hasSuffix(".app") }
            .sorted()
            .map { "\(root)/\($0)" }
    }

    /// Read a bundle's identifier + short version — only after the `xcodebuild` probe says it is an
    /// Xcode, a structural check rather than a guess from the bundle's name.
    public static func bundleInfo(ofBundle bundle: String) -> BundleInfo? {
        let probe = "\(bundle)/\(DeveloperDirectory.bundleSuffix)/\(DeveloperDirectory.probeRelativePath)"
        guard FileManager.default.isExecutableFile(atPath: probe) else {
            return nil
        }
        guard let data = FileManager.default.contents(atPath: "\(bundle)/Contents/Info.plist"),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil),
              let values = plist as? [String: Any],
              let identifier = values[identifierKey] as? String,
              let shortVersion = values[shortVersionKey] as? String else {
            return nil
        }
        return BundleInfo(identifier: identifier, shortVersion: shortVersion)
    }
}
