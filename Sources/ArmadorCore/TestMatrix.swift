//
//  TestMatrix.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The measured test matrix behind `reference/test-matrix.md`: every declared test, the platforms
//  it compiles for, and the plans that run it, from source + manifests + test plans + `mise.toml`
//  only — never a test run. Pure: `armador test-matrix` reads the files and hands their text in.
//
//  A test runs on a platform when its guards compile it there (``TestSourceScan``), its kind's
//  targets build for it (``TestKindManifest``), and a plan lists its target without skipping it by
//  tag (``TestPlanFile``). The matrix's ROWS partition the tests: a test a tag-selecting plan picks
//  (the Contract plan's `.integrationContract`) is that plan's row; every other test is its kind's.
//  The test plans name no destination, so a plan runs wherever its targets build.
//

import ReleaseCore

/// Every declared test of the repository, with where it compiles and what runs it.
public struct TestMatrix: Sendable {
    /// One declared test.
    public struct Test: Equatable, Sendable {
        /// Its kind.
        public let kind: TestKind
        /// Its module.
        public let module: String
        /// Its source file, relative to the repository root.
        public let path: String
        /// The declaration.
        public let declaration: TestDeclaration
        /// The plan tags it carries.
        public let tags: Set<String>
        /// The matrix row it belongs to.
        public let row: Row
        /// The platforms it runs on.
        public let runsOn: Set<Platform>

        /// The test target it belongs to.
        public var target: String {
            module + kind.directory
        }
    }

    /// A row of the "what runs where" table.
    public enum Row: Hashable, Sendable {
        /// The tests of a kind that no tag-selecting plan claims.
        case kind(TestKind)
        /// The tests a tag-selecting plan selects, by plan name.
        case taggedPlan(String)
    }

    /// Every test, sorted by kind, module, path and line.
    public let tests: [Test]
    /// Every scanned test source, by path.
    public let scans: [TestSourceScan]
    /// What each kind's targets declare, for the kinds whose manifests could be read.
    public let manifests: [TestKind: TestKindManifest]
    /// The test plans, by name.
    public let plans: [TestPlanFile]
    /// The simulator pins.
    public let pins: SimulatorPins?
    /// The modules with a source directory of each kind.
    public let modules: [TestKind: [String]]
    /// The committed snapshot references.
    public let corpus: ReferenceImageCorpus
    /// What stops the matrix from being measured, or a guard that breaks the platform-scope convention.
    public let problems: [TestMatrixProblem]

    /// Measure the matrix. `sources` maps each test source's path (`Projects/<Module>/<kind
    /// directory>/…swift`) to its text, `manifests` each `Tuist/ProjectDescriptionHelpers` file's path
    /// to its text, `plans` each test plan's name to its JSON, `miseToml` is `mise.toml`, and
    /// `referenceImages` lists the paths of the committed `.png` references.
    public init(sources: [String: String],
                manifests: [String: String],
                plans: [String: String],
                miseToml: String,
                referenceImages: [String]) {
        var problems: [TestMatrixProblem] = []
        scans = sources.keys.sorted().map { TestSourceScan(path: $0, text: sources[$0] ?? "") }
        problems += scans.flatMap(\.problems)

        var kindManifests: [TestKind: TestKindManifest] = [:]
        for kind in TestKind.allCases {
            do {
                let manifest = try TestKindManifest(kind: kind, files: manifests)
                kindManifests[kind] = manifest
                problems += Self.targetScopeProblems(manifest)
            } catch {
                problems.append(error)
            }
        }
        self.manifests = kindManifests

        var parsedPlans: [TestPlanFile] = []
        for name in plans.keys.sorted() {
            do {
                try parsedPlans.append(TestPlanFile(name: name, json: plans[name] ?? ""))
            } catch {
                problems.append(error)
            }
        }
        self.plans = parsedPlans

        do {
            pins = try SimulatorPins(miseToml: miseToml)
        } catch {
            pins = nil
            problems.append(error)
        }

        var modules: [TestKind: Set<String>] = [:]
        for path in sources.keys {
            if let (kind, module) = Self.place(of: path) {
                modules[kind, default: []].insert(module)
            }
        }
        self.modules = modules.mapValues { $0.sorted() }
        tests = Self.tests(scans: scans, manifests: kindManifests, plans: parsedPlans)
        corpus = ReferenceImageCorpus(paths: referenceImages)
        self.problems = problems
    }

