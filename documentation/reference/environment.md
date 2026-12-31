# Environment variables — the complete list

> **Reference — every environment variable armador reads or sets, grouped by who sets it.** Each row
> gives the meaning in one line, the default (or "required" where armador stops without it), the type or
> command that reads it, and the spec section that describes it in depth. The specs stay the place for
> the behaviour; this page is the index. `EnvironmentReferenceTests` (ArmadorCoreTests) fails when a
> variable armador's Swift sources name is missing from the sections before *Outside armador's Swift
> sources*, and when a variable listed there is no longer named by any source.

"Required" means the command that reads the variable stops with a message naming it when it is unset or
empty; another command may not read it at all. `B&C` is
[`specs/build-and-commands.md`](../specs/build-and-commands.md), `TS` is
[`specs/testing-strategy.md`](../specs/testing-strategy.md), `TF` is
[`specs/testflight-delivery.md`](../specs/testflight-delivery.md) and `DocC` is
[`specs/docc-documentation.md`](../specs/docc-documentation.md).

## Set by the app, in its `mise.toml` `[env]`

armador carries no app's name and reads none from `[env]`: the app's name, schemes, bundle ids,
platforms, folders, tasks and organisation come from its Tuist manifests and mise tasks, gathered by
`armador generate` into the untracked `build/armador.json` (`commands.md` § Setup & support files). What
stays here is what the manifests do not say: the toolchain, the simulators and the build environment.

### Build

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `DOCC_SKIP_TARGETS` | Third-party targets, comma-separated, exempt from DocC warnings-as-errors | none (no target exempt) | `DocsCheckInvocation` (`docs --check`) | DocC § Third-party catalogs are not held to warnings-as-errors |

