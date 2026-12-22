//
//  ShellPipeDelivery.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Whether one `Shell.pipe` delivered all its consumer was meant to read. Either side can be the one that
/// finds out: the write to the consumer, or the read of a producer whose output has nowhere to go.
actor ShellPipeDelivery {
    /// Whether some of the producer's output never reached the consumer.
    private(set) var wasCutShort = false

    /// Records that the consumer stopped reading before the end.
    func cutShort() {
        wasCutShort = true
    }
}
