//
//  TestKind.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The four kinds of test target the Tuist helpers derive, one source directory each
//  (`Projects/<Module>/<directory>`) and one target name each (`<Module><directory>`), as
//  `Module+Target.swift`'s `rootFolder(_:)` maps them. The helper property that names a module's
//  target of the kind is what `TestKindManifest` looks for in the manifests.
//

/// A kind of test target.
public enum TestKind: String, CaseIterable, Sendable {
    case unit
    case snapshot
    case accessibility
    case ui

    /// The source directory under `Projects/<Module>/`, which is also the target name's suffix.
    public var directory: String {
        switch self {
        case .unit:
            "Tests"
        case .snapshot:
            "SnapshotTests"
        case .accessibility:
            "AccessibilityTests"
        case .ui:
            "UITests"
        }
    }

    /// The name the matrix prints for the kind.
    public var title: String {
        switch self {
        case .unit:
            "Unit"
        case .snapshot:
            "Snapshot"
        case .accessibility:
            "Accessibility"
        case .ui:
            "UI (XCUITest)"
        }
    }

    /// The `Module` helper property whose value names a module's target of this kind — the
    /// `name:` argument of the `target(…)` call that declares it.
    public var targetNameProperty: String {
        switch self {
        case .unit:
            "unitTestsTargetName"
        case .snapshot:
            "snapshotTestsTargetName"
        case .accessibility:
            "accessibilityTestsTargetName"
        case .ui:
            "uiTestsTargetName"
        }
    }

    /// The kind and module of a test target, from its name; `nil` for a name that is no test target.
    /// The longer suffixes are tried first, since every one of them ends in `Tests`.
    public static func of(target name: String) -> (kind: TestKind, module: String)? {
        for kind in [TestKind.accessibility, .snapshot, .ui, .unit] where name.hasSuffix(kind.directory) {
            let module = String(name.dropLast(kind.directory.count))
            return module.isEmpty ? nil : (kind, module)
        }
        return nil
    }
}