### Toolchain and simulators

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `XCODE_VERSION` | The one Xcode pin; `DEVELOPER_DIR` is derived from it | required by `xcode-pin` and `machine`; when set, `archive`, `export` and `release-all` stop (exit 5) unless the Xcode under `DEVELOPER_DIR` is that version; elsewhere only names the pin in the `▶ xcode:` line | `DeveloperDirectory`, `xcode-pin`, `machine`, `XcodePinGate` (`archive`, `export`, `release-all`); `deps-outdated` reads it from `mise.toml` text | B&C § The Xcode pin |
| `SIM_OS_VERSION` | The iOS and visionOS simulator runtime version | required for a simulator platform; `test-matrix` requires it only when the default scheme's platforms have one | `SimulatorList.target`, `machine`; `test-matrix` and `deps-outdated` read it from `mise.toml` text | B&C § Hard rules; TS § Simulator identity |
| `SIM_DEVICE_IOS` | This checkout's iOS simulator name, `<model> (<WORKTREE_TAG>)` in `mise.toml` | required for iOS | `SimulatorList.target` (`SimulatorEnsure`: build, run, shot, test, `sim-*`) | B&C § Hard rules; TS § Simulator identity |
| `SIM_DEVICE_VISIONOS` | This checkout's visionOS simulator name | required for visionOS | `SimulatorList.target` | B&C § Hard rules; TS § Simulator identity |
| `SIM_DEVICE_TYPE_IOS` | The model the iOS device is created from | required for iOS (by `test-matrix` when the default scheme builds for iOS) | `SimulatorList.target`, `ShowcaseDisplay`; `test-matrix` reads it from `mise.toml` text | B&C § Hard rules; TS § Simulator identity |
| `SIM_DEVICE_TYPE_VISIONOS` | The model the visionOS device is created from | required for visionOS (by `test-matrix` when the default scheme builds for visionOS) | `SimulatorList.target`; `test-matrix` reads it from `mise.toml` text | B&C § Hard rules; TS § Simulator identity |
| `SIM_OS_VERSION_WATCHOS` | The watchOS simulator runtime version: a pin of its own, since watchOS versions are not iOS's; `SIM_OS_VERSION` never stands in | required when the app tests on watchOS (the default scheme's or the `<app>-Tests` scheme's platforms include it): a watch run, `sim-*` on watchos and `machine` stop without it | `SimulatorList.target`, `machine` (`ToolchainPinCheck.ownRuntimePins`) | B&C § Hard rules; TS § Simulator identity |
| `SIM_DEVICE_WATCHOS` | This checkout's watch simulator name | required for watchOS | `SimulatorList.target` (`SimulatorEnsure`: build, test, `sim-*`) | B&C § Hard rules; TS § Simulator identity |
| `SIM_DEVICE_TYPE_WATCHOS` | The model the watch device is created from | required for watchOS (by `test-matrix` when the app has a watch) | `SimulatorList.target`; `test-matrix` reads it, and `SIM_OS_VERSION_WATCHOS`, from `mise.toml` text | B&C § Hard rules; TS § Simulator identity |
| `SIM_DEVICE_WATCHOS_PHONE` | The companion iPhone the watch pairs with, when the app wants one of its own: created like any checkout device, from `SIM_DEVICE_TYPE_IOS` on `SIM_OS_VERSION`. Unset, the watch pairs with the checkout's iPhone, `SIM_DEVICE_IOS` | optional | `WatchCompanion` (`SimulatorEnsure`, the watch pre-boot, `sim-reset watchos`) | B&C § Hard rules; app conventions § A watch app |
| `SIM_OS_VERSION_TVOS` | The tvOS simulator runtime version: a pin of its own, since tvOS and iOS runtimes can differ in version; `SIM_OS_VERSION` never stands in | required when the app tests on tvOS (the default scheme's or the `<app>-Tests` scheme's platforms include it): a tvOS run, `sim-*` on tvos and `machine` stop without it | `SimulatorList.target`, `machine` (`ToolchainPinCheck.ownRuntimePins`) | B&C § Hard rules; app conventions § A tvOS app |
| `SIM_DEVICE_TVOS` | This checkout's tvOS simulator name | required for tvOS | `SimulatorList.target` (`SimulatorEnsure`: build, run, shot, test, `sim-*`) | B&C § Hard rules; app conventions § A tvOS app |
| `SIM_DEVICE_TYPE_TVOS` | The model the tvOS device is created from | required for tvOS (by `test-matrix` when the app tests on tvOS) | `SimulatorList.target`; `test-matrix` reads it, and `SIM_OS_VERSION_TVOS`, from `mise.toml` text | B&C § Hard rules; app conventions § A tvOS app |
| `SIM_DEVICE_TYPE_IPAD` | The iPad model for `test --device ipad` and the iPad showcase canvases | required for that device | `ShowcaseDisplay`, `ShowcaseSimulatorEnvironment` | B&C § `armador test` — options, banner, exit codes |
| `SIM_DEVICE_TYPE_DUO` | The iPhone Duo model for `test --device duo-cover/duo-inner` and the Duo canvases | required for that device | `ShowcaseDisplay`, `ShowcaseSimulatorEnvironment` | B&C § `armador test` — options, banner, exit codes |
| `DEST_MACOS` | The macOS `-destination`; iOS and visionOS destinations are composed from the resolved UDID instead | `platform=macOS,arch=<host architecture>` (`arm64` or `x86_64`, the running machine's) | `BuildDestination` | B&C § Hard rules |
| `WORKTREE_TAG` | The checkout's tag in a device name; `--device` and the showcase build `<model> (<WORKTREE_TAG>)` from it | required for a non-iPhone `--device` or canvas | `ShowcaseSimulatorEnvironment` | B&C § Hard rules; TS § Simulator identity |

`WORKTREE_TAG` is itself a `mise.toml` template over two inputs armador never reads, listed under
*Outside armador's Swift sources*: exporting `WORKTREE_TAG` has no effect, `SIM_WORKTREE_TAG` overrides
it. A one-off `SIM_*` override is `SIM_OS_VERSION=<version> mise run …`; a lasting one is an edit to
`mise.toml`.

### Release

The release's app facts come from `build/armador.json`; the signing team is the developer's (below).

## Set by the owner or the CI service, outside the repository

Account-specific or per-developer values, never in a tracked file. The per-developer ones live in the
developer's armador file; the variables below override it, and on CI, which has no such file, they are
the service's variables.

### The developer's armador file

One file of the developer, outside every repository: `$XDG_CONFIG_HOME/armador/config.toml`, by default
`~/.config/armador/config.toml`. `armador config` shows each setting and its source, `armador config
--init` writes a commented template and `armador config get <key>` prints one value (`commands.md`
§ Setup & support files).

```toml
[general]
team = "<team id>"
copyright_owner = "<name>"
copyright_notice = ""

[app.Example]
team = "<another team id>"
copyright_owner = "<another name>"

[armador]
sign_identity = "<Developer ID certificate hash or name>"
notary_profile = "<notarytool keychain profile>"
```

`[general]` holds the values for every app; `[app.<name>]` holds `team`, `copyright_owner` and
`copyright_notice` for the app whose default scheme is `<name>` (quoted, `[app."My App"]`, when a bare
TOML key cannot hold it), over `[general]`. `sign_identity` and `notary_profile` belong in `[armador]`
only, and `[armador]` holds nothing else: they serve armador's own release. Either key in `[general]`,
where the previous version kept them, is refused with the move to `[armador]`. The file is a TOML subset:
those headers, `key = "string"` (escapes `\" \\ \n \t`), `#` comments and blank lines; anything else, an
unknown table or key, and a table of the earlier template (`[signing]`, `[copyright]`, `[organization]`,
`[app_store_connect]`) are refused naming the line. A blank value counts as unset everywhere. The precedence:

- team: `DEVELOPMENT_TEAM`, then `[app.<name>] team`, then `[general] team`;
- copyright owner: `COPYRIGHT_OWNER`, then `[app.<name>] copyright_owner`, then the app's Tuist
  `organizationName`, then `[general] copyright_owner`;
- copyright notice: `COPYRIGHT_NOTICE`, then `[app.<name>] copyright_notice`, then
  `[general] copyright_notice`; a set notice replaces the header's licence line verbatim, and unset, the
  line follows the repository's licence file (`SPDX-License-Identifier: <id> · see the <file> file`,
  `See the <file> file for the licence.`, or `All rights reserved.` with no file);
