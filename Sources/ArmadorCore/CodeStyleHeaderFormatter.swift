//
//  CodeStyleHeaderFormatter.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Formats one Swift file's module-aware header from the file's text alone.
///
/// The match of an old Xcode-style header is narrow on purpose: only its metadata lines are
/// replaced, so a note below the header survives as a source comment. See
/// `specs/build-and-commands.md` § Style, docs, housekeeping (the header check).
public struct CodeStyleHeaderFormatter: Sendable {
    /// The year a file without a dated header gets.
    public let currentYear: Int
    /// The owner, and the notice that may replace the licence line, from the app's configuration.
    public let copyright: CodeStyleCopyright
    /// The app's name, the second line's first part: the workspace's name, else the project's.
    public let appName: String
    /// The repository's licence file, which the licence line names unless the notice replaces it.
    public let licence: CodeStyleLicence
    /// Where the Tuist manifests sit, whose files are the `Manifests` module.
    public let manifests: TuistManifestPaths
    /// The folder holding the modules, relative to the repository root.
    public let modulesDirectory: String
    /// The package's targets when the repository is a Swift package; nil for a Tuist app.
    public let package: GatheredPackage?
    /// The folders of the Swift packages nested in an app's repository, relative to its root
    /// (``CodeStyleHeaders/nestedPackages(root:tuistFolder:fileManager:)``); empty for a Swift package.
    public let nestedPackages: [String]

    public init(currentYear: Int,
                copyright: CodeStyleCopyright,
                appName: String = AppIdentity.name,
                licence: CodeStyleLicence = .none,
                manifests: TuistManifestPaths = .rootLayout,
                modulesDirectory: String = ModulesLocation.directory,
                package: GatheredPackage? = nil,
                nestedPackages: [String] = []) {
        self.currentYear = currentYear
        self.copyright = copyright
        self.appName = appName
        self.licence = licence
        self.manifests = manifests
        self.modulesDirectory = modulesDirectory
        self.package = package
        self.nestedPackages = nestedPackages
    }

    /// The module a repository-relative path belongs to: `<modulesDirectory>/<Module>/…` (`Tools` for
    /// `<modulesDirectory>/tools/…`), `<Target>` for `<package>/Sources/<Target>/…` or
    /// `<package>/Tests/<Target>/…` of a package in `nestedPackages`, `Scripts`, `Manifests` for the Tuist
    /// manifests where `manifests` locates them (``TuistManifestPaths/isManifest(_:)``), else the app's
    /// name. A manifest inside a module's folder keeps that module's name. In a Swift package (`package`),
    /// the module is the target whose folder holds the file (``GatheredPackage/target(containing:)``),
    /// `Manifests` for the root `Package.swift`, else the app's name.
    public static func moduleName(relativePath: String,
                                  appName: String = AppIdentity.name,
                                  modulesDirectory: String = ModulesLocation.directory,
                                  manifests: TuistManifestPaths = .rootLayout,
                                  package: GatheredPackage? = nil,
                                  nestedPackages: [String] = []) -> String {
        if let package {
            if let target = package.target(containing: relativePath) {
                return target.name
            }
            return relativePath == GatheredPackage.manifest ? "Manifests" : appName
        }
        let components = relativePath.split(separator: "/").map(String.init)
        if let target = nestedPackageTarget(components: components, nestedPackages: nestedPackages) {
            return target
        }
        let inModules = ModulesLocation.moduleRelativeComponents(parts: components, modulesDirectory: modulesDirectory)
        if let inModules, inModules.count >= 2, let module = inModules.first {
            return module == "tools" ? "Tools" : module
        }
        if components.first == "scripts" {
            return "Scripts"
        }
        if manifests.isManifest(relativePath) || components.first == "Tuist"
            || components == ["Project.swift"] || components == ["Tuist.swift"] {
            return "Manifests"
        }
        if let module = inModules?.first {
            return module == "tools" ? "Tools" : module
        }
        return appName
    }

    /// The header's second line without its `//  `: `<App> · <Module>`, or the name once when the module
    /// is the app itself, so a file at the app's top level does not repeat it.
    public static func appAndModule(appName: String, module: String) -> String {
        module == appName ? appName : "\(appName) · \(module)"
    }

    /// Whether the line is a SwiftLint disable or enable directive, which stays above the header.
    static func isLeadingSwiftLintDirective(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.hasPrefix("// swiftlint:disable") || trimmed.hasPrefix("// swiftlint:enable")
    }

