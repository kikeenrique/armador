//
//  ArmadorTypeFiles.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// armador's source files grouped by type, split into each type's core and its facets, and the walk
/// the commands graph takes over them.
///
/// A facet is reached only once code already reached names one of its members, so the walk depends
/// on its starting point: `armador build` reaches `XcodebuildRoute+Build.swift`, `armador archive`
/// does not.
struct ArmadorTypeFiles {
    /// Every type that owns a file.
    let types: Set<String>
    /// The files that writing the type's name reaches.
    let core: [String: [ArmadorSourceFile]]
    /// The facets of each type, with the member names that reach them.
    let facets: [String: [(file: ArmadorSourceFile, members: Set<String>)]]

    /// Split `byOwner` — the package's files grouped by owning type.
    init(_ byOwner: [String: [ArmadorSourceFile]]) {
        types = Set(byOwner.keys)
        var core: [String: [ArmadorSourceFile]] = [:]
        var facets: [String: [(file: ArmadorSourceFile, members: Set<String>)]] = [:]
        for (owner, files) in byOwner {
            for file in files {
                let members = file.facetMembers
                if members.isEmpty {
                    core[owner, default: []].append(file)
                } else {
                    facets[owner, default: []].append((file, members))
                }
            }
        }
        self.core = core
        self.facets = facets
    }

    /// Everything reached from `start` by reading `entering` (its files that count): the types their code
    /// names and the files it reads. A named type in `through` is followed — its core is read, and its
    /// facets once a name read so far is one of their members; a named type in `open` (a flow) is not
    /// followed, but its facets are read on the same condition, so what a flow's facet launches is drawn
    /// from the code that uses it. Any other named type is reached and not read.
    func reach(from start: String,
               entering: [ArmadorSourceFile],
               through: Set<String>,
               open: Set<String> = []) -> (types: Set<String>, files: Set<String>) {
        var reached: Set<String> = [start]
        var read: Set<String> = []
        var names: Set<String> = []
        var candidates = facets[start] ?? []
        var pending = entering
        repeat {
            while let file = pending.popLast() {
                if read.insert(file.name).inserted {
                    names.formUnion(file.identifiers)
                }
            }
            for type in types.intersection(names).subtracting(reached) {
                reached.insert(type)
                if through.contains(type) {
                    pending += core[type] ?? []
                }
                if through.contains(type) || open.contains(type) {
                    candidates += facets[type] ?? []
                }
            }
            pending += candidates
                .filter { !read.contains($0.file.name) && !$0.members.isDisjoint(with: names) }
                .map(\.file)
        } while !pending.isEmpty
        return (reached, read)
    }
}
