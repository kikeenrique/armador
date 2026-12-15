//
//  ReleaseCore.Platform+Declared.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ReleaseCore

extension ReleaseCore.Platform {
    /// The platforms `scheme` (the default scheme when nil) builds for, from the same gathered facts
    /// ``requireDeclared(scheme:)`` reads, with the scheme's resolved name; throws as it does.
    static func declared(scheme: String? = nil) throws -> (scheme: String, platforms: [ReleaseCore.Platform]) {
        let context = try FactsAccess.require()
        let name = scheme ?? context.name
        do throws(AppPlatformsError) {
            return try (name, AppPlatforms.platforms(ofScheme: name, in: context))
        } catch {
            throw ValidationError(error.description)
        }
    }

    /// Throws, as a `ValidationError` like `release-all`'s `--platforms`, when `scheme` (the default
    /// scheme when nil) does not build for this platform, or is no scheme the gathered facts know. A
    /// missing or stale `build/armador.json` stops the command first, saying to run `mise run generate`.
    ///
    /// Each command that takes one platform calls it from `validate()` or first in `run()`, so the refusal
    /// comes before any generate, build, simulator or network work. `Platform`'s `ExpressibleByArgument`
    /// cannot check it: a failed conversion there reports only "invalid value", losing the message.
    func requireDeclared(scheme: String? = nil) throws {
        let (name, declared) = try Self.declared(scheme: scheme)
        do throws(AppPlatformsError) {
            _ = try AppPlatforms.require([self], scheme: name, declared: declared)
        } catch {
            throw ValidationError(error.description)
        }
    }

    /// Throws, as a `ValidationError`, when `command` does not work on this platform: watchOS is
    /// tested and built, never archived, exported, uploaded or run on its own. Called before
    /// ``requireDeclared(scheme:)``, so the refusal names the real reason rather than the scheme.
    func requireSupported(by command: String) throws {
        do throws(PlatformSupportError) {
            try requireReleasable(by: command)
        } catch {
            throw ValidationError(error.description)
        }
    }

    /// Throws, as ``requireDeclared(scheme:)`` does, when this platform is none of the simulators the
    /// app tests on: the default scheme's platforms plus the tests scheme's
    /// (``AppContext/testedPlatforms``). For the simulator commands, which serve the test runs, so a
    /// watch that only the tests scheme builds is still a device they manage.
    func requireTested() throws {
        let context = try FactsAccess.require()
        do throws(AppPlatformsError) {
            _ = try AppPlatforms.require([self],
                                         scheme: "\(context.name) or \(context.name)-Tests",
                                         declared: context.testedPlatforms)
        } catch {
            throw ValidationError(error.description)
        }
    }
}