- release values: `ARMADOR_SIGN_IDENTITY` and `ARMADOR_NOTARY_PROFILE`, then `[armador]`.

The app's table applies when `build/armador.json` is current; without it only `[general]` does, except in
`generate`, which takes the name from `tuist dump` before the facts exist. The resolved team also reaches
the app's Tuist manifests: armador sets `TUIST_DEVELOPMENT_TEAM` for every `tuist` it starts, unless the
variable is already set (*Set by armador itself*), so no app derives it in its `mise.toml`. The App
Store Connect key is not in this file: it comes from the `ASC_*` variables, else Apple's standard key
folder.

### The variables

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `XDG_CONFIG_HOME` | The folder holding the developer's armador file, `armador/config.toml` | `~/.config` | `DeveloperConfig` (`config`, `archive`, `export`, `release-all`, `code-style-headers`, `code-style-check`, `code-style-fix`) | `commands.md` § Setup & support files |
| `DEVELOPMENT_TEAM` | The signing team, passed to every archive and into `ExportOptions.plist`, and to the app's manifests as `TUIST_DEVELOPMENT_TEAM`; overrides `team` of the armador file, and is how CI sets it | required by `archive`, `export` and `release-all` (from the variable or the file) | `DeveloperConfig`, `SigningTeamError` (ReleaseCore), `ReleaseConfig` (`archive`, `export`, `release-all`) | TF § Signing team |
| `COPYRIGHT_OWNER` | The name in the Swift file header's copyright line; overrides the armador file and the app's Tuist `organizationName` | none: with no owner anywhere, the header commands stop | `CodeStyleCopyright`, `DeveloperConfig` (`code-style-headers`, `code-style-check`, `code-style-fix`) | B&C § Style, docs, housekeeping |
| `COPYRIGHT_NOTICE` | Replaces the Swift file header's licence line verbatim; overrides `copyright_notice` of the armador file | unset: the line follows the repository's licence file | `CodeStyleCopyright`, `DeveloperConfig` (`code-style-headers`, `code-style-check`, `code-style-fix`) | B&C § Style, docs, housekeeping |
| `ARMADOR_SIGN_IDENTITY` | armador's own release: the Developer ID Application certificate's SHA-1 hash or full name; overrides `[armador] sign_identity` | required by the release tasks (from the variable or the file) | `DeveloperConfig` (`config`); this repository's `release`, `release:notarize` | [`releasing.md`](releasing.md) § One-time setup |
| `ARMADOR_NOTARY_PROFILE` | armador's own release: the `notarytool` keychain profile's name; overrides `[armador] notary_profile` | required by the release tasks (from the variable or the file) | `DeveloperConfig` (`config`); this repository's `release`, `release:notarize` | [`releasing.md`](releasing.md) § One-time setup |
| `ASC_KEY_ID` | App Store Connect API key id; with `ASC_ISSUER_ID` it wins over the key file | the key JSON's key id | `ASCCredentials` (`validate`, `upload`, `status`, `game-center`) | TF § Authentication |
| `ASC_ISSUER_ID` | App Store Connect issuer id, read only together with `ASC_KEY_ID` | the key JSON's issuer id | `ASCCredentials` | TF § Authentication |
| `ASC_P8_PATH` | The `.p8` key for the environment route; without it altool searches its default folders, and `status` and `game-center` cannot sign | none | `ASCCredentials` | TF § Authentication |
| `ASC_API_KEY_PATH` | The Fastlane-shaped key JSON, when the environment route is not used | the first `*.json` in `~/.appstoreconnect/private_keys/` | `ASCCredentials` | TF § Authentication |
| `ASC_APP_ID` | The app's App Store Connect id; skips the lookup by the default scheme's bundle id | none (look the app up by bundle id) | `ReleaseConfig`, `ASCAppResolution` (`status`, `game-center`) | TF § Authentication; TF § The pipeline |
| `ARMADOR_FACTS` | A gathered file to read instead of `build/armador.json`, its inputs still checked under the project root; for trying a checkout without writing into it | `build/armador.json` | `FactsAccess` (every command that needs the facts) | `commands.md` § Setup & support files |

