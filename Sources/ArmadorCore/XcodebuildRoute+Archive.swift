//
//  XcodebuildRoute+Archive.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The program and argv that archive one ``ArchiveInvocation`` (`armador archive`, and `release-all`,
/// which forwards the route). The archive has no xcsift step, so the routes differ only in the program:
/// Tuist formats the output and reports the run, direct prints xcodebuild's raw output.
extension XcodebuildRoute {
    /// What `armador archive` gets when `--xcodebuild` is not typed: `via-tuist`
    /// (`tuist xcodebuild archive`).
    public static let archiveDefault: XcodebuildRoute = .viaTuist

    /// The program and argv this route launches for `invocation`.
    public func archiveCommand(for invocation: ArchiveInvocation) -> (program: String, arguments: [String]) {
        switch self {
        case .direct:
            (program, invocation.xcodebuildArguments)
        case .viaTuist:
            (program, invocation.tuistArguments)
        }
    }
}
