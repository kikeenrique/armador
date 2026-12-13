//
//  MiseTaskList.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The app's mise tasks, from `mise tasks ls --json`: an array of objects of which only `name`, `file`,
/// `source` and `global` are read.
public struct MiseTaskList: Equatable, Sendable {
    /// One task.
    public struct Task: Decodable, Equatable, Sendable {
        public let name: String
        /// The task's own script, for a file task; nil for a task written inside a config file.
        public let file: String?
        /// The file that defines the task: the script, or the config file holding it.
        public let source: String?
        /// Whether the task comes from the developer's global mise configuration, not the app's.
        public let global: Bool

        public init(name: String, file: String? = nil, source: String? = nil, global: Bool = false) {
            self.name = name
            self.file = file
            self.source = source
            self.global = global
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: TaskCodingKeys.self)
            name = try container.decode(String.self, forKey: .name)
            file = try container.decodeIfPresent(String.self, forKey: .file)
            source = try container.decodeIfPresent(String.self, forKey: .source)
            global = try container.decodeIfPresent(Bool.self, forKey: .global) ?? false
        }
    }

    /// The keys of one ``Task`` in `mise tasks ls --json`.
    private enum TaskCodingKeys: String, CodingKey {
        case name, file, source, global
    }

    /// The app's tasks: global ones left out, since another developer's machine lacks them.
    public let tasks: [Task]

    /// The task names, sorted, each once.
    public var names: [String] {
        Array(Set(tasks.map(\.name))).sorted()
    }

    /// The files that define the tasks (scripts and config files), as absolute paths, sorted, each once.
    public var definingFiles: [String] {
        Array(Set(tasks.flatMap { [$0.file, $0.source].compactMap(\.self) })).sorted()
    }

    public init(tasks: [Task]) {
        self.tasks = tasks.filter { !$0.global }
    }

    /// The tasks `json` lists.
    public init(json: Data) throws {
        try self.init(tasks: JSONDecoder().decode([Task].self, from: json))
    }

    /// Whether the app defines a task named `name`.
    public func defines(_ name: String) -> Bool {
        tasks.contains { $0.name == name }
    }
}
