//
//  ShellReadEvent.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// What finished first while the async `Shell.run` reads a child's output under a bound: the read
/// (with everything it captured), the deadline, or the deadline's timer being cancelled because the
/// read had already ended.
enum ShellReadEvent: Sendable {
    /// The output reached its end; carries every byte read before it.
    case ended(Data)
    /// The bound passed with the read still open.
    case deadline
    /// The deadline's timer was cancelled — the read ended first.
    case timerCancelled
}
