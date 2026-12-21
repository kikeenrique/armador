//
//  DocsCheckInvocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// The `--check` docbuild of one module, and the lines around the run.
///
/// See `specs/docc-documentation.md` § What `--check` judges and § Third-party catalogs are not held
/// to warnings-as-errors.
public enum DocsCheckInvocation {
    /// The check's DerivedData, deleted before the first module is built, because an incremental
    /// docbuild caches warnings and would false-pass.
    public static let buildDirectory = "build/docc-check"

    /// The `[env]` variable that lists, comma-separated, the third-party targets whose DocC is not
    /// warnings-clean, so warnings-as-errors is not applied to them. The app names them, because they
    /// are its dependencies; unset or empty, every target is held to warnings-as-errors.
    public static let skipTargetsVariable = "DOCC_SKIP_TARGETS"

    /// The targets exempt from warnings-as-errors in this process.
    public static var skipTargets: [String] {
        skipTargets(environment: ProcessInfo.processInfo.environment)
    }

    /// The targets `DOCC_SKIP_TARGETS` lists in `environment`, in order: each entry trimmed, empty
    /// entries dropped.
    public static func skipTargets(environment: [String: String]) -> [String] {
        (environment[skipTargetsVariable] ?? "")
            .split(separator: ",", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// The build settings that scope `--warnings-as-errors` by target name: a flat command-line
    /// `OTHER_DOCC_FLAGS` would reach every dependency too, and a red third-party catalog would fail
    /// the build before ours is judged. Each of `skipTargets` gets the `LENIENT` mode, which maps to
    /// no flag.
    ///
    /// The setting names carry the app's name in capitals (`<NAME>_DOCC_…`), so they cannot collide
    /// with a setting of a dependency.
    public static func buildSettings(skipTargets: [String]) -> [String] {
        let prefix = AppIdentity.doccSettingPrefix
        return [
            "OTHER_DOCC_FLAGS=$(\(prefix)FLAGS_$(\(prefix)MODE_$(TARGET_NAME):default=STRICT))",
            "\(prefix)FLAGS_STRICT=--warnings-as-errors"
        ] + skipTargets.map { "\(prefix)MODE_\($0)=LENIENT" }
    }

    /// The scheme that doc-builds `module`: its own name, except the app's module `appModule`
    /// (the default scheme's app target), whose scheme carries the app's name (without this the docbuild fails with
    /// "does not contain a scheme named <module>").
    public static func scheme(for module: String, appModule: String = AppIdentity.moduleName) -> String {
        module == appModule ? AppIdentity.name : module
    }

    /// `xcodebuild`'s arguments to check `module`, exempting `skipTargets` from warnings-as-errors.
    public static func xcodebuildArguments(module: String, skipTargets: [String] = skipTargets) -> [String] {
        DocsLayout.docbuildArguments(scheme: scheme(for: module), derivedDataPath: buildDirectory)
            + buildSettings(skipTargets: skipTargets)
    }

    /// `xcodebuild`'s arguments to check a Swift package's target through `scheme`, run at the package's
    /// root: no workspace, since xcodebuild opens the package there and generates its schemes, and the
    /// package destination (``DocsLayout/packageDestination``). `derivedDataPath` is the check's own
    /// directory for a root package, an absolute one for a nested package (``DocsNestedPackage``).
    public static func packageXcodebuildArguments(scheme: String,
                                                  derivedDataPath: String = buildDirectory,
                                                  skipTargets: [String] = skipTargets) -> [String] {
        [
            "docbuild",
            "-scheme", scheme,
            "-destination", DocsLayout.packageDestination,
            "-derivedDataPath", derivedDataPath
        ] + buildSettings(skipTargets: skipTargets)
    }

    /// The line the check starts with.
    public static func headline(moduleFilter: String?) -> String {
        "Checking DocC (warnings-as-errors)\(moduleFilter.map { " — \($0)" } ?? "")..."
    }

    /// The line a failed check ends with, naming the failed modules in order.
    public static func failureLine(failed: [String]) -> String {
        "DocC check FAILED: \(failed.joined(separator: " "))"
    }

    /// The line a passed check ends with, naming the judged `modules` in order, or saying that none was
    /// judged, so a check that judged nothing never reads as a clean one.
    public static func passLine(modules: [String]) -> String {
        modules.isEmpty
            ? "DocC check passed — nothing judged: no module has a catalog."
            : "DocC check passed — warnings-clean: \(modules.joined(separator: " "))."
    }
}
