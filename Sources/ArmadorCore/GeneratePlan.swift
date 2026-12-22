//
//  GeneratePlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What one `armador generate` run does, decided from its flags before anything runs: the phases, the
/// cache profile, whether the facts follow, and every step in order
/// (`specs/build-and-commands.md` § *`armador generate`*).
public struct GeneratePlan: Equatable, Sendable {
    /// One step of a run; the command does each as it comes.
    public enum Step: Equatable, Sendable {
        /// Stop when a package checkout links to nothing (``TuistCheckoutLinks``).
        case checkLinks
        /// Stop when `DEVELOPER_DIR` names no Xcode (``DeveloperDirectory``).
        case requirePinnedXcode
        /// Stop when the installed Tuist is below ``TuistVersionFloor``.
        case checkTuistVersion
        /// Resolve the signing team every `tuist` that follows receives.
        case resolveTeam
        /// Launch `tuist` with these arguments.
        case tuist([String])
        /// Say that there is no package to install.
        case reportNothingToInstall
        /// Gather the facts and write them.
        case gatherFacts
    }

    /// The profile a warm stores when none is typed: the third-party packages only, so the app's own
    /// modules stay editable source.
    public static let defaultWarmProfile = "only-external"

    /// The line printed in place of an asked-for install when the app declares no package.
    public static let nothingToInstallLine = "– install: no Tuist/Package.swift, so there is nothing to install"

    /// The phases to run, in run order; empty for `--gather-only`.
    public let phases: [GeneratePhase]

    /// The profile typed with `--cache-profile`, as typed: Tuist judges the name, so its built-in
    /// profiles and an app's custom ones all work.
    public let typedProfile: String?

    /// Whether the install was asked for by name, so a run with nothing to install says so.
    private let typedInstall: Bool

    /// Whether a flag asks for Tuist by name, which a Swift package cannot serve.
    private let asksForTuist: Bool

    /// The profile of the warm: the typed one, else ``defaultWarmProfile``.
    public var warmProfile: String {
        typedProfile ?? Self.defaultWarmProfile
    }

    /// The profile of the generate: the warm's when the run warms, so it links what the warm stored; else
    /// the typed one, and none when none was typed, which keeps the app's or Tuist's default.
    public var generateProfile: String? {
        phases.contains(.warm) ? warmProfile : typedProfile
    }

    /// Whether the facts are gathered: after a generate, and for `--gather-only`. After an install alone
    /// there may be no scheme file, and after a warm alone the test scheme is missing.
    public var gathersFacts: Bool {
        phases.isEmpty || phases.contains(.generate)
    }

    /// The last line of a run that warms and does not generate; nil for any other run.
    public var closingLine: String? {
        guard phases.contains(.warm), !phases.contains(.generate) else {
            return nil
        }
        return "⚠︎ a warm leaves the workspace without the test scheme: run "
            + "`mise run generate --generate --cache-profile \(warmProfile)` before any test run"
    }

    /// The line a Swift package stops with when a flag asks for Tuist; nil when the run can go on.
    public var packageStopLine: String? {
        guard asksForTuist else {
            return nil
        }
        return "✗ generate: --install, --warm, --generate and --cache-profile are for an app built with Tuist; "
            + "this repository is a Swift package and runs no Tuist."
    }

    /// Decides the run.
    ///
    /// - Parameters:
    ///   - selected: the phases typed; none means the plain run, install and generate.
    ///   - profile: the profile typed with `--cache-profile`.
    ///   - gatherOnly: whether `--gather-only` was typed.
    ///   - hasOutput: whether `--output` was typed.
    /// - Throws: the refused combination.
    public init(selected: Set<GeneratePhase> = [],
                profile: String? = nil,
                gatherOnly: Bool = false,
                hasOutput: Bool = false) throws(GeneratePlanError) {
        asksForTuist = !selected.isEmpty || profile != nil
        guard !(gatherOnly && asksForTuist) else {
            throw .gatherOnlyWithPhase
        }
        let running: Set<GeneratePhase> = selected.isEmpty ? [.install, .generate] : selected
        phases = gatherOnly ? [] : GeneratePhase.allCases.filter(running.contains)
        typedProfile = profile
        typedInstall = selected.contains(.install)
        guard profile == nil || phases.contains(.warm) || phases.contains(.generate) else {
            throw .profileWithoutUse
        }
        guard !hasOutput || gathersFacts else {
            throw .outputWithoutFacts
        }
    }

    /// Every step of the run in a Tuist app, in order.
    ///
    /// - Parameters:
    ///   - tuistDirectory: the folder of the Tuist manifests, absolute.
    ///   - declaresPackages: whether `Tuist/Package.swift` exists
    ///     (``GenerateInvocation/needsInstall(root:tuistDirectory:fileManager:)``).
    public func steps(tuistDirectory: String, declaresPackages: Bool) -> [Step] {
        var steps: [Step] = phases.isEmpty ? [] : [.checkLinks]
        // A warm compiles, and a binary's hash includes the toolchain.
        if phases.contains(.warm) {
            steps.append(.requirePinnedXcode)
        }
        steps += [.checkTuistVersion, .resolveTeam]
        for phase in phases {
            switch phase {
            case .install:
                if declaresPackages {
                    steps.append(.tuist(GenerateInvocation.installArguments(tuistDirectory: tuistDirectory)))
                } else if typedInstall {
                    steps.append(.reportNothingToInstall)
                }
            case .warm:
                steps.append(.tuist(GenerateInvocation.warmArguments(tuistDirectory: tuistDirectory,
                                                                     cacheProfile: warmProfile)))
            case .generate:
                steps.append(.tuist(GenerateInvocation.generateArguments(tuistDirectory: tuistDirectory,
                                                                         cacheProfile: generateProfile)))
            }
        }
        if gathersFacts {
            steps.append(.gatherFacts)
        }
        return steps
    }
}
