//
//  TestSourceScanner.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Reads one test source's lines into declarations, guards and problems (``TestSourceScan``).
///
/// A stack of open `#if` groups, each remembering the platforms its parent admits, the ones its
/// branches have taken, and what it has seen inside.
struct TestSourceScanner {
    /// An open `#if` group.
    struct Frame {
        let line: Int
        let condition: String
        let reading: PlatformScope.Reading
        let parent: Set<Platform>
        var covered: Set<Platform>
        var active: Set<Platform>
        var branch = 0
        var narrows: Bool
        var declarationCount = 0
        var scopesTests = false
        var narrowedCode = false
        var narrowedImport = false
    }

    let path: String
    let lines: [Substring]
    let importsXCTest: Bool
    /// The app's platforms: what a line outside every guard compiles for.
    let platforms: Set<Platform>
    var stack: [Frame] = []
    var declarations: [TestDeclaration] = []
    var guards: [PlatformGuard] = []
    var suiteAttributes: [String] = []
    var problems: [TestMatrixProblem] = []

    /// The platforms the current line compiles for.
    var active: Set<Platform> {
        stack.last?.active ?? platforms
    }

    init(path: String, lines: [Substring], platforms: Set<Platform> = PlatformCondition.all) {
        self.path = path
        self.lines = lines
        self.platforms = platforms
        importsXCTest = lines.contains { Self.trimmed($0) == "import XCTest" }
    }

    /// `line` without leading or trailing whitespace.
    static func trimmed(_ line: Substring) -> Substring {
        let start = line.drop(while: \.isWhitespace)
        return start.prefix(start.count - start.reversed().prefix(while: \.isWhitespace).count)
    }

    /// Whether `line` starts an `@Test` attribute (and not, say, `@Testing.Tag`).
    static func isTestAttribute(_ line: Substring) -> Bool {
        guard line.hasPrefix("@Test") else {
            return false
        }
        let next = line.dropFirst("@Test".count).first
        return next.map { !$0.isLetter } ?? true
    }

    mutating func run() {
        for index in lines.indices {
            let line = Self.trimmed(lines[index])
            if line.hasPrefix("#") {
                directive(line, index: index)
            } else if !line.isEmpty, !line.hasPrefix("//") {
                content(line, index: index)
            }
        }
        for frame in stack.reversed() {
            problems.append(.unbalancedGuard(path: path, line: frame.line))
        }
    }

    mutating func directive(_ line: Substring, index: Int) {
        let word = line.prefix { !$0.isWhitespace && $0 != "(" }
        let rest = String(line.dropFirst(word.count)).trimmingCharacters(in: .whitespaces)
        switch word {
        case "#if":
            let parent = active
            let admitted = parent.intersection(evaluate(rest, line: index + 1))
            stack.append(Frame(
                line: index + 1,
                condition: rest,
                reading: PlatformScope.read(lines: lines, guardIndex: index),
                parent: parent,
                covered: admitted,
                active: admitted,
                narrows: admitted != parent
            ))
        case "#elseif":
            let condition = evaluate(rest, line: index + 1)
            branch(index: index) { frame in frame.parent.subtracting(frame.covered).intersection(condition) }
        case "#else":
            branch(index: index) { frame in frame.parent.subtracting(frame.covered) }
        case "#endif":
            guard let frame = stack.popLast() else {
                problems.append(.unbalancedGuard(path: path, line: index + 1))
                return
            }
            close(frame)
        default:
            break
        }
    }

    /// Open the next branch of the innermost group; `admitted` gives the platforms it admits.
    mutating func branch(index: Int, admitted: (Frame) -> Set<Platform>) {
        guard var frame = stack.popLast() else {
            problems.append(.unbalancedGuard(path: path, line: index + 1))
            return
        }
        frame.active = admitted(frame)
        frame.covered.formUnion(frame.active)
        frame.branch += 1
        frame.narrows = frame.active != frame.parent
        stack.append(frame)
    }

    /// The platforms `condition` admits; every platform, with a problem, when it cannot be read.
    mutating func evaluate(_ condition: String, line: Int) -> Set<Platform> {
        do {
            return try PlatformCondition(parsing: condition).platforms
        } catch {
            problems.append(.condition(path: path, line: line, error: error))
            return PlatformCondition.all
        }
    }

    /// Record a closed group, and whether its comment agrees with what it does.
    mutating func close(_ frame: Frame) {
        let role: PlatformGuard.Role = if frame.scopesTests {
            .scopesTests
        } else if frame.narrowedCode {
            .forksCode
        } else if frame.narrowedImport {
            .importOnly
        } else {
            .neutral
        }
        guards.append(PlatformGuard(
            line: frame.line,
            condition: frame.condition,
            role: role,
            declarationCount: frame.declarationCount,
            reading: frame.reading
        ))
        switch (role, frame.reading) {
        case (.scopesTests, .absent):
            problems.append(.missingScope(path: path, line: frame.line, condition: frame.condition))
        case let (.scopesTests, .malformed(text)):
            problems.append(.malformedScope(path: path, line: frame.line, text: text))
        case (.scopesTests, .scope),
             (_, .absent):
            break
        case (_, .scope),
             (_, .malformed):
            problems.append(.strayScope(path: path, line: frame.line))
        }
    }

    /// A line of code: note it on every narrowing group around it, and declare a test when it is one.
    mutating func content(_ line: Substring, index: Int) {
        let isImport = line.hasPrefix("import ") || line.hasPrefix("@testable import ")
        for position in stack.indices where stack[position].narrows {
            if isImport {
                stack[position].narrowedImport = true
            } else {
                stack[position].narrowedCode = true
            }
        }
        if line.hasPrefix("@Suite") {
            suiteAttributes.append(attribute(from: index))
        } else if Self.isTestAttribute(line) {
            declare(name: functionName(from: index), index: index, attribute: attribute(from: index))
        } else if importsXCTest, line.hasPrefix("func test") {
            declare(name: functionName(from: index), index: index, attribute: "")
        }
    }

    mutating func declare(name: String, index: Int, attribute: String) {
        var scoping: (line: Int, branch: Int)?
        for position in stack.indices {
            stack[position].declarationCount += 1
            if stack[position].narrows {
                stack[position].scopesTests = true
                scoping = (stack[position].line, stack[position].branch)
            }
        }
        declarations.append(TestDeclaration(
            name: name,
            line: index + 1,
            platforms: active,
            attribute: attribute,
            scopingGuardLine: scoping?.line,
            scopingBranch: scoping?.branch
        ))
    }

    /// The attribute starting on line `index`: its lines up to the one that closes its parentheses.
    func attribute(from index: Int) -> String {
        var depth = 0
        var inString = false
        var escaped = false
        var text: [Substring] = []
        for line in lines[index...] {
            text.append(Self.trimmed(line))
            for character in line {
                if escaped {
                    escaped = false
                } else if character == "\\" {
                    escaped = inString
                } else if character == "\"" {
                    inString.toggle()
                } else if !inString, character == "(" {
                    depth += 1
                } else if !inString, character == ")" {
                    depth -= 1
                }
            }
            if depth <= 0 {
                break
            }
        }
        return text.joined(separator: " ")
    }

    /// The name in the first `func <name>` at or after line `index`.
    func functionName(from index: Int) -> String {
        for line in lines[index...] {
            guard let range = line.range(of: "func ") else {
                continue
            }
            let name = line[range.upperBound...].prefix { $0.isLetter || $0.isNumber || $0 == "_" }
            if !name.isEmpty {
                return String(name)
            }
        }
        return "?"
    }
}
