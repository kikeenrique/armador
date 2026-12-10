//
//  ReleaseCore.Platform+Declared.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArgumentParser
import ReleaseCore

extension ReleaseCore.Platform {
    /// Throws, as a `ValidationError` like `release-all`'s `--platforms`, when the app's `APP_PLATFORMS`
    /// leaves this platform out, or names an unknown platform or none (that error's own message).
    ///
    /// Each command that takes one platform calls it from `validate()`, so the refusal comes before any
    /// generate, build, simulator or network work. `Platform`'s `ExpressibleByArgument` cannot check it:
    /// a failed conversion there reports only "invalid value", losing the message.
    func requireDeclared() throws {
        do throws(AppPlatformsError) {
            _ = try AppPlatforms.require([self], declared: AppPlatforms.resolved())
        } catch {
            throw ValidationError(error.description)
        }
    }
}
