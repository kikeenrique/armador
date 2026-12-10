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

The app describes itself here and nowhere else; armador carries no app's name.

### Identity and layout

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `APP_NAME` | The Tuist project's name; the workspace, schemes, artifacts, results-archive folder and DocC setting prefix derive from it | `ExampleApp` (placeholder; `machine` fails on it unset) | `AppIdentity` (ReleaseCore), every command | B&C § Hard rules |
| `APP_BUNDLE_ID` | The app's bundle id: the launch id of the app's own scheme, and how `status` finds the app | none: `run`/`shot` need it or `--bundle-id`; the bundle-id prefix falls back to `com.example.` | `AppLocator`, `AppIdentity.bundleIdentifierPrefix`, `ReleaseConfig` (`status`) | B&C § Hard rules; TF § The pipeline |
| `BUNDLE_ID_<scheme>` | The launch bundle id of a scheme other than the app's (an example app, say) | none: the scheme needs `--bundle-id` | `AppLocator` (`run`, `shot`, showcase) | B&C § Hard rules |
| `APP_MODULE` | The app's own module, whose scheme and product carry `APP_NAME`: UI-test target, DocC check, `modules-graph` catalog | `Application` (also when blank) | `AppIdentity.moduleName` | B&C § Hard rules |
| `TEST_SCHEME_MACOS` | The scheme a native macOS test run uses when none is typed | `<APP_NAME>-Workspace` | `AppIdentity.macOSTestScheme` (`test macos`) | B&C § Hard rules |
| `WORKSPACE_DIR` | The generated workspace's folder, relative to the repository root | the root (also when blank or `.`) | `WorkspaceLocation` (every `-workspace` and `tuist --path`) | B&C § Hard rules |
| `MODULES_DIR` | The folder holding the modules, relative to the repository root | `Projects` (also when blank or `.`) | `ModulesLocation` | B&C § Hard rules |
| `APP_PLATFORMS` | The platforms the app ships on, space- or comma-separated (`ios macos visionos`): the test-matrix baseline and columns, the simulator pins and runtimes required, the default of `--platforms`; a platform given to a command outside the list is refused before any other work; an unknown name or an empty list is an error naming the accepted values | every platform armador knows (also when blank) | `AppPlatforms` (ReleaseCore); `test-matrix`, `machine`, `release-all`, `upload-all`, every command that takes one platform | B&C § Hard rules; TS § Platform scope comments; TF § The pipeline |
| `BUILD_ENV` | Space-separated `NAME=value` pairs added to every `tuist` and `xcodebuild` launch only; a malformed entry stops the launch | none | `BuildEnvironment`, `Shell` (ReleaseCore); `machine` reports a malformed value | B&C § Hard rules |
| `COPYRIGHT_OWNER` | The name in the Swift file header's copyright line | required by `code-style-headers` and `code-style-fix` (also when blank) | `CodeStyleCopyright` (`code-style-headers`, `code-style-fix`) | B&C § Style, docs, housekeeping |
| `COPYRIGHT_NOTICE` | The sentence after the owner in that line | `All rights reserved.` (also when blank) | `CodeStyleCopyright` (`code-style-headers`, `code-style-fix`) | B&C § Style, docs, housekeeping |
| `DOCC_SKIP_TARGETS` | Third-party targets, comma-separated, exempt from DocC warnings-as-errors | none (no target exempt) | `DocsCheckInvocation` (`docs --check`) | DocC § Third-party catalogs are not held to warnings-as-errors |

