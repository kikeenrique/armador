//
//  TuistProjectDump.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// A `Project.swift` as `tuist dump project --path <dir>` prints it: only the fields armador reads.
/// Every other key, and every key a later Tuist adds, is ignored.
public struct TuistProjectDump: Decodable, Equatable, Sendable {
    public let name: String
    public let organizationName: String?
    /// The file header template when the manifest sets one as text.
    public let fileHeaderTemplate: String?
    /// The file header template's file when the manifest points at one.
    public let fileHeaderTemplateFile: TuistPathDump?
    public let schemes: [TuistSchemeDump]
    public let targets: [TuistTargetDump]

    public init(name: String,
                organizationName: String? = nil,
                fileHeaderTemplate: String? = nil,
                fileHeaderTemplateFile: TuistPathDump? = nil,
                schemes: [TuistSchemeDump] = [],
                targets: [TuistTargetDump] = []) {
        self.name = name
        self.organizationName = organizationName
        self.fileHeaderTemplate = fileHeaderTemplate
        self.fileHeaderTemplateFile = fileHeaderTemplateFile
        self.schemes = schemes
        self.targets = targets
    }

    private enum CodingKeys: String, CodingKey {
        case name, organizationName, fileHeaderTemplate, schemes, targets
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        organizationName = try container.decodeIfPresent(String.self, forKey: .organizationName)
        schemes = try container.decodeIfPresent([TuistSchemeDump].self, forKey: .schemes) ?? []
        targets = try container.decodeIfPresent([TuistTargetDump].self, forKey: .targets) ?? []
        // `FileHeaderTemplate` is an enum: `{"string": {"_0": "…"}}` or `{"file": {"_0": {"pathString": …}}}`.
        let template = try container.decodeIfPresent(TuistJSONValue.self, forKey: .fileHeaderTemplate) ?? .null
        if case let .object(fields) = template, let text = fields["string"]?.singleString {
            fileHeaderTemplate = text
            fileHeaderTemplateFile = nil
        } else if case let .object(fields) = template, let file = fields["file"] {
            fileHeaderTemplate = nil
            fileHeaderTemplateFile = Self.path(in: file)
        } else {
            fileHeaderTemplate = template.singleString
            fileHeaderTemplateFile = nil
        }
    }

    private static func path(in value: TuistJSONValue) -> TuistPathDump? {
        guard case let .object(fields) = value else {
            return nil
        }
        if case let .string(path)? = fields["pathString"] {
            return TuistPathDump(pathString: path, type: fields["type"]?.singleString)
        }
        return fields["_0"].flatMap(path(in:))
    }
}
