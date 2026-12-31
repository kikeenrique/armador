//
//  TestMatrix.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// Every declared test of the repository, with where it compiles and what runs it — the measurement
/// behind `reference/test-matrix.md`, from the tree and the gathered facts, never a test run.
///
/// A test runs on a platform when its guards compile it there (``TestSourceScan``), its own target
/// builds for it (``platforms(of:module:)``), and a plan lists its target without skipping it by tag
/// (``TestPlanFile``); the plans name no destination. The rows partition the tests: a test a
/// tag-selecting plan picks is that plan's row, every other test its kind's.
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
    /// The folder, relative to the repository root, the source paths sit under.
    public let modulesDirectory: String
    /// The app's platforms (the default scheme's), in `Platform` order: the baseline a kind's destinations
    /// and a guard must cover or explain, and the page's platform columns.
    public let platforms: [Platform]
    /// What each gathered target builds for, by target name.
    let gatheredBuilds: [String: TestTargetBuild]

    /// Measure the matrix. `sources` maps each test source's path (`<modulesDirectory>/<Module>/<kind
    /// directory>/…swift`) to its text, `manifests` each `Tuist/ProjectDescriptionHelpers` file's path
    /// to its text, `plans` each test plan's name to its JSON, `miseToml` is `mise.toml`, and
    /// `referenceImages` lists the paths of the committed `.png` references, `platforms` are the app's,
    /// and `targets` are the gathered ones, whose destinations are those of each target on its own.
    public init(sources: [String: String],
                manifests: [String: String],
                plans: [String: String],
                miseToml: String,
                referenceImages: [String],
                modulesDirectory: String = ModulesLocation.directory,
                platforms: [Platform] = AppPlatforms.declared,
                targets: [GatheredTarget] = []) {
        self.modulesDirectory = modulesDirectory
        self.platforms = platforms
        let gatheredBuilds = Self.gatheredBuilds(targets)
        self.gatheredBuilds = gatheredBuilds
        var problems: [TestMatrixProblem] = []
        scans = sources.keys.sorted().map { TestSourceScan(path: $0, text: sources[$0] ?? "", platforms: platforms) }
        problems += scans.flatMap(\.problems)

        var kindManifests: [TestKind: TestKindManifest] = [:]
        for kind in TestKind.allCases {
            do {
                let manifest = try TestKindManifest(kind: kind, files: manifests)
                kindManifests[kind] = manifest
                problems += Self.targetScopeProblems(manifest, platforms: platforms)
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
            pins = try SimulatorPins(miseToml: miseToml, platforms: platforms)
        } catch {
            pins = nil
            problems.append(error)
        }

        var modules: [TestKind: Set<String>] = [:]
        for path in sources.keys {
            if let (kind, module) = Self.place(of: path, modulesDirectory: modulesDirectory) {
                modules[kind, default: []].insert(module)
            }
        }
        self.modules = modules.mapValues { $0.sorted() }
        tests = Self.tests(scans: scans, plans: parsedPlans, modulesDirectory: modulesDirectory) { target, kind in
            gatheredBuilds[target]?.platforms ?? kindManifests[kind]?.platforms ?? PlatformCondition.all
        }
        corpus = ReferenceImageCorpus(paths: referenceImages, modulesDirectory: modulesDirectory, platforms: platforms)
        self.problems = problems
    }

    /// What each of `targets` that lists a destination builds for, by target name.
    private static func gatheredBuilds(_ targets: [GatheredTarget]) -> [String: TestTargetBuild] {
        let listed = targets.filter { !$0.destinations.isEmpty }
        return Dictionary(listed.map { ($0.name, TestTargetBuild($0)) }) { $0.union($1) }
    }

    /// The kind and module of a test source path, `<modulesDirectory>/<Module>/<kind directory>/…`.
    public static func place(of path: String,
                             modulesDirectory: String = ModulesLocation.directory) -> (kind: TestKind, module: String)? {
        guard let parts = ModulesLocation.moduleRelativeComponents(path, modulesDirectory: modulesDirectory),
              parts.count > 2,
              let kind = TestKind.allCases.first(where: { $0.directory == parts[1] }) else {
            return nil
        }
        return (kind, parts[0])
    }

    /// The lines that stop the command when the modules folder is absent; `nil` when `isDirectory` says
    /// it exists as a folder. The lines name the folder and the variable that moves it.
    public static func missingModulesDirectoryLines(modulesDirectory: String, isDirectory: Bool) -> [String]? {
        // swiftlint:disable:previous discouraged_optional_collection - nil (nothing stops) is not empty (stop with no line)
        guard !isDirectory else {
            return nil
        }
        return [
            "✗ \(modulesDirectory) is missing: test-matrix reads each module's test folders from it, and never "
                + "creates it.",
            "  armador takes the folder from the targets' source folders in build/armador.json "
                + "(`mise run generate` gathers it again; `--projects` names another folder)."
        ]
    }

    /// A kind whose destinations leave out one of the app's `platforms` must say why above their
    /// declaration; one that leaves out none must not carry a scope comment. A destination outside the
    /// app's platforms is a problem of its own: the test helpers and the default scheme's targets disagree, and
    /// silently dropping the platform would hide which one is wrong.
    static func targetScopeProblems(_ manifest: TestKindManifest,
                                    platforms: [Platform] = Platform.allCases)
        -> [TestMatrixProblem] {
        let app = Set(platforms)
        let undeclared = Platform.allCases.filter { manifest.platforms.contains($0) && !app.contains($0) }
        let outside: [TestMatrixProblem] = undeclared.isEmpty ? [] : [.undeclaredDestination(
            path: manifest.destinationsPath,
            line: manifest.destinationsLine,
            kind: manifest.kind.title,
            platforms: undeclared.map(\.rawValue)
        )]
        let narrowed = manifest.platforms.intersection(app) != app
        return outside + scopeProblems(manifest, narrowed: narrowed)
    }

    /// Whether the scope comment above a kind's destinations agrees with whether they narrow.
    private static func scopeProblems(_ manifest: TestKindManifest, narrowed: Bool) -> [TestMatrixProblem] {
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

    /// Every declared test, placed in its row, with the platforms it runs on; `built` gives the platforms
    /// a target, named with its kind, builds for.
    static func tests(scans: [TestSourceScan],
                      plans: [TestPlanFile],
                      modulesDirectory: String = ModulesLocation.directory,
                      built: (_ target: String, _ kind: TestKind) -> Set<Platform>) -> [Test] {
        let tagNames = Set(plans.flatMap { $0.entries.flatMap { $0.selectedTags + $0.skippedTags } })
        var tests: [Test] = []
        for scan in scans {
            guard let (kind, module) = place(of: scan.path, modulesDirectory: modulesDirectory) else {
                continue
            }
            let target = module + kind.directory
            let suiteTags = tags(in: scan.suiteAttributes.joined(separator: " "), known: tagNames)
            let built = built(target, kind)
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

    /// The app's platforms `module`'s target of `kind` builds for: the gathered target's own, else its
    /// kind's, else all of them when the kind's manifest could not be read.
    ///
    /// The manifests' text gives one destination list per kind, so only the gathered facts tell apart two
    /// targets of a kind that build for different platforms.
    public func platforms(of kind: TestKind, module: String) -> Set<Platform> {
        let app = Set(platforms)
        return (build(of: module + kind.directory, kind: kind)?.platforms ?? app).intersection(app)
    }

    /// What the target named `target` builds for: the gathered target's own values, else its `kind`'s; nil
    /// when the kind's manifest could not be read either.
    func build(of target: String, kind: TestKind) -> TestTargetBuild? {
        gatheredBuilds[target] ?? manifests[kind].map { TestTargetBuild($0) }
    }
}