### Toolchain and simulators

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `XCODE_VERSION` | The one Xcode pin; `DEVELOPER_DIR` is derived from it | required by `xcode-pin` and `machine`; elsewhere only names the pin in the `▶ xcode:` line | `DeveloperDirectory`, `xcode-pin`, `machine`; `deps-outdated` reads it from `mise.toml` text | B&C § The Xcode pin |
| `SIM_OS_VERSION` | The iOS and visionOS simulator runtime version | required for a simulator platform; `test-matrix` requires it only when `APP_PLATFORMS` has one | `SimulatorList.target`, `machine`; `test-matrix` and `deps-outdated` read it from `mise.toml` text | B&C § Hard rules; TS § Simulator identity |
| `SIM_DEVICE_IOS` | This checkout's iOS simulator name, `<model> (<WORKTREE_TAG>)` in `mise.toml` | required for iOS | `SimulatorList.target` (`SimulatorEnsure`: build, run, shot, test, `sim-*`) | B&C § Hard rules; TS § Simulator identity |
| `SIM_DEVICE_VISIONOS` | This checkout's visionOS simulator name | required for visionOS | `SimulatorList.target` | B&C § Hard rules; TS § Simulator identity |
| `SIM_DEVICE_TYPE_IOS` | The model the iOS device is created from | required for iOS (by `test-matrix` when `APP_PLATFORMS` has iOS) | `SimulatorList.target`, `ShowcaseDisplay`; `test-matrix` reads it from `mise.toml` text | B&C § Hard rules; TS § Simulator identity |
| `SIM_DEVICE_TYPE_VISIONOS` | The model the visionOS device is created from | required for visionOS (by `test-matrix` when `APP_PLATFORMS` has visionOS) | `SimulatorList.target`; `test-matrix` reads it from `mise.toml` text | B&C § Hard rules; TS § Simulator identity |
| `SIM_DEVICE_TYPE_IPAD` | The iPad model for `test --device ipad` and the iPad showcase canvases | required for that device | `ShowcaseDisplay`, `ShowcaseSimulatorEnvironment` | B&C § `armador test` — options, banner, exit codes |
| `SIM_DEVICE_TYPE_DUO` | The iPhone Duo model for `test --device duo-cover/duo-inner` and the Duo canvases | required for that device | `ShowcaseDisplay`, `ShowcaseSimulatorEnvironment` | B&C § `armador test` — options, banner, exit codes |
| `DEST_MACOS` | The macOS `-destination`; iOS and visionOS destinations are composed from the resolved UDID instead | required for macOS | `BuildDestination` | B&C § Hard rules |
| `WORKTREE_TAG` | The checkout's tag in a device name; `--device` and the showcase build `<model> (<WORKTREE_TAG>)` from it | required for a non-iPhone `--device` or canvas | `ShowcaseSimulatorEnvironment` | B&C § Hard rules; TS § Simulator identity |

`WORKTREE_TAG` is itself a `mise.toml` template over two inputs armador never reads, listed under
*Outside armador's Swift sources*: exporting `WORKTREE_TAG` has no effect, `SIM_WORKTREE_TAG` overrides
it. A one-off `SIM_*` override is `SIM_OS_VERSION=<version> mise run …`; a lasting one is an edit to
`mise.toml`.

### Release

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `RELEASE_SCHEME` | The scheme a release archives | `APP_NAME` | `ReleaseConfig` (`archive`, `release-all`) | TF § Delivery model |
| `DEVELOPMENT_TEAM` | The signing team, passed to every archive and into `ExportOptions.plist`; account-specific, so it lives in the untracked `.env.local` that `[env]` loads | required by `archive`, `export` and `release-all` (also when blank) | `SigningTeam` (ReleaseCore), `ReleaseConfig` (`archive`, `export`, `release-all`) | TF § Signing team |
| `RELEASE_ARCHIVE_AUDIT_TASK` | The app's mise task (with fixed arguments) run after each platform's archive, platform appended | none (no audit) | `ReleaseHook` (`release-all`) | TF § App hooks |
| `RELEASE_UPLOAD_CHECK_TASK` | The app's mise task run once before anything is uploaded | none (no check) | `ReleaseHook` (`upload`, `upload-all`, `release-all`) | TF § App hooks |

## Set by the owner or the CI service, outside the repository

