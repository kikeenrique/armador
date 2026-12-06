//
//  SupportCommandContext.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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

    /// The generated files of this armador. Fails with the folder it expected when the bundle is not
    /// beside the binary.
    static func generatedFiles() throws -> [GeneratedFile] {
        let executable = (Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0]))
            .resolvingSymlinksInPath()
        do {
            let directory = try SupportBundleLocator.resourceDirectory(
                bundleName: SupportBundle.name,
                executableDirectory: executable.deletingLastPathComponent()
            )
            return try SupportFiles.generatedFiles(supportDirectory: directory)
        } catch let error as SupportBundleError {
            throw ValidationError(error.description)
        }
    }
}
