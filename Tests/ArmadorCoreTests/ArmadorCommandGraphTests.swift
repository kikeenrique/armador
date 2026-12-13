//
//  ArmadorCommandGraphTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ArmadorCore

@Suite("ArmadorCommandGraph — what armador's subcommands run")
struct ArmadorCommandGraphTests {
    private static let root = """
    struct Tool: ParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "armador",
            subcommands: [BuildCommand.self, ShotCommand.self, RunCommand.self, GroupCommand.self]
        )
    }
    """

    private static func file(_ name: String, _ text: String) -> ArmadorSourceFile {
        ArmadorSourceFile(path: "Sources/armador/\(name)", text: text)
    }

    @Test("Shell.run, Shell.pipe and xcrun dispatch are read from literals; comments and strings are not")
    func launchSites() {
        // Given: a file launching through every Shell form, with decoys in a comment and a string.
        let source = Self.file("BuildCommand.swift", """
        // Shell.run("decoy", [])
        let note = "Shell.run(\\"decoy\\", [])"
        let create = ["simctl", "create"]
        try Shell.pipe("tuist", arguments, into: "xcsift", ["-f", "toon"])
        try Shell.run("xcrun", ["xcresulttool", "get"], echo: false)
        try Shell.run("xcrun", create)
        try Shell.run("xcrun", Plan.arguments(udid: udid))
        """)
        let plan = Self.file("Plan.swift", """
        enum Plan {
            static func arguments(udid: String) -> [String] {
                ["log", "show"]
            }
        }
        """)

        // When: the file's launch sites are read.
        let sites = ArmadorLaunchScanner.sites(in: source, lookup: ["Plan": [plan]])

        // Then: every program is resolved, the dispatched ones to their tool, and nothing is left over.
        #expect(sites.tools == ["tuist", "xcsift", "xcresulttool", "simctl", "log"])
        #expect(sites.unresolved.isEmpty)
    }

    @Test("a dispatcher's leading options are skipped: the tool is the first argv element that is not an option")
    func dispatcherOptions() {
        // Given: xcrun asked to find docc, and xcrun with a non-literal before any tool.
        let source = Self.file("DocsCommand.swift", """
        try Shell.run("xcrun", ["--find", "docc"], echo: false)
        try Shell.run("xcrun", ["--sdk", sdk, "clang"])
        """)

        // When: the file's launch sites are read.
        let sites = ArmadorLaunchScanner.sites(in: source, lookup: [:])

        // Then: docc is drawn; the argv whose tool cannot be read is left for a declaration.
        #expect(sites.tools == ["docc"])
        #expect(sites.unresolved == [#"["--sdk",sdk,"clang"]"#])
    }

    @Test("a non-literal executable is reported unresolved under its expression")
    func unresolvedSite() {
        // Given: an executable computed at runtime.
        let source = Self.file("X.swift", "try Shell.run(step.executable, step.arguments)")

        // When: the file's launch sites are read.
        let sites = ArmadorLaunchScanner.sites(in: source, lookup: [:])

        // Then: the site is named for a declaration, not silently dropped.
        #expect(sites.unresolved == ["step.executable"])
    }