Account-specific values: the untracked `.env.local` or the CI service's variables, never a tracked file.

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `ASC_KEY_ID` | App Store Connect API key id; with `ASC_ISSUER_ID` it wins over the key file | the key file's `key_id` | `ASCCredentials` (`validate`, `upload`, `status`) | TF § Authentication |
| `ASC_ISSUER_ID` | App Store Connect issuer id, read only together with `ASC_KEY_ID` | the key file's `issuer_id` | `ASCCredentials` | TF § Authentication |
| `ASC_P8_PATH` | The `.p8` key for the environment route; without it altool searches its default folders and `status` cannot sign | none | `ASCCredentials` | TF § Authentication |
| `ASC_API_KEY_PATH` | The Fastlane-shaped key JSON, when the environment route is not used | the first `*.json` in `~/.appstoreconnect/private_keys/` | `ASCCredentials` | TF § Authentication |
| `XDG_CONFIG_HOME` | The folder holding the developer's own `armador/config.toml` (signing team, App Store Connect key, organisation, copyright); a variable above wins over the file | `~/.config` | `DeveloperConfig` (not yet read by any command) | `commands.md` § Setup & support files |
| `ASC_APP_ID` | The app's App Store Connect id; skips the lookup by `APP_BUNDLE_ID` | none (look the app up by bundle id) | `ReleaseConfig`, `ASCAppResolution` (`status`) | TF § Authentication; TF § The pipeline |

## Set by GitHub Actions, only read

armador never sets these. A run counts as a CI run for its session id when `GITHUB_RUN_ID` is set.

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `GITHUB_ACTIONS` | `true` on a GitHub runner: enables the stall annotation and `test-report --post` | not `true`: no annotation, nothing posted | `test` (stall watch), `test-report --post` | B&C § `armador test` — options, banner, exit codes; B&C § Test sessions and the session report |
| `GITHUB_RUN_ID` | The workflow run; its presence makes the session id `<run id>-<attempt>-<job>` | none (local session id) | `TestRunRecord.CIRun`, `TestSession`; required by `CICommentContext` | B&C § Test sessions and the session report |
| `GITHUB_RUN_ATTEMPT` | The run's attempt | `1` for the comment and the archive folder; empty in the session id | `TestRunRecord.CIRun`, `CICommentContext`, `ResultsArchivePlan` | B&C § Test sessions and the session report |
| `GITHUB_RUN_NUMBER` | Names the results-archive folder `<run number>-<attempt>` | a UTC timestamp | `ResultsArchivePlan` (`test --archive-results`) | B&C § Runner-local results archive |
| `GITHUB_JOB` | The job id: session id, run record, default `--job-name` | `job` for the comment | `TestRunRecord.CIRun`, `test-report --post` | B&C § Test sessions and the session report |
| `GITHUB_WORKFLOW` | The workflow's name | required by `test-report --post` | `TestRunRecord.CIRun`, `CICommentContext` | B&C § Test sessions and the session report |
| `GITHUB_REPOSITORY` | `<owner>/<repo>` the comment is posted to | required by `test-report --post` | `CICommentContext` | B&C § Test sessions and the session report |
| `GITHUB_EVENT_NAME` | The triggering event; a `pull_request*` event takes sha and branch from the event payload | empty | `CICommentContext` | B&C § Test sessions and the session report |
| `GITHUB_EVENT_PATH` | The event payload file: the PR number, head sha and head ref | none | `test-report --post` | B&C § Test sessions and the session report |
| `GITHUB_SHA` | The commit; required for an event that is not a pull request | required outside a PR event | `TestRunRecord.CIRun`, `CICommentContext` | B&C § Test sessions and the session report; TS § The PR comment — one per commit, every test job |
| `GITHUB_REF_NAME` | The branch; required for an event that is not a pull request | required outside a PR event | `TestRunRecord.CIRun`, `CICommentContext` | B&C § Test sessions and the session report |
| `GITHUB_HEAD_REF` | A pull request's head branch, when the payload names none | empty | `TestRunRecord.CIRun`, `CICommentContext` | B&C § Test sessions and the session report |
| `GITHUB_STEP_SUMMARY` | The step's summary file; each test run appends its section | none (no append) | `TestRunSummaryDestinations` (`test`) | B&C § After every run: the timing line, the near-allowance warning, the run summary |

