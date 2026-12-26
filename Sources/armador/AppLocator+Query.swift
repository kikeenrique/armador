//
//  AppLocator+Query.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore

extension AppLocator {
    /// The build settings of `invocation`, from the `-showBuildSettings` query that names the same
    /// container, scheme, destination, configuration and build settings the build used. Read by `run` and
    /// `shot` to find their `.app`.
    static func buildSettings(for invocation: BuildInvocation,
                              developerDirectory: DeveloperDirectory) async throws -> String {
        try await Shell.run("xcodebuild",
                            showBuildSettingsArguments(for: invocation),
                            environment: developerDirectory.environmentOverride,
                            echo: false,
                            stream: false)
    }

    /// The built products directory of `invocation`, from ``buildSettings(for:developerDirectory:)``: what
    /// `armador build --print-products-dir` prints. Throws `AppLocatorError.noBuiltProductsDir` when the
    /// output names none.
    static func builtProductsDirectory(for invocation: BuildInvocation,
                                       developerDirectory: DeveloperDirectory) async throws -> String {
        let settings = try await buildSettings(for: invocation, developerDirectory: developerDirectory)
        guard let directory = builtProductsDir(fromBuildSettings: settings) else {
            throw AppLocatorError.noBuiltProductsDir
        }
        return directory
    }
}
