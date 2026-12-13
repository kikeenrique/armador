//
//  MiseTaskScannerTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ArmadorCore

@Suite("MiseTaskScanner — what a task shim runs")
struct MiseTaskScannerTests {
    private static func scan(_ body: String, groups: Set<String> = ["test-session"]) -> [CommandGraphNode] {
        MiseTaskScanner.scan(name: "probe", text: "#!/usr/bin/env zsh\n" + body, armadorGroups: groups).invocations
    }

    @Test("armador, mise run, swift scripts and tools are read; a grouped subcommand reads whole")
    func detectsInvocations() {
        // Given: a shim running one of each kind of command.
        let body = """
        set -euo pipefail
        armador test-session start
        armador test "$PLATFORM" ExampleApp-Tests --label Unit -testPlan Logic
        mise run diagrams
        swift scripts/capture-address-search-apple.swift "$@"
        tuist inspect dependencies --only implicit | xcsift -f toon
        """

        // When: it is scanned.
        let nodes = Self.scan(body)

        // Then: every program appears once, as the right kind of node.
        #expect(nodes == [
            .task("diagrams"), .armador("test"), .armador("test-session start"),
            .script("scripts/capture-address-search-apple.swift"), .tool("tuist"), .tool("xcsift")
        ])
    }

    @Test("comments, echoed text, heredoc bodies and test conditions run nothing")
    func ignoresText() {
        // Given: commands named only in a comment, a string, a heredoc and a `[[ … ]]` test.
        let body = """
        # armador build is what this used to run; never `xcodebuild test` here
        echo "use mise run snapshot-record <Module> instead" >&2
        cat >&2 <<EOF
          mise run test-record Application
          xcodebuild archive
        EOF
        [[ -z "$X" || "$X" == tuist ]] && exit 2
        armador machine
        """

        // When: it is scanned.
        let nodes = Self.scan(body)

        // Then: only the real command is read; the plumbing (`cat`, `echo`, `exit`) is left out.
        #expect(nodes == [.armador("machine")])
    }

    @Test("case patterns, array assignments and glob qualifiers are not commands")
    func ignoresShellStructure() {
        // Given: a case block whose patterns look like words, plus zsh arrays and globs.
        let body = """
        for arg in "$@"; do
          case "$arg" in
            macos|ios|visionos) PLATFORM="$arg" ;;
            --keep=*) keep+=("${arg#--keep=}") ;;
            *) echo "unknown" >&2; exit 2 ;;
          esac
        done
        typeset -A SUFFIX=(ios iOS visionos visionOS)
        for d in "$TMP"/*(ND); do targets+=("$d"); done
        (( ${#targets} == 0 )) && exit 0
        git status --short
        """

        // When: it is scanned.
        let nodes = Self.scan(body)

        // Then: none of `macos`, `ios`, `ND` reads as a program — only git does.
        #expect(nodes == [.tool("git")])
    }

    @Test("a command run through a variable resolves from its assignment, and xcrun to its tool")
    func resolvesVariablesAndDispatchers() {
        // Given: a substitution-valued variable, a path-valued one, and a function call.
        let body = """
        DOCC=$(xcrun --find docc 2>/dev/null)
        SWIFT_BIN="$HOME/Library/Developer/Toolchains/$NAME.xctoolchain/usr/bin/swift"
        merge() {
          "$DOCC" merge "$@"
        }
        "$SWIFT_BIN" build -c release
        merge archives
        if ! automationmodetool 2>&1 | grep -q "DOES NOT REQUIRE"; then exit 1; fi
        """

        // When: it is scanned.
        let nodes = Self.scan(body)

        // Then: `docc` is read from xcrun, `swift` from the path, and the function name is not a tool.
        #expect(nodes == [.tool("automationmodetool"), .tool("docc"), .tool("swift")])
    }

    @Test("#MISE headers give the description and the depends edges; a python task body is not read")
    func headers() {
        // Given: a python task with mise headers and a line that looks like a shell command.
        let text = """
        #!/usr/bin/env python3
        #MISE description="Print the board"
        #MISE depends=["diagrams", "modules-graph"]
        armador build ios
        """

        // When: it is scanned.
        let shim = MiseTaskScanner.scan(name: "board", text: text, armadorGroups: [])

        // Then: the headers are read and the body is not.
        #expect(shim.description == "Print the board")
        #expect(shim.interpreter == "python3")
        #expect(!shim.scanned)
        #expect(shim.invocations == [.task("diagrams"), .task("modules-graph")])
    }

    @Test("logical lines join continuations and drop heredoc bodies and comment lines")
    func logicalLines() {
        // Given: a continued command, a heredoc with a quoted delimiter, and a comment.
        let text = "a \\\n  b\n# c\nexec python3 - <<'EOF'\nimport os\nEOF\nd"

        // When: the lines are read.
        let lines = ShellScript.logicalLines(text)

        // Then: the continuation is one line, and the heredoc body and comment are gone.
        #expect(lines == ["a    b", "exec python3 - <<'EOF'", "d"])
    }
}
