//
//  SimulatorPairDecision.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What ensuring a watch simulator's pairing with its companion phone takes, from the listed pairs.
///
/// A watch is paired with one phone. armador pairs a watch with none, keeps a pair it finds, and
/// refuses a watch paired with another phone: unpairing could break another checkout's or a person's
/// own pairing, so it is left to the owner.
public enum SimulatorPairDecision: Equatable, Sendable {
    /// The watch is already paired with the phone, under this pair identifier.
    case paired(pairUDID: String)
    /// The watch has no pair: `simctl pair <watch> <phone>` is needed.
    case pairNeeded
    /// The watch is paired with another phone.
    case foreignPair(SimulatorPair)

    /// Decide for the watch `watchUDID` and the phone `phoneUDID`, from `pairs`.
    public static func decide(watchUDID: String, phoneUDID: String, pairs: [SimulatorPair]) -> Self {
        guard let pair = pairs.first(where: { $0.watch.udid == watchUDID }) else {
            return .pairNeeded
        }
        return pair.phone.udid == phoneUDID ? .paired(pairUDID: pair.pairUDID) : .foreignPair(pair)
    }

    /// The stop line for a watch paired with another phone; nil for any other decision.
    public func refusal(watch: String, phone: String) -> String? {
        guard case let .foreignPair(pair) = self else {
            return nil
        }
        return """
        the watch simulator '\(watch)' is paired with '\(pair.phone.name)' (\(pair.phone.udid)), not with \
        '\(phone)', and armador never unpairs — unpair it with `xcrun simctl unpair \(pair.pairUDID)` \
        if that pairing is not needed
        """
    }
}