## Set by GitHub Actions, only read

armador never sets these. A run counts as a CI run for its session id when `GITHUB_RUN_ID` is set.

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `GITHUB_ACTIONS` | `true` on a GitHub runner: enables the stall annotation and `test-report --post` | not `true`: no annotation, nothing posted | `test` (stall watch), `test-report --post` | B&C § `armador test` — options, banner, exit codes; B&C § Test sessions and the session report |
| `GITHUB_RUN_ID` | The workflow run; its presence makes the session id `<run id>-<attempt>-<job>` | none (local session id) | `TestRunRecord.CIRun`, `TestSession`; required by `CICommentContext` | B&C § Test sessions and the session report |
| `GITHUB_RUN_ATTEMPT` | The run's attempt | `1` for the comment and the archive folder; empty in the session id | `TestRunRecord.CIRun`, `CICommentContext`, `ResultsArchivePlan`, `ResultBundleUploadPlan` | B&C § Test sessions and the session report |
| `GITHUB_RUN_NUMBER` | Names the results-archive folder `<run number>-<attempt>` | a UTC timestamp (`result-uploads`: the placeholder `<run number>-<attempt>`) | `ResultsArchivePlan` (`test --archive-results`), `ResultBundleUploadPlan` (`result-uploads`) | B&C § Runner-local results archive; TS § Result bundle uploads |
| `GITHUB_JOB` | The job id: session id, run record, default `--job-name` | `job` for the comment | `TestRunRecord.CIRun`, `test-report --post` | B&C § Test sessions and the session report |
| `GITHUB_WORKFLOW` | The workflow's name | required by `test-report --post` | `TestRunRecord.CIRun`, `CICommentContext` | B&C § Test sessions and the session report |
| `GITHUB_REPOSITORY` | `<owner>/<repo>` the comment is posted to | required by `test-report --post` | `CICommentContext` | B&C § Test sessions and the session report |
| `GITHUB_EVENT_NAME` | The triggering event; a `pull_request*` event takes sha and branch from the event payload | empty | `CICommentContext` | B&C § Test sessions and the session report |
| `GITHUB_EVENT_PATH` | The event payload file: the PR number, head sha and head ref | none | `test-report --post` | B&C § Test sessions and the session report |
| `GITHUB_SHA` | The commit; required for an event that is not a pull request | required outside a PR event | `TestRunRecord.CIRun`, `CICommentContext` | B&C § Test sessions and the session report; TS § The PR comment — one per commit, every test job |
| `GITHUB_REF_NAME` | The branch; required for an event that is not a pull request | required outside a PR event | `TestRunRecord.CIRun`, `CICommentContext` | B&C § Test sessions and the session report |
| `GITHUB_HEAD_REF` | A pull request's head branch, when the payload names none | empty | `TestRunRecord.CIRun`, `CICommentContext` | B&C § Test sessions and the session report |
| `GITHUB_STEP_SUMMARY` | The step's summary file; each test run appends its section, and `result-uploads` its table when it withholds a bundle | none (no append) | `TestRunSummaryDestinations` (`test`), `result-uploads` | B&C § After every run: the timing line, the near-allowance warning, the run summary; TS § Result bundle uploads |
| `GITHUB_OUTPUT` | The step's output file; `result-uploads` writes the `paths` output the upload step reads | none (the log lines only) | `result-uploads` | TS § Result bundle uploads |

