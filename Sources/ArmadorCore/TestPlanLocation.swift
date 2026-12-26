//
//  TestPlanLocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Where each test plan sits, from the generated schemes that name it rather than from a folder
/// convention, and which project each plan target's container names. Pure: the gathered facts come in.
///
/// A scheme records a plan as `<TestPlanReference reference = "container:path/Name.xctestplan">`.
/// Xcode resolves `container:` against the folder holding the scheme's container: the `.xcworkspace`'s
/// folder for a scheme under `<Workspace>.xcworkspace/xcshareddata/xcschemes/`, the `.xcodeproj`'s
/// folder for one under `<Project>.xcodeproj/xcshareddata/xcschemes/`. `generate` stores the reference
/// so resolved, repository-relative (``GatheredScheme/init(name:file:containerDirectory:)``), in
/// ``GatheredScheme/testPlans``; this type reads it back. A plan no scheme names is looked for in the
/// Tuist folder (``TuistManifestPaths/testPlan(_:)``), where the plans sat by convention before.
public enum TestPlanLocation {
    /// The file name suffix of a test plan.
    public static let fileExtension = ".xctestplan"

    /// The plan name of the repository-relative `path` (`Apps/Logic.xctestplan` → `Logic`); nil when it
    /// is no test plan.
    public static func name(of path: String) -> String? {
        guard let file = path.split(separator: "/").last, file.hasSuffix(fileExtension) else {
            return nil
        }
        return String(file.dropLast(fileExtension.count))
    }

    /// Each plan the generated schemes name, by plan name, repository-relative: the workspace's schemes
    /// first, then each project's in project order; the first scheme to name a plan places it.
    public static func paths(facts: GatheredFacts) -> [String: String] {
        let schemes = facts.workspaceSchemes + facts.projects.flatMap(\.schemes)
        var located: [String: String] = [:]
        for path in schemes.flatMap(\.testPlans) {
            if let name = name(of: path), located[name] == nil {
                located[name] = path
            }
        }
        return located
    }

    /// The plan `name`: where a scheme places it in `located`, else in the Tuist folder of `paths`.
    public static func path(of name: String, located: [String: String], paths: TuistManifestPaths) -> String {
        located[name] ?? paths.testPlan(name)
    }

    /// The repository-relative path of every plan ``TestPlanCheck/planNames`` does not name: the ones a
    /// generated scheme places in `located`, then the ones only `folderFiles`, the file names in the Tuist
    /// folder `tuistDirectory`, holds.
    public static func unknownPlans(located: [String: String], folderFiles: [String], tuistDirectory: String) -> [String] {
        var paths = located
        for file in folderFiles {
            if let name = name(of: file), paths[name] == nil {
                paths[name] = TuistManifestPaths.path(file, in: tuistDirectory)
            }
        }
        return paths.filter { !TestPlanCheck.planNames.contains($0.key) }.map(\.value).sorted()
    }

    /// Each gathered project's `.xcodeproj`, repository-relative, with the names of its targets.
    public static func containers(facts: GatheredFacts) -> [String: Set<String>] {
        var containers: [String: Set<String>] = [:]
        for project in facts.projects {
            let container = TuistManifestPaths.path(project.name + ".xcodeproj", in: project.path)
            containers[container, default: []].formUnion(project.targets.map(\.name))
        }
        return containers
    }

    /// A plan target's `containerPath` (`container:Example/Example.xcodeproj`) resolved against the
    /// folder of the plan at `planPath`, repository-relative; nil when it is empty or leaves the
    /// repository. Xcode's editor reads the reference from the plan's own folder, and Tuist from the
    /// folder of the manifest that lists the plan; a plan kept beside that manifest reads the same to both.
    public static func resolvedContainer(_ containerPath: String, planPath: String) -> String? {
        let prefix = "container:"
        let relative = containerPath.hasPrefix(prefix) ? String(containerPath.dropFirst(prefix.count)) : containerPath
        guard !relative.isEmpty else {
            return nil
        }
        let folder = planPath.split(separator: "/").dropLast().joined(separator: "/")
        return TuistPathDump.normalised(folder.isEmpty ? relative : folder + "/" + relative)
    }
}
