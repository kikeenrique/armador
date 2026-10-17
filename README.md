# Armador — the project-tooling playmaker

Standalone Swift package: the single entry point for project tooling
([ADR-0022](../../../documentation/decisions/0022-mise-swift-tooling-migration.md)) — the build, test,
run/screenshot, visionOS-XCUITest, code-style, DocC and housekeeping families, plus the local-first
TestFlight delivery pipeline
([ADR-0020](../../../documentation/decisions/0020-testflight-delivery-architecture.md)). The migration
is complete: `mise/lib/` is gone, no mise task runs a standalone script, and every task shims this CLI
except four — `test-armador` and `armador-linux` (which build armador itself), `deps-check` (one
`tuist inspect` call) and `sample-index` (a separate package). Decoupled from the Tuist app
graph. Invoked by thin `mise` task shims — you normally run the `mise run …` tasks, not this binary
directly.

## How it is built and invoked

`armador` is a **command on PATH**, built by `mise install` (2026-09-20). It is a dependency of the repo
that merely lives inside it, so the repo's `mise.toml` builds it where mise installs dependencies:

```toml
[hooks]
postinstall = "swift build -c release --package-path Projects/tools/Armador && Projects/tools/Armador/.build/release/armador xcode-pin"
```

The hook's second half pins the toolchain with the binary it just built: `armador xcode-pin` resolves
`XCODE_VERSION` and writes `DEVELOPER_DIR` into the untracked `.env.local` (see `xcode-pin` under
*Layout* below), so the pin is derived once per `mise install` rather than on every mise invocation.

and `[env]`'s `_.path` puts `Projects/tools/Armador/.build/release` on PATH. Every task shim therefore
calls `armador <cmd> "$@"`. The former `swift run --package-path Projects/tools/Armador armador <cmd>`
form is gone: SwiftPM re-resolved and re-checked the package on every call (measured 2.1 s warm, 6.6 s
cold, per invocation) and the first task of any lane silently compiled the tool. `mise install` is the
bootstrap — in a fresh checkout, a task run before it fails with `command not found: armador`.
`.build/` is gitignored; the binary is never committed. Rationale, including why mise's `spm:` backend
cannot be used (it takes no local path):
[`specs/build-and-commands.md`](../../../documentation/specs/build-and-commands.md) § *armador is
installed by `mise install`*.

*Armador* — Spanish for the playmaker ("repartidor de juego") who assembles the play, and the
shipowner who fits out a ship and sends it off. The package directs Apple's machinery
(`xcodebuild`/`altool`/`simctl`); it doesn't do the work itself.

## Layout

