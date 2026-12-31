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
[`documentation/plans/extraction-and-shared-wow.md`](documentation/plans/extraction-and-shared-wow.md);
its configuration design is overtaken by the decision records ADR-0010 to ADR-0012 in
[`documentation/decisions/`](documentation/decisions/).

## How an app uses it

armador is a **command on PATH**, installed by `mise install` from the release the app pins in its
`mise.toml`. armador declares no configuration of its own for the app: `mise run generate` comes
first, after a checkout and after every manifest or task change. It runs `tuist install` (when
`Tuist/Package.swift` exists) and `tuist generate`, and gathers the app's facts from its Tuist
manifests, the schemes Tuist generated and its mise tasks into the untracked `build/armador.json`: the
default scheme (the workspace's name, else the project's), each scheme's targets, platforms and bundle
id, the modules folder, the task names and the organisation name. Every other command reads that file.
armador needs Tuist 4.217.0 or later; `generate` and `machine` check it. A repository that is a plain
Swift package (a root `Package.swift`, no Tuist manifest) gets the commands that need no app (`generate`
from `swift package dump-package`, the style check and its fixer, headers, measures, the support files,
`docs --check`); the rest stop with one line saying the repository is a Swift package.

The platforms are iOS, macOS, visionOS, tvOS and watchOS; which command takes which is in
[one table](documentation/reference/commands.md#the-platforms-each-command-takes). watchOS is built and
tested only, since a watch app ships inside its iOS app. What has run on tvOS in an app is in
[the conventions](documentation/reference/app-conventions.md#32-a-tvos-app).

What the manifests do not say stays in the `[env]` table of `mise.toml`:

| Variable | Meaning |
|---|---|
| `XCODE_VERSION` | The one toolchain pin; `DEVELOPER_DIR` derives from it |
| `SIM_OS_VERSION`, `SIM_OS_VERSION_*`, `SIM_DEVICE_TYPE_*`, `SIM_DEVICE_*`, `DEST_MACOS` | The simulator matrix (watchOS and tvOS have a runtime pin of their own) and the macOS destination (default: the running Mac's architecture) |
| `DOCC_SKIP_TARGETS` | Third-party targets (comma-separated) exempt from DocC warnings-as-errors |

The developer's own values (signing team, copyright owner and notice) live in one file outside every
repository, `~/.config/armador/config.toml`: a `[general]` table for every app and an `[app.<name>]`
table per app over it. `armador config` shows each value and its source and `--init` writes the file.
The variables `DEVELOPMENT_TEAM`, `COPYRIGHT_OWNER` and `COPYRIGHT_NOTICE` override it, so CI, which
has no such file, sets them in its own variables. armador hands the team to the app's Tuist manifests as
`TUIST_DEVELOPMENT_TEAM` for every `tuist` it starts, so no app derives it. The app's Tuist
`organizationName` serves as the copyright owner when neither the variable nor the app's table names one.
The Swift file header's licence line follows the licence file at the app's repository root unless the
notice replaces it.
The App Store Connect key lives in its standard folder, `~/.appstoreconnect/private_keys/`, or in the
`ASC_*` variables.

Every variable armador reads or sets, with its default and where it is read:
[`documentation/reference/environment.md`](documentation/reference/environment.md).

The tree, manifests, names and test plans an app must have for the test commands:
[`documentation/reference/app-conventions.md`](documentation/reference/app-conventions.md).

The commands are listed, with their forms and flags, in
[`documentation/reference/commands.md`](documentation/reference/commands.md), and described in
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
CI builds and tests it on both, natively, for every push to `main` and every pull request that changes
more than documentation ([the workflows](documentation/reference/releasing.md#the-workflows)).

## Release: subcommands → mise tasks

The tag comes first. `tag` names the version and tags `HEAD`; the owner pushes the tag; `release-all`
then builds exactly that pushed tag and does everything else. `release` does the three in one command, run
by the owner: it refuses an agent session.

| Step | Subcommand | mise task |
|---|---|---|
| all of it | `release` | `release` |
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
`upload-all` — and each can be run by itself to redo one step. `archive`, `export`, `validate` and
`testflight` take the platform (`ios`/`macos`/`visionos`/`tvos`) as an argument; `release-all` and
`upload-all` default to the default scheme's platforms and refuse a platform outside them.

`release-all --trial` rehearses a release: the same archive, export and validation of every platform, from
`HEAD` and with no tag. It tags, publishes and uploads nothing.

Two steps only some apps have are mise tasks of a fixed name; an app without the task skips the step,
and a line says so:

- `release-archive-audit` — after each archive, with the platform appended.
- `release-upload-check` — once before any upload (`--skip-upload-check` skips it).

## Support files: the way of working and the shared tasks

`Support/` holds the files every app receives: `wow.md`, the shared way of working; `swiftlint.yml`,
the shared SwiftLint rule set (the opt-in rules, the thresholds and the custom rules behind the way of
working), which the app's `.swiftlint.yml` names as its `parent_config`; `swift-format`, the shared
SwiftFormat options, which the formatter reads before the app's own `.swift-format`; and `tasks/`, the
shared mise task shims. They ship as a resource bundle
beside the binary, not as text inside it. The shims are the release tasks above, `generate`, `machine`,
`code-style-check` and `code-style-fix`, the style gate and its fixer, `result-uploads`, the CI step
that passes a failed job's result bundles of at most 200 MB to its artifact upload and leaves a larger
one in the runner's results archive, and `crashes`, the app's crashes on this Mac or the
checkout's simulator, read by `manzanero crashes` (manzanero `0.5.0` or later) for the scheme's bundle
identifiers.

| Subcommand | What it does |
|---|---|
| `support-write` | Writes and updates `.armador/wow.md`, `.armador/swiftlint.yml`, `.armador/swift-format` and the shims in `mise/tasks`, and removes a shim this armador no longer ships |
| `support-check` | Fails when one of them is missing, edited, not executable or left over |
| `machine` | Runs the same check after verifying the toolchain pin and the SwiftFormat and SwiftLint versions |

An app pins armador in the `[tools]` table of its `mise.toml`, with the version without the `v` (mise
resolves the `v2026.12.102` tag of the GitHub release):

```toml
[tools]
"github:kikeenrique/armador" = "2026.12.102"
```

`mise install` then provides `armador` from the release archive for the machine, support bundle
included: `armador-aarch64-apple-darwin.tar.gz` on Apple silicon, and the static musl archives on x86_64
and aarch64 Linux. The `pin-check.yml` workflow proves the pin on the three
([releasing](documentation/reference/releasing.md#the-workflows)).

The app runs `armador support-write` from the `postinstall` hook of its `mise.toml`, so the files are
written right after the install (`[hooks]` needs mise's `experimental` setting):

```toml
[hooks]
postinstall = "armador xcode-pin && armador support-write"
```

`xcode-pin` is optional in the hook: it rewrites only its own `DEVELOPER_DIR` line in the untracked
`.env.local`, and an app that treats that file as hand-written leaves it out and runs `armador xcode-pin`
by hand instead. The app tracks the support files, and imports the way of working from its `AGENTS.md`
with the line `@.armador/wow.md`. The files are never edited in the app: a change is made here and arrives
with the next pin bump.

## Build and test

```bash
mise install        # the pinned tools
mise run build      # swift build; warnings are errors
mise exec -- armador xcode-pin   # once per checkout, on a Mac: the pinned Xcode's path into .env.local
mise run test       # swift test
mise run generate            # the shared shim: this package's facts into build/armador.json
mise run code-style-check    # the shared shim: the whole style gate, changing no file (needs the facts)
mise run code-style-fix      # the shared shim: rewrite the headers, then SwiftFormat (no SwiftLint fix)
mise run docs --check        # doc-build each module, warnings as errors (needs the xcode-pin step)
mise run machine             # the shared shim: this host's shape, the style tools' versions and the generated-files check
mise run linux      # compile the whole package for Linux (Static Linux SDK), from a Mac
mise run check:secrets       # secret scan of the commits to be pushed (--all: whole history)
mise run check:identifiers   # no machine or account identifier in them
mise run package             # the macOS release archive, under tmp/dist/<version>
mise run package-linux-musl  # the two static Linux archives
mise run smoke-test          # unpack each archive as an installer would and run it
```

armador uses itself under the rules an app gets: this repository is a Swift package, so
`support-write` delivers it the way of working and the `generate`, `machine`, `code-style-check` and
`code-style-fix` shims. They and its own `docs` task run the `armador` it has just built, which
`mise.toml` puts first on PATH (`.build/debug`); `mise run build` therefore comes before the shims and
before `xcode-pin`, which an app runs from its `postinstall` hook. SwiftFormat
reads the generated `.armador/swift-format`, with no root `.swift-format` since armador adds no option
of its own, and SwiftLint reads `.swiftlint.yml` at the root.

armador's own release (not an app's) is one task the owner runs, `mise run release`; see
[`documentation/reference/releasing.md`](documentation/reference/releasing.md).

Both library targets are unit-tested with Swift Testing (`Tests/ReleaseCoreTests`,
`Tests/ArmadorCoreTests`), and the executable's App Store Connect reader and writer against canned answers
(`Tests/ArmadorCommandTests`). No suite reaches App Store Connect, and no suite reads an app's files: an app checks its own test plans, test-parts
file and Tuist manifests with `armador check-test-plans`. The suites that run the real xcsift run only
when it is on PATH, and are skipped otherwise. What the executable does by launching `tuist`,
`xcodebuild`, `altool` or `gh` is exercised by real runs: a release needs signing credentials, so that
path is not unit-tested.

## What a real release run needs

- The app's facts gathered and its workspace generated (`mise run generate`).
- App Store Connect credentials: a JSON file holding the key id and issuer id beside its `.p8` key in
  `~/.appstoreconnect/private_keys/`; armador passes the key file to altool. The environment
  variables `ASC_KEY_ID` and `ASC_ISSUER_ID` override it on CI. Dry check:
  `xcrun altool --generate-jwt --apiKey <key id> --apiIssuer <issuer id> --p8-file-path <path>`.
- For a macOS App Store `.pkg`, a *Mac Installer Distribution* signing identity.
- The `gh` command, logged in: the tag check and the GitHub Release go through it.

## Documentation

[`documentation/`](documentation/README.md) holds the specs, the command index, the gotchas and the
decision records. The comments in the sources cite them by path and section
(`specs/build-and-commands.md § Tests`).

## License

Armador is available under the [MIT license](license). Third-party components retain their respective
licenses and notices in `ThirdParty/`.
