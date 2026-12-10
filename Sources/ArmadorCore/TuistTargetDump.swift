//
//  TuistTargetDump.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// One target of a `tuist dump project` document: only the fields armador reads. Every other key, and
/// every key a later Tuist adds, is ignored.
public struct TuistTargetDump: Decodable, Equatable, Sendable {
    public let name: String
    /// Tuist's product name: `app`, `framework`, `unit_tests`, `ui_tests`, `app_extension`, …
    public let product: String
    public let bundleId: String?
    /// Tuist destination names: `iPhone`, `iPad`, `mac`, `appleVision`, `appleWatch`, …
    public let destinations: [String]
    /// The minimum OS per platform, keyed as Tuist prints it (`iOS`, `macOS`, `visionOS`, `watchOS`).
    public let deploymentTargets: [String: String]
    /// The source globs, as written in the manifest.
    public let sourceGlobs: [TuistPathDump]
    /// The buildable folders, as written in the manifest.
    public let buildableFolders: [TuistPathDump]
    /// The names of the targets of the same project this one depends on.
    public let targetDependencies: [String]

    public init(name: String,
                product: String,
                bundleId: String? = nil,
                destinations: [String] = [],
                deploymentTargets: [String: String] = [:],
                sourceGlobs: [TuistPathDump] = [],
                buildableFolders: [TuistPathDump] = [],
                targetDependencies: [String] = []) {
        self.name = name
        self.product = product
        self.bundleId = bundleId
        self.destinations = destinations
        self.deploymentTargets = deploymentTargets
        self.sourceGlobs = sourceGlobs
        self.buildableFolders = buildableFolders
        self.targetDependencies = targetDependencies
    }

    private enum CodingKeys: String, CodingKey {
        case name, product, bundleId, destinations, deploymentTargets, sources, buildableFolders, dependencies
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        product = try container.decode(String.self, forKey: .product)
        bundleId = try container.decodeIfPresent(String.self, forKey: .bundleId)
        destinations = try container.decodeIfPresent([String].self, forKey: .destinations) ?? []
        let targets = try container.decodeIfPresent([String: TuistJSONValue].self, forKey: .deploymentTargets) ?? [:]
        deploymentTargets = targets.compactMapValues(\.singleString)
        let sources = try container.decodeIfPresent(TuistJSONValue.self, forKey: .sources) ?? .null
        sourceGlobs = Self.paths(in: sources, under: "glob")
        let folders = try container.decodeIfPresent(TuistJSONValue.self, forKey: .buildableFolders) ?? .null
        buildableFolders = Self.paths(in: folders, under: nil)
        let dependencies = try container.decodeIfPresent([TuistJSONValue].self, forKey: .dependencies) ?? []
        targetDependencies = dependencies.compactMap(Self.targetDependency)
    }

    /// The folders that hold the target's sources, repository-relative: each glob cut before its first
    /// wildcard component (`Sources/**` → `Sources`), then each buildable folder; each once, in order.
    public func sourceFolders(manifestDirectory: String, tuistRootDirectory: String) -> [String] {
        let globFolders = sourceGlobs.map { glob in
            let parts = glob.pathString.split(separator: "/", omittingEmptySubsequences: false)
            var fixed = Array(parts.prefix { !$0.contains("*") && !$0.contains("{") && !$0.contains("?") })
            // A glob naming one file (`Sources/App.swift`) gives that file's folder, not the file.
            if fixed.count == parts.count, fixed.last?.contains(".") == true {
                fixed.removeLast()
            }
            return TuistPathDump(pathString: fixed.joined(separator: "/"), type: glob.type)
        }
        var seen: Set<String> = []
        return (globFolders + buildableFolders)
            .compactMap {
                $0.repositoryRelative(manifestDirectory: manifestDirectory, tuistRootDirectory: tuistRootDirectory)
            }
            .filter { seen.insert($0).inserted }
    }

    /// Every `{"pathString": …}` object inside `value`; with `key`, only those held under that key, so a
    /// glob's `excluding` list is not read as a source folder.
    private static func paths(in value: TuistJSONValue, under key: String?) -> [TuistPathDump] {
        switch value {
        case let .array(values):
            return values.flatMap { paths(in: $0, under: key) }
        case let .object(fields):
            if key == nil, case let .string(path)? = fields["pathString"] {
                return [TuistPathDump(pathString: path, type: fields["type"]?.singleString)]
            }
            if let key, let inner = fields[key] {
                return paths(in: inner, under: nil)
            }
            return fields.keys.sorted()
                .filter { $0 != "excluding" && $0 != "exceptions" }
                .flatMap { paths(in: fields[$0] ?? .null, under: key) }
        default:
            return []
        }
    }

    /// The target name of a `{"target": {"name": …}}` dependency; nil for any other kind.
    private static func targetDependency(_ value: TuistJSONValue) -> String? {
        guard case let .object(fields) = value,
              case let .object(target)? = fields["target"],
              case let .string(name)? = target["name"] else {
            return nil
        }
        return name
    }
}
