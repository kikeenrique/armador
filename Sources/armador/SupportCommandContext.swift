//
//  SupportCommandContext.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import ArmadorSupport
import Foundation
import ReleaseCore

/// What the support commands and `machine` share: the files this armador writes, read from the bundle
/// beside its binary, and the app root they go to.
enum SupportCommandContext {
    /// The app's root: `MISE_PROJECT_ROOT`, else the current directory.
    static var root: URL {
        ReleaseLayout.fromEnvironment().root
    }

    /// The generated files of this armador for the root's kind: a Swift package receives only the shims
    /// it can run, and a repository of no known kind is served as an app. Fails with the folder it
    /// expected when the bundle is not beside the binary.
    static func generatedFiles() throws -> [GeneratedFile] {
        let executable = Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0])
        let kind = ProjectKind.detect(root: root) ?? .tuistApp
        do {
            let directory = try SupportBundleLocator.resourceDirectory(bundleName: SupportBundle.name,
                                                                       executable: executable)
            return try SupportFiles.generatedFiles(supportDirectory: directory, kind: kind)
        } catch let error as SupportBundleError {
            throw ValidationError(error.description)
        }
    }
}
