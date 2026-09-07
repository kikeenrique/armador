//
//  DrainedData.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation

/// Box for the reader thread's result (a plain `var` captured by a Thread trips Sendable checking).
///
/// Widened from `private` to `internal` when it moved out of `RemoteTags.swift`
/// (one entity per file); it stays module-internal.
final class DrainedData: @unchecked Sendable {
    var data = Data()
}
