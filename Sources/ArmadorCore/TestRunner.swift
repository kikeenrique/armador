//
//  TestRunner.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Which program `armador test` launches for its run, as an `armador test --runner <runner>` value: a plain
//  `xcodebuild <action> …` (the default, and what every lane ran before the option existed) or
//  `tuist xcodebuild <action> …`, which runs the same xcodebuild line and then uploads the result bundle
//  for Tuist's test insights.
//
//  Either way ``TestInvocation/xcodebuildArguments`` stays the single source of every xcodebuild flag;
//  the Tuist runner only wraps it (``TestInvocation/tuistArguments``). The tee'd raw log, the result
//  bundle, the xcsift passes, the run summary and the verdict are the same for both.
//
//  The value is an option, never an environment variable (§ *Tuning flags, not environment variables*):
//  `--help` lists it and its default, and the `▶ runner:` banner line repeats it.
//

/// The program an `armador test` run launches — the two values `--runner` accepts, verbatim.
///
/// A value that is not one of the raw values is refused by ArgumentParser before the run starts, through
/// `init(rawValue:)` (`TestRunner+ExpressibleByArgument.swift` in the `armador` target).
public enum TestRunner: String, Sendable, CaseIterable {
    /// `xcodebuild <action> …` — the default. Behaviour without `--runner` is this, unchanged.
    case xcodebuild
    /// `tuist xcodebuild <action> --verbose [--skip-quarantine] …` — the same xcodebuild line, run by
    /// Tuist so it uploads the run for its test insights (needs a Tuist login, or a token that may
    /// create runs — `specs/build-and-commands.md` § *The test runner*).
    case tuist

    /// What a run gets when `--runner` is not typed.
    public static let defaultRunner: TestRunner = .xcodebuild

    /// The program this runner launches.
    public var program: String {
        rawValue
    }

    /// Whether the run's raw log is passed through ``PresignedURLRedaction`` after the run. Only the
    /// Tuist runner prints presigned storage URLs (its `--verbose` HTTP debug lines); a plain xcodebuild
    /// log is left byte-for-byte as xcodebuild wrote it.
    public var redactsRawLog: Bool {
        self == .tuist
    }

    /// The pre-run `▶ runner:` line, e.g. `tuist xcodebuild (--runner tuist)`.
    public var summary: String {
        switch self {
        case .xcodebuild:
            "xcodebuild"
        case .tuist:
            "tuist xcodebuild (--runner tuist; uploads the run for Tuist's test insights)"
        }
    }

    /// The program and argv this runner launches for `invocation`: xcodebuild's own arguments, or
    /// those wrapped for `tuist xcodebuild`.
    public func command(for invocation: TestInvocation) -> (program: String, arguments: [String]) {
        switch self {
        case .xcodebuild:
            (program, invocation.xcodebuildArguments)
        case .tuist:
            (program, invocation.tuistArguments)
        }
    }
}