## Set by mise and the system

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `MISE_PROJECT_ROOT` | The repository root every `build/` path and artifact hangs from | the working directory | `ReleaseLayout.fromEnvironment` (most commands), `clean-scratch` | B&C § Style, docs, housekeeping |
| `MISE_CONFIG_ROOT` | `clean-scratch`'s root when `--root` and `MISE_PROJECT_ROOT` are absent | the working directory | `clean-scratch` | B&C § Style, docs, housekeeping |
| `PATH` | Where `mmdr` and `tuist` are looked up before use, and where every child program is found | the process's own | `diagrams`, `manifest-check`, `Shell` | B&C § armador's `Shell`; DocC § Tasks |
| `CLAUDECODE` | Set by Claude Code in the commands an agent session runs; when set and not empty, `release` and `game-center --apply` refuse to run | unset | `OneCommandRelease` (`release`, `game-center`) | TF § The pipeline |
| `PORT` | The local port `docs-serve` listens on | `8000` | `DocsServeInvocation` (`docs-serve`) | DocC § Tasks |

## Set by armador itself, for the programs it starts

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `ARMADOR_ARCHIVE_PATH` | The `.xcarchive` armador has just written, set for the app's `release-archive-audit` task | set only for that task | `ReleaseHookEnvironment` (ReleaseCore), `release-all` | TF § App hooks |
| `ARMADOR_BUILD_NUMBER` | The build number, set for the archive audit, and for the upload check when every staged artifact records the same build | not set for the upload check when unknown | `ReleaseHookEnvironment` (ReleaseCore), `release-all`, `UploadCheck` (`upload`, `upload-all`) | TF § App hooks |
| `ARMADOR_MARKETING_VERSION` | The marketing version, set for the archive audit, and for the upload check when the recorded version is of the staged build | not set for the upload check when unknown | `ReleaseHookEnvironment` (ReleaseCore), `release-all`, `UploadCheck` (`upload`, `upload-all`) | TF § App hooks |
| `ARMADOR_PLATFORM` | The platform (`ios`, `macos`, `visionos`, `tvos`; no tvOS release has gone through armador yet), set for the archive audit, and for the upload check when one platform is uploaded | not set for an upload of several platforms | `ReleaseHookEnvironment` (ReleaseCore), `release-all`, `UploadCheck` (`upload`, `upload-all`) | TF § App hooks |
| `ARMADOR_SCHEME` | The scheme archived or uploaded, set for both release hooks | set for every hook armador runs | `ReleaseHookEnvironment` (ReleaseCore), `release-all`, `UploadCheck` (`upload`, `upload-all`) | TF § App hooks |
| `DEVELOPER_DIR` | The pinned Xcode's developer folder: written to `.env.local` by `xcode-pin`, read back by the commands that resolve the toolchain, and handed to each child with `XCODE_VERSION` | required (no fallback) | `DeveloperDirectory`, `ToolchainEnvironment` (build, run, shot, test, docs, `sim-*`, `generate --warm`, …), `machine` | B&C § The Xcode pin: `xcode-pin` and `xcode-locate` |
| `GIT_TERMINAL_PROMPT` | Set to `0` on `git ls-remote` so a private or renamed repository cannot hang on a credential prompt | set by armador | `RemoteTags` (`deps-outdated`) | B&C § Style, docs, housekeeping |
| `TEST_RUNNER_SNAPSHOT_TESTING_RECORD` | swift-snapshot-testing's record mode, set from `--record-snapshots`; the `TEST_RUNNER_` prefix carries it past xcodebuild into the test process | cleared when the flag is absent | `TestProcessVariables`, `SnapshotRecordMode` (`test`, `snapshot-record`) | B&C § Recording flags |
| `TEST_RUNNER_REPLAY_RECORD_MODE` | Replay's record mode, set from `--record-replays` | cleared when the flag is absent | `TestProcessVariables`, `ReplayRecordMode` (`test`) | B&C § Recording flags |
| `TUIST_DEVELOPMENT_TEAM` | The signing team for the app's Tuist manifests, which see only `TUIST_`-prefixed variables: added to every `tuist` armador starts, resolved like `DEVELOPMENT_TEAM` (the variable, then `[app.<name>] team`, then `[general] team`); never shown in a log line | left as it is when already set and not blank; not set when no team resolves | `TuistTeamEnvironment` (ArmadorCore), `TuistLaunchEnvironment`, `Shell` (ReleaseCore), `TuistTeam` (`generate`, and every command that reads the facts and runs `tuist`) | TF § Signing team |
| `TEST_RUNNER_ARMADOR_DUO_DISPLAY` | The iPhone Duo display, `cover` or `inner`, the app's UI tests make active with `XCUIDevice.hinge`, set from `--device duo-cover` or `duo-inner` (a Duo showcase canvas passes it too) | cleared on every other run | `TestProcessVariables`, `TestDevice` (`test`, `test-parts`, `showcase`) | B&C § `armador test` — options, banner, exit codes |