    /// The kind and module of a test source path, `Projects/<Module>/<kind directory>/…`.
    public static func place(of path: String) -> (kind: TestKind, module: String)? {
        let parts = path.split(separator: "/")
        guard parts.count > 3, parts[0] == "Projects",
              let kind = TestKind.allCases.first(where: { $0.directory == parts[2] }) else {
            return nil
        }
        return (kind, String(parts[1]))
    }

    /// A kind whose destinations leave out a platform must say why above their declaration; one
    /// that leaves out none must not carry a scope comment.
    static func targetScopeProblems(_ manifest: TestKindManifest) -> [TestMatrixProblem] {
        let narrowed = manifest.platforms != PlatformCondition.all
        switch (narrowed, manifest.reading) {
        case (true, .scope),
             (false, .absent):
            return []
        case (true, .absent):
            let path = manifest.destinationsPath
            return [.missingTargetScope(path: path, line: manifest.destinationsLine, kind: manifest.kind.title)]
        case let (true, .malformed(text)):
            return [.malformedScope(path: manifest.destinationsPath, line: manifest.destinationsLine, text: text)]
        case (false, .scope),
             (false, .malformed):
            return [.strayScope(path: manifest.destinationsPath, line: manifest.destinationsLine)]
        }
    }

    /// Every declared test, placed in its row, with the platforms it runs on.
    static func tests(scans: [TestSourceScan],
                      manifests: [TestKind: TestKindManifest],
                      plans: [TestPlanFile]) -> [Test] {
        let tagNames = Set(plans.flatMap { $0.entries.flatMap { $0.selectedTags + $0.skippedTags } })
        var tests: [Test] = []
        for scan in scans {
            guard let (kind, module) = place(of: scan.path) else {
                continue
            }
            let target = module + kind.directory
            let suiteTags = tags(in: scan.suiteAttributes.joined(separator: " "), known: tagNames)
            let built = manifests[kind]?.platforms ?? PlatformCondition.all
            for declaration in scan.declarations {
                let tags = suiteTags.union(Self.tags(in: declaration.attribute, known: tagNames))
                let entries = plans.flatMap { plan in
                    plan.entries.filter { $0.target == target }.map { (plan: plan, entry: $0) }
                }
                let selecting = entries.first { !$0.entry.selectedTags.isEmpty && $0.entry.runs(tags: tags) }
                let runs = entries.contains { $0.entry.runs(tags: tags) }
                tests.append(Test(
                    kind: kind,
                    module: module,
                    path: scan.path,
                    declaration: declaration,
                    tags: tags,
                    row: selecting.map { .taggedPlan($0.plan.name) } ?? .kind(kind),
                    runsOn: runs ? declaration.platforms.intersection(built) : []
                ))
            }
        }
        return tests.sorted { lhs, rhs in
            (TestKind.allCases.firstIndex(of: lhs.kind) ?? 0, lhs.module, lhs.path, lhs.declaration.line)
                < (TestKind.allCases.firstIndex(of: rhs.kind) ?? 0, rhs.module, rhs.path, rhs.declaration.line)
        }
    }

    /// The tags among `known` that `attribute` names (`.tag`, followed by a non-identifier character).
    static func tags(in attribute: String, known: Set<String>) -> Set<String> {
        known.filter { tag in
            var rest = Substring(attribute)
            while let range = rest.range(of: tag) {
                let next = rest[range.upperBound...].first
                if next.map({ !($0.isLetter || $0.isNumber || $0 == "_") }) ?? true {
                    return true
                }
                rest = rest[range.upperBound...]
            }
            return false
        }
    }
}
