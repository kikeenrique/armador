//
//  DocsCheckInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador docs --check [Module]`: each module's scheme is doc-built with warnings as errors into a
//  clean `build/docc-check` (an incremental docbuild caches warnings and would false-pass), so an
//  orphaned symbol or image reference, an ambiguous link or a missing diagram fails the run instead
//  of surfacing only when someone opens Xcode. The verdict is ``DocsCheckVerdict``'s.
//
//  `--warnings-as-errors` is scoped by TARGET NAME, not passed as a flat `OTHER_DOCC_FLAGS`: a
//  command-line build setting applies to every target in the build, dependencies included, and a
//  third-party catalog that is not warnings-clean fails the whole build (exit 65) before our own
//  catalog is judged. `OTHER_DOCC_FLAGS` resolves per target through
//  `EXAMPLEAPP_DOCC_MODE_<TARGET_NAME>`: unset (every target of ours) → `STRICT` → the flag; set to
//  `LENIENT` for the dependencies in ``lenientTargets`` → an undefined setting → no flag, so those
//  catalogs still compile and only their warnings stop being fatal.
//

/// The `--check` docbuild of one module, and the lines around the run.
public enum DocsCheckInvocation {
    /// The check's DerivedData, deleted before the first module is built.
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
    /// SwiftEarcut was a red catalog once; it is warnings-clean at its current pin and is not listed.
    /// A project generated with its externals from the binary cache builds no dependency
    /// documentation at all, so this list only bites on a from-source generation. Name a target here
    /// only when its DocC is red for reasons outside this repository, and say which — never one of ours.
    public static let lenientTargets = ["XMLCoder", "TelemetryDeck", "SnapshotTesting", "ZIPFoundation"]

    /// The build settings that scope `--warnings-as-errors` by target name.
    public static var buildSettings: [String] {
        [
            "OTHER_DOCC_FLAGS=$(EXAMPLEAPP_DOCC_FLAGS_$(EXAMPLEAPP_DOCC_MODE_$(TARGET_NAME):default=STRICT))",
            "EXAMPLEAPP_DOCC_FLAGS_STRICT=--warnings-as-errors"
        ] + lenientTargets.map { "EXAMPLEAPP_DOCC_MODE_\($0)=LENIENT" }
    }

    /// The scheme that doc-builds `module`: its own name, except the app, whose target is
    /// `Application` while its scheme is `ExampleApp` (without this the docbuild fails with "does not
    /// contain a scheme named Application").
    public static func scheme(for module: String) -> String {
        module == "Application" ? "ExampleApp" : module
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
