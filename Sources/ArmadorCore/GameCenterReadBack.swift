//
//  GameCenterReadBack.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The comparison after the writes, made again until App Store Connect has processed the pictures.
public enum GameCenterReadBack {
    /// The seconds between two readings: each costs a request per entry, so they grow apart.
    static let firstPause = 10
    static let longestPause = 60

    /// The first comparison `compare` gives with no picture in processing, or the last one once `timeout`
    /// seconds were waited.
    ///
    /// - Parameters:
    ///   - timeout: The most seconds waited between readings, all together.
    ///   - sleep: Waits a number of seconds.
    ///   - say: Prints a line.
    ///   - compare: Reads App Store Connect and compares it.
    public static func settled(timeout: Int,
                               sleep: (Int) async throws -> Void,
                               say: (String) -> Void,
                               compare: () async throws -> GameCenterComparison) async throws -> GameCenterComparison {
        var waited = 0
        var pause = firstPause
        while true {
            let comparison = try await compare()
            let seconds = min(pause, timeout - waited)
            guard comparison.picturesInProcessing > 0, seconds > 0 else {
                return comparison
            }
            say("… App Store Connect is processing \(comparison.picturesInProcessing) picture(s): looking again in \(seconds) s "
                + "(\(waited) of \(timeout) s waited)")
            try await sleep(seconds)
            waited += seconds
            pause = min(pause * 2, longestPause)
        }
    }
}
