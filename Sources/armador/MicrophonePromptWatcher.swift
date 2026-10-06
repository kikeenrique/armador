//
//  MicrophonePromptWatcher.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The polling loop behind `armador sim-answer-microphone-prompt` (TC-123 CI experiment). About once a
//  second it finds the prompt's host apps (`MicrophonePromptMatcher.hostBundleIdentifiers`, through
//  `NSRunningApplication.runningApplications(withBundleIdentifier:)`, plus `pgrep -x` by process name for an
//  agent LaunchServices does not list), reads each one's windows through the Accessibility API
//  (`AXUIElementCreateApplication`, `kAXWindowsAttribute`), and asks `MicrophonePromptMatcher` whether the
//  window is the simulator's microphone prompt. A match is pressed with
//  `AXUIElementPerformAction(_:kAXPressAction)` ("Simulates a single click, such as on a button" —
//  ApplicationServices reference), unless it is a dry run. `AXIsProcessTrusted()` ("Returns whether the
//  current process is a trusted accessibility client") is logged at the start and whenever it changes.
//  Each window is logged once per distinct content; each press and every AX error is logged. macOS only.
//

#if os(macOS)
    import AppKit
    import ApplicationServices
    import ArmadorCore
    import Foundation
    import Logging
    import ReleaseCore

    struct MicrophonePromptWatcher {
        /// The pause between polls.
        static let pollInterval: TimeInterval = 1
        /// A window pressed less than this long ago is not pressed again (it may still be closing).
        static let repressInterval: TimeInterval = 5
        /// The longest an Accessibility call may wait for the host app to answer.
        static let messagingTimeout: Float = 2

        let dryRun: Bool
        let keepWatching: Bool

        /// Window contents already logged, so a window is logged once and not every second.
        var loggedWindows: Set<String> = []
        /// AX errors already logged, per host pid and read.
        var loggedErrors: Set<String> = []
        /// When each window signature was last pressed.
        var lastPress: [String: Date] = [:]
        /// The host list last logged.
        var loggedHosts = ""
        /// Presses made (or, in a dry run, that would have been made).
        var presses = 0

        init(dryRun: Bool, keepWatching: Bool) {
            self.dryRun = dryRun
            self.keepWatching = keepWatching
        }

        /// Poll until `deadline`, or until the first press when not keeping watch.
        mutating func watch(until deadline: Date) -> MicrophonePromptClickerOutcome {
            var trusted = AXIsProcessTrusted()
            logTrust(trusted)
            logProcessChain()
            while Date() < deadline {
                let nowTrusted = AXIsProcessTrusted()
                if nowTrusted != trusted {
                    trusted = nowTrusted
                    ArmadorLog.output.info("· Accessibility trust changed: AXIsProcessTrusted() = \(trusted)")
                }
                if poll(), !keepWatching {
                    break
                }
                Thread.sleep(forTimeInterval: Self.pollInterval)
            }
            return MicrophonePromptClickerOutcome(presses: presses, trusted: trusted)
        }

        /// One pass over every host window. Returns whether it pressed (or, dry, would have pressed).
        mutating func poll() -> Bool {
            let hosts = hostProcesses()
            let hostList = hosts.map { "\($0.name) pid \($0.pid)" }.joined(separator: ", ")
            if hostList != loggedHosts {
                loggedHosts = hostList
                ArmadorLog.output.info("· prompt hosts running: \(hostList.isEmpty ? "none" : hostList)")
            }
            var pressed = false
            for host in hosts {
                let application = AXUIElementCreateApplication(host.pid)
                AXUIElementSetMessagingTimeout(application, Self.messagingTimeout)
                var (windows, error) = PromptWindowContents.elements(application, kAXWindowsAttribute)
                if windows.isEmpty {
                    logErrorOnce(key: "\(host.pid) windows", error: error, what: "\(host.name) windows")
                    let children = PromptWindowContents.elements(application, kAXChildrenAttribute)
                    windows = children.elements
                    error = children.error
                    logErrorOnce(key: "\(host.pid) children", error: error, what: "\(host.name) children")
                }
                for window in windows {
                    guard handle(window: window, host: host) else {
                        continue
                    }
                    pressed = true
                    if !keepWatching {
                        return true
                    }
                }
            }
            return pressed
        }

        /// Log `window` once, and press its Allow button when it is the prompt. Returns whether it pressed.
        mutating func handle(window: AXUIElement, host: (pid: pid_t, name: String)) -> Bool {
            let contents = PromptWindowContents(window: window)
            let signature = "\(host.pid)\u{1E}\(contents.signature)"
            if loggedWindows.insert(signature).inserted {
                let texts = contents.texts.map { MicrophonePromptMatcher.truncated($0) }.joined(separator: " | ")
                ArmadorLog.output.info("""
                · window in \(host.name) (pid \(host.pid)): title "\(MicrophonePromptMatcher.truncated(contents.title))" \
                texts [\(texts)] buttons [\(contents.buttonTitles.joined(separator: ", "))]
                """)
            }
            switch MicrophonePromptMatcher.decision(texts: contents.texts, buttonTitles: contents.buttonTitles) {
            case .notThePrompt:
                return false
            case .noAcceptableButton:
                if loggedWindows.insert("no-button\u{1E}\(signature)").inserted {
                    ArmadorLog.diagnostics.warning("⚠︎ the prompt is showing but has no Allow or OK button; not pressing")
                }
                return false
            case let .press(index, title):
                if let last = lastPress[signature], Date().timeIntervalSince(last) < Self.repressInterval {
                    return false
                }
                lastPress[signature] = Date()
                guard !dryRun else {
                    presses += 1
                    ArmadorLog.output.info("· DRY RUN: would press \"\(title)\" in \(host.name) (pid \(host.pid)); not pressing")
                    return true
                }
                let result = AXUIElementPerformAction(contents.buttons[index], kAXPressAction as CFString)
                guard result == .success else {
                    ArmadorLog.diagnostics.warning("⚠︎ pressing \"\(title)\" in \(host.name) failed: AX error \(result.name)")
                    return false
                }
                presses += 1
                ArmadorLog.output.info("✓ pressed \"\(title)\" in \(host.name) (pid \(host.pid)) — press \(presses)")
                return true
            }
        }

        /// The running host apps: by bundle id through LaunchServices, and by process name through `pgrep`.
        func hostProcesses() -> [(pid: pid_t, name: String)] {
            var hosts: [(pid: pid_t, name: String)] = []
            for bundleIdentifier in MicrophonePromptMatcher.hostBundleIdentifiers {
                for application in NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier) {
                    hosts.append((application.processIdentifier, bundleIdentifier))
                }
            }
            for name in MicrophonePromptMatcher.hostProcessNames {
                let output = (try? Shell.run("pgrep", ["-x", name], echo: false, stream: false, timeout: 10)) ?? ""
                for pid in MicrophonePromptMatcher.processIdentifiers(fromPgrepOutput: output)
                    where !hosts.contains(where: { $0.pid == pid }) {
                    hosts.append((pid, name))
                }
            }
            return hosts
        }

        /// Log a failed AX read once per key; a success or "no value" is not worth a line.
        mutating func logErrorOnce(key: String, error: AXError, what: String) {
            guard error != .success, error != .noValue, loggedErrors.insert("\(key) \(error.rawValue)").inserted else {
                return
            }
            ArmadorLog.diagnostics.warning("⚠︎ reading \(what): AX error \(error.name)")
        }

        /// Log this process's chain up to launchd: macOS may judge the Accessibility check by the process
        /// that started the chain (on CI, the agent), so the log names the path a grant would need.
        func logProcessChain() {
            var chain: [String] = []
            var pid = getpid()
            for _ in 0 ..< 12 where pid > 1 {
                let arguments = ["-o", "ppid=,comm=", "-p", "\(pid)"]
                let output = (try? Shell.run("ps", arguments, echo: false, stream: false, timeout: 10)) ?? ""
                guard let entry = ProcessAncestryEntry(psOutput: output) else {
                    break
                }
                chain.append("\(entry.command) (pid \(pid))")
                pid = entry.parentProcessIdentifier
            }
            ArmadorLog.output.info("· process chain: \(chain.joined(separator: " ← "))")
        }

        func logTrust(_ trusted: Bool) {
            if trusted {
                ArmadorLog.output.info("· AXIsProcessTrusted() = true: this process may read and press other apps' controls")
            } else {
                ArmadorLog.output.info("""
                · AXIsProcessTrusted() = false: this process lacks Accessibility permission, so macOS will refuse \
                to let it read or press the prompt (AX error apiDisabled). Polling anyway — a grant made while it \
                runs (sim-grant-microphone --apply) can take effect.
                """)
            }
        }
    }
#endif