    /// `contents` with the module-aware header for the file at `relativePath`.
    public func formattedContents(relativePath: String, contents originalContents: String) -> String {
        let contents = originalContents.replacingOccurrences(of: "\r\n", with: "\n")
        let fileName = relativePath.split(separator: "/").last.map(String.init) ?? relativePath
        var lines = contents.components(separatedBy: "\n")
        if contents.hasSuffix("\n") {
            lines.removeLast()
        }

        let prefix = leadingPrefix(in: lines)
        var remainingLines = Array(lines.dropFirst(stackedXcodeHeadersEnd(in: lines, start: prefix.bodyStart)))
        while remainingLines.first?.isEmpty == true {
            remainingLines.removeFirst()
        }

        let module = Self.moduleName(relativePath: relativePath,
                                     appName: appName,
                                     modulesDirectory: modulesDirectory,
                                     manifests: manifests,
                                     package: package,
                                     nestedPackages: nestedPackages)
        let headerLines = [
            "//",
            "//  \(fileName)",
            "//  \(Self.appAndModule(appName: appName, module: module))",
            "//",
            copyright.line(year: headerYear(in: contents)),
            copyright.licenceLine(for: licence),
            "//"
        ]

        var outputLines = prefix.lines
        if !outputLines.isEmpty {
            outputLines.append("")
        }
        outputLines += headerLines
        outputLines.append("")
        outputLines += remainingLines
        return outputLines.joined(separator: "\n") + "\n"
    }

    func leadingPrefix(in lines: [String]) -> CodeStyleHeaderPrefix {
        var prefix: [String] = []
        var searchStart = 0

        if lines.first?.hasPrefix("#!") == true {
            prefix.append(lines[0])
            searchStart = 1
            while searchStart < lines.count, lines[searchStart].isEmpty {
                searchStart += 1
            }
        }

        while searchStart < lines.count, Self.isLeadingSwiftLintDirective(lines[searchStart]) {
            prefix.append(lines[searchStart])
            searchStart += 1
            while searchStart < lines.count, lines[searchStart].isEmpty {
                searchStart += 1
            }
        }

        return CodeStyleHeaderPrefix(lines: prefix, bodyStart: searchStart)
    }

    func stackedXcodeHeadersEnd(in lines: [String], start: Int) -> Int {
        var headerStart = start
        var bodyStart = start
        while let headerEnd = xcodeHeaderEnd(in: lines, start: headerStart) {
            bodyStart = headerEnd
            headerStart = headerEnd
            while headerStart < lines.count, lines[headerStart].isEmpty {
                headerStart += 1
            }
        }
        return bodyStart
    }

    func xcodeHeaderEnd(in lines: [String], start: Int) -> Int? {
        guard start + 3 < lines.count else {
            return nil
        }
        let headerPrefix = lines[start ..< start + 4].map { $0.trimmingCharacters(in: .whitespaces) }
        guard headerPrefix[0] == "//",
              headerPrefix[1].hasPrefix("//  "),
              headerPrefix[1].hasSuffix(".swift"),
              headerPrefix[2].hasPrefix("//  "),
              headerPrefix[3] == "//" else {
            return nil
        }

        let metadataStart = start + 4
        guard metadataStart < lines.count else {
            return metadataStart
        }
        let metadataLine = lines[metadataStart].trimmingCharacters(in: .whitespaces)
        guard metadataLine.hasPrefix("//  Created by ") || metadataLine.hasPrefix("//  Copyright ") else {
            return metadataStart
        }
        let metadataEnd = metadataStart + 1
        if metadataEnd < lines.count, lines[metadataEnd].trimmingCharacters(in: .whitespaces) == "//" {
            return metadataEnd + 1
        }
        if metadataLine.hasPrefix("//  Copyright "), let licenceEnd = licenceLineEnd(in: lines, start: metadataEnd) {
            return licenceEnd
        }
        return metadataEnd
    }

    /// The end of the current header's licence line and closing `//` when they start at `start`: a
    /// non-blank comment line directly followed by `//`. Only a line under the copyright line counts, so
    /// an Xcode `Created by` header, whose line under it is not a licence, reads as before.
    func licenceLineEnd(in lines: [String], start: Int) -> Int? {
        guard start + 1 < lines.count,
              lines[start].trimmingCharacters(in: .whitespaces).hasPrefix("//  "),
              lines[start + 1].trimmingCharacters(in: .whitespaces) == "//" else {
            return nil
        }
        return start + 2
    }
}
