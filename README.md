# Armador — the project-tooling playmaker

Standalone Swift package: the single entry point for project tooling
([ADR-0022](../../../documentation/decisions/0022-mise-swift-tooling-migration.md)) — the build, test,
run/screenshot, visionOS-XCUITest, code-style, DocC and housekeeping families, plus the local-first
TestFlight delivery pipeline
([ADR-0020](../../../documentation/decisions/0020-testflight-delivery-architecture.md)). Every mise task
shims this CLI except four — `test-armador` and `armador-linux` (which build armador itself),
`deps-check` (one `tuist inspect` call) and `sample-index` (a separate package). Decoupled from the
Tuist app graph; you normally run the `mise run …` tasks, not this binary directly.

What every command does, and why:
[`specs/build-and-commands.md`](../../../documentation/specs/build-and-commands.md). Every subcommand
and flag: [`reference/commands.md`](../../../documentation/reference/commands.md). Decisions armador
carries out: the xcodebuild route
([ADR-0058](../../../documentation/decisions/0058-xcodebuild-route-direct-or-via-tuist.md)), test tuning in
options and plans ([ADR-0059](../../../documentation/decisions/0059-test-tuning-in-options-and-plans.md)),
no Xcode fallback ([ADR-0060](../../../documentation/decisions/0060-armador-has-no-xcode-fallback.md)) and
the CI microphone grant
([ADR-0061](../../../documentation/decisions/0061-sim-grant-microphone-writes-protected-tcc-database.md)).

*Armador* — Spanish for the playmaker ("repartidor de juego") who assembles the play, and the
shipowner who fits out a ship and sends it off. The package directs Apple's machinery
(`xcodebuild`/`altool`/`simctl`); it doesn't do the work itself.

## How it is built and invoked

`armador` is a **command on PATH**, built by `mise install`: `mise.toml`'s `[hooks] postinstall` runs
`swift build -c release` on this package and then `armador xcode-pin`, and `[env]`'s `_.path` puts
`Projects/tools/Armador/.build/release` on PATH, so every task shim calls `armador <cmd> "$@"`.
`mise install` is the bootstrap — in a fresh checkout, a task run before it fails with
`command not found: armador`. `.build/` is gitignored; the binary is never committed. Why a binary and
a hook: [`specs/build-and-commands.md`](../../../documentation/specs/build-and-commands.md) § *armador is
installed by `mise install`*; the pin: § *The Xcode pin: `xcode-pin` and `xcode-locate`*.

## Layout

- **`ReleaseCore`** — pure, unit-tested release-domain logic: version computation (`ReleaseVersion` /
  `VersionComputer`), `ExportOptions.plist` templating, the `Codable` `ReleaseManifest`, SHA-256
  checksums, on-disk layout; the async program runner (`Shell.run` / `Shell.pipe`, built on swiftlang's
  swift-subprocess — the spec § *armador's `Shell`*); and the log handler behind every status line (the
  spec § *armador output*). No ArgumentParser dependency.
- **`ArmadorCore`** — pure, unit-tested logic for every other command family: parsing, planning, argv
  composition and output formats, as value types. The spec names the types behind each command.
- **`armador`** — the `swift-argument-parser` executable: the subcommands, which read files, launch
  programs through `Shell` and print.

The package must compile on Linux, where the measures lane builds it (AGENTS.md § CI/CD Pipeline):
every Darwin-only API is guarded, and `mise run armador-linux` proves it from a Mac.

## Release: subcommands → mise tasks

The tag comes first. `tag` names the version and tags `HEAD`; the owner pushes the tag; `release-all`
then builds exactly that pushed tag and does everything else.

| Step | Subcommand | mise task |
|---|---|---|
| — | `version` | (the CalVer version a tag would get) |
| start | `tag` | `release-tag` |
| everything after the push | `release-all [tag]` | `release-all` |
| archive | `archive <platform>` | `archive <platform>` |
| export | `export <platform> <type>` | `export <platform> <type>` |
| validate | `validate <platform>` | `validate <platform>` |
| GitHub Release | `retain [tag]` | `publish-release [tag]` |
| upload | `upload <platform>` / `upload-all` | `testflight <platform>` / `upload-all` |
| — | `status` | `status [platform]` |

`release-all` chains the single steps — per platform `archive`, `export`, `validate`; then `retain`
(the GitHub Release, before the upload, so the bytes are kept even if the upload fails) and
`upload-all` — and each can be run by itself to redo one step. Every task takes the platform
(`ios`/`macos`/`visionos`) as an argument.

Two steps only some apps have are named in the app's `mise.toml` `[env]` and run as mise tasks; unset,
they do not run:

- `RELEASE_ARCHIVE_AUDIT_TASK` — after each archive, with the platform appended.
- `RELEASE_UPLOAD_CHECK_TASK` — once before any upload (`--skip-upload-check` skips it).

## Support files: the way of working and the shared tasks

`Support/` holds the files every app receives: `wow.md`, the shared way of working, and `tasks/`,
the shared mise task shims. They ship as a resource bundle beside the binary, not as text inside it.

| Subcommand | What it does |
|---|---|
| `support-write` | Writes `.armador/wow.md` and the shims into `mise/tasks`; reports only what changed |
| `support-check` | Fails when one of them is missing, edited or not executable |
| `machine` | Runs the same check after verifying the toolchain pin |

An app runs `armador support-write` from the `postinstall` hook of its `mise.toml`, tracks the files,
and imports the way of working from its `AGENTS.md` with the line `@.armador/wow.md`. The files are
never edited in the app: a change is made here and arrives with the next pin bump.

## Test

```bash
mise run test-armador   # swift test + xcsift, with its own scratch path
```

Run it through the task. The raw form needs `--scratch-path Projects/tools/Armador/.build/tests`: SwiftPM
shares one scratch tree between configurations, so a debug `swift test` in `.build` invalidates the
release products `mise install`'s hook builds, and the next install rebuilds from scratch
([`reference/gotchas.md`](../../../documentation/reference/gotchas.md) § *A debug `swift test` in
armador's shared `.build` invalidates the release binary*).

Both library targets are unit-tested with Swift Testing: `ReleaseCore` (`Tests/ReleaseCoreTests`) and
`ArmadorCore` (`Tests/ArmadorCoreTests`). What the `armador` executable itself does by shelling out to
`tuist`/`xcodebuild`/`altool`/`gh` is exercised by real runs — a release needs signing credentials, so
that path isn't unit-tested here.

## Prerequisites for a real release run

- Generated workspace (`tuist generate --no-open`).
- App Store Connect credentials — a Fastlane-shaped JSON (`key_id`, `issuer_id`) beside its `.p8`
  sibling in `~/.appstoreconnect/private_keys/`; the CLI passes the `.p8` to altool via
  `--p8-file-path`. Env vars (`ASC_KEY_ID`/`ASC_ISSUER_ID`) override for CI. See
  [the spec](../../../documentation/specs/testflight-delivery.md) § Authentication. Dry check:
  `xcrun altool --generate-jwt --apiKey <id> --apiIssuer <uuid> --p8-file-path <path>`.
- macOS App Store `.pkg` also needs a *Mac Installer Distribution* identity (in place — see the spec
  § macOS App Store specifics).
