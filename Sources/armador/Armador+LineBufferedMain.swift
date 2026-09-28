//
//  Armador+LineBufferedMain.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  armador's entry point: line-buffer stdout, then hand over to ArgumentParser's own `main(_:)`.
//
//  Off a terminal (every CI log, every `mise run` piped into a file) C stdio BLOCK-buffers stdout,
//  while every child's output and armador's `→`/`▶` lines go to stderr, which is unbuffered. A
//  `print` status line therefore reached the log late — after output that came after it — and a
//  process killed mid-hang lost it entirely: TC-114's red sim-prep log showed nothing past simctl's
//  EINVAL line, and the green one printed `✓ sim booted` after `bootstatus`'s output. Line buffering
//  makes each `print` reach the log when it is printed, for the whole CLI, with no per-call flush.
//
//  Darwin only: the lanes that read these logs run on macOS, and on glibc `stdout` is a mutable C
//  global that Swift 6 rejects as not concurrency-safe. The Linux measures lane keeps libc's default.
//
//  It also bootstraps swift-log once, before any command runs, so every status line — armador's own
//  and any library's — renders through `ArmadorLogHandler` (timestamp, level, the line's stream).
//

import ArgumentParser
import Foundation
import ReleaseCore

extension Armador {
    /// Replaces ArgumentParser's `main()` only to line-buffer stdout and bootstrap logging first;
    /// parsing, dispatch and error exits are ArgumentParser's `main(_:)` unchanged.
    static func main() async {
        #if canImport(Darwin)
            setvbuf(stdout, nil, _IOLBF, 0)
        #endif
        ArmadorLog.bootstrap()
        await main(nil)
    }
}
