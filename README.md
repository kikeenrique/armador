# Armador — the project-tooling playmaker

A Swift command-line tool that is the single entry point for the tooling of an Apple multiplatform
app: build, test, run and screenshot, simulators, code style, DocC, housekeeping, and a local-first
release pipeline to TestFlight. An app's mise tasks are thin shims over it, so every app that adopts
armador gets the same commands and the same way of working.

*Armador* — Spanish for the playmaker ("repartidor de juego") who assembles the play, and the
shipowner who fits out a ship and sends it off. The tool directs Apple's machinery
(`xcodebuild`, `altool`, `simctl`); it does not do the work itself.

What is done and what is open:
[`documentation/roadmap/standalone-tool.md`](documentation/roadmap/standalone-tool.md). The design and
the decisions behind it:
[`documentation/plans/2026-12-05-extraction-and-shared-wow.md`](documentation/plans/2026-12-05-extraction-and-shared-wow.md).

## How an app uses it

armador is a **command on PATH**, installed by `mise install` from the release the app pins in its
`mise.toml`. The app tells armador about itself in the `[env]` table of the same file:

| Variable | Meaning |
|---|---|
| `APP_NAME` | The Tuist project's name, as in `<name>.xcworkspace`; every other name derives from it |
| `APP_BUNDLE_ID` | The app's bundle id |
| `BUNDLE_ID_<scheme>` | The bundle id of a scheme other than the app's |
| `TEST_SCHEME_MACOS` | The default scheme of a native macOS test run |
| `COPYRIGHT_OWNER` | The name in the Swift file header's copyright line; no default |
| `COPYRIGHT_NOTICE` | The sentence after that name; default `All rights reserved.` |
| `DOCC_SKIP_TARGETS` | Third-party targets (comma-separated) exempt from DocC warnings-as-errors |
| `WORKSPACE_DIR` | The generated workspace's folder, relative to the repository root; default the root |
| `MODULES_DIR` | The folder holding the modules, relative to the repository root; default `Projects` |
| `APP_MODULE` | The app's own module, whose scheme and product carry `APP_NAME`; default `Application` |
| `APP_PLATFORMS` | The platforms the app ships on (`ios macos visionos`, any subset); default all of them |
| `BUILD_ENV` | `NAME=value` pairs (space-separated) added to every `tuist` and `xcodebuild` launch only |
| `XCODE_VERSION` | The one toolchain pin; `DEVELOPER_DIR` derives from it |
| `DEVELOPMENT_TEAM` | The signing team, from the untracked `.env.local`, never a literal; unset, `archive`, `export` and `release-all` stop |
| `SIM_OS_VERSION`, `SIM_DEVICE_TYPE_*`, `SIM_DEVICE_*`, `DEST_MACOS` | The simulator matrix and the macOS destination |
| `RELEASE_SCHEME` | The scheme a release archives; default `APP_NAME` |
| `RELEASE_ARCHIVE_AUDIT_TASK`, `RELEASE_UPLOAD_CHECK_TASK` | The app's own mise tasks a release runs on each archive and before an upload |

Every variable armador reads or sets, with its default and where it is read:
[`documentation/reference/environment.md`](documentation/reference/environment.md).

The tree, manifests, names and test plans an app must have for the test commands:
[`documentation/reference/app-conventions.md`](documentation/reference/app-conventions.md).

Each is described in
[`documentation/specs/build-and-commands.md`](documentation/specs/build-and-commands.md); the release
ones and the App Store Connect credentials in
[`documentation/specs/testflight-delivery.md`](documentation/specs/testflight-delivery.md).

Tasks are run as `mise run <task>`, not by calling the binary. `mise run machine` is the first step
of every test run and release: it checks the computer against the pins and the generated files
against what this armador writes.

## Layout

- **`ReleaseCore`** — pure, unit-tested release logic: version computation, export options, the
  release manifest, checksums, the on-disk layout, the release gate; the async program runner
  (`Shell.run` / `Shell.pipe`, on swift-subprocess); and the log handler behind every status line.
  No ArgumentParser dependency.
