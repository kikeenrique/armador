//
//  ShellLineFilter.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  A line-by-line decision on what a consumer gets to read: `Shell.pipe(…lineFilter:)` passes each line of
//  the producer's output through one, and `Shell.run(…inputLineFilter:)` each line of its input file
//  (``ShellLineForwarding`` does the splitting). Generic on purpose — ReleaseCore knows no xcodebuild; the
//  one filter armador uses is `XcodebuildOutputBoundary` (ArmadorCore).
//

/// Decides, line by line and in order, which lines reach a consumer. A value type: each pipe or read starts
/// from its own copy, so a filter's state belongs to one stream only.
public protocol ShellLineFilter: Sendable {
    /// Whether `line` — its text without the line terminator — is passed on. Called once per line, in
    /// stream order, so a filter may change its answer for every later line.
    mutating func admits(_ line: String) -> Bool
}
