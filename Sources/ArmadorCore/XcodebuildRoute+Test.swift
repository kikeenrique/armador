//
//  XcodebuildRoute+Test.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test --xcodebuild direct|via-tuist`: the default launches exactly the xcodebuild line every
//  lane ran before the option existed; `via-tuist` wraps that same line (``TestInvocation/tuistArguments``)
//  and uploads the result bundle for Tuist's test insights. Either way ``TestInvocation/xcodebuildArguments``
//  stays the single source of every xcodebuild flag, and the tee'd raw log, the result bundle, the xcsift
//  passes, the run summary and the verdict are the same for both.
//

extension XcodebuildRoute {
    /// What an `armador test` run gets when `--xcodebuild` is not typed: `direct`, unchanged.
    public static let testDefault: XcodebuildRoute = .direct

    /// Whether the run's raw log is passed through ``PresignedURLRedaction`` after the run. Only the
    /// via-tuist route prints presigned storage URLs (Tuist's `--verbose` HTTP debug lines); a direct
    /// xcodebuild log is left byte-for-byte as xcodebuild wrote it.
    public var redactsRawLog: Bool {
        self == .viaTuist
    }

    /// `armador test`'s pre-run `▶ xcodebuild:` line, e.g. `via-tuist (tuist xcodebuild; …)`.
    public var testSummary: String {
        switch self {
        case .direct:
            "direct"
        case .viaTuist:
            "via-tuist (tuist xcodebuild; uploads the run for Tuist's test insights)"
        }
    }

    /// The program and argv this route launches for `invocation`: xcodebuild's own arguments, or those
    /// wrapped for `tuist xcodebuild`.
    public func command(for invocation: TestInvocation) -> (program: String, arguments: [String]) {
        switch self {
        case .direct:
            (program, invocation.xcodebuildArguments)
        case .viaTuist:
            (program, invocation.tuistArguments)
        }
    }
}