    @Test("subcommands nest through their groups; a flow shared by two subcommands gets its own edges")
    func graphShape() {
        // Given: two commands reusing one launching flow, a third reusing a command, and a group.
        let files = [
            Self.file("Tool.swift", Self.root),
            Self.file("BuildCommand.swift", """
            struct BuildCommand { static let configuration = CommandConfiguration(commandName: "build")
                func run() throws { try Shell.pipe("tuist", [], into: "xcsift", []) } }
            """),
            Self.file("ShotCommand.swift", """
            struct ShotCommand { static let configuration = CommandConfiguration(commandName: "shot")
                func run() throws { try AppFlow.go(); try Shell.run("xcrun", ["simctl", "io"]) } }
            """),
            Self.file("RunCommand.swift", """
            struct RunCommand { static let configuration = CommandConfiguration(commandName: "run")
                func run() throws { try AppFlow.go(); _ = BuildCommand.self } }
            """),
            Self.file("AppFlow.swift", "enum AppFlow { static func go() throws { try Shell.run(\"open\", []) } }"),
            Self.file("GroupCommand.swift", """
            struct GroupCommand { static let configuration = CommandConfiguration(commandName: "session",
                subcommands: [StartCommand.self]) }
            """),
            Self.file(
                "StartCommand.swift",
                "struct StartCommand { static let configuration = CommandConfiguration(commandName: \"start\") }"
            )
        ]

        // When: the graph is derived.
        let graph = ArmadorCommandGraph(files: files)

        // Then: names, groups, the flow and every edge are as the code says.
        // (The fixture has none of the real declared files, so only their stale declarations may show.)
        #expect(!graph.problems.contains { !$0.isStaleDeclaration })
        #expect(Set(graph.subcommands.values) == ["build", "shot", "run", "session start"])
        #expect(graph.groups == ["session"])
        #expect(graph.flows == ["AppFlow"])
        #expect(graph.edges == [
            CommandGraphEdge(.armador("build"), .tool("tuist")),
            CommandGraphEdge(.armador("build"), .tool("xcsift")),
            CommandGraphEdge(.armador("shot"), .flow("AppFlow")),
            CommandGraphEdge(.armador("shot"), .tool("simctl")),
            CommandGraphEdge(.armador("run"), .flow("AppFlow")),
            CommandGraphEdge(.armador("run"), .armador("build")),
            CommandGraphEdge(.flow("AppFlow"), .tool("open"))
        ])
    }

    @Test("a facet's launches are drawn only from the subcommands that name its members")
    func facetsPerCommand() {
        // Given: two commands sharing a route type; only build names the facet whose launch pipes into
        // xcsift, archive names another facet and launches tuist itself, and a conformance file is core.
        let files = [
            Self.file("Tool.swift", """
            struct Tool { static let configuration = CommandConfiguration(commandName: "armador",
                subcommands: [BuildCommand.self, ArchiveCommand.self]) }
            """),
            Self.file("BuildCommand.swift", """
            struct BuildCommand { static let configuration = CommandConfiguration(commandName: "build")
                var route: Route = .viaTuist
                func run() throws { try route.buildLaunch().go() } }
            """),
            Self.file("ArchiveCommand.swift", """
            struct ArchiveCommand { static let configuration = CommandConfiguration(commandName: "archive")
                var route: Route = .viaTuist
                func run() throws { let arguments = route.archiveArguments(); try Shell.run("tuist", arguments) } }
            """),
            Self.file("Route.swift", "enum Route { case viaTuist }"),
            Self.file("Route+Parsing.swift", "extension Route: Parsing { static let help = Help() }"),
            Self.file("Route+Build.swift", "extension Route { func buildLaunch() -> Launch { Launch() } }"),
            Self.file("Route+Archive.swift", "extension Route { func archiveArguments() -> [String] { [] } }"),
            Self.file("Launch.swift", "struct Launch {}"),
            Self.file("Launch+Go.swift", """
            extension Launch { func go() throws { try Shell.pipe("tuist", [], into: "xcsift", []) } }
            """)
        ]

        // When: the graph is derived.
        let graph = ArmadorCommandGraph(files: files)

        // Then: the route is no flow (its core launches nothing), build reaches xcsift through the build
        // facet, and archive — which never names `buildLaunch` — does not.
        #expect(!graph.problems.contains { !$0.isStaleDeclaration })
        #expect(graph.flows.isEmpty)
        #expect(graph.edges == [
            CommandGraphEdge(.armador("build"), .tool("tuist")),
            CommandGraphEdge(.armador("build"), .tool("xcsift")),
            CommandGraphEdge(.armador("archive"), .tool("tuist"))
        ])
    }

    @Test("a facet is a member-adding extension file; a type's own file and a conformance are not")
    func facetMembers() {
        // Given: a type's own file, a conformance extension, and a facet whose function has a local.
        let own = Self.file("Route.swift", "enum Route { case direct; var program: String { \"x\" } }")
        let conformance = Self.file("Route+Parsing.swift", "extension Route: Parsing { static let help = 1 }")
        let facet = Self.file("Route+Build.swift", """
        extension Route {
            static let buildDefault: Route = .direct
            func buildLaunch() -> Int { let local = 1; return local }
        }
        """)

        // When/Then: only the facet has members, and only its top-level declarations count.
        #expect(own.facetMembers.isEmpty)
        #expect(conformance.facetMembers.isEmpty)
        #expect(facet.facetMembers == ["buildDefault", "buildLaunch"])
    }

    @Test("an unread Process() and an unresolved site are problems, never silent gaps")
    func problems() {
        // Given: a file starting its own Process and one with a computed executable.
        let files = [
            Self.file("Rogue.swift", "let process = Process()"),
            Self.file("Odd.swift", "try Shell.run(name, [])")
        ]

        // When: the graph is derived.
        let graph = ArmadorCommandGraph(files: files)

        // Then: both are reported, and so is every declared site the input no longer has.
        #expect(graph.problems.contains(.undeclaredLauncher(file: "Rogue.swift")))
        #expect(graph.problems.contains(.unresolvedLaunch(file: "Odd.swift", expression: "name")))
        #expect(graph.problems.contains(.staleDeclaration("MachineCommand.swift: xcodebuild")))
    }

    @Test("swift-subprocess's run, qualified or with a bare .name/.path, is a direct launch; a mention is not",
          arguments: [
              ("let result = try await Subprocess.run(configuration, output: .string(limit: 1))", true),
              ("let result = try await run(.name(\"ls\"), output: .discarded)", true),
              ("let result = try await run(.path(\"/bin/ls\"), output: .discarded)", true),
              ("try await Shell.run(\"ls\", [])", false),
              ("try await queue.run(.name(\"job\"))", false),
              ("// Subprocess.run(configuration) and Process() in a comment\nlet text = \"Process()\"", false)
          ])
    func directLaunches(source: String, launches: Bool) {
        // Given: one file holding the source.
        let file = Self.file("Some.swift", source)

        // When/Then: only a real call that starts a program counts as a direct launch.
        #expect(ArmadorLaunchScanner.launchesDirectly(file) == launches, "\(source)")
    }

    @Test("a direct launch is fine in a declared launcher file and a problem anywhere else")
    func launcherDeclaration() {
        // Given: the two declared Shell files launching through swift-subprocess, and a rogue file
        // doing the same.
        let files = [
            Self.file("Shell+Run.swift", "let result = try await Subprocess.run(configuration, input: input)"),
            Self.file("Shell+Pipe.swift", "let result = try await Subprocess.run(producer, input: .none)"),
            Self.file("Rogue.swift", "let result = try await run(.name(\"git\"), output: .discarded)")
        ]

        // When: the graph is derived.
        let graph = ArmadorCommandGraph(files: files)

        // Then: only the undeclared file is reported, and neither declared file is stale.
        #expect(graph.problems.contains(.undeclaredLauncher(file: "Rogue.swift")))
        #expect(!graph.problems.contains(.undeclaredLauncher(file: "Shell+Run.swift")))
        #expect(!graph.problems.contains(.undeclaredLauncher(file: "Shell+Pipe.swift")))
        #expect(!graph.problems.contains { $0.description.contains("launcherImplementations") })
    }

    @Test("a declared launcher file that no longer starts a program is a stale declaration")
    func staleLauncherDeclaration() {
        // Given: one declared launcher still launching, the other with its launch removed.
        let files = [
            Self.file("Shell+Run.swift", "let result = try await Subprocess.run(configuration, input: input)"),
            Self.file("Shell+Pipe.swift", "enum Nothing {}")
        ]

        // When: the graph is derived.
        let graph = ArmadorCommandGraph(files: files)

        // Then: the declaration that matches nothing is reported, so the table cannot outlive the code.
        #expect(graph.problems.contains(.staleDeclaration("launcherImplementations: Shell+Pipe.swift")))
        #expect(!graph.problems.contains(.staleDeclaration("launcherImplementations: Shell+Run.swift")))
    }

    @Test("the tokenizer reads raw and multi-line strings whole and keeps interpolated names")
    func tokenizer() {
        // Given: strings that hold comment markers and quotes, and an interpolation.
        let quotes = String(repeating: "\"", count: 3)
        let text = ##"let a = #"// "x""#; "## + "let b = \(quotes)\n/* no */\n\(quotes); " + #"f("\(Shell.self)")"#

        // When: it is tokenized.
        let tokens = SwiftTokenizer.tokens(in: text)

        // Then: the strings are literals, and the interpolated type name is an identifier.
        #expect(tokens.contains(.string(#"// "x""#, interpolated: false)))
        #expect(tokens.contains(.string("\n/* no */\n", interpolated: false)))
        #expect(tokens.contains(.identifier("Shell")))
    }
}
