//
//  Shell+Subprocess.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The translation between `Shell`'s contract and swift-subprocess, shared by `Shell.run` and
//  `Shell.pipe`; internal, not API.
//

import Foundation
import Subprocess
#if canImport(System)
    import System
#else
    import SystemPackage
#endif

extension Shell {
    /// The SIGTERM-then-SIGKILL sequence a bounded command is stopped with: SIGTERM to the launched
    /// process only (not its process group), SIGKILL if it is still alive 5 s later.
    static let boundedStop: [TeardownStep] = [.gracefulShutDown(allowedDurationToNextStep: .seconds(5))]

    /// A bare name is looked up on the child environment's `PATH`; anything with a `/` is a path
    /// (swift-subprocess refuses a name that contains one).
    static func executable(for program: String) -> Executable {
        program.contains("/") ? .path(FilePath(program)) : .name(program)
    }

    /// This process's environment with `overrides` applied — inherited unchanged when empty.
    static func environment(merging overrides: [String: String]) -> Subprocess.Environment {
        guard !overrides.isEmpty else {
            return .inherit
        }
        return .inherit.updating(keyed(overrides).mapValues { Optional($0) })
    }

    /// The environment a launch of `program` gets: this process's, with ``TuistLaunchEnvironment``'s
    /// variables when `program` is `tuist`, ``BuildEnvironment``'s pairs when it is `tuist` or
    /// `xcodebuild`, then `overrides`. Throws ``BuildEnvironmentError`` before anything starts when
    /// `BUILD_ENV` is malformed, and whatever the installed team resolver throws.
    static func environment(for program: String, merging overrides: [String: String]) throws -> Subprocess.Environment {
        try environment(merging: childOverrides(for: program, merging: overrides))
    }

    /// The variables a launch of `program` sets over this process's environment: ``TuistLaunchEnvironment``'s
    /// for `tuist`, then ``BuildEnvironment``'s additions for `program` read from `environment`, which win
    /// because the app named them itself, then `overrides`, which win because a caller that names a
    /// variable (a pinned `DEVELOPER_DIR`) means that value for this one launch.
    static func childOverrides(for program: String,
                               merging overrides: [String: String],
                               environment: [String: String] = ProcessInfo.processInfo.environment) throws
        -> [String: String] {
        try TuistLaunchEnvironment.additions(for: program)
            .merging(BuildEnvironment.additions(for: program, environment: environment)) { _, build in build }
            .merging(overrides) { _, override in override }
    }

    /// `values` keyed by swift-subprocess's environment key type.
    static func keyed(_ values: [String: String]) -> [Subprocess.Environment.Key: String] {
        var keyed: [Subprocess.Environment.Key: String] = [:]
        for (name, value) in values {
            if let key = Subprocess.Environment.Key(rawValue: name) {
                keyed[key] = value
            }
        }
        return keyed
    }

    /// The number `CommandError.exitCode` carries: the exit code, or the signal number for a child
    /// a signal ended.
    static func exitCode(of status: TerminationStatus) -> Int32 {
        switch status {
        case let .exited(code):
            code
        case let .signaled(signal):
            signal
        }
    }

    /// The exit status a POSIX shell gives a command it could not start: 127 when there is no such
    /// program, 126 when it is there but cannot be run. `nil` for an error that is not a launch failure.
    static func launchFailureExitCode(_ error: SubprocessError) -> Int32? {
        if error.code == .executableNotFound || error.underlyingError == .noSuchFileOrDirectory {
            return 127
        }
        return error.code == .spawnFailed ? 126 : nil
    }

    /// Reads `output` to its end, keeping every byte and, when `echoesToStandardError`, copying each
    /// chunk to this process's stderr as it arrives. swift-subprocess ends the sequence at end-of-file,
    /// or — once the child has exited — after draining what the pipe still holds, so a grandchild that
    /// inherited the pipe cannot hold the read open. A read error ends the capture with what was read
    /// so far.
    static func readToEnd(_ output: SubprocessOutputSequence, echoesToStandardError: Bool) async -> Data {
        var data = Data()
        do {
            for try await buffer in output {
                let chunk = Data(buffer: buffer)
                data.append(chunk)
                if echoesToStandardError {
                    FileHandle.standardError.write(chunk)
                }
            }
        } catch {
            // The capture ends here, keeping what was read.
        }
        return data
    }

    /// Reads `execution`'s output to its end; with a `timeout`, a child still running at the deadline
    /// is stopped with ``boundedStop`` and the read continues until the dying child's output ends.
    /// Returns the captured bytes and whether the bound was hit.
    static func readToEnd(_ execution: Execution<some InputProtocol, SequenceOutput, some ErrorOutputProtocol>,
                          echoesToStandardError: Bool,
                          timeout: TimeInterval?) async -> (output: Data, timedOut: Bool) {
        let output = execution.standardOutput
        return await withTaskGroup(of: ShellReadEvent.self) { group in
            group.addTask {
                await .ended(readToEnd(output, echoesToStandardError: echoesToStandardError))
            }
            if let timeout {
                group.addTask {
                    do {
                        try await Task.sleep(for: .seconds(timeout))
                        return .deadline
                    } catch {
                        return .timerCancelled
                    }
                }
            }
            var captured = Data()
            var timedOut = false
            while let event = await group.next() {
                switch event {
                case let .ended(data):
                    captured = data
                    group.cancelAll()
                case .deadline:
                    timedOut = true
                    await execution.teardown(using: boundedStop)
                case .timerCancelled:
                    break
                }
            }
            return (captured, timedOut)
        }
    }
}
