//
//  SupportBundle.swift
//  Armador · ArmadorSupport
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The support files armador ships beside its binary: the shared way of working (`wow.md`), the
//  shared lint rules (`swiftlint.yml`), the shared formatter settings (`swift-format`) and the shared
//  mise task shims (`tasks/`). They are plain files in a SwiftPM resource bundle, not text compiled
//  into the binary. This target exists to carry them; its one type names the bundle.
//

import Foundation

public enum SupportBundle {
    /// The bundle's name without extension, `<package>_<target>`, as SwiftPM names it. Beside the
    /// executable it is `<name>.bundle` on Apple platforms and `<name>.resources` elsewhere.
    public static let name = "Armador_ArmadorSupport"

    /// The folder holding `wow.md`, `swiftlint.yml`, `swift-format` and `tasks/` in this build's own
    /// bundle — for the package's tests. armador itself looks beside its executable instead (`SupportBundleLocator`),
    /// because this accessor traps when the bundle is missing and a command should say so in words.
    public static var moduleResourceDirectory: URL {
        Bundle.module.resourceURL ?? Bundle.module.bundleURL
    }
}
