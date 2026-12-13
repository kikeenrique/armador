//
//  GatheredFacts.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What `armador generate` gathers from the app's Tuist manifests (or a Swift package's manifest) and
/// mise tasks, and writes to `build/armador.json`: the app's facts armador needs, its own version, and
/// the stamp of the inputs.
///
/// It holds named fields only: no signing team, no key, no path under a home folder, nothing copied
/// from a manifest's settings wholesale. The developer's own facts stay in the environment.
public struct GatheredFacts: Codable, Equatable, Sendable {
    /// The armador that gathered the file; another armador gathers again.
    public let armadorVersion: String
    public let stamp: GeneratedFactsStamp
    /// The folder holding the Tuist manifests (`Tuist.swift`, `Workspace.swift`), repository-relative;
    /// empty for the root.
    public let tuistDirectory: String
    /// The workspace's name when there is a `Workspace.swift`.
    public let workspaceName: String?
    /// The schemes Tuist generated under the workspace's `.xcworkspace` (`<name>-Workspace` among them),
    /// read from their files.
    public let workspaceSchemes: [GatheredScheme]
    /// Every project: the workspace's, in its order, or the one at the Tuist folder.
    public let projects: [GatheredProject]
    /// The first project's `organizationName`, when set.
    public let organizationName: String?
    /// The first project's file header template, when set as text.
    public let fileHeaderTemplate: String?
    /// The first project's file header template file, repository-relative, when set as a file.
    public let fileHeaderTemplateFile: String?
    /// The Xcode versions `Tuist.swift` pins, in one line; nil when it pins none.
    public let compatibleXcodeVersions: String?
    /// The scheme a command uses when none is named: the workspace's name, else the first project's.
    public let defaultScheme: String
    /// The app's mise task names, sorted.
    public let tasks: [String]
    /// The files that define the tasks, repository-relative (part of the stamp's inputs).
    public let taskFiles: [String]
    /// What the repository is; absent in a file gathered from a Tuist app, so such a file reads as one
    /// (``projectKind``).
    public let kind: ProjectKind?
    /// The package's name and targets, for a Swift package only.
    public let package: GatheredPackage?

    public init(armadorVersion: String,
                stamp: GeneratedFactsStamp,
                tuistDirectory: String,
                workspaceName: String?,
                workspaceSchemes: [GatheredScheme],
                projects: [GatheredProject],
                organizationName: String?,
                fileHeaderTemplate: String?,
                fileHeaderTemplateFile: String?,
                compatibleXcodeVersions: String?,
                defaultScheme: String,
                tasks: [String],
                taskFiles: [String],
                kind: ProjectKind? = nil,
                package: GatheredPackage? = nil) {
        self.armadorVersion = armadorVersion
        self.stamp = stamp
        self.tuistDirectory = tuistDirectory
        self.workspaceName = workspaceName
        self.workspaceSchemes = workspaceSchemes
        self.projects = projects
        self.organizationName = organizationName
        self.fileHeaderTemplate = fileHeaderTemplate
        self.fileHeaderTemplateFile = fileHeaderTemplateFile
        self.compatibleXcodeVersions = compatibleXcodeVersions
        self.defaultScheme = defaultScheme
        self.tasks = tasks
        self.taskFiles = taskFiles
        self.kind = kind
        self.package = package
    }

    /// What the repository is: ``kind``, a Tuist app when the file records none.
    public var projectKind: ProjectKind {
        kind ?? .tuistApp
    }

    /// Whether the app defines a mise task named `name`.
    public func definesTask(_ name: String) -> Bool {
        tasks.contains(name)
    }
}
