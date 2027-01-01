//
//  ReleaseCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import Foundation
import Logging
import ReleaseCore

/// A whole release of an app in one command, run by the owner: the tag (`tag`), its push, then
/// `release-all`.
///
/// It refuses an agent session, since it pushes. `OneCommandRelease` decides the steps left, so a rerun
/// after a stop goes on with the tag already at `HEAD`.
struct ReleaseCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "release",
        abstract: "Release HEAD in one command, from the owner's own terminal: tag it, push the tag, then release-all."
    )

    @OptionGroup var tagOptions: TagOptions

    @OptionGroup var releaseOptions: ReleaseOptions

    func validate() throws {
        let tag = tagOptions.version().tag
        guard ReleaseVersion(tag: tag) != nil else {
            throw ValidationError("\(tag) would not be a release tag: --build takes digits only.")
        }
    }

    func run() async throws {
        if let refusal = OneCommandRelease.agentSessionRefusal(environment: ProcessInfo.processInfo.environment) {
            try CheckFailure.stop([refusal])
        }
        ReleaseGit.warnWithoutTerminal()
        let refusal = OneCommandRelease.lockedScreenRefusal(screenLocked: MacUITestConditionsReader.read()?.screenLocked)
        if !refusal.isEmpty {
            try CheckFailure.stop(refusal)
        }
        var releaseAll = try ReleaseAllCommand.parse([])
        releaseAll.options = releaseOptions
        // Checked before the tag exists, so a mistyped platform or a missing team leaves nothing pushed.
        let targets = try await releaseAll.checkRequirements()

        let reused = try await tagToReuse()
        let version = reused?.version ?? tagOptions.version()
        let tag = version.tag
        releaseAll.tagOverride = tag
        let remoteTagObject = reused == nil ? nil : try await ReleaseGit.remoteTagObject(tag)
        for step in OneCommandRelease.steps(hasTagAtHead: reused != nil, remoteTagObject: remoteTagObject) {
            switch step {
            case .tagHead:
                let tagged = try await TagCommand.tagHead(version)
                ArmadorLog.output.info("\(tagged)")
            case .reuseTag:
                ArmadorLog.output.info("↷ \(tag) is already at HEAD: releasing it, with no new tag")
            case .pushTag:
                try await ReleaseGit.push(tag: tag)
            case .releaseAll:
                try await releaseAll.runRelease(targets)
            }
        }
    }

    /// The release tag at `HEAD` (`OneCommandRelease.tagToReuse`), its refusal as a `ValidationError`.
    private func tagToReuse() async throws -> ReleaseTag? {
        let atHead = try await ReleaseGit.releaseTagsAtHead()
        do {
            return try OneCommandRelease.tagToReuse(atHead: atHead)
        } catch {
            throw ValidationError(error.description)
        }
    }
}
