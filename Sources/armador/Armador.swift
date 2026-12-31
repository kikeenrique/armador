//
//  Armador.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The single entry point for project tooling (ADR-0003), invoked by thin `mise/tasks` shims.
//

import ArgumentParser
import ArmadorCore

@main
struct Armador: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "armador",
        abstract: "Builds, tests, runs and releases an Apple app from its mise tasks.",
        version: "armador \(armadorVersion)",
        subcommands: [
            BuildCommand.self,
            TestCommand.self,
            TestSessionCommand.self,
            TestReportCommand.self,
            TestPreflightCommand.self,
            TestCleanupCommand.self,
            TestPartsCommand.self,
            ResultUploadsCommand.self,
            CheckTestPlansCommand.self,
            RunCommand.self,
            ShotCommand.self,
            ShowcaseCommand.self,
            SimEnsureCommand.self,
            SimEraseCommand.self,
            SimResetCommand.self,
            SimPrepCommand.self,
            SimGrantMicrophoneCommand.self,
            SimRestartCoreCommand.self,
            SimLogsCommand.self,
            CrashesCommand.self,
            SnapshotRecordCommand.self,
            AXQueryCommand.self,
            MachineCommand.self,
            GenerateCommand.self,
            ConfigCommand.self,
            SupportWriteCommand.self,
            SupportCheckCommand.self,
            XcodeLocateCommand.self,
            XcodePinCommand.self,
            MeasuresCommand.self,
            DepsOutdatedCommand.self,
            CommandsGraphCommand.self,
            TestMatrixCommand.self,
            RoadmapCommand.self,
            CleanScratchCommand.self,
            ModulesGraphCommand.self,
            CodeStyleCheckCommand.self,
            CodeStyleFixCommand.self,
            CodeStyleHeadersCommand.self,
            MarkdownCheckCommand.self,
            ManifestCheckCommand.self,
            SwiftLintConfigCheckCommand.self,
            DiagramsCommand.self,
            DocsCommand.self,
            DocsExportCommand.self,
            DocsServeCommand.self,
            DocsSetupCommand.self,
            VersionCommand.self,
            ReleaseCommand.self,
            TagCommand.self,
            ArchiveCommand.self,
            ExportCommand.self,
            ValidateCommand.self,
            RetainCommand.self,
            UploadCommand.self,
            ReleaseAllCommand.self,
            UploadAllCommand.self,
            StatusCommand.self,
            GameCenterCommand.self
        ]
    )
}
