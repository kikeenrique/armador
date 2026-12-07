//
//  WorkspaceLocationTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing
@testable import ReleaseCore

/// `WORKSPACE_DIR` moves the generated workspace and the Tuist project's folder; unset keeps both at the
/// repository root, with today's paths.
@Suite("WorkspaceLocation")
struct WorkspaceLocationTests {
    @Test("an unset, blank or dot WORKSPACE_DIR means the repository root")
    func defaultDirectory() {
        // Given/When/Then: no usable value gives the root, written as an empty folder.
        #expect(WorkspaceLocation.directory(environment: [:]).isEmpty)
        #expect(WorkspaceLocation.directory(environment: ["WORKSPACE_DIR": "  "]).isEmpty)
        #expect(WorkspaceLocation.directory(environment: ["WORKSPACE_DIR": "."]).isEmpty)
        #expect(WorkspaceLocation.directory(environment: ["WORKSPACE_DIR": "./"]).isEmpty)
    }

    @Test("WORKSPACE_DIR is normalised to a relative folder without empty or dot components")
    func normalisedDirectory() {
        // Given/When/Then: slashes and dots around the folder are dropped; nested folders are kept.
        #expect(WorkspaceLocation.directory(environment: ["WORKSPACE_DIR": "Apps"]) == "Apps")
        #expect(WorkspaceLocation.directory(environment: ["WORKSPACE_DIR": " ./Apps/ "]) == "Apps")
        #expect(WorkspaceLocation.directory(environment: ["WORKSPACE_DIR": "Apps//Example/"]) == "Apps/Example")
    }

    @Test("at the root the workspace path is the bare workspace name, as before")
    func rootWorkspacePath() {
        // Given: no workspace folder.
        // When: the workspace's paths are built.
        let relative = WorkspaceLocation.workspacePath(directory: "", workspaceName: "ExampleApp.xcworkspace")
        let absolute = WorkspaceLocation.workspace(in: URL(fileURLWithPath: "/repo"),
                                                   directory: "",
                                                   workspaceName: "ExampleApp.xcworkspace")

        // Then: they are the paths armador used before the variable existed.
        #expect(relative == "ExampleApp.xcworkspace")
        #expect(absolute == URL(fileURLWithPath: "/repo").appendingPathComponent("ExampleApp.xcworkspace"))
        #expect(WorkspaceLocation.directoryURL(in: URL(fileURLWithPath: "/repo"), directory: "")
            == URL(fileURLWithPath: "/repo"))
    }

    @Test("a workspace folder puts the workspace and the Tuist project inside it")
    func subfolderWorkspacePath() {
        // Given: the workspace kept in `Apps/`.
        let root = URL(fileURLWithPath: "/repo")

        // When: the workspace's paths are built.
        let relative = WorkspaceLocation.workspacePath(directory: "Apps", workspaceName: "ExampleApp.xcworkspace")
        let absolute = WorkspaceLocation.workspace(in: root, directory: "Apps", workspaceName: "ExampleApp.xcworkspace")

        // Then: both name the workspace inside the folder, and the Tuist project is the folder.
        #expect(relative == "Apps/ExampleApp.xcworkspace")
        #expect(absolute.path == "/repo/Apps/ExampleApp.xcworkspace")
        #expect(WorkspaceLocation.directoryURL(in: root, directory: "Apps").path == "/repo/Apps")
    }

    @Test("tuist gets --path only when the workspace is in a folder")
    func tuistPathArguments() {
        // Given/When/Then: the root adds nothing; a folder adds `--path <folder>`.
        #expect(WorkspaceLocation.tuistPathArguments(directory: "").isEmpty)
        #expect(WorkspaceLocation.tuistPathArguments(directory: "Apps") == ["--path", "Apps"])
    }
}
