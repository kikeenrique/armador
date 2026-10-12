//
//  PipeReader.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Reads one pipe to its end on a thread of its own, keeping what it read and optionally copying each
/// chunk to this process's stderr as it arrives, and lets the caller wait until the end was reached.
///
/// The reading side owns end-of-file, so a capture is complete by construction: ``waitForEnd()``
/// returns only after the reader has seen EOF and appended every byte before it. `Shell` used to read
/// with a `readabilityHandler` that it set to `nil` after the child exited, then drained the pipe —
/// and a handler call already in flight could have taken the last bytes with `availableData` but not
/// yet appended them, so the drain found nothing and the capture came back empty (TC-153: an empty
/// `echo` capture on a CI push lane, about 1 run in 250 under a parallel test load on a developer Mac).
///
/// The reader blocks in `read(2)` until the write end is closed by every process holding it — the
/// same condition the old `readDataToEndOfFile()` drain waited for, so no caller waits longer than it
/// did. A child that is killed (the `timeout` path) closes its end as it dies.
///
/// `@unchecked Sendable`: every stored property is a `let`, and each is safe to use from two threads —
/// the collector is lock-guarded, the semaphore is a synchronisation primitive, and the file handle is
/// read only by the reader thread once it has started.
final class PipeReader: @unchecked Sendable {
    /// Everything read from the pipe, complete once ``waitForEnd()`` has returned.
    let collector = OutputCollector()

    private let handle: FileHandle
    private let echoesToStandardError: Bool
    private let reachedEnd = DispatchSemaphore(value: 0)

    /// Starts reading `handle` at once, so the pipe never fills and stalls the writer.
    /// - Parameters:
    ///   - handle: the read end of the pipe.
    ///   - echoesToStandardError: whether each chunk is also written to this process's stderr.
    init(_ handle: FileHandle, echoesToStandardError: Bool) {
        self.handle = handle
        self.echoesToStandardError = echoesToStandardError
        let thread = Thread { [self] in
            readToEnd()
        }
        thread.name = "armador.PipeReader"
        thread.start()
    }

    /// Blocks until the reader has seen the pipe's end and kept every byte before it.
    func waitForEnd() {
        reachedEnd.wait()
    }

    /// The reader thread's body — internal only so ``init(_:echoesToStandardError:)`` can start it.
    func readToEnd() {
        defer {
            reachedEnd.signal()
        }
        while true {
            // `nil` or empty is end-of-file; a read error ends the capture the same way, with what
            // was read so far kept.
            guard let data = try? handle.read(upToCount: 64 * 1024), !data.isEmpty else {
                return
            }
            collector.append(data)
            if echoesToStandardError {
                FileHandle.standardError.write(data)
            }
        }
    }
}
