//
//  Armador.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The single entry point for project tooling (ADR-0022): delivery today, build/test as the shell
//  tasks migrate. Delivery subcommands mirror the phases: version → archive → export → validate →
//  retain → upload. `release-all` / `upload-all` orchestrate a coordinated multi-platform release over
//  those same phases (everything-but-upload, then upload). Invoked by thin `mise` task shims
//  (mise/tasks/archive, export, testflight, publish-release, release-all, upload-all).
//

import ArgumentParser

@main
struct Armador: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "armador",
        abstract: "Project tooling playmaker (ADR-0022): TestFlight delivery (ADR-0020), with build/test to follow.",
        subcommands: [
            BuildCommand.self,
            TestCommand.self,
            TestSessionCommand.self,
            TestReportCommand.self,
            RunCommand.self,
            ShotCommand.self,
            SimEnsureCommand.self,
            SimEraseCommand.self,
            SimPrepCommand.self,
            SimGrantMicrophoneCommand.self,
            SimRestartCoreCommand.self,
            SimLogsCommand.self,
            SnapshotRecordCommand.self,
            AXQueryCommand.self,
            MachineCommand.self,
            XcodeLocateCommand.self,
            XcodePinCommand.self,
            MeasuresCommand.self,
            DepsOutdatedCommand.self,
            CommandsGraphCommand.self,
            TestMatrixCommand.self,
            RoadmapCommand.self,
            CleanScratchCommand.self,
            ModulesGraphCommand.self,
            CodeStyleFixCommand.self,
            CodeStyleHeadersCommand.self,
            MarkdownCheckCommand.self,
            SwiftLintConfigCheckCommand.self,
            DiagramsCommand.self,
            DocsCommand.self,
            DocsExportCommand.self,
            DocsServeCommand.self,
            DocsSetupCommand.self,
            VersionCommand.self,
            ArchiveCommand.self,
            ExportCommand.self,
            ValidateCommand.self,
            RetainCommand.self,
            UploadCommand.self,
            ReleaseAllCommand.self,
            UploadAllCommand.self,
            StatusCommand.self
        ]
    )
}
