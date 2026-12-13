//
//  XcodeInstallationsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("XcodeInstallations")
struct XcodeInstallationsTests {
    private static let home = "/Users/someone"

    /// An Xcode-shaped bundle: the identifier every real Xcode carries, at a given version.
    private static func xcode(_ shortVersion: String) -> XcodeInstallations.BundleInfo {
        XcodeInstallations.BundleInfo(identifier: XcodeInstallations.bundleIdentifier,
                                      shortVersion: shortVersion)
    }

    /// A fake install layout: root → its `.app` bundles, and bundle → what its `Info.plist` says.
    /// Anything not listed answers "not an Xcode", exactly as the real probe does. `aliases` maps a
    /// symbolic-link entry to the real bundle it leads to; an entry not listed there is a real bundle.
    private static func locate(_ version: String,
                               installs: [String: XcodeInstallations.BundleInfo],
                               aliases: [String: String] = [:],
                               home: String = home) throws -> String {
        try XcodeInstallations.developerDirectory(
            version: version,
            home: home,
            bundlesInRoot: { root in
                installs.keys
                    .filter { $0.hasPrefix("\(root)/") && !$0.dropFirst(root.count + 1).contains("/") }
                    .sorted()
            },
            infoForBundle: { installs[$0] },
            canonicalBundle: { aliases[$0] ?? $0 }
        )
    }