For one run, `test --device` and a showcase canvas also replace `SIM_DEVICE_TYPE_IOS` and `SIM_DEVICE_IOS`
with the iPad or Duo model and its name (`ShowcaseSimulatorEnvironment`).

## Outside armador's Swift sources

These matter to an armador setup but no Swift source of armador names them; the test does not check
this section.

### Read by this repository's own tasks

Read by `mise/tasks`, for building and releasing armador itself; an app never sets them.

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `ARMADOR_LINUX_TOOLCHAIN` | The Swift toolchain version of the Linux build | `6.4.0` | `linux`, `package-linux-musl`, `third-party` | [`releasing.md`](releasing.md) § The workflows |
| `ARMADOR_PACKAGE_FORCE_LIB` | `1` makes a test archive with a Swift runtime copied into `lib/`; `release:ci` refuses to run while it is set | unset | `package`, `release:ci` | [`releasing.md`](releasing.md) § Homebrew formula |
| `ARMADOR_SMOKE_IMAGE` | The container image the Linux archive's smoke test runs in, already present | `ubuntu:26.04` | `smoke-test` | — |

### Read by other programs

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `WORKTREE_DIR` | The checkout folder's name, from mise's `config_root` template context | — | the app's `mise.toml` template for `WORKTREE_TAG` | [`reference/gotchas.md`](gotchas.md) § Every checkout gets its OWN simulator |
| `SIM_WORKTREE_TAG` | A fixed device tag for a CI checkout whose folder name is generic | `WORKTREE_DIR` | the app's `mise.toml` template for `WORKTREE_TAG` | B&C § Hard rules |
| `SNAPSHOT_TESTING_RECORD` | swift-snapshot-testing's own spelling, read inside the test process; armador clears it on every run | — | swift-snapshot-testing | B&C § Recording flags |
| `REPLAY_RECORD_MODE` | Replay's own spelling; armador clears it on every run | — | Replay | B&C § Recording flags |
| `ARMADOR_DUO_DISPLAY` | The Duo display as the app's UI tests read it inside the test process; armador clears this spelling on every run | — (no hinge set) | the app's UI tests | [`reference/app-conventions.md`](app-conventions.md) |
| `TUIST_FULL_HANDLE` | The Tuist server project, `<account>/<project>`, in `.env.local` or the CI service | none (local cache only) | Tuist | B&C § Configuration |
| `TUIST_TOKEN` | The CI account token for the Tuist server | none | Tuist | B&C § Configuration |
| `GH_TOKEN` | The token `gh` posts the PR comment with | none | `gh` | B&C § Test sessions and the session report |
