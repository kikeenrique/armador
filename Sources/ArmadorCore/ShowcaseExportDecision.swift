//
//  ShowcaseExportDecision.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Whether a showcase canvas exports the result bundle on disk: only when this run of the flow wrote it.
///
/// `armador test` can stop before it starts (the macOS UI preflight, a refused argument), and the
/// bundle of an earlier run is then still on disk under the same name.
public enum ShowcaseExportDecision: Equatable, Sendable {
    /// This run of the flow, green or red, wrote the bundle.
    case export
    /// The flow never ran, so a bundle on disk is an earlier run's.
    case flowDidNotRun
    /// The flow's run ended without a bundle, as a failed build can.
    case noResultBundle

    /// Decides from the canvas's run record, read before the flow and again after it.
    ///
    /// `armador test` deletes the old bundle before xcodebuild starts and writes the record after it
    /// ends, so a changed record proves that a bundle on disk is this run's.
    public static func decide(recordBefore: TestRunRecord?,
                              recordAfter: TestRunRecord?,
                              bundleExists: Bool) -> Self {
        guard let recordAfter, recordAfter != recordBefore else {
            return .flowDidNotRun
        }
        return bundleExists ? .export : .noResultBundle
    }

    /// The line printed when nothing is exported; `nil` for ``export``.
    public func skipLine(for canvas: ShowcaseCanvas) -> String? {
        let reason: String
        switch self {
        case .export:
            return nil
        case .flowDidNotRun:
            reason = "the flow did not run"
        case .noResultBundle:
            reason = "the flow wrote no result bundle"
        }
        return "showcase \(canvas.rawValue): nothing exported, \(reason); the canvas's folder is unchanged"
    }
}
