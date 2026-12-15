//
//  FixtureCopiesPlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Which fresh copies of a tracked fixtures folder `armador test --fixture-copies` makes before a run,
/// and where, so each launch of the app under test can take a copy no earlier launch has touched.
///
/// The test runner cannot always copy the fixtures itself (the macOS UI-test runner is sandboxed), and
/// an app task that copies them and exports a variable around the run breaks the rule that every test
/// switch is an `armador test` flag. So armador copies, under its own output area, and hands the test
/// process only the place (``TestProcessVariables/fixtureCopiesVariable``).
///
/// Pure: the folder's listing is injected; the copying is the command's.
/// `specs/build-and-commands.md` § `armador test` — options, banner, exit codes, *Fixture copies*.
public struct FixtureCopiesPlan: Sendable, Equatable {
    /// One entry of the fixtures folder's top level, as the command read it.
    public struct Entry: Sendable, Equatable {
        public let name: String
        public let isDirectory: Bool

        public init(name: String, isDirectory: Bool) {
            self.name = name
            self.isDirectory = isDirectory
        }
    }

    /// What the command found at the fixtures folder's path.
    public enum Listing: Sendable, Equatable {
        /// Nothing, or something that is not a folder.
        case noFolder
        /// A folder, with its top-level entries.
        case entries([Entry])
    }

    /// What the invocation asked for.
    public struct Request: Sendable, Equatable {
        /// The `--fixture-copies` value, relative to the repository root (an absolute path is taken as
        /// is), or `nil` when the flag was not passed.
        public let folder: String?
        /// The `--fixture-copies-each` value, or `nil` when it was not passed.
        public let each: Int?
        /// Whether the run's mode runs tests; a build-only run has no test to hand copies to.
        public let runsTests: Bool

        public init(folder: String?, each: Int?, runsTests: Bool) {
            self.folder = folder
            self.each = each
            self.runsTests = runsTests
        }
    }

    /// Where the run lives: the repository root, the build output folder, and the run's label, the
    /// device's suffix included.
    public struct Place: Sendable, Equatable {
        public let root: URL
        public let buildDir: URL
        public let label: String

        public init(root: URL, buildDir: URL, label: String) {
            self.root = root
            self.buildDir = buildDir
            self.label = label
        }
    }

    /// One copy to make: a whole fixture folder, hidden files included, to its numbered place.
    public struct Copy: Sendable, Equatable {
        public let source: URL
        public let destination: URL

        public init(source: URL, destination: URL) {
            self.source = source
            self.destination = destination
        }
    }

    /// The default of `--fixture-copies-each`.
    public static let defaultCopiesEach = 1

    /// The tracked folder whose immediate subfolders are the fixtures, absolute.
    public let fixtures: URL

    /// The folder the copies go into, emptied first: `build/TestFixtures-<label>`.
    public let destination: URL

    /// The fixtures' names, sorted, so the copies and the banner do not depend on the listing's order.
    public let fixtureNames: [String]

    /// How many copies of each fixture.
    public let copiesEach: Int

    /// Every copy, fixture by fixture, numbered from 1: `<fixture>-<n>`.
    public var copies: [Copy] {
        fixtureNames.flatMap { name in
            (1 ... copiesEach).map { number in
                Copy(source: fixtures.appendingPathComponent(name, isDirectory: true),
                     destination: destination.appendingPathComponent("\(name)-\(number)", isDirectory: true))
            }
        }
    }

    /// The pre-run `▶ fixture copies:` line.
    public var summary: String {
        let count = fixtureNames.count * copiesEach
        let noun = count == 1 ? "copy" : "copies"
        return "\(count) \(noun) (\(copiesEach) each of \(fixtureNames.joined(separator: ", "))) → \(destination.path)"
    }

    /// The folder a run's copies go into, named by the run's label like its result bundle, so two runs
    /// with different labels never share one: `build/TestFixtures-<label>`, or `build/TestFixtures`
    /// for the unlabelled run.
    public static func destination(label: String, buildDir: URL) -> URL {
        buildDir.appendingPathComponent(label.isEmpty ? "TestFixtures" : "TestFixtures-\(label)", isDirectory: true)
    }

    /// The plan for this invocation, `nil` without `--fixture-copies`, or the reason the run stops.
    ///
    /// - Parameters:
    ///   - request: the options as typed, and whether the run runs tests.
    ///   - place: the repository root, the build folder and the run's label.
    ///   - listing: what is at an absolute folder path.
    public static func resolve(_ request: Request,
                               in place: Place,
                               listing: (URL) -> Listing) -> Result<FixtureCopiesPlan?, FixtureCopiesError> {
        guard let folder = request.folder else {
            return request.each == nil ? .success(nil) : .failure(.eachWithoutFolder)
        }
        let copiesEach = request.each ?? defaultCopiesEach
        guard copiesEach >= 1 else {
            return .failure(.eachBelowOne(copiesEach))
        }
        guard request.runsTests else {
            return .failure(.buildOnly)
        }
        let fixtures = URL(fileURLWithPath: folder, isDirectory: true, relativeTo: place.root).standardizedFileURL
        guard case let .entries(entries) = listing(fixtures) else {
            return .failure(.noFolder(folder))
        }
        // A dot-folder is a tool's (a version-control or editor folder), never a fixture.
        let names = entries.filter { $0.isDirectory && !$0.name.hasPrefix(".") }.map(\.name).sorted()
        guard !names.isEmpty else {
            return .failure(.noFixture(folder))
        }
        return .success(FixtureCopiesPlan(fixtures: fixtures,
                                          destination: destination(label: place.label, buildDir: place.buildDir),
                                          fixtureNames: names,
                                          copiesEach: copiesEach))
    }
}
