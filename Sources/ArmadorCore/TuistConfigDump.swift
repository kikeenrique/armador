//
//  TuistConfigDump.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A `Tuist.swift` as `tuist dump config --path <dir>` prints it: only the Xcode versions the app pins.
public struct TuistConfigDump: Decodable, Equatable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case project, compatibleXcodeVersions
    }

    /// The pinned Xcode versions in one line (`exact 26.0`, `list 26.0, 26.1`); nil when every Xcode
    /// is compatible (`all`) or the field is absent.
    public let compatibleXcodeVersions: String?

    public init(compatibleXcodeVersions: String? = nil) {
        self.compatibleXcodeVersions = compatibleXcodeVersions
    }

    public init(from decoder: any Decoder) throws {
        // Tuist 4 nests the field under `project.tuist`; earlier configurations kept it at the top.
        let container = try decoder.container(keyedBy: CodingKeys.self)
        var value = try container.decodeIfPresent(TuistJSONValue.self, forKey: .compatibleXcodeVersions)
        if value == nil,
           container.contains(.project),
           case let .object(project) = try container.decode(TuistJSONValue.self, forKey: .project),
           case let .object(tuist)? = project["tuist"] {
            value = tuist["compatibleXcodeVersions"]
        }
        let summary = value?.summary ?? ""
        compatibleXcodeVersions = summary.isEmpty || summary == "all" ? nil : summary
    }
}