## Set by mise and the system

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `MISE_PROJECT_ROOT` | The repository root every `build/` path and artifact hangs from | the working directory | `ReleaseLayout.fromEnvironment` (most commands), `clean-scratch` | B&C § Style, docs, housekeeping |
| `MISE_CONFIG_ROOT` | `clean-scratch`'s root when `--root` and `MISE_PROJECT_ROOT` are absent | the working directory | `clean-scratch` | B&C § Style, docs, housekeeping |
| `PATH` | Where `mmdr` and `tuist` are looked up before use, and where every child program is found | the process's own | `diagrams`, `manifest-check`, `Shell` | B&C § armador's `Shell`; DocC § Tasks |
| `PORT` | The local port `docs-serve` listens on | `8000` | `DocsServeInvocation` (`docs-serve`) | DocC § Tasks |

## Set by armador itself, for the programs it starts

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `DEVELOPER_DIR` | The pinned Xcode's developer folder: written to `.env.local` by `xcode-pin`, read back by the commands that resolve the toolchain, and handed to each child with `XCODE_VERSION` | required (no fallback) | `DeveloperDirectory`, `ToolchainEnvironment` (build, run, shot, test, docs, `sim-*`, …), `machine` | B&C § The Xcode pin: `xcode-pin` and `xcode-locate` |
| `GIT_TERMINAL_PROMPT` | Set to `0` on `git ls-remote` so a private or renamed repository cannot hang on a credential prompt | set by armador | `RemoteTags` (`deps-outdated`) | B&C § Style, docs, housekeeping |
| `TEST_RUNNER_SNAPSHOT_TESTING_RECORD` | swift-snapshot-testing's record mode, set from `--record-snapshots`; the `TEST_RUNNER_` prefix carries it past xcodebuild into the test process | cleared when the flag is absent | `TestProcessVariables`, `SnapshotRecordMode` (`test`, `snapshot-record`) | B&C § Recording flags |
| `TEST_RUNNER_REPLAY_RECORD_MODE` | Replay's record mode, set from `--record-replays` | cleared when the flag is absent | `TestProcessVariables`, `ReplayRecordMode` (`test`) | B&C § Recording flags |
| `TEST_RUNNER_ARMADOR_DUO_DISPLAY` | The iPhone Duo display, `cover` or `inner`, the app's UI tests make active with `XCUIDevice.hinge`, set from `--device duo-cover` or `duo-inner` (a Duo showcase canvas passes it too) | cleared on every other run | `TestProcessVariables`, `TestDevice` (`test`, `test-parts`, `showcase`) | B&C § `armador test` — options, banner, exit codes |

For one run, `test --device` and a showcase canvas also replace `SIM_DEVICE_TYPE_IOS` and `SIM_DEVICE_IOS`
with the iPad or Duo model and its name (`ShowcaseSimulatorEnvironment`), and `BUILD_ENV`'s pairs reach
`tuist` and `xcodebuild` only.

## Outside armador's Swift sources

These matter to an armador setup but no Swift source of armador names them; the test does not check
this section.

### Read by this repository's own tasks

Read by `mise/tasks`, for building and releasing armador itself; an app never sets them.

| Variable | Meaning | Default | Read by | In depth |
|---|---|---|---|---|
| `ARMADOR_SIGN_IDENTITY` | The Developer ID Application certificate's SHA-1 hash or full name, in `.env.local` | required | `release`, `release:notarize` | [`contributing/releasing.md`](../contributing/releasing.md) § One-time setup |
| `ARMADOR_NOTARY_PROFILE` | The `notarytool` keychain profile's name, in `.env.local` | required | `release`, `release:notarize` | [`contributing/releasing.md`](../contributing/releasing.md) § One-time setup |
| `ARMADOR_LINUX_TOOLCHAIN` | The Swift toolchain version of the Linux build | `6.4.0` | `linux`, `package-linux-musl`, `third-party` | [`contributing/releasing.md`](../contributing/releasing.md) § The workflows |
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
| `TUIST_DEVELOPMENT_TEAM` | `DEVELOPMENT_TEAM` for the app's Tuist manifests, which see only `TUIST_`-prefixed variables | none | the app's manifests | TF § Signing team |
| `GH_TOKEN` | The token `gh` posts the PR comment with | none | `gh` | B&C § Test sessions and the session report |
