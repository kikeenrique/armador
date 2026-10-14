//
//  XcodebuildRoute+Build.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador build|run|shot --xcodebuild via-tuist|direct`: the whole build launch — program, argv, xcsift
//  mode and producer environment — for one ``BuildInvocation``. `armador build` and the build inside
//  `armador run` / `armador shot` (`AppRunFlow`) both take their launch from here, so the three cannot drift.
//
//  The two routes differ in exactly three ways, each because of what the other side reads:
//  - **argv:** `tuist xcodebuild build …` or `xcodebuild build …`, the same xcodebuild arguments either
//    way (``BuildInvocation/xcodebuildArguments``). Both pin `-workspace`, and armador passes no
//    `-derivedDataPath`, so both build into the workspace's one DerivedData folder (the `-showBuildSettings`
//    lookup in `AppLocator` follows either; `specs/build-and-commands.md` § *The xcodebuild route*).
//  - **xcsift mode:** Tuist formats every line through its embedded xcbeautify, so its output is read with
//    `--xcbeautify` (``BuildInvocation/xcsiftArguments``); direct xcodebuild output is raw, and is read
//    without it (``BuildInvocation/rawXcsiftArguments``) — TC-82's rule, the test path's shape.
//  - **producer environment:** `GITHUB_ACTIONS` is removed only for Tuist, whose formatter switches to a
//    GitHub renderer on it (TC-103). xcodebuild has no renderer for the variable to switch, so it gets the
//    environment unchanged, as `armador test`'s direct xcodebuild does.
//

extension XcodebuildRoute {
    /// What `armador build`, `armador run` and `armador shot` get when `--xcodebuild` is not typed:
    /// `via-tuist` (`tuist xcodebuild build`), unchanged from before the option existed.
    public static let buildDefault: XcodebuildRoute = .viaTuist

    /// The launch that builds `invocation` through this route, with `environment` as the environment the
    /// build would otherwise inherit (this process's).
    public func buildLaunch(for invocation: BuildInvocation, environment: [String: String]) -> BuildLaunch {
        switch self {
        case .viaTuist:
            BuildLaunch(program: program,
                        arguments: invocation.tuistArguments,
                        xcsiftArguments: BuildInvocation.xcsiftArguments,
                        producerEnvironment: BuildInvocation.producerEnvironment(from: environment))
        case .direct:
            BuildLaunch(program: program,
                        arguments: invocation.xcodebuildArguments,
                        xcsiftArguments: BuildInvocation.rawXcsiftArguments,
                        producerEnvironment: environment)
        }
    }
}