    /// A throwaway home directory, symbolic links in its own path already resolved (macOS's temporary
    /// directory sits under the `/var` link), so expected paths can be spelled by concatenation.
    private static func makeHome() throws -> String {
        let name = "xcode-installations-\(UUID().uuidString)"
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: directory.appendingPathComponent("Applications"),
                                                withIntermediateDirectories: true)
        return directory.resolvingSymlinksInPath().path
    }

    /// A REAL Xcode-shaped bundle on disk: the `xcodebuild` probe, executable, and an `Info.plist`
    /// carrying the Xcode identifier at `shortVersion` — everything `bundleInfo(ofBundle:)` reads.
    private static func makeFakeXcode(at bundle: String, shortVersion: String) throws {
        let manager = FileManager.default
        let developer = "\(bundle)/\(DeveloperDirectory.bundleSuffix)"
        let probe = "\(developer)/\(DeveloperDirectory.probeRelativePath)"
        try manager.createDirectory(atPath: (probe as NSString).deletingLastPathComponent,
                                    withIntermediateDirectories: true)
        let created = manager.createFile(atPath: probe,
                                         contents: Data("#!/bin/sh\n".utf8),
                                         attributes: [.posixPermissions: 0o755])
        #expect(created)
        let plist: [String: Any] = [
            XcodeInstallations.identifierKey: XcodeInstallations.bundleIdentifier,
            XcodeInstallations.shortVersionKey: shortVersion
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: URL(fileURLWithPath: "\(bundle)/Contents/Info.plist"))
    }

    /// The real-file-system locator, confined to the throwaway home's `Applications` root so the host's
    /// own `/Applications` never takes part.
    private static func locateOnDisk(_ version: String, home: String) throws -> String {
        try XcodeInstallations.developerDirectory(
            version: version,
            home: home,
            bundlesInRoot: { root in
                root == "\(home)/Applications" ? XcodeInstallations.appBundles(in: root) : []
            },
            infoForBundle: XcodeInstallations.bundleInfo(ofBundle:),
            canonicalBundle: XcodeInstallations.canonicalPath(ofBundle:)
        )
    }

    @Test("the one Xcode reporting the pinned version answers with its Contents/Developer")
    func exactMatchResolves() throws {
        // Given: two Xcodes installed the ordinary way, one of them the pin.
        let installs = [
            "/Applications/Xcode.app": Self.xcode("27.0"),
            "/Applications/Xcode-26.6.app": Self.xcode("26.6")
        ]

        // When: the pin is looked up.
        let path = try Self.locate("27.0", installs: installs)

        // Then: the developer directory of that bundle, and never the other one.
        #expect(path == "/Applications/Xcode.app/Contents/Developer")
    }

    @Test("the version is matched in FULL — 27.0 is not 27.0.1")
    func versionIsMatchedInFull() {
        // Given: only a point release of the pinned major.minor is installed.
        let installs = ["/Applications/Xcode.app": Self.xcode("27.0.1")]

        // When/Then: a prefix is not a match, so the pin is refused rather than silently satisfied by
        // an Xcode that did not render the snapshot corpus.
        let error = #expect(throws: XcodeInstallationsError.self) {
            try Self.locate("27.0", installs: installs)
        }
        #expect(error == .notInstalled(version: "27.0", roots: XcodeInstallations.roots(home: Self.home)))
    }

    @Test("the Xcodes.app root is searched, not only /Applications")
    func xcodesAppRootIsSearched() throws {
        // Given: an Xcode installed under the Xcodes.app layout, which nests bundles one level down.
        let installs = ["/Applications/Xcode/Xcode-27.0.app": Self.xcode("27.0")]

        // When: the pin is looked up.
        let path = try Self.locate("27.0", installs: installs)

        // Then: it is found there too.
        #expect(path == "/Applications/Xcode/Xcode-27.0.app/Contents/Developer")
    }

    @Test("the per-user ~/Applications root is searched, through the injected home")
    func perUserRootIsSearched() throws {
        // Given: an Xcode installed only in this user's own Applications folder.
        let installs = ["\(Self.home)/Applications/Xcode.app": Self.xcode("27.0")]

        // When: the pin is looked up with that home injected.
        let path = try Self.locate("27.0", installs: installs)

        // Then: the third root contributed the match.
        #expect(path == "\(Self.home)/Applications/Xcode.app/Contents/Developer")
    }

    @Test("an app that is not Xcode is ignored even when it reports the same version")
    func nonXcodeBundleIsIgnored() {
        // Given: some other .app carrying the pinned version string — the identifier is what decides.
        let installs = [
            "/Applications/NotXcode.app": XcodeInstallations.BundleInfo(identifier: "com.example.NotXcode",
                                                                        shortVersion: "27.0")
        ]

        // When/Then: no Xcode matched, so the pin fails rather than resolving to a stranger's bundle.
        #expect(throws: XcodeInstallationsError.self) {
            try Self.locate("27.0", installs: installs)
        }
    }

    @Test("zero matches name the version, the roots searched, and the pin to fix")
    func zeroMatchesNameThePin() {
        // Given: a host with no Xcode at all.
        // When: the pin is looked up.
        let error = #expect(throws: XcodeInstallationsError.self) {
            try Self.locate("27.0", installs: [:])
        }

        // Then: the message is the whole diagnosis — what was wanted, where it was looked for, and
        // which line to edit (together with Codemagic's duplicate).
        let description = error?.description ?? ""
        #expect(description.contains("27.0"))
        #expect(description.contains("/Applications"))
        #expect(description.contains("/Applications/Xcode"))
        #expect(description.contains("\(Self.home)/Applications"))
        #expect(description.contains("XCODE_VERSION in mise.toml [env]"))
        #expect(description.contains("codemagic.yaml"))
    }

    @Test("aliases of ONE bundle collapse to one match, answered by the resolved real path")
    func aliasesOfOneBundleCollapse() throws {
        // Given: the hosted-image layout — one real bundle and three alias entries leading to it, the
        // aliases sorting BEFORE the real name so the listing reaches an alias first.
        let real = "/Applications/Xcode_27.0.0.app"
        let aliasNames = ["/Applications/Xcode.app", "/Applications/Xcode_27.0.app", "/Applications/Xcode_27.app"]
        var installs = [real: Self.xcode("27.0")]
        for alias in aliasNames {
            installs[alias] = Self.xcode("27.0")
        }
        let aliases = Dictionary(uniqueKeysWithValues: aliasNames.map { ($0, real) })

        // When: the pin is looked up.
        let path = try Self.locate("27.0", installs: installs, aliases: aliases)

        // Then: one Xcode, not four — and the path is the real bundle's, never the first alias listed.
        #expect(path == "\(real)/Contents/Developer")
    }

    @Test("on disk: symbolic-link aliases of one real bundle resolve to that bundle")
    func symlinkAliasesOnDiskResolve() throws {
        // Given: a real fake Xcode 27.0 in a throwaway Applications root, plus the hosted image's alias
        // names as symbolic links to it (relative links, and one absolute).
        let home = try Self.makeHome()
        defer { try? FileManager.default.removeItem(atPath: home) }
        let root = "\(home)/Applications"
        let real = "\(root)/Xcode_27.0.0.app"
        try Self.makeFakeXcode(at: real, shortVersion: "27.0")
        try FileManager.default.createSymbolicLink(atPath: "\(root)/Xcode_27.0.app",
                                                   withDestinationPath: "Xcode_27.0.0.app")
        try FileManager.default.createSymbolicLink(atPath: "\(root)/Xcode_27.app",
                                                   withDestinationPath: "Xcode_27.0.0.app")
        try FileManager.default.createSymbolicLink(atPath: "\(root)/Xcode.app", withDestinationPath: real)

        // When: the pin is looked up through the real lister, probe, plist reader and link resolver.
        let path = try Self.locateOnDisk("27.0", home: home)

        // Then: the aliases collapse, and the answer is the real bundle's developer directory.
        #expect(path == "\(real)/Contents/Developer")
    }

    @Test("on disk: aliases collapse but a second REAL copy is still REFUSED as ambiguous")
    func aliasesPlusSecondRealCopyIsAmbiguous() throws {
        // Given: one real bundle with two aliases, and a second real COPY reporting the same version.
        let home = try Self.makeHome()
        defer { try? FileManager.default.removeItem(atPath: home) }
        let root = "\(home)/Applications"
        let real = "\(root)/Xcode_27.0.0.app"
        let copy = "\(root)/Xcode-copy.app"
        try Self.makeFakeXcode(at: real, shortVersion: "27.0")
        try Self.makeFakeXcode(at: copy, shortVersion: "27.0")
        try FileManager.default.createSymbolicLink(atPath: "\(root)/Xcode.app",
                                                   withDestinationPath: "Xcode_27.0.0.app")
        try FileManager.default.createSymbolicLink(atPath: "\(root)/Xcode_27.app",
                                                   withDestinationPath: "Xcode_27.0.0.app")

        // When: the pin is looked up.
        let error = #expect(throws: XcodeInstallationsError.self) {
            try Self.locateOnDisk("27.0", home: home)
        }

        // Then: exactly the two real bundles are named (in listing order), no alias among them.
        #expect(error == .ambiguous(version: "27.0", paths: [copy, real]))
    }

    @Test("two matches are REFUSED, with both paths named")
    func ambiguityIsRefused() {
        // Given: the same version installed twice as two REAL bundles (no alias between them) — a copy,
        // or an Xcodes.app install beside a dragged-in one.
        let installs = [
            "/Applications/Xcode.app": Self.xcode("27.0"),
            "/Applications/Xcode/Xcode-27.0.app": Self.xcode("27.0")
        ]

        // When: the pin is looked up.
        let error = #expect(throws: XcodeInstallationsError.self) {
            try Self.locate("27.0", installs: installs)
        }

        // Then: no winner is picked; both are named so the reader can remove or rename one.
        #expect(error == .ambiguous(version: "27.0",
                                    paths: ["/Applications/Xcode.app", "/Applications/Xcode/Xcode-27.0.app"]))
        let description = error?.description ?? ""
        #expect(description.contains("/Applications/Xcode.app"))
        #expect(description.contains("/Applications/Xcode/Xcode-27.0.app"))
        #expect(description.contains("Ambiguity is refused"))
    }
}
