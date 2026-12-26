# ADR-0007: armador has no Xcode fallback — it runs the branch's pin or nothing

> Imported from the app repository armador was extracted from; "ExampleApp" stands for that app.
> Later changes are recorded in this repository's own documents.

**Status:** Accepted
**Date:** 2026-10-24

## Context

A developer Mac and every CI runner carry several Xcodes: the pinned one that rendered the snapshot corpus,
and a newer one being evaluated. Snapshot references are toolchain-bound, so the Xcode a lane runs on must
be the one the branch names, and the lane's log must say which one ran.

The same Xcode sits at a different path on every machine (Xcodes.app's `/Applications/Xcode/`, the
GitHub runner's and Codemagic's own layouts), so the version is the portable fact and the path is not.
Apple ships no command that finds an Xcode by version: `xcode-select -p` and `xcrun` report only the
selected one, and `xcode-select` is a single global shared by every checkout, agent session and workflow
on the host.

## Decision

**armador chooses no Xcode. It requires `DEVELOPER_DIR`, derived from the one pin, and refuses to spawn
any toolchain child without it.**

- **One pin.** `mise.toml` `[env] XCODE_VERSION`, beside `SIM_OS_VERSION`, is the only place the version is
  written. `armador xcode-pin`, run by `mise install`'s `postinstall` hook, resolves it with the
  `xcode-locate` directory walk (`XcodeInstallations`: the version matched in full, aliases resolved, zero
  matches and two real bundles both errors) and writes `DEVELOPER_DIR=<path>` into the untracked
  `.env.local` (`EnvLocalPin`), which every `mise run` loads.
- **Required, never defaulted.** `DeveloperDirectory.required(environment:)` treats unset and empty alike as
  `DeveloperDirectoryError.notSet`, and a path without `usr/bin/xcodebuild` as not a toolchain.
  `ToolchainEnvironment.resolve()` is the preamble of every command that spawns a toolchain child: it prints
  `▶ xcode: Xcode <version> (XCODE_VERSION pin) — <path>` and hands the value to each child explicitly as
  well as by inheritance. `xcode-pin` and `xcode-locate` are the only commands that do not read it first,
  because it is what they produce.
- **A tripwire, not a lookup.** `armador machine`, the first step of every CI lane, checks the pin against
  `xcodebuild -version` under `DEVELOPER_DIR`, the pinned iOS and visionOS runtimes, and Codemagic's own
  `xcode:` selection (`ToolchainPinCheck`), and exits 5 naming both values on any drift. `MachineShape`
  reports the `DEVELOPER_DIR` it ran with, or omits it when unset.

## Alternatives weighed

- **Fall back to `xcode-select -p`.** Rejected: it is a machine-wide global, so on a host with two Xcodes a
  lane cannot say which one it got, two branches cannot pin different ones, and changing it for one session
  changes it for every other. An early `AppRunFlow` resolved the Simulator GUI this way; its failure was an
  instance of that class.
- **A per-command `--developer-dir` option.** Rejected: it is per invocation, so the same lane could run two
  ways, a task shim could forget to forward it, and the version would live at every call site. The property
  wanted is *determined*, not merely explicit.

## Consequences

- A fresh checkout or CI VM cannot run a toolchain command before `mise install`; the error names it.
- A bump is one edit (`XCODE_VERSION` and `SIM_OS_VERSION`), Codemagic's `xcode:` keys mirrored, the Xcode
  installed, and `mise install`; a missed step fails at the next lane's first step.
- A second Xcode of the same version installed after the pin was written is not noticed until the next
  `mise install`: ambiguity is refused when the pin is generated, not when it is read.
- Guards: `DeveloperDirectoryTests`, `EnvLocalPinTests`, `XcodeInstallationsTests`,
  `ToolchainPinCheckTests` and `MachineShapeTests`.

## References

- [`../specs/build-and-commands.md`](../specs/build-and-commands.md) § The Xcode pin: `xcode-pin` and
  `xcode-locate`.
- [`../specs/testing-strategy.md`](../specs/testing-strategy.md) § Pin CI Xcode (*THE BRANCH PINS THE*
  *XCODE*, *The tripwire*).
- The app's Swift tooling migration log, 2026-09-19 — the two rejected shapes.
- [ADR-0003](0003-mise-swift-tooling-migration.md) — armador as the tooling chokepoint.
- `Projects/tools/Armador/Sources/ArmadorCore/DeveloperDirectory.swift`, `ToolchainPinCheck.swift`,
  `MachineShape.swift`; `Projects/tools/Armador/Sources/armador/ToolchainEnvironment.swift`,
  `XcodePinCommand.swift`, `MachineCommand.swift`.

## Superseded in part

`machine` now checks the runtime of every simulator platform of the app, watchOS and tvOS against pins of
their own, and not only iOS and visionOS
([`../specs/testing-strategy.md`](../specs/testing-strategy.md) § Pin CI Xcode).
