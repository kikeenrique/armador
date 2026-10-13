//
//  TestKindManifest.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  What the Tuist helpers declare for a test kind's targets: the destinations and the deployment
//  targets. Read, not evaluated: the reader finds the `target(name: <kind's name property>, …)` call
//  in `Tuist/ProjectDescriptionHelpers`, takes its `destinations:` and `deploymentTargets:`
//  arguments — or, when one is left out, the default in the `func target(name:…)` declaration — and
//  follows a bare identifier to the `var <identifier>: Destinations { … }` (or `DeploymentTargets`)
//  that returns the literal. Only literals of the shapes the helpers use are understood
//  (`[.iPhone, .iPad, .mac, .appleVision]`, `.multiplatform(iOS: "…", …)`, `.iOS("…")`); anything
//  else is a problem, so a reshaped manifest fails the measurement instead of misreporting it.
//
//  The line that declares the destinations is kept: when they leave out a platform, the comment
//  block above it must state the scope (``PlatformScope``), as a guard's does in a test source.
//

import Foundation
import ReleaseCore

/// The destinations and deployment targets the manifests declare for one test kind.
public struct TestKindManifest: Equatable, Sendable {
    /// One helper file: its path and lines.
    struct Source {
        let path: String
        let lines: [Substring]
    }

    /// A `target(name:…)` call found in a helper.
    struct Call {
        /// Its labelled arguments' expressions, by label.
        let arguments: [String: String]
        /// The helper that makes it.
        let source: Source
        /// The one-based line the call starts on.
        let line: Int
    }

    /// Where a value is written as a literal.
    struct Site {
        /// The literal.
        let expression: String
        /// The helper that writes it.
        let path: String
        /// The one-based line of the declaration that writes it.
        let line: Int
    }

    /// The location of the manifest helpers, for problems that name no single file.
    static let helpers = "Tuist/ProjectDescriptionHelpers"

    /// The kind.
    public let kind: TestKind
    /// The destination names as written (`iPhone`, `iPad`, `mac`, `appleVision`), in order.
    public let destinations: [String]
    /// The platforms those destinations build for.
    public let platforms: Set<Platform>
    /// The minimum OS version per platform.
    public let deploymentTargets: [Platform: String]
    /// The file that declares the destinations' literal.
    public let destinationsPath: String
    /// The one-based line of that declaration.
    public let destinationsLine: Int
    /// What the comment above that declaration says.
    public let reading: PlatformScope.Reading

    /// Read the declaration for `kind` from `files` (a helper's path → its text).
    public init(kind: TestKind, files: [String: String]) throws(TestMatrixProblem) {
        let sources = files.keys.sorted().map { Source(path: $0, lines: Self.lines(files[$0] ?? "")) }
        let call = try Self.call(named: kind.targetNameProperty, in: sources)
        let destinationsSite = try Self.resolve(argument: "destinations", type: "Destinations", call: call, in: sources)
        let deploymentSite = try Self.resolve(
            argument: "deploymentTargets",
            type: "DeploymentTargets",
            call: call,
            in: sources
        )
        self.kind = kind
        destinations = Self.destinationNames(destinationsSite.expression)
        var platforms: Set<Platform> = []
        for name in destinations {
            guard let platform = Self.platform(ofDestination: name) else {
                throw .unreadable(path: destinationsSite.path, reason: "unknown destination `.\(name)`")
            }
            platforms.insert(platform)
        }
        guard !platforms.isEmpty else {
            throw .unreadable(path: destinationsSite.path, reason: "no destination in `\(destinationsSite.expression)`")
        }
        self.platforms = platforms
        deploymentTargets = try Self.deploymentTargets(deploymentSite.expression, path: deploymentSite.path)
        destinationsPath = destinationsSite.path
        destinationsLine = destinationsSite.line
        let declaring = sources.first { $0.path == destinationsSite.path }?.lines ?? []
        reading = PlatformScope.read(lines: declaring, guardIndex: destinationsSite.line - 1)
    }

    /// The platform a destination name builds for; `nil` for one the reader does not know.
    static func platform(ofDestination name: String) -> Platform? {
        switch name {
        case "iPhone",
             "iPad":
            .iOS
        case "mac":
            .macOS
        case "appleVision":
            .visionOS
        default:
            nil
        }
    }

    /// The text's lines.
    static func lines(_ text: String) -> [Substring] {
        text.split(separator: "\n", omittingEmptySubsequences: false)
    }

    /// The `target(name: <property>, …)` call: its labelled arguments, and where it is.
    static func call(named property: String, in sources: [Source]) throws(TestMatrixProblem) -> Call {
        for source in sources {
            let text = source.lines.joined(separator: "\n")
            guard let range = text.range(of: "target(name: \(property),") else {
                continue
            }
            let open = text.index(range.lowerBound, offsetBy: "target".count)
            let line = text[..<range.lowerBound].count { $0 == "\n" } + 1
            let arguments = arguments(of: argumentList(in: text, from: open))
            return Call(arguments: arguments, source: source, line: line)
        }
        throw .unreadable(path: helpers, reason: "no `target(name: \(property), …)` call declares the test targets")
    }

