//
//  BuildLaunch.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One build launch, fully composed: `<program> <arguments> 2>&1 | xcsift <xcsiftArguments>`, the producer
//  running with `producerEnvironment`. Built by ``XcodebuildRoute/buildLaunch(for:environment:)`` and run
//  by `BuildLaunch+Run.swift` in the `armador` target; a plain value, so the composition is unit-testable.
//

/// The program, argv, xcsift flags and producer environment of one `armador build|run|shot` build.
public struct BuildLaunch: Sendable, Equatable {
    /// `tuist` or `xcodebuild` — the `--xcodebuild` route's program.
    public let program: String
    /// The producer's argv.
    public let arguments: [String]
    /// The flags of the `xcsift` that reads the producer's combined output.
    public let xcsiftArguments: [String]
    /// The producer's WHOLE environment (`Shell.pipe` replaces the inherited one with it).
    public let producerEnvironment: [String: String]

    public init(program: String, arguments: [String], xcsiftArguments: [String], producerEnvironment: [String: String]) {
        self.program = program
        self.arguments = arguments
        self.xcsiftArguments = xcsiftArguments
        self.producerEnvironment = producerEnvironment
    }
}
