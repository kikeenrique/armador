//
//  XcodebuildRoute+Build.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador build|run|shot --xcodebuild via-tuist|direct`: the whole build launch — program, argv, xcsift
//  mode and output boundary — for one ``BuildInvocation``. `armador build` and the build inside
//  `armador run` / `armador shot` (`AppRunFlow`) both take their launch from here, so the three cannot drift.
//
//  Both routes feed xcsift RAW xcodebuild output with the same flags (``BuildInvocation/xcsiftArguments``,
//  no `--xcbeautify` — TC-82's rule), and both producers inherit armador's environment. They differ in two
//  ways, each because of what Tuist adds:
//  - **argv:** `tuist xcodebuild build --verbose …` or `xcodebuild build …`, the same xcodebuild arguments
//    either way (``BuildInvocation/xcodebuildArguments``). `--verbose` turns off Tuist's xcbeautify
//    formatter, which dropped actool's warning (TC-157) and switched to a GitHub renderer on
//    `GITHUB_ACTIONS` (TC-103). Both pin `-workspace`, and armador passes no `-derivedDataPath`, so both
//    build into the workspace's one DerivedData folder (`specs/build-and-commands.md` § *The xcodebuild
//    route*).
//  - **output boundary:** `--verbose` also prints Tuist's own lines after xcodebuild exits (HTTP traffic,
//    the commit message), so via-tuist bounds xcsift's input at xcodebuild's terminal marker
//    (``XcodebuildOutputBoundary``). Direct xcodebuild prints nothing after it, and runs unfiltered.
//

extension XcodebuildRoute {
    /// What `armador build`, `armador run` and `armador shot` get when `--xcodebuild` is not typed:
    /// `via-tuist` (`tuist xcodebuild build`, now with `--verbose`), the program it ran before the option
    /// existed.
    public static let buildDefault: XcodebuildRoute = .viaTuist

    /// The launch that builds `invocation` through this route.
    public func buildLaunch(for invocation: BuildInvocation) -> BuildLaunch {
        switch self {
        case .viaTuist:
            BuildLaunch(program: program,
                        arguments: invocation.tuistArguments,
                        xcsiftArguments: BuildInvocation.xcsiftArguments,
                        boundsOutputAtMarker: true)
        case .direct:
            BuildLaunch(program: program,
                        arguments: invocation.xcodebuildArguments,
                        xcsiftArguments: BuildInvocation.xcsiftArguments,
                        boundsOutputAtMarker: false)
        }
    }
}
