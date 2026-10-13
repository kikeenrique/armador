//
//  XcodeInstallations.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  WHERE the pinned Xcode is. `mise.toml` `[env]` pins `XCODE_VERSION` and DERIVES `DEVELOPER_DIR`
//  from it by calling `armador xcode-locate <version>`; this is what that command runs.
//
//  It exists because Apple ships no command that finds an Xcode BY VERSION. `xcode-select -p` and
//  `xcrun` only report the machine-wide SELECTED Xcode — a global shared by every checkout, agent
//  session and workflow on the box, which is exactly the thing the branch pin replaced. `mdfind`
//  answers only while Spotlight has indexed /Applications, and returns nothing on a CI image that
//  never finished indexing. `system_profiler SPDeveloperToolsDataType` costs seconds per call.
//  `xcodes` is a third-party install this repo would then have to pin and provision. So the lookup is
//  a directory walk, and it lives here, in the tool the repo already installs.
//
//  It has to be CHEAP, because `[env]` renders on EVERY `mise` invocation — every `mise run`, every
//  `mise exec`, every shim. The `Contents/Developer/usr/bin/xcodebuild` probe below is what makes it
//  so: only an Xcode bundle carries that file, so the Info.plist read happens for the two or three
//  Xcodes on the host and for nothing else in /Applications. The probe is a STRUCTURE check, never a
//  guess from the bundle NAME: the hosted-image convention `Xcode_26.6.app` does not hold on a
//  self-hosted Mac or under Xcodes.app.
//
//  Zero matches and several matches are BOTH errors. Ambiguity is refused, never resolved: picking one
//  silently is how a lane starts rendering snapshot references from an Xcode nobody chose.
//
//  "Several" counts BUNDLES, not NAMES. GitHub's hosted images list one Xcode under several
//  `/Applications` entries (`Xcode_27.0.0.app` beside `Xcode_27.0.app`, `Xcode_27.app` and
//  `Xcode.app` aliases — symbolic links to one directory). The listing does not resolve links and the
//  probe and plist read follow them, so every alias qualifies with the same version. Each candidate is
//  therefore CANONICALISED — every symbolic link in its path resolved — before the duplicate check,
//  so aliases of one bundle collapse to one match, and the path written is that resolved real path,
//  never whichever alias the listing happened to reach first. Two REAL copies reporting the same
//  version are still two bundles, and still refused.
//
//  THE FIRST-RENDER WRINKLE. `mise install` renders `[env]` BEFORE its `postinstall` hook builds this
//  binary, so on a fresh checkout or a cold CI VM the very first render has no `armador` to call. The
//  `[env]` template guards on the binary being executable and renders `DEVELOPER_DIR` EMPTY for that
//  one command, silently; the hook's own `swift build` then runs under the machine's default
//  toolchain, which is acceptable because it builds a plain SwiftPM package with no Xcode-version
//  dependency. The empty value cannot leak into a build or a test: ``DeveloperDirectory/required(environment:fileExists:)``
//  treats unset AND empty alike as ``DeveloperDirectoryError/notSet``, so every armador command that
//  spawns a toolchain child refuses to run rather than picking an Xcode. Every later render — the
//  binary now exists — resolves the pin for real, and a pin naming an absent or ambiguous Xcode fails
//  the render loudly with the messages below.
//
//  Pure: the roots, a bundle lister, an Info.plist reader and a link resolver come in, the decision
//  comes out.
//

import Foundation

/// Find the installed Xcode whose `CFBundleShortVersionString` is EXACTLY a requested version, and
/// report its developer directory.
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

    /// Search the real file system, with the cheap structural filter described in the header.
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

    /// Read a bundle's identifier + short version — but only after the `xcodebuild` probe says it is
    /// an Xcode at all, which is what keeps this cheap enough to run on every `mise` invocation.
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
