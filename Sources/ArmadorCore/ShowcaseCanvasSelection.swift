//
//  ShowcaseCanvasSelection.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// The canvases one `armador showcase` argument runs, given the platforms of the scheme the command works
/// on.
///
/// `all` means the app's canvases: a canvas of a platform the scheme does not build for cannot run, so it
/// is left out and named once, never reported as a failure. A named canvas is kept whatever its platform:
/// the command refuses it before this, as every command refuses an undeclared platform.
public struct ShowcaseCanvasSelection: Sendable, Equatable {
    /// The canvases to run, in declaration order.
    public let canvases: [ShowcaseCanvas]
    /// The canvases `all` leaves out because the scheme lacks their platform.
    public let leftOut: [ShowcaseCanvas]
    /// The scheme whose platforms decided, for the log line.
    public let scheme: String

    /// `↷ showcase all: left out macos — scheme 'App' does not build for macos`, or `nil` when nothing
    /// was left out.
    public var leftOutLine: String? {
        guard !leftOut.isEmpty else {
            return nil
        }
        var platforms: [Platform] = []
        for canvas in leftOut where !platforms.contains(canvas.platform) {
            platforms.append(canvas.platform)
        }
        let names = leftOut.map(\.rawValue).joined(separator: ", ")
        let missing = platforms.map(\.rawValue).joined(separator: ", ")
        return "↷ showcase all: left out \(names) — scheme '\(scheme)' does not build for \(missing)"
    }

    public init(argument: String, scheme: String, declared: [Platform]) {
        let selected = ShowcaseCanvas.selection(argument)
        self.scheme = scheme
        guard argument == "all" else {
            canvases = selected
            leftOut = []
            return
        }
        canvases = selected.filter { declared.contains($0.platform) }
        leftOut = selected.filter { !declared.contains($0.platform) }
    }
}
