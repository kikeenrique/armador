//
//  XcodebuildRoute+Archive.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador archive --xcodebuild via-tuist|direct` (and `armador release-all`, which forwards it): the
//  program and argv that archive one ``ArchiveInvocation``. The archive has no xcsift step — its output
//  streams as the launched program prints it — so the routes differ only in the program and its leading
//  `xcodebuild`: Tuist formats the output and reports the run; direct prints xcodebuild's raw output.
//  Both name the same workspace, so they archive from the same DerivedData folder.
//

extension XcodebuildRoute {
    /// What `armador archive` gets when `--xcodebuild` is not typed: `via-tuist`
    /// (`tuist xcodebuild archive`), unchanged from before the option existed.
    public static let archiveDefault: XcodebuildRoute = .viaTuist

    /// The program and argv this route launches for `invocation`.
    public func archiveCommand(for invocation: ArchiveInvocation) -> (program: String, arguments: [String]) {
        switch self {
        case .direct:
            (program, invocation.xcodebuildArguments)
        case .viaTuist:
            (program, invocation.tuistArguments)
        }
    }
}
