//
//  TuistCheckoutLinksTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("The check for package checkouts that link to nothing, before generate runs Tuist")
struct TuistCheckoutLinksTests {
    /// A fresh repository root of its own for one test, holding the folders named; the caller removes it.
    private static func makeRoot(folders: [String]) throws -> URL {
        let name = "armador-checkout-links-\(UUID().uuidString)"
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        for folder in folders {
            try FileManager.default.createDirectory(at: root.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
        return root
    }

    private static func link(_ path: String, to target: String, in root: URL) throws {
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent(path),
                                                   withDestinationURL: root.appendingPathComponent(target))
    }

    @Test("a link to a removed folder is reported; a live link and a real folder are not")
    func brokenLink() throws {
        // Given: the three shapes a checkouts folder can hold.
        let root = try Self.makeRoot(folders: ["cache/alive", "Tuist/.build/checkouts/plain"])
        defer { try? FileManager.default.removeItem(at: root) }
        try Self.link("Tuist/.build/checkouts/alive-package", to: "cache/alive", in: root)
        try Self.link("Tuist/.build/checkouts/gone-package", to: "cache/gone", in: root)

        // When: the folder is checked.
        let dangling = TuistCheckoutLinks.danglingEntries(in: root.appendingPathComponent("Tuist/.build/checkouts"))

        // Then: only the link to nothing is reported.
        #expect(dangling == ["gone-package"])
    }

    @Test("several broken links are reported sorted")
    func sorted() throws {
        // Given: two broken links created out of name order.
        let root = try Self.makeRoot(folders: [])
        defer { try? FileManager.default.removeItem(at: root) }
        for name in ["zeta", "alpha"] {
            try Self.link(name, to: "gone-\(name)", in: root)
        }

        // When / Then: both, by name.
        #expect(TuistCheckoutLinks.danglingEntries(in: root) == ["alpha", "zeta"])
    }

    @Test("a run goes on with no Tuist folder, no checkouts folder, or live links only")
    func passes() throws {
        // Given: a repository with no `Tuist/` folder.
        let root = try Self.makeRoot(folders: ["cache/alive"])
        defer { try? FileManager.default.removeItem(at: root) }

        // When / Then: nothing stops it, nor once the folder exists with no checkout, as in a fresh one.
        #expect(TuistCheckoutLinks.stopLines(root: root, tuistDirectory: "").isEmpty)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("Tuist"), withIntermediateDirectories: true)
        #expect(TuistCheckoutLinks.stopLines(root: root, tuistDirectory: "").isEmpty)

        // When / Then: nor with a checkout whose cache folder is there.
        try FileManager.default.createDirectory(at: root.appendingPathComponent("Tuist/.build/checkouts"),
                                                withIntermediateDirectories: true)
        try Self.link("Tuist/.build/checkouts/package", to: "cache/alive", in: root)
        #expect(TuistCheckoutLinks.stopLines(root: root, tuistDirectory: "").isEmpty)
    }

    @Test("the checkouts are those of the Tuist folder serving the manifests, above them or beside them",
          arguments: ["Tuist", "Apps/Tuist"])
    func locatedTuistFolder(tuist: String) throws {
        // Given: manifests in `Apps`, and a broken checkout in the `Tuist/` folder that serves them.
        let root = try Self.makeRoot(folders: ["Apps", "\(tuist)/.build/checkouts"])
        defer { try? FileManager.default.removeItem(at: root) }
        try Self.link("\(tuist)/.build/checkouts/package", to: "gone", in: root)

        // When: the check runs for those manifests.
        let lines = TuistCheckoutLinks.stopLines(root: root, tuistDirectory: "Apps")

        // Then: it stops, naming that folder and the entry.
        #expect(lines.first?.contains("1 entry of \(tuist)/.build/checkouts is a link") == true)
        #expect(lines.first?.hasSuffix(": package") == true)
        #expect(lines.contains { $0.contains("Remove \(tuist)/.build by hand") })
    }

    @Test("the check deletes nothing: the broken link is still there afterwards")
    func deletesNothing() throws {
        // Given: one broken checkout.
        let root = try Self.makeRoot(folders: ["Tuist/.build/checkouts"])
        defer { try? FileManager.default.removeItem(at: root) }
        try Self.link("Tuist/.build/checkouts/package", to: "gone", in: root)

        // When: the check stops on it.
        #expect(!TuistCheckoutLinks.stopLines(root: root, tuistDirectory: "").isEmpty)

        // Then: the link is there, for a person to remove.
        let path = root.appendingPathComponent("Tuist/.build/checkouts/package").path
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: path).hasSuffix("gone"))
    }

    @Test("the failure says which entries, that install cannot repair them, and the step to take by hand")
    func failureLines() {
        // Given / When: the lines for two broken entries.
        let lines = TuistCheckoutLinks.failureLines(dangling: ["alpha", "beta"], tuistFolder: "Tuist")
        let text = lines.joined(separator: "\n")

        // Then: the reader learns what is broken, what to do, and where the reason is.
        #expect(lines.first?.hasPrefix("✗ generate: 2 entries of Tuist/.build/checkouts are links") == true)
        #expect(text.contains("alpha, beta"))
        #expect(text.contains("`tuist install` cannot repair"))
        #expect(text.contains("Remove Tuist/.build by hand"))
        #expect(text.contains("mise run generate"))
        #expect(text.contains("gotchas.md § An emptied user cache leaves"))
    }
}
