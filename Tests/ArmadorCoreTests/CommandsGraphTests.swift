//
//  CommandsGraphTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ArmadorCore

@Suite("CommandsGraph — grouping, diagrams and Mermaid")
struct CommandsGraphTests {
    private static let document = """
    # Commands
    Intro: mise run build is not a section.

    ## Generate & install

    ```bash
    tuist generate && mise run build macos
    armador xcode-pin
    ```

    ## Build

    ```bash
    mise run build ios   # the app
    ## not a heading inside a fence
    ```

    ## Test lanes

    mise run test-unit and mise run test ios are both here.
    """

    @Test("a task goes to the section of its index entry, before an earlier mention; the rest to Other")
    func grouping() {
        // Given: the index above, its tasks and an unwrapped subcommand.
        let tasks = ["build", "test", "test-unit", "stray"]

        // When: the groups are read.
        let groups = CommandsDocumentGroup.groups(in: Self.document, tasks: tasks, subcommands: ["xcode-pin"])

        // Then: `build` belongs to Build despite the chained mention, `test` is not read out of
        // `test-unit`, the subcommand is placed by its line, and the unmentioned task is Other.
        #expect(groups == [
            CommandsDocumentGroup(title: "Generate & install", tasks: [], subcommands: ["xcode-pin"]),
            CommandsDocumentGroup(title: "Build", tasks: ["build"]),
            CommandsDocumentGroup(title: "Test lanes", tasks: ["test", "test-unit"]),
            CommandsDocumentGroup(title: "Other", tasks: ["stray"])
        ])
        #expect(groups.map(\.slug) == ["generate-and-install", "build", "test-lanes", "other"])
    }

    @Test("a diagram follows armador and flows but does not expand another group's task")
    func diagramSelection() {
        // Given: two tasks in two sections, one running the other plus an armador subcommand.
        let tasks = [
            "build": "#!/usr/bin/env zsh\narmador build \"$@\"\n",
            "test-unit": "#!/usr/bin/env zsh\nmise run build\narmador build\n"
        ]
        let sources = [
            "Tool.swift": """
            struct Tool { static let c = CommandConfiguration(commandName: "armador", subcommands: [BuildCommand.self]) }
            """,
            "BuildCommand.swift": """
            struct BuildCommand { static let c = CommandConfiguration(commandName: "build")
                func run() throws { try Shell.run("tuist", []) } }
            """
        ]

        // When: the graph is drawn.
        let graph = CommandsGraph(taskFiles: tasks, sourceFiles: sources, document: Self.document)
        let testLanes = graph.diagrams.first { $0.slug == "test-lanes" }

        // Then: the test-lanes diagram reaches tuist through armador, and draws `build` unexpanded.
        // (The fixture has none of the real declared files, so only their stale declarations may show.)
        #expect(!graph.problems.contains { !$0.isStaleDeclaration })
        #expect(testLanes?.edges == [
            CommandGraphEdge(.task("test-unit"), .task("build")),
            CommandGraphEdge(.task("test-unit"), .armador("build")),
            CommandGraphEdge(.armador("build"), .tool("tuist"))
        ])
    }

    @Test("a task running a missing subcommand or task is a problem")
    func taskProblems() {
        // Given: a task naming a subcommand and a task that do not exist.
        let tasks = ["lane": "#!/usr/bin/env zsh\narmador nope\nmise run ghost\n"]

        // When: the graph is derived with no armador sources.
        let graph = CommandsGraph(taskFiles: tasks, sourceFiles: [:], document: Self.document)

        // Then: both are reported against the task.
        #expect(graph.problems.contains(.unknownArmadorSubcommand(task: "lane", subcommand: "nope")))
        #expect(graph.problems.contains(.unknownTask(task: "lane", reference: "ghost")))
    }

    @Test("without sources, the subcommand paths give the subcommands by full name and every enclosing group")
    func reducedArmadorGraph() {
        // Given: a top-level subcommand, a nested one, and an empty path.
        let paths = [["build"], ["test-session", "start"], []]

        // When: the reduced armador graph is derived.
        let armador = ArmadorCommandGraph(subcommandPaths: paths)

        // Then: the runnable subcommands by full name, the group, and nothing a source scan would add.
        #expect(Set(armador.subcommands.values) == ["build", "test-session start"])
        #expect(armador.groups == ["test-session"])
        #expect(armador.flows.isEmpty)
        #expect(armador.edges.isEmpty)
        #expect(armador.problems.isEmpty)
    }

    @Test("without sources, tasks reach real subcommands with no problem and no tool edges; a typo is still unknown")
    func reducedCommandsGraph() {
        // Given: tasks running a subcommand, a grouped subcommand and a misspelled one, and a reduced armador.
        let tasks = [
            "build": "#!/usr/bin/env zsh\narmador build \"$@\"\n",
            "test-unit": "#!/usr/bin/env zsh\narmador test-session start\nmise run build\n",
            "lane": "#!/usr/bin/env zsh\narmador biuld\n"
        ]
        let armador = ArmadorCommandGraph(subcommandPaths: [["build"], ["test-session", "start"]])

        // When: the graph is drawn from the tasks and the reduced armador.
        let graph = CommandsGraph(taskFiles: tasks, armador: armador, document: Self.document)
        let testLanes = graph.diagrams.first { $0.slug == "test-lanes" }

        // Then: only the misspelled subcommand is a problem, and the diagram stops at the subcommands.
        #expect(graph.problems == [.unknownArmadorSubcommand(task: "lane", subcommand: "biuld")])
        #expect(Set(testLanes?.edges ?? []) == [
            CommandGraphEdge(.task("test-unit"), .armador("test-session start")),
            CommandGraphEdge(.task("test-unit"), .task("build"))
        ])
        #expect(!graph.edges.contains { $0.to.kind == .tool })
    }

    @Test("the --check success line names the sources in full mode and the subcommands in reduced mode")
    func checkPassedLine() {
        // Given/When: the line for the same check with and without armador's sources.
        let full = CommandsGraph.checkPassedLine(diagramCount: 4,
                                                 tasksDirectory: "mise/tasks",
                                                 sourcesRead: true,
                                                 document: "documentation/reference/commands.md")
        let reduced = CommandsGraph.checkPassedLine(diagramCount: 4,
                                                    tasksDirectory: "mise/tasks",
                                                    sourcesRead: false,
                                                    document: "documentation/reference/commands.md")

        // Then: each says what was compared; only the full mode mentions the sources.
        #expect(full
            == "commands graph: 4 diagrams match mise/tasks, the armador sources and documentation/reference/commands.md")
        #expect(reduced
            == "commands graph: 4 diagrams match mise/tasks, this armador's subcommands and documentation/reference/commands.md")
    }

    @Test("a missing commands index stops the run naming its path and what it must hold; a read one does not")
    func missingDocumentLines() throws {
        // Given: the default page path, once unread and once read.
        let document = "documentation/reference/commands.md"

        // When: the decision is asked for each.
        let missing = try #require(CommandsGraph.missingDocumentLines(document: document, documentText: nil))
        let present = CommandsGraph.missingDocumentLines(document: document, documentText: "## Build\n")

        // Then: the missing page is named by its repository-relative path with how to create it; a read
        // page, even a short one, goes on to the graph.
        #expect(missing.first?.hasPrefix("✗ documentation/reference/commands.md is missing") == true)
        #expect(missing.joined().contains("`##` section"))
        #expect(missing.joined().contains("`mise run <task>`"))
        #expect(missing.joined().contains("mise run commands-graph"))
        #expect(present == nil)
    }

    @Test("a missing task directory stops the run naming its path and what it must hold; a present one does not")
    func missingTasksDirectoryLines() throws {
        // Given: the default task directory, once absent and once present.
        let tasksDirectory = "mise/tasks"

        // When: the decision is asked for each.
        let missing = try #require(CommandsGraph.missingTasksDirectoryLines(tasksDirectory: tasksDirectory,
                                                                            isDirectory: false))
        let present = CommandsGraph.missingTasksDirectoryLines(tasksDirectory: tasksDirectory, isDirectory: true)

        // Then: the missing folder is named by its repository-relative path with what it must hold and
        // how to name another; a present folder goes on to the graph.
        #expect(missing.first?.hasPrefix("✗ mise/tasks is missing") == true)
        #expect(missing.joined().contains("one executable file per task"))
        #expect(missing.joined().contains("`--tasks`"))
        #expect(present == nil)
    }

    @Test("the Mermaid source is sorted, classed per kind and shaped per kind")
    func mermaid() {
        // Given: a small diagram given out of order.
        let diagram = CommandsGraphDiagram(title: "Build",
                                           slug: "build",
                                           nodes: [.tool("tuist"), .flow("AppFlow"), .task("build")],
                                           edges: [
                                               CommandGraphEdge(.flow("AppFlow"), .tool("tuist")),
                                               CommandGraphEdge(.task("build"), .flow("AppFlow"))
                                           ])

        // When: it is rendered.
        let lines = diagram.mermaid.split(separator: "\n").map(String.init)

        // Then: nodes and edges come in kind-then-name order, each kind with its class and shape.
        #expect(lines.contains("flowchart LR"))
        #expect(Array(lines.suffix(8)) == [
            "    task_build[\"build\"]",
            "    flow_AppFlow([\"AppFlow\"])",
            "    tool_tuist[[\"tuist\"]]",
            "    class task_build task",
            "    class flow_AppFlow flow",
            "    class tool_tuist tool",
            "    task_build --> flow_AppFlow",
            "    flow_AppFlow --> tool_tuist"
        ])
    }
}
