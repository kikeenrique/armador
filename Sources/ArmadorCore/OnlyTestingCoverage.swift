//
//  OnlyTestingCoverage.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Which `-only-testing` selectors of a run matched no test the result bundle records as run.
///
/// xcodebuild says nothing about a selector that matches nothing; when every selector does, armador's
/// 0-test tripwire stops the run, but one dead selector beside a live one passes in silence. A selector
/// `<Target>[/<Suite>…[/<test>]]` matches a test when its components lead the test's identifier URL
/// path (`test://com.apple.xcode/<Project>/<Target>/<Suite>/<test>`). An XCTest method's URL ends
/// without parentheses and a Swift Testing function's with them (`name()`, `name(x:)`, its arguments
/// in a `?args=` query), which is how xcodebuild matches too: a Swift Testing function named without
/// its `()` runs nothing. Pure.
public struct OnlyTestingCoverage: Sendable, Equatable {
    /// The run's selectors, in the order typed.
    public let selectors: [String]
    /// Each executed test's path: `[Target, Suite…, test]`.
    let executed: [[String]]

    /// The selectors that matched no executed test, in the order typed.
    public var unmatched: [String] {
        selectors.filter { !matches($0) }
    }

    /// One `⚠︎` line per selector that matched nothing. A selector whose `()`-suffixed spelling names an
    /// executed Swift Testing function says so; one that names a test (three components or more) with
    /// no parentheses, and no executed twin, says what to try. Empty when every selector matched.
    public var lines: [String] {
        unmatched.map { selector in
            let line = "⚠︎ -only-testing:\(selector) matched no test that ran"
            let components = selector.split(separator: "/")
            guard components.count >= 3, components.last?.contains("(") == false else {
                return line
            }
            if matches(selector + "()") {
                return line + " — Swift Testing names a function with its parentheses: -only-testing:\(selector)()"
            }
            return line + " — if it names a Swift Testing function, add its parentheses: -only-testing:\(selector)()"
        }
    }

    public init(selectors: [String], bundle: XcresultTestCases) {
        self.selectors = selectors
        executed = bundle.all.map { Self.path(of: $0) }
    }

    /// Every `-only-testing` selector of `arguments`, in the single-token (`-only-testing:T/C`) and the
    /// two-token (`-only-testing T/C`) spelling.
    public static func selectors(in arguments: [String]) -> [String] {
        let flag = "-only-testing"
        var selectors: [String] = []
        for (index, argument) in arguments.enumerated() {
            if argument.hasPrefix(flag + ":") {
                selectors.append(String(argument.dropFirst(flag.count + 1)))
            } else if argument == flag, index + 1 < arguments.count {
                selectors.append(arguments[index + 1])
            }
        }
        return selectors
    }

    /// The target, suites and test of a bundle test case, the test without its `?args=` query.
    static func path(of test: XcresultTestCase) -> [String] {
        var parts = test.urlPathComponents
        if let last = parts.last, let query = last.firstIndex(of: "?") {
            parts[parts.count - 1] = String(last[..<query])
        }
        return parts
    }

    /// Whether `selector` leads some executed test's path.
    func matches(_ selector: String) -> Bool {
        let wanted = selector.split(separator: "/").map(String.init)
        return !wanted.isEmpty && executed.contains { $0.starts(with: wanted) }
    }
}