- **`ReleaseCore`** — pure, unit-tested release-domain logic: version computation (`ReleaseVersion` /
  `VersionComputer`), `ExportOptions.plist` templating, the `Codable` `ReleaseManifest`, SHA-256
  checksums, on-disk layout, and the async program runner (`Shell.run` / `Shell.pipe`, built on
  swiftlang's swift-subprocess — [the spec](../../../documentation/specs/build-and-commands.md)
  § *armador's `Shell`*). No ArgumentParser dependency.
- **`ArmadorCore`** — pure, unit-tested logic for the migrated task families: `BuildDestination` /
  `BuildInvocation` (build), `TestInvocation` / `WorkerCap` / `ReplayForwarding` /
  `TestResultsSummary` (test), the run summary every `armador test` writes after every run
  (`TestRunSummary` renders the Markdown; `TestLaneTiming` is the test-time-against-wall-time line;
  `TestLaneStatus` is armador's own verdict from its exit code, never xcsift's `status`;
  `TestRunResults` renders the counts, Failed table and expected failures from the `.xcresult`'s
  `XcresultTestCases` / `XcresultTestCounts`, xcsift's only as a marked fallback;
  `XcresultTestSpan` is the bundle's test time for that line; `TestRunBuildErrors` decides from the
  bundle whether the Build errors section appears at all (only for a build that failed);
  `FlakyTestReconciliation` checks xcsift's flaky list against the bundle's attempts, and `RePressScan`
  reads the UI tests' held-press activities into the re-pressed lines;
  `XcsiftTestReport` decodes a second, internal `xcsift -f json` pass over the saved raw log;
  `NearAllowanceCheck` lists passing tests above 70 % of the default per-test allowance, a warning that
  never changes the exit code; `TestRunSummaryDestinations` resolves `build/TestSummary-<label>.md`,
  `build/TestRun-<label>.json` and, when the command layer passes it in, `$GITHUB_STEP_SUMMARY`;
  `TestRunSummaryWriter` writes them best-effort, appending to the step summary within GitHub's 1 MiB
  per-step limit (`StepSummarySection`), and the executable's `TestRunSummaryPublisher` prints one line each),
  `SimulatorList` / `AppLocator` (run/shot), `SimulatorEnsurePlan` (find-or-create the worktree's
  device, failing loudly on a present-but-unavailable or duplicate one), `SimulatorHostResetPlan` (the `sim-restart-core`
  sequence — the hand-run reset that no lane calls), `DeveloperDirectory` (the REQUIRED `DEVELOPER_DIR` preamble),
  `XcodeInstallations` (the locator that DERIVES it from the `XCODE_VERSION` pin) and `EnvLocalPin`
  (the minimal, idempotent `.env.local` rewrite that stores the result), and `RoadmapReport` with the
  `Roadmap*` types (the roadmap view: board parsing, derived status, dependency order, state tags),
  `ScratchCleanOptions` / `ScratchCleanPlan` (what `clean-scratch` may delete, every guard checked
  before the first delete), `ModulesGraphInvocation` (the `tuist graph` argv),
  `CodeStyleFixInvocation` (the paths and SwiftFormat argv), `CodeStyleHeaderFormatter` /
  `CodeStyleHeaders` (the module-aware file header, checked or fixed), `MarkdownSpanCheck` with the
  `Markdown*` scanner types (the CommonMark-shaped span, delimiter and list-shape check),
  `SwiftLintConfigFile` / `SwiftLintRuleTable` / `SwiftLintConfigCheck` (the SwiftLint config check),
  `DiagramSources` (the Mermaid sources and their render targets) and the `Docs*` types of the DocC
  tasks: `DocsOptions`, `DocsLayout`, `DocsCatalogs` (catalog discovery), `DocsCheckInvocation` (the
  `--check` docbuild and the third-party targets exempt from warnings-as-errors), `DocsCheckLog` /
  `DocsCheckVerdict` (one module's verdict), `DocsBuildInvocation`, `DocsExportInvocation`,
  `DocsServeInvocation` and `DocsSetupInvocation`.
  Reads the mise `[env]` single source of truth (`DEST_*` / `SIM_*` / `*_BUNDLE_ID`).
- **`armador`** — the `swift-argument-parser` executable: `build <platform> [scheme]`,
  `test <platform> [scheme] [--label L] [xcodebuild args…]`,
  `snapshot-record <Module> [--visionos|--macos]` (record missing refs on that slice — ADR-0019 T3.6:
  always the shared test scheme narrowed to its host-less snapshot plan and scoped by
  `-only-testing`), `run` / `shot` /
  `sim-erase` / `sim-prep` (boot the pinned sim **headless**, via `simctl` — armador opens no simulator
  GUI (2026-09-19); it grants no permission — TC-128) / `sim-restart-core`
  (`simctl shutdown all` + a graceful CoreSimulatorService stop — the TC-34 mitigation the device erase
  cannot do, written against the drawable starvation TC-34 was then diagnosed as; never measured to help, and it quits no GUI; no platform
  argument, there is one world per host. **Hand-run only since 2026-09-20**: no task and no CI lane
  calls it), `xcode-locate <version>` (READ-ONLY: the developer directory
  of the Xcode with EXACTLY that version; stdout is the path and nothing else),
  `xcode-pin` (WRITE: resolve `XCODE_VERSION` through that same locator and store
  `DEVELOPER_DIR=<path>` in the untracked `.env.local` — called by `mise.toml` `[hooks] postinstall`,
  so the pin is derived ONCE per `mise install` rather than on every mise invocation; the rewrite
  replaces an existing uncommented assignment in place, appends one when there is none, creates the
  file when missing, and leaves every other byte alone). Those two are the only subcommands that do
  not require `DEVELOPER_DIR`, since they produce it. `roadmap [--open]` prints the roadmap board or
  every open item by state tag (read-only; any warning exits 1). 
  `clean-scratch [--build|--tmp|--all] [--dry-run] [--keep NAME]… [--root <path>]` empties `build/` and/or `tmp/` under the project root
  (usage errors exit 2, refusals 3). `modules-graph` renders the Tuist product graph into the
  Application DocC resources. `code-style-fix [paths…]` applies the module-aware headers, then
  SwiftFormat; `code-style-headers --check|--fix [paths…]` is the header step alone.
  `markdown-check [paths…]` and `swiftlint-config-check [config]` are `code-style-check`'s Markdown and
  config steps (findings print raw, exit 1). `diagrams [Module] [--list]` renders the DocC Mermaid
  diagrams with mmdr. `docs [--articles-only] [--clean] [--check [Module]]` builds the merged DocC
  archive or checks the catalogs with warnings as errors; `docs-export [/base-path]`, `docs-serve` and
  `docs-setup` export it as a static site, preview it, and warm Tuist's cache for it. Plus the delivery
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
mise run test-armador   # the task: swift test + xcsift, with the scratch path below
```

Run it through the task. The raw form needs `--scratch-path Projects/tools/Armador/.build/tests`: SwiftPM
shares one scratch tree between configurations, so a DEBUG `swift test` in `.build` invalidates the
RELEASE products `mise install`'s hook builds, and the next install pays a ~100 s rebuild instead of
~0.6 s (measured 2026-09-20 —
[`reference/gotchas.md`](../../../documentation/reference/gotchas.md) § *A debug `swift test` in
armador's shared `.build` invalidates the release binary*).

Both library targets are unit-tested with Swift Testing: `ReleaseCore` (`Tests/ReleaseCoreTests`) and
`ArmadorCore` (`Tests/ArmadorCoreTests`), where each command's parsing, planning, argv composition and
output formats live as value types. What the `armador` executable itself does by shelling out to
`tuist`/`xcodebuild`/`altool`/`gh` is exercised by real runs — a release needs signing credentials, so
that path isn't unit-tested here.

## Prerequisites for a real run

- Generated workspace (`tuist generate --no-open`).
- App Store Connect credentials — a Fastlane-shaped JSON (`key_id`, `issuer_id`) beside its `.p8`
  sibling in `~/.appstoreconnect/private_keys/`; the CLI passes the `.p8` to altool via
  `--p8-file-path`. Env vars (`ASC_KEY_ID`/`ASC_ISSUER_ID`) override for CI. See
  [the spec](../../../documentation/specs/testflight-delivery.md) § Authentication. Dry check:
  `xcrun altool --generate-jwt --apiKey <id> --apiIssuer <uuid> --p8-file-path <path>`.
- macOS App Store `.pkg` also needs a *Mac Installer Distribution* identity (in place — see the spec
  § macOS App Store specifics).
