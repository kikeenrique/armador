//
//  Shell.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The one place the CLI shells out to external tools (`tuist`/`xcodebuild`/`altool`/`gh`) — arguments
//  are passed as an array (no shell-string interpolation), so the "no inline xcodebuild, one source of
//  truth" rule holds while the orchestration stays Swift, not string munging (ADR-0002 facet e).
//
//  Every child runs through swiftlang's swift-subprocess, and the API is async:
//  `Shell+Run.swift` runs one command, `Shell+Pipe.swift` runs `first 2>&1 | second`, and
//  `Shell+Subprocess.swift` translates between this contract and swift-subprocess. The behaviour is
//  specified in documentation/specs/build-and-commands.md § armador's `Shell`.
//

/// Runs external programs for armador:
/// ``run(_:_:environment:echo:stream:mergeStandardError:input:inputLineFilter:timeout:)`` and
/// ``pipe(_:_:into:_:lineFilter:echo:)``. A failure is a ``CommandError``.
public enum Shell {
}
