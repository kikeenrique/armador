//
//  AppPlatformsError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// A platform asked for that the scheme a command works on does not build for, or a scheme the gathered
/// facts do not know.
public enum AppPlatformsError: Error, Equatable, CustomStringConvertible {
    /// Platforms asked for that the scheme's targets do not build for, with the scheme and its platforms.
    case undeclared([Platform], scheme: String, declared: [Platform])
    /// Platforms asked of a simulator command that neither the app's default scheme nor its tests scheme
    /// builds for, with the app's name and their platforms together. Those commands take no scheme, so
    /// the way out is the manifest alone.
    case untested([Platform], app: String, tested: [Platform])
    /// A scheme `build/armador.json` does not list.
    case unknownScheme(String)

    public var description: String {
        switch self {
        case let .undeclared(platforms, scheme, declared):
            let asked = platforms.map(\.rawValue).joined(separator: ", ")
            let listed = declared.isEmpty ? "none armador builds" : declared.map(\.rawValue).joined(separator: " ")
            return """
            The scheme \(scheme) does not build for \(asked): its platforms are \(listed). Pass another \
            scheme that does, or add the destination to its targets in the Tuist manifest and run \
            `mise run generate`.
            """
        case let .untested(platforms, app, tested):
            let asked = platforms.map(\.rawValue).joined(separator: ", ")
            let listed = tested.isEmpty ? "none armador builds" : tested.map(\.rawValue).joined(separator: " ")
            return """
            The app's default scheme \(app) and its tests scheme \(app)-Tests do not build for \(asked): \
            their platforms are \(listed). Add the destination to a target of one of them in the Tuist \
            manifest and run `mise run generate`.
            """
        case let .unknownScheme(scheme):
            return """
            No scheme is named \(scheme) in build/armador.json. Check the name, or run `mise run generate` \
            after a manifest change.
            """
        }
    }
}
