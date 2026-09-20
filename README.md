# Armador — the project-tooling playmaker

Standalone Swift package: the single entry point for project tooling
([ADR-0022](../../../documentation/decisions/0022-mise-swift-tooling-migration.md)) — the build, test,
run/screenshot, and visionOS-XCUITest families, plus the local-first TestFlight delivery pipeline
([ADR-0020](../../../documentation/decisions/0020-testflight-delivery-architecture.md)). The migration
is complete: `mise/lib/` is gone and every platform task shims this CLI. Decoupled from the Tuist app
graph, built with `swift build`. Invoked by thin `mise` task shims — you normally run the
`mise run …` tasks, not this binary directly.

*Armador* — Spanish for the playmaker ("repartidor de juego") who assembles the play, and the
shipowner who fits out a ship and sends it off. The package directs Apple's machinery
(`xcodebuild`/`altool`/`simctl`); it doesn't do the work itself.

## Layout

- **`ReleaseCore`** — pure, unit-tested release-domain logic: version computation (`ReleaseVersion` /
  `VersionComputer`), `ExportOptions.plist` templating, the `Codable` `ReleaseManifest`, SHA-256
  checksums, on-disk layout, and the `Process` runner (`Shell.run` / `Shell.pipe`). No ArgumentParser
  dependency.
- **`ArmadorCore`** — pure, unit-tested logic for the migrated task families: `BuildDestination` /
  `BuildInvocation` (build), `TestInvocation` / `WorkerCap` / `ReplayForwarding` /
  `TestResultsSummary` (test), `SimulatorList` / `AppLocator` (run/shot), `SimulatorHostResetPlan`
  (the sim-restart-core sequence).
  Reads the mise `[env]` single source of truth (DEST_* / SIM_* / *_BUNDLE_ID).
- **`armador`** — the `swift-argument-parser` executable: `build <platform> [scheme]`,
  `test <platform> [scheme] [--label L] [xcodebuild args…]`,
  `snapshot-record <Module> [--visionos|--macos]` (record missing refs on that slice — ADR-0019 T3.6:
  always the host-less `ExampleApp-Snapshot` scheme scoped by `-only-testing`), `run` / `shot` /
  `sim-erase` / `sim-prep` (boot the pinned sim **headless**, via `simctl` — armador opens no simulator
  GUI (2026-09-19) — and pre-grant privacy, the visionOS UITest precondition) / `sim-restart-core`
  (`simctl shutdown all` + a graceful CoreSimulatorService stop — the TC-34 drawable-starvation
  mitigation the device erase cannot do, never measured to help, and it quits no GUI; no platform
  argument, there is one world per host), and the delivery
  subcommands `version`, `archive`, `export`, `validate`, `retain`,
  `upload`, `status`, plus the `release-all` / `upload-all` orchestrators.

## Phases → subcommands → mise tasks

| Phase | Subcommand | mise task |
|---|---|---|
| — | `version` | (used by CI `ci_pre_xcodebuild.sh`) |
| 1a archive | `archive <platform>` | `archive <platform>` |
| 1b export | `export <platform> <type>` | `export <platform> <type>` |
| 1c validate | `validate <platform>` | `validate <platform>` |
| 2 retain | `retain <tag>` | `publish-release <tag>` |
| 3 upload | `upload <platform>` | `testflight <platform>` |
| — | `status` | `status [platform]` |

Every task takes the platform (`ios`/`macos`/`visionos`) as an argument — no unsuffixed iOS default —
so the mise tasks map 1:1 to the CLI subcommands.

## Test

```
swift test --package-path Projects/tools/Armador
```

`ReleaseCore` is fully unit-tested (Swift Testing). The `Process`-invoking subcommands drive
`tuist`/`xcodebuild`/`altool`/`gh` and are exercised by a real end-to-end release run — they need signing
credentials, so they aren't unit-tested here.

## Prerequisites for a real run

- Generated workspace (`tuist generate --no-open`).
- App Store Connect credentials — a Fastlane-shaped JSON (`key_id`, `issuer_id`) beside its `.p8`
  sibling in `~/.appstoreconnect/private_keys/`; the CLI passes the `.p8` to altool via
  `--p8-file-path`. Env vars (`ASC_KEY_ID`/`ASC_ISSUER_ID`) override for CI. See
  [the spec](../../../documentation/specs/testflight-delivery.md) § Authentication. Dry check:
  `xcrun altool --generate-jwt --apiKey <id> --apiIssuer <uuid> --p8-file-path <path>`.
- macOS App Store `.pkg` also needs a *Mac Installer Distribution* identity (in place — see the spec
  § macOS App Store specifics).
