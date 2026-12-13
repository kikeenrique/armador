//
//  GatheredFacts+Package.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

extension GatheredFacts {
    /// The facts of a Swift package: its name as the app's name and default scheme, its targets, the
    /// mise tasks and the stamp; no Tuist folder, workspace, project or scheme. Pure: the dump, the task
    /// list and the stamp are read by the caller.
    public static func gather(armadorVersion: String,
                              package dump: SwiftPackageDump,
                              tasks: [String],
                              taskFiles: [String],
                              stamp: GeneratedFactsStamp) -> GatheredFacts {
        GatheredFacts(armadorVersion: armadorVersion,
                      stamp: stamp,
                      tuistDirectory: "",
                      workspaceName: nil,
                      workspaceSchemes: [],
                      projects: [],
                      organizationName: nil,
                      fileHeaderTemplate: nil,
                      fileHeaderTemplateFile: nil,
                      compatibleXcodeVersions: nil,
                      defaultScheme: dump.name,
                      tasks: Array(Set(tasks)).sorted(),
                      taskFiles: taskFiles,
                      kind: .swiftPackage,
                      package: GatheredPackage(dump))
    }
}