- **`ArmadorCore`** — pure, unit-tested logic for every other command family: parsing, planning,
  argument composition and output formats, as value types.
- **`ArmadorSupport`** — the support files, as a resource bundle (see below).
- **`armador`** — the swift-argument-parser executable: the subcommands, which read files, launch
  programs through `Shell` and print.

The package compiles and its tests pass on Linux as well as macOS; every Darwin-only API is guarded.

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
(`ios`/`macos`/`visionos`) as an argument; `release-all` and `upload-all` default to the app's
`APP_PLATFORMS` and refuse a platform outside it.

Every subcommand, with its form and flags:
[`documentation/reference/commands.md`](documentation/reference/commands.md).

Two steps only some apps have are named in the app's `mise.toml` `[env]` and run as mise tasks; unset,
they do not run:

- `RELEASE_ARCHIVE_AUDIT_TASK` — after each archive, with the platform appended.
- `RELEASE_UPLOAD_CHECK_TASK` — once before any upload (`--skip-upload-check` skips it).

## Support files: the way of working and the shared tasks

`Support/` holds the files every app receives: `wow.md`, the shared way of working, and `tasks/`,
the shared mise task shims. They ship as a resource bundle beside the binary, not as text inside it.

| Subcommand | What it does |
|---|---|
| `support-write` | Writes and updates `.armador/wow.md` and the shims in `mise/tasks`, and removes a shim this armador no longer ships |
| `support-check` | Fails when one of them is missing, edited, not executable or left over |
| `machine` | Runs the same check after verifying the toolchain pin |

An app runs `armador support-write` from the `postinstall` hook of its `mise.toml`, tracks the files,
and imports the way of working from its `AGENTS.md` with the line `@.armador/wow.md`. The files are
never edited in the app: a change is made here and arrives with the next pin bump.

## Build and test

```bash
mise install        # the pinned tools
mise run build      # swift build; warnings are errors
mise run test       # swift test
mise run linux      # compile the whole package for Linux (Static Linux SDK), from a Mac
mise run check:secrets       # secret scan of the commits to be pushed (--all: whole history)
mise run check:identifiers   # no machine or account identifier in them
mise run package             # the macOS release archive, under tmp/dist/<version>
mise run package-linux-musl  # the two static Linux archives
mise run smoke-test          # unpack each archive as an installer would and run it
```

armador's own release (not an app's) is one task the owner runs, `mise run release <tag>`; see
[`documentation/contributing/releasing.md`](documentation/contributing/releasing.md).

Both library targets are unit-tested with Swift Testing (`Tests/ReleaseCoreTests`,
`Tests/ArmadorCoreTests`). No suite reads an app's files: an app checks its own test plans, test-parts
file and Tuist manifests with `armador check-test-plans`. The suites that run the real xcsift run only
when it is on PATH, and are skipped otherwise. What the executable does by launching `tuist`,
`xcodebuild`, `altool` or `gh` is exercised by real runs: a release needs signing credentials, so that
path is not unit-tested.

## What a real release run needs

- A generated workspace (`tuist generate --no-open`).
- App Store Connect credentials: a JSON file with `key_id` and `issuer_id` beside its `.p8` key in
  `~/.appstoreconnect/private_keys/`; armador passes the key file to altool. The environment
  variables `ASC_KEY_ID` and `ASC_ISSUER_ID` override it on CI. Dry check:
  `xcrun altool --generate-jwt --apiKey <key_id> --apiIssuer <issuer_id> --p8-file-path <path>`.
- For a macOS App Store `.pkg`, a *Mac Installer Distribution* signing identity.
- The `gh` command, logged in: the tag check and the GitHub Release go through it.

## Documentation

[`documentation/`](documentation/README.md) holds the specs, the command index, the gotchas and the
decision records. The comments in the sources cite them by path and section
(`specs/build-and-commands.md § Tests`).

## License

Armador is available under the [MIT license](license). Third-party components retain their respective
licenses and notices in `ThirdParty/`.
