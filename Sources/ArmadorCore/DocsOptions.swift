//
//  DocsOptions.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador docs`' arguments, read by hand as the shell task read them: `--articles-only`, `--clean`
//  and `--check` anywhere, in any order; any other argument starting with `--` is ignored; any other
//  argument names the module `--check` judges, the last one winning (an empty one clears it). The
//  module is read without `--check` too, and then unused.
//

/// What one `armador docs` run does.
public struct DocsOptions: Equatable, Sendable {
    /// `--articles-only`: convert each catalog with `docc convert`, without xcodebuild.
    public var articlesOnly: Bool
    /// `--clean`: delete the merged archive, the static site and the full build's DerivedData first.
    public var clean: Bool
    /// `--check`: judge the catalogs with warnings as errors instead of building the merged archive.
    public var check: Bool
    /// The one module `--check` judges; `nil` judges every catalog.
    public var moduleFilter: String?

    public init(articlesOnly: Bool = false, clean: Bool = false, check: Bool = false, moduleFilter: String? = nil) {
        self.articlesOnly = articlesOnly
        self.clean = clean
        self.check = check
        self.moduleFilter = moduleFilter
    }

    /// The options `arguments` select. Nothing is refused: an unknown `--` flag is ignored, as in the
    /// shell task.
    public static func parse(_ arguments: [String]) -> DocsOptions {
        var options = DocsOptions()
        for argument in arguments {
            switch argument {
            case "--articles-only":
                options.articlesOnly = true
            case "--clean":
                options.clean = true
            case "--check":
                options.check = true
            case _ where argument.hasPrefix("--"):
                continue
            default:
                options.moduleFilter = argument.isEmpty ? nil : argument
            }
        }
        return options
    }
}
