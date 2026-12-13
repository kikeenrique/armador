//
//  ShellLineFilter+Replacement.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The default of ``ShellLineFilter/replacement(for:)``: no rewrite. A filter that only admits or refuses
//  lines (`XcodebuildOutputBoundary`) forwards every admitted line exactly as the producer wrote it.
//

extension ShellLineFilter {
    /// `nil` — the admitted line is forwarded byte for byte.
    public func replacement(for _: String) -> String? {
        nil
    }
}