    /// The text between the parenthesis at `open` and its match.
    static func argumentList(in text: String, from open: String.Index) -> Substring {
        var depth = 0
        var index = open
        while index < text.endIndex {
            switch text[index] {
            case "(",
                 "[":
                depth += 1
            case ")",
                 "]":
                depth -= 1
                if depth == 0 {
                    return text[text.index(after: open) ..< index]
                }
            default:
                break
            }
            index = text.index(after: index)
        }
        return text[text.index(after: open)...]
    }

    /// `label: expression` pairs split at the top-level commas of an argument list.
    static func arguments(of list: Substring) -> [String: String] {
        var parts: [String] = []
        var depth = 0
        var current = ""
        for character in list {
            switch character {
            case "(",
                 "[":
                depth += 1
            case ")",
                 "]":
                depth -= 1
            case "," where depth == 0:
                parts.append(current)
                current = ""
                continue
            default:
                break
            }
            current.append(character)
        }
        parts.append(current)
        var result: [String: String] = [:]
        for part in parts {
            guard let colon = part.firstIndex(of: ":") else {
                continue
            }
            let label = part[..<colon].trimmingCharacters(in: .whitespacesAndNewlines)
            result[label] = part[part.index(after: colon)...].trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return result
    }

    /// Where the value of `argument` is written as a literal: the call's own argument, the default
    /// in `func target(name:…)`, or the body of the computed property a bare identifier names.
    static func resolve(argument: String,
                        type: String,
                        call: Call,
                        in sources: [Source]) throws(TestMatrixProblem) -> Site {
        var site: Site
        if let given = call.arguments[argument] {
            let offset = call.source.lines[(call.line - 1)...].firstIndex {
                TestSourceScanner.trimmed($0).hasPrefix("\(argument):")
            }
            site = Site(expression: given, path: call.source.path, line: (offset ?? call.line - 1) + 1)
        } else {
            guard let found = defaultArgument(argument, type: type, in: sources) else {
                throw .unreadable(path: helpers, reason: "no default for `\(argument):` in `func target(name:…)`")
            }
            site = found
        }
        var hops = 0
        while let first = site.expression.first, first.isLetter, hops < 4 {
            guard let found = property(site.expression, type: type, in: sources) else {
                throw .unreadable(path: helpers, reason: "no `var \(site.expression): \(type) { … }` returns a literal")
            }
            site = found
            hops += 1
        }
        return site
    }

    /// The default value of `argument` in the `func target(name:…)` declaration.
    static func defaultArgument(_ argument: String, type: String, in sources: [Source]) -> Site? {
        let prefix = "\(argument): \(type) = "
        for source in sources {
            guard let start = source.lines.firstIndex(where: { $0.contains("func target(name: String") }) else {
                continue
            }
            for index in source.lines.indices[start...] {
                let line = TestSourceScanner.trimmed(source.lines[index])
                if line.hasPrefix(prefix) {
                    let value = line.dropFirst(prefix.count)
                    let expression = String(value.hasSuffix(",") ? value.dropLast() : value)
                    return Site(expression: expression, path: source.path, line: index + 1)
                }
                if line.contains("{") {
                    break
                }
            }
        }
        return nil
    }

    /// The expression a `var <name>: <type> { … }` returns, and where it is declared.
    static func property(_ name: String, type: String, in sources: [Source]) -> Site? {
        let declaration = "var \(name): \(type) {"
        for source in sources {
            guard let index = source.lines.firstIndex(where: { $0.contains(declaration) }) else {
                continue
            }
            let body = source.lines[(index + 1)...].prefix { !TestSourceScanner.trimmed($0).hasPrefix("}") }
            let expression = body.map { TestSourceScanner.trimmed($0) }.joined(separator: " ")
            let value = expression.hasPrefix("return ") ? String(expression.dropFirst("return ".count)) : expression
            return Site(expression: value, path: source.path, line: index + 1)
        }
        return nil
    }

    /// The destination names in a `[.iPhone, .iPad, …]` literal.
    static func destinationNames(_ expression: String) -> [String] {
        expression
            .trimmingCharacters(in: CharacterSet(charactersIn: "[] "))
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .map { $0.hasPrefix(".") ? String($0.dropFirst()) : $0 }
            .filter { !$0.isEmpty }
    }

    /// The versions in `.multiplatform(iOS: "…", macOS: "…", visionOS: "…")` or `.iOS("…")`.
    static func deploymentTargets(_ expression: String, path: String) throws(TestMatrixProblem) -> [Platform: String] {
        let names: [String: Platform] = ["iOS": .iOS, "macOS": .macOS, "visionOS": .visionOS]
        if expression.hasPrefix(".multiplatform(") {
            var result: [Platform: String] = [:]
            for (label, value) in arguments(of: Substring(expression.dropFirst(".multiplatform(".count).dropLast())) {
                if let platform = names[label] {
                    result[platform] = value.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
                }
            }
            if !result.isEmpty {
                return result
            }
        }
        for (name, platform) in names where expression.hasPrefix(".\(name)(\"") && expression.hasSuffix("\")") {
            return [platform: String(expression.dropFirst(name.count + 3).dropLast(2))]
        }
        throw .unreadable(path: path, reason: "cannot read the deployment targets `\(expression)`")
    }
}
