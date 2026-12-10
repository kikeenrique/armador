//
//  TuistSchemeDump.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// One scheme a manifest declares, from `tuist dump project` or `tuist dump workspace`: only the fields
/// armador reads. Every other key is ignored.
public struct TuistSchemeDump: Decodable, Equatable, Sendable {
    public let name: String
    /// The targets of the build action, in order.
    public let buildTargets: [String]
    /// The targets of the test action, in order.
    public let testTargets: [String]
    /// The test plans of the test action, as written in the manifest.
    public let testPlans: [TuistPathDump]
    /// Whether the scheme has an archive action.
    public let archives: Bool

    public init(name: String,
                buildTargets: [String] = [],
                testTargets: [String] = [],
                testPlans: [TuistPathDump] = [],
                archives: Bool = false) {
        self.name = name
        self.buildTargets = buildTargets
        self.testTargets = testTargets
        self.testPlans = testPlans
        self.archives = archives
    }

    private enum CodingKeys: String, CodingKey {
        case name, buildAction, testAction, archiveAction
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        let build = try container.decodeIfPresent(TuistJSONValue.self, forKey: .buildAction) ?? .null
        buildTargets = Self.list(build, "targets").compactMap { Self.field($0, "targetName") }
        let test = try container.decodeIfPresent(TuistJSONValue.self, forKey: .testAction) ?? .null
        testTargets = Self.list(test, "targets").compactMap { entry in
            Self.object(entry, "target").flatMap { Self.field($0, "targetName") }
        }
        testPlans = Self.list(test, "testPlans").compactMap { plan in
            // A test plan's path is `{"path": {"_0": {"pathString": …}}}` in Tuist 4; a bare
            // `{"path": {"pathString": …}}` is read too.
            guard let path = Self.object(plan, "path") else {
                return nil
            }
            let inner = Self.object(path, "_0") ?? path
            return Self.field(inner, "pathString").map {
                TuistPathDump(pathString: $0, type: Self.field(inner, "type"))
            }
        }
        let archive = try container.decodeIfPresent(TuistJSONValue.self, forKey: .archiveAction) ?? .null
        archives = archive != .null
    }

    private static func object(_ value: TuistJSONValue, _ key: String) -> TuistJSONValue? {
        guard case let .object(fields) = value, let inner = fields[key], inner != .null else {
            return nil
        }
        return inner
    }

    private static func list(_ value: TuistJSONValue, _ key: String) -> [TuistJSONValue] {
        guard case let .array(values)? = object(value, key) else {
            return []
        }
        return values
    }

    private static func field(_ value: TuistJSONValue, _ key: String) -> String? {
        guard case let .string(text)? = object(value, key) else {
            return nil
        }
        return text
    }
}
