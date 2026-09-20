//
//  XcodeInstallationsTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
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
    /// Anything not listed answers "not an Xcode", exactly as the real probe does.
    private static func locate(_ version: String,
                               installs: [String: XcodeInstallations.BundleInfo],
                               home: String = home) throws -> String {
        try XcodeInstallations.developerDirectory(
            version: version,
            home: home,
            bundlesInRoot: { root in
                installs.keys
                    .filter { $0.hasPrefix("\(root)/") && !$0.dropFirst(root.count + 1).contains("/") }
                    .sorted()
            },
            infoForBundle: { installs[$0] }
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

    @Test("two matches are REFUSED, with both paths named")
    func ambiguityIsRefused() {
        // Given: the same version installed twice — a copy, or an Xcodes.app install beside a
        // dragged-in one.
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
