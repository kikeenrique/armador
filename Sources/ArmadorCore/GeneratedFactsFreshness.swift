//
//  GeneratedFactsFreshness.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How `build/armador.json` compares with the inputs it was gathered from
/// (``GeneratedFactsStamp/freshness(against:)``).
public enum GeneratedFactsFreshness: Equatable, Sendable {
    /// Every input is as it was.
    case current
    /// Only the mise side (`mise.toml`, the task files) changed: the command goes on with the facts as
    /// gathered and prints a note, because most such edits (a comment, a tool version) change no fact.
    case miseChanged
    /// A Tuist input changed, or was added or removed: the schemes and targets may be other ones, so
    /// the command stops.
    case stale
}
