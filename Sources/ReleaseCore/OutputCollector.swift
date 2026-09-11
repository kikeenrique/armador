//
//  OutputCollector.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// A lock-guarded byte buffer the background readability handler appends to while the main thread waits.
///
/// Widened from `private` to `internal` when it moved out of `Shell.swift`
/// (one entity per file); it stays module-internal.
final class OutputCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var buffer = Data()

    var data: Data {
        lock.lock()
        defer { lock.unlock() }
        return buffer
    }

    func append(_ data: Data) {
        lock.lock()
        defer { lock.unlock() }
        buffer.append(data)
    }
}
