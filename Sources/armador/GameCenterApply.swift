//
//  GameCenterApply.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import BagbutikCore
import Foundation
import ReleaseCore

/// `armador game-center --apply`: compares, prints the plan, asks, writes it and reads the result back.
///
/// The plan, its execution and its wording are ArmadorCore's; this joins them to the credentials, the network
/// and the terminal.
struct GameCenterApply {
    /// The bundle's folder, where the pictures are read from.
    let folder: URL
    let bundle: GameCenterBundle
    /// Whether the question before the first write is skipped.
    let isConfirmed: Bool
    /// The most seconds waited for App Store Connect to process the pictures.
    let processingTimeout: Int
    /// Prints a comparison.
    let show: (GameCenterComparison) -> Void

    private let log = WritingRequestLog()
    private let patience = RequestPatience(sleep: { try await Task.sleep(for: .seconds($0)) }, say: { Self.say($0) })

    /// Stops a run that may not write, before any request: an agent session, since only the owner writes to
    /// App Store Connect, and a run that could not ask before the first write.
    static func checkMayRun(environment: [String: String], isConfirmed: Bool, hasTerminal: Bool) throws {
        if let refusal = OneCommandRelease.agentSessionRefusal(environment: environment, subject: "`game-center --apply`") {
            try CheckFailure.stop([refusal])
        }
        guard isConfirmed || hasTerminal else {
            throw ValidationError("--apply asks before the first write and this run has no terminal: --yes skips the question")
        }
    }

    private static func say(_ line: String) {
        ArmadorLogStream.write(.standardOutput, line + "\n")
    }

    /// What an error says beside the HTTP status; nil when the status says it all.
    private static func detail(of error: any Error) -> String? {
        switch error {
        case let error as ServiceError:
            error.errorResponse?.errors?.first.map { $0.detail ?? $0.title }
        case let error as URLError:
            error.localizedDescription
        case let error as CocoaError:
            error.localizedDescription
        case let error as UnconfirmedCreationError:
            detail(of: error.reason)
        case is RequestLimitError:
            nil
        default:
            "\(error)"
        }
    }

    func run() async throws {
        let transport = GameCenterTransport(log: log) { try await AppStoreConnect.send($0, delegate: $1) }
        let credentials = try ASCCredentials.load()
        let service = try AppStoreConnect.service(credentials: credentials, command: "game-center") { request, delegate in
            try await transport.api(request, delegate: delegate)
        }
        let (appID, comparison) = try await firstComparison(service: service, keyID: credentials.keyID)
        let plan = GameCenterPlan(comparison: comparison)
        show(comparison)
        print(lines: [""] + GameCenterWriteReport.lines(plan, appID: appID, bundleID: ReleaseConfig.bundleID))
        let problems = AppStoreConnectGameCenterWriter.problems(in: plan)
        guard problems.isEmpty else {
            try CheckFailure
                .stop(problems.map { "✗ \($0)" } + ["✗ game-center: \(problems.count) problem(s). Nothing was written."])
        }
        if !plan.steps.isEmpty, !isConfirmed,
           !GameCenterWriteReport.isYes(ControllingTerminal.ask(GameCenterWriteReport.question)) {
            try CheckFailure.stop([GameCenterWriteReport.declined])
        }

        let writer = AppStoreConnectGameCenterWriter(service: service, appID: appID) { try await transport.upload($0) }
        let folder = folder
        let executor = GameCenterPlanExecutor(writer: writer,
                                              patience: patience,
                                              pictureData: { try Data(contentsOf: folder.appendingPathComponent($0)) },
                                              say: { Self.say($0) })
        let outcome = await executor.run(plan)
        if let stop = outcome.stop {
            let reason = await reason(for: stop.error, isWrite: true)
            await printRequests()
            try CheckFailure.stop(GameCenterWriteReport.stopped(at: stop.step,
                                                                reason: reason,
                                                                unconfirmed: (stop.error as? UnconfirmedCreationError)?.request,
                                                                done: outcome.done))
        }
        try await finish(plan: plan, first: comparison, done: outcome.done, service: service, appID: appID)
    }

    /// Reads the result back, prints it and fails unless App Store Connect now holds all of the file.
    private func finish(plan: GameCenterPlan,
                        first: GameCenterComparison,
                        done: [GameCenterWriteStep],
                        service: BagbutikService,
                        appID: String) async throws {
        var result = first
        if !done.isEmpty || first.picturesInProcessing > 0 {
            do {
                result = try await GameCenterReadBack.settled(timeout: processingTimeout,
                                                              sleep: { try await Task.sleep(for: .seconds($0)) },
                                                              say: { Self.say($0) },
                                                              compare: { try await compare(service: service, appID: appID) })
            } catch {
                let reason = await reason(for: error, isWrite: false)
                await printRequests()
                try CheckFailure.stop(GameCenterWriteReport.readBackFailed(reason: reason, done: done))
            }
            print(lines: ["", "App Store Connect after the writes:"])
            show(result)
        }
        await printRequests()
        let problems = GameCenterWriteReport.problems(result, skipped: plan.skipped)
        guard problems.isEmpty else {
            try CheckFailure.stop(problems)
        }
        print(lines: ["✓ App Store Connect holds everything the file does."])
    }

    /// The app's id and the comparison the plan is made of. Nothing was written yet, and a failure says so.
    private func firstComparison(service: BagbutikService,
                                 keyID: String) async throws -> (appID: String, comparison: GameCenterComparison) {
        do {
            let appID = try await patience.run(NamedRequest(.get, "the app's id")) {
                try await AppStoreConnect.resolveAppID(service: service, keyID: keyID)
            }
            return try await (appID, compare(service: service, appID: appID))
        } catch let error as ASCAppIDError {
            throw error
        } catch {
            let reason = await reason(for: error, isWrite: false)
            try CheckFailure.stop(["✗ game-center: \(reason). Nothing was written."])
        }
    }

    private func compare(service: BagbutikService, appID: String) async throws -> GameCenterComparison {
        let reader = PatientGameCenterReader(reader: AppStoreConnectGameCenterReader(service: service, appID: appID),
                                             patience: patience)
        return try await GameCenterComparison(bundle: bundle, remote: .read(from: reader, comparing: bundle))
    }

    private func reason(for error: any Error, isWrite: Bool) async -> String {
        // armador's own refusals happen beside an answer, whose status would be told as the cause.
        if error is GameCenterWriteError || error is RefusedRequestError || error is CocoaError {
            return Self.detail(of: error) ?? "\(error)"
        }
        return await GameCenterReadFailure.reason(status: log.lastStatus, detail: Self.detail(of: error), isWrite: isWrite)
    }

    private func printRequests() async {
        await print(lines: [""] + GameCenterWriteReport.requests(log.counts, uploads: log.uploads))
    }

    private func print(lines: [String]) {
        lines.forEach(Self.say)
    }
}
