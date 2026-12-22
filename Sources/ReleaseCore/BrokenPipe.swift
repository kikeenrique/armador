//
//  BrokenPipe.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  A signal's disposition belongs to the whole process, so `Shell` never changes it behind its caller's
//  back: the program that owns the process decides, once, at its start. armador's `main()` does, which
//  covers its own stdout and stderr as well as what `Shell` writes to a child.
//

import Foundation

/// What a write to a pipe nobody reads any more does to this process.
public enum BrokenPipe {
    /// Makes such a write fail with an error, instead of ending the process with SIGPIPE and no message.
    ///
    /// Call it once, before anything is written: ``Shell`` needs it to report a program that closes its
    /// input early. It holds for this process only: swift-subprocess gives every child the default
    /// dispositions back, so a child is still ended by SIGPIPE.
    public static func failsTheWrite() {
        signal(SIGPIPE, SIG_IGN)
    }
}
