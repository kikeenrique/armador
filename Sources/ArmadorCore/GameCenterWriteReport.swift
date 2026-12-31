//
//  GameCenterWriteReport.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The lines `armador game-center --apply` prints beside the comparison's: the plan, the question, a stop and
/// the end.
public enum GameCenterWriteReport {
    /// The question before the first write, asked after the plan was printed, under a line on how to read what
    /// would be written.
    public static let question = """
    --verbose shows every value to be written, a long text cut.
    Write this to App Store Connect? armador cannot undo it. Type yes to go on:\u{20}
    """

    /// What a run that was not told to go on ends with.
    public static let declined = "✗ game-center: the answer was not yes. Nothing was written."

    /// The plan: the app it writes to, the steps of each kind, and what is left alone.
    ///
    /// - Parameters:
    ///   - plan: The plan.
    ///   - appID: App Store Connect's id of the app.
    ///   - bundleID: The app's bundle id.
    public static func lines(_ plan: GameCenterPlan, appID: String, bundleID: String) -> [String] {
        var lines = ["Plan for the app \(appID) (\(bundleID)) in App Store Connect:"]
        lines += counts(of: plan.steps)
        if plan.steps.isEmpty {
            lines.append("  nothing to write")
        }
        return lines + plan.skipped.map { "✗ \($0)" }
    }

    /// Whether `answer`, typed to ``question``, says to go on.
    public static func isYes(_ answer: String?) -> Bool {
        answer?.lowercased().filter { !$0.isWhitespace } == "yes"
    }

    /// What a run that stopped at a step ends with: the step, the reason, what was done and how to go on.
    ///
    /// - Parameters:
    ///   - step: The step that failed.
    ///   - reason: Why.
    ///   - unconfirmed: The creation left without an answer, when that is what stopped the run.
    ///   - done: The steps finished before it.
    public static func stopped(at step: GameCenterWriteStep,
                               reason: String,
                               unconfirmed: NamedRequest? = nil,
                               done: [GameCenterWriteStep]) -> [String] {
        let doubt = unconfirmed.map { creation in
            "The creation (\(creation)) may or may not have reached App Store Connect, so it was not sent again: the next run "
                + "compares first and creates only what is missing, and a picture left waiting is resumed as the same picture."
        }
        return ["✗ game-center: stopped at \(step): \(reason)."]
            + [doubt].compactMap(\.self)
            + (done.isEmpty ? ["No step was finished."] : ["Done before that:"] + counts(of: done))
            + ["Run it again to go on: it compares again and writes only what is missing."]
    }

    /// What a run whose writes are done and whose reading back failed ends with.
    public static func readBackFailed(reason: String, done: [GameCenterWriteStep]) -> [String] {
        ["✗ game-center: the result could not be read back: \(reason)."]
            + (done.isEmpty ? ["Nothing was written."] : ["Done before that:"] + counts(of: done))
            + ["Run it again to compare again."]
    }

    /// The requests sent, by method and kind of resource, and the transfers of pictures apart.
    public static func requests(_ counts: [String: Int], uploads: Int) -> [String] {
        ["Requests sent to App Store Connect:"]
            + counts.sorted { $0.key < $1.key }.map { row($0.key, $0.value) }
            + ["Picture transfers to the hosts it named: \(uploads)"]
    }

    /// Why a finished run is no success, one line each; empty when App Store Connect holds all of the file.
    public static func problems(_ comparison: GameCenterComparison, skipped: [String]) -> [String] {
        var lines: [String] = []
        if !skipped.isEmpty {
            lines.append("✗ game-center: \(skipped.count) thing(s) skipped, named in the plan above.")
        }
        if comparison.picturesInProcessing > 0 {
            lines.append("✗ game-center: \(comparison.picturesInProcessing) picture(s) were still being processed when the time "
                + "was up. Run it again later: it sends nothing that is there.")
        }
        if !comparison.isSettled {
            lines.append("✗ game-center: App Store Connect does not hold everything the file does.")
        }
        return lines
    }

    private static func counts(of steps: [GameCenterWriteStep]) -> [String] {
        GameCenterWriteStep.Kind.allCases.compactMap { kind in
            let count = steps.count { $0.kind == kind }
            return count == 0 ? nil : row(kind.label, count)
        }
    }

    private static func row(_ title: String, _ count: Int) -> String {
        "  " + title + String(repeating: " ", count: max(1, 44 - title.count)) + "\(count)"
    }
}
