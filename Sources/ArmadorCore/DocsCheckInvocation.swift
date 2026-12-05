//
//  DocsCheckInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ReleaseCore

/// The `--check` docbuild of one module, and the lines around the run.
///
/// See `specs/docc-documentation.md` § What `--check` judges and § Third-party catalogs are not held
/// to warnings-as-errors.
public enum DocsCheckInvocation {
    /// The check's DerivedData, deleted before the first module is built, because an incremental
    /// docbuild caches warnings and would false-pass.
    public static let buildDirectory = "build/docc-check"

    /// Third-party targets whose DocC is not warnings-clean, so warnings-as-errors is NOT applied to
    /// them. Each one fails on its own sources, not on anything of ours:
    ///
    /// - `XMLCoder` — `XMLEncoder.swift` documents an external parameter name (`withRootKey`) and
    ///   leaves `doctype` undocumented.
    /// - `TelemetryDeck` — its SwiftSDK sources carry unresolvable symbol links (`send`, `with(id:)`)
    ///   and the same external-name / undocumented-parameter issues.
    /// - `SnapshotTesting` — the pinned swift-snapshot-testing fork's catalog links symbols its
    ///   sources no longer declare (`assertSnapshot(of:as:named:record:timeout:file:testName:line:)`,
    ///   `snapshots(diffTool:record:)`) and stale disambiguation hashes. Reached only through
    ///   TestsCoreKit.
    /// - `ZIPFoundation` — `Archive+Progress.swift` documents a parameter (`entry`) its method does
    ///   not have and leaves `url` undocumented. Reached through SampleDownloadKit.
    ///
    /// A project generated with its externals from the binary cache builds no dependency
    /// documentation at all, so this list only bites on a from-source generation. Name a target here
    /// only when its DocC is red for reasons outside this repository, and say which — never one of ours.
    public static let lenientTargets = ["XMLCoder", "TelemetryDeck", "SnapshotTesting", "ZIPFoundation"]

    /// The build settings that scope `--warnings-as-errors` by target name: a flat command-line
    /// `OTHER_DOCC_FLAGS` would reach every dependency too, and a red third-party catalog would fail
    /// the build before ours is judged.
    ///
    /// The setting names carry the app's name in capitals (`<NAME>_DOCC_…`), so they cannot collide
    /// with a setting of a dependency.
    public static var buildSettings: [String] {
        let prefix = AppIdentity.doccSettingPrefix
        return [
            "OTHER_DOCC_FLAGS=$(\(prefix)FLAGS_$(\(prefix)MODE_$(TARGET_NAME):default=STRICT))",
            "\(prefix)FLAGS_STRICT=--warnings-as-errors"
        ] + lenientTargets.map { "\(prefix)MODE_\($0)=LENIENT" }
    }

    /// The scheme that doc-builds `module`: its own name, except the app, whose target is
    /// `Application` while its scheme carries the app's name (without this the docbuild fails with
    /// "does not contain a scheme named Application").
    public static func scheme(for module: String) -> String {
        module == "Application" ? AppIdentity.name : module
    }

    /// `xcodebuild`'s arguments to check `module`.
    public static func xcodebuildArguments(module: String) -> [String] {
        DocsLayout.docbuildArguments(scheme: scheme(for: module), derivedDataPath: buildDirectory) + buildSettings
    }

    /// The line the check starts with.
    public static func headline(moduleFilter: String?) -> String {
        "Checking DocC (warnings-as-errors)\(moduleFilter.map { " — \($0)" } ?? "")..."
    }

    /// The line a failed check ends with, naming the failed modules in order.
    public static func failureLine(failed: [String]) -> String {
        "DocC check FAILED: \(failed.joined(separator: " "))"
    }

    /// The line a passed check ends with.
    public static func passLine(moduleCount: Int) -> String {
        "DocC check passed — \(moduleCount) module(s) warnings-clean."
    }
}
