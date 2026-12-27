//
//  Armador+LineBufferedMain.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Off a terminal C stdio block-buffers stdout while stderr is unbuffered, so a stdout line reaches a CI
//  log late, after output that followed it, and is lost if the process is killed. Line buffering fixes
//  that for the whole CLI. Darwin only: on glibc `stdout` is a mutable C global Swift 6 rejects as not
//  concurrency-safe, and the Linux measures lane needs no ordering.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension Armador {
    /// Replaces ArgumentParser's `main()` only to turn a broken pipe into a failed write (`BrokenPipe`),
    /// line-buffer stdout, bootstrap logging, refuse `release` in an agent session
    /// (`OneCommandRelease.agentSessionRefusal(environment:)`), stop a command a Swift package cannot serve
    /// (``FactsAccess/guardSwiftPackage(arguments:)``), check the gathered facts first and, for a command
    /// that reads them, install the signing team its `tuist` launches get (``TuistTeam``); parsing, dispatch
    /// and error exits are ArgumentParser's `main(_:)` unchanged.
    static func main() async {
        BrokenPipe.failsTheWrite()
        #if canImport(Darwin)
            setvbuf(stdout, nil, _IOLBF, 0)
        #endif
        ArmadorLog.bootstrap()
        FactsAccess.install()
        let arguments = Array(CommandLine.arguments.dropFirst())
        do {
            // Before every other check, so an agent session is told why whatever the checkout holds.
            if arguments.first == "release", !HelpRequest.isTyped(in: arguments),
               let refusal = OneCommandRelease.agentSessionRefusal(environment: ProcessInfo.processInfo.environment) {
                try CheckFailure.stop([refusal])
            }
            try FactsAccess.guardSwiftPackage(arguments: arguments)
        } catch {
            exit(withError: error)
        }
        if FactsAccess.needsFacts(arguments: arguments) {
            do {
                try FactsAccess.require()
            } catch {
                exit(withError: error)
            }
            TuistTeam.installFromFacts()
        }
        await main(nil)
    }
}
