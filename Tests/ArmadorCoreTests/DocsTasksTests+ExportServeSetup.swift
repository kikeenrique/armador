//
//  DocsTasksTests+ExportServeSetup.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

extension DocsTasksTests {
    @Suite("docs-export, docs-serve and docs-setup")
    struct ExportServeSetup {
        @Test("docs-export hosts under the first argument, or / when it is missing or empty")
        func exportArguments() {
            // Given/When: no argument, an empty one, and a base path.
            let base = DocsExportInvocation.basePath(["/exampleapp"])

            // Then: the default twice, the given path once, in the transform's argv.
            #expect(DocsExportInvocation.basePath([]) == "/")
            #expect(DocsExportInvocation.basePath([""]) == "/")
            #expect(DocsExportInvocation.transformArguments(basePath: base) == [
                "docc", "process-archive", "transform-for-static-hosting",
                "documentation/docc/merged.doccarchive",
                "--output-path", "documentation/docc/site",
                "--hosting-base-path", "/exampleapp"
            ])
        }

        @Test("docs-serve serves on PORT, or 8000 when it is unset or empty, passing the archive and port to the server")
        func servePort() {
            // Given/When/Then: the three PORT cases, and the python argv.
            #expect(DocsServeInvocation.port(environment: [:]) == "8000")
            #expect(DocsServeInvocation.port(environment: ["PORT": ""]) == "8000")
            #expect(DocsServeInvocation.port(environment: ["PORT": "9000"]) == "9000")
            #expect(DocsServeInvocation.pythonArguments(archive: "a", port: "9000")
                == ["-c", DocsServeInvocation.serverProgram, "a", "9000"])
            #expect(DocsServeInvocation.startLines(port: "9000") == ["Open: http://localhost:9000", "Press Ctrl+C to stop."])
        }

        @Test("the server redirects / to /documentation, falls back to index.html and logs nothing")
        func serverProgram() {
            // Given/When: the program text.
            let program = DocsServeInvocation.serverProgram

            // Then: the behaviours the docs renderer needs, and the program starts unindented.
            #expect(program.hasPrefix("import sys, os\n"))
            #expect(program.contains("self.send_header(\"Location\", \"/documentation\")"))
            #expect(program.contains("self.path = '/index.html'"))
            #expect(program.contains("def log_message(self, *args):\n        pass"))
        }

        @Test("docs-setup warms the external dependencies' cache, then regenerates without opening Xcode")
        func setupArguments() {
            // Given/When/Then: the two tuist steps.
            #expect(DocsSetupInvocation.warmArguments() == ["cache", "warm", "--cache-profile", "only-external"])
            #expect(DocsSetupInvocation.generateArguments() == ["generate", "--no-open"])
        }

        @Test("docs-setup points both tuist steps at the Tuist folder when it is not the root")
        func setupArgumentsInWorkspaceFolder() {
            // Given: the Tuist project kept in `Apps/`.
            let folder = "Apps"

            // When/Then: each step ends with `--path Apps`; the root adds nothing.
            #expect(DocsSetupInvocation.warmArguments(workspaceDirectory: folder)
                == ["cache", "warm", "--cache-profile", "only-external", "--path", "Apps"])
            #expect(DocsSetupInvocation.generateArguments(workspaceDirectory: folder)
                == ["generate", "--no-open", "--path", "Apps"])
            #expect(DocsSetupInvocation.generateArguments(workspaceDirectory: "") == ["generate", "--no-open"])
        }

        @Test("a docbuild names the workspace inside the workspace folder")
        func docbuildWorkspaceInFolder() {
            // Given: the workspace path a Tuist folder `Apps` gives.
            let workspace = "Apps/ExampleApp.xcworkspace"

            // When: a docbuild's arguments are built with it.
            let arguments = DocsLayout.docbuildArguments(scheme: "ExampleApp-Workspace",
                                                         derivedDataPath: "build/docc",
                                                         workspace: workspace)

            // Then: `-workspace` carries the folder, and the default comes from the one workspace helper.
            #expect(arguments.starts(with: ["docbuild", "-workspace", "Apps/ExampleApp.xcworkspace"]))
            #expect(DocsLayout.workspace == WorkspaceLocation.workspacePath())
        }
    }
}
