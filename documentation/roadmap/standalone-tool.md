---
feature: armador as a standalone tool with a shared way of working
branch: main
---
# armador as a standalone tool

Archive: [`archive/standalone-tool/`](archive/standalone-tool/README.md) — the done items and log of every
merged branch.

The design, the decisions and each step's result are in
[the plan](../plans/2026-12-05-extraction-and-shared-wow.md). This board holds the open work, in the
order it is to be done, and on whom each item waits; what is done is in the archive, and the items done
since the last rotation stand at the end until the next close-out rotates them. Item states are those of
[`ways-of-working.md`](../ways-of-working.md) § Roadmap item states.

## Next: release v0.1.1

- [ ] `owner` **Release `v0.1.1`.** The fixes below are local. The owner pushes, CI confirms, and the
  owner runs `mise run release v0.1.1`, preceded by a rehearsal, which also tries the rehearsal's kept
  state.

## After the release, v0.1.0

- [x] **The Homebrew formula in the tap.** The owner pushed the tap; `brew install armador` installs
  `0.1.0` from it and `brew test armador` passes: the version, `support-write` and `support-check`
  through the `bin/` link. A machine that also has armador through mise runs the mise one by name, since
  mise's shims come first in the path.
- [x] **The second app's session is told the pin**, with what `v0.1.0` holds and what does not fit that
  app's layout yet.

## A second real run in an app

- [ ] `owner` **A second real run in an app, with the local binary**: `machine`, a full `generate`, a
  build and a test run. The first real run worked as far as `generate`, a macOS build and a platform
  refusal, and its five findings are fixed; this run tries the fixes for real. It is also the first run
  of the developer's file, of the team handed to Tuist, of `tuist install` inside `generate`, of the
  Tuist version check, and of the paths that follow the Tuist folder (the code-style defaults,
  `test-matrix` and `check-test-plans`), all changed since the first run. The owner runs it, or gives
  the word.

## Adoption

- [x] **The second app's switch.** It pins `0.1.0`, takes the shared tasks from `support-write`, tests
  through a test scheme and plan, and has removed its bundled copy of armador. Its release dry run
  passed on both of its platforms with no tag, upload or publication: `machine`, `archive`, the audit
  hook, `export` and `validate`. Until it adopts the four test kinds and the module folders,
  `check-test-plans` and `test-matrix --check` fail there.
- [ ] `blocked` **A real run in the app armador came from**, on that app's pending merge, then its
  migration. Its layout has no `Workspace.swift`, untried with the scheme files. Until it pins a
  published armador and deletes its copy, each change it makes to that copy is ported here by hand.

## Found by the first real use of `v0.1.0`, for `v0.1.1`

The second app pinned `0.1.0` and ran it: `mise install`, the generated files, `generate` with the team
reaching Tuist, `machine`, and `test` on a test plan beside `Workspace.swift` all work.

- [ ] `ci` **`archive` no longer echoes the signing team in clear.** The echoed command and an error show
  the team and altool's key and issuer ids as `[REDACTED]` and the home folder as `~`; the program
  receives its arguments unchanged.
- [ ] `ready` **xcodebuild prints the signing team in its own output.** It prints its command line and
  its command-line build settings, team included, and armador does not filter that. To be observed in a
  real archive and decided.
- [ ] `owner` **A lone `archive` does not run the `release-archive-audit` hook**; only `release-all`
  does. Whether `archive` runs it too, or prints that the audit is still to run.
- [ ] `ci` **`archive`, `export` and `release-all` check the Xcode version.** With `XCODE_VERSION` set,
  they ask the Xcode at `DEVELOPER_DIR` for its version and stop with `machine`'s line on another one.
- [ ] `ci` **The generated tasks' descriptions list every option their commands accept**, the
  `archive` task's `--micro` included; eight tasks changed.
- [ ] `ci` **`machine` prints a line for the generated-files check when it passes.**
- [ ] `ci` **A change in `mise.toml` or a task file prints one note and the command goes on.** A change
  in a Tuist manifest still stops. A facts file written by `0.1.0` is refused once and regenerated.
- [x] **An app's own step before generating**, decided: no hook. An app keeps its own task that runs
  its step and then `armador generate`.
- [ ] `ready` **A failed run's `build/TestSummary.md` can grow very large**, about 90 KB in that app.
  Only the Build errors table can carry warnings, and only in build-for-testing mode, capped at 20 rows
  with messages at full length; the Failed tests table has no row cap and full-length messages. To do:
  get the file's shape from the app, then cap message length and the failed-tests rows, with a count of
  what is left out.
- [ ] `ready` **`xcode-pin` is optional in the documented `postinstall` hook.** It rewrites only its own
  `DEVELOPER_DIR` line in `.env.local`; an app runs it from the hook or by hand. The documentation
  says so in one sentence.
- [ ] `ready` **A log message names a flag that does not exist.** `Sources/armador/RetainCommand.swift`
  logs `--skip-github`; the flag is `--skip-git-hub`.
- [x] **The shared rules say release tasks have no default platform**, decided: the rule stands as
  written; `release-all` and `upload-all` taking every platform of the scheme is what "all" says, not a
  default platform. Nothing changes.

## Can be done now

- [ ] `ci` **CI skips a documentation-only change.** `ci.yml` filters both triggers by path: a change to
  only `documentation/`, `README.md`, `license`, `.gitignore` or `ThirdParty/` starts no run, while
  `documentation/reference/environment.md` (read by a test) and `Support/` still run it. A
  documentation-only push starting no run and a source push starting one confirm it.

- [ ] `ci` **A rehearsal's kept state is no longer taken for a release's.** The kept state records its
  source (local archive or draft) and a run in the other mode discards it. The notarize task is read
  through, not run; the next release's rehearsal confirms it.
- [ ] `ready` **armador and a simulator's life.** An app's rule is that a test run never boots a
  simulator cold and never shuts one down. Read what armador does today against that rule and report;
  also whether the simulator's OS version is read from the app in every case.
- [ ] `ready` **Release audit hook arguments.** The `release-archive-audit` hook passes only the
  platform; the second app's audit task also takes the products.
- [ ] `ready` **The bundled `lib/` path is unexercised.** The `v0.1.0` macOS binary has no `lib/` and
  its only non-system rpath is `@loader_path`. `package` creates `lib/` and adds `@loader_path/lib`
  before signing only when `swift-stdlib-tool` copies a runtime, which the build did not need so far;
  that branch has never run for a release. If a macOS archive ever bundles runtimes, check the rpath, the
  signing of `lib/*.dylib` and the formula's install of `lib/` once.
- [ ] `ready` **The pin on Linux.** The pin `"github:kikeenrique/armador" = "0.1.0"` is tried on macOS
  arm64 only; on Linux, mise picking the musl archive of the machine's architecture and the binary
  finding its support bundle there are untried.

## Decisions

- [ ] `owner` **The last values an app sets**: `BUILD_ENV`, `DOCC_SKIP_TARGETS` and the simulator
  models (`SIM_DEVICE_TYPE_IOS` and the like) stay in the app's `mise.toml` until decided.
- [ ] `owner` **The platforms** the plan lists under step 11: tvOS and watchOS (one platform set or
  two, the tvOS test scheme, how a watch app is modelled) and the runtime pin (one, or one per
  platform).
- [ ] `kept` **The source headers say "All rights reserved"** beside the MIT `license`, by the owner's
  decision for `0.1.0`.
- [ ] `owner` **The scope of `showcase all`.** It runs every canvas, also those of a platform the app
  does not have, and reports them as failed. Whether `all` means the app's platforms only.
- [ ] `owner` **An app's own header template.** The header check finds and replaces only a header of
  the fixed shape and takes the year from it, so a free Tuist template would be stacked on every run.
  It needs the template matched as a pattern, its macros as wildcards and the year captured; no app
  sets a template today.
- [ ] `owner` **The four test kinds in an app that lacks some**: whether such an app adds them, as
  decided so far, or armador accepts fewer.
- [ ] `owner` **What still assumes manifests at the repository root.** The code-style default paths, the
  helpers and plans of `test-matrix` and what `check-test-plans` reads now follow the Tuist folder.
  Three things remain, each changing behaviour: the header and category rules recognise a manifest only
  at the top level, so a manifest one level down gets the app's header; `manifest-check` runs without
  the facts and reads root paths; and the plans of a workspace of several projects are read beside
  `Workspace.swift`, where the testing spec wants them beside each `Project.swift`.

## Later

- [ ] `blocked` **CI's Linux tests on aarch64**, on an aarch64 Linux build of the pinned xcsift: until
  one is published, mise cannot install it on `ubuntu-26.04-arm`, so `build-test-linux` runs on x86_64
  only.
- [ ] `blocked` **The remaining two apps' migration**, after the second app's: each pins a published
  armador, runs `support-write`, adds the four test kinds, its test plans and `@.armador/wow.md` in its
  `AGENTS.md`. Done when each app's `machine`, `check-test-plans` and `test-matrix --check` pass.
- [ ] `blocked` **Two apps of one repository releasing separately** (a tag prefix): untried, until a
  repository needs it.
- [ ] `blocked` **The first tag-first release of an app** through the merged flow; it has shipped none.
- [ ] `blocked` **tvOS, first slice**, on the platform decisions: one UI-test run through
  `armador test`, about 15 sites. The app's UI tests must be written for focus and the remote: `tap()`
  does not exist on tvOS.
- [ ] `blocked` **tvOS run, screenshots, snapshots and release**, then **watchOS**. Done when a
  UI-test run passes through armador on each of the five platforms.

## Done since the last rotation

- [x] **The first push of `main`, and CI on it.** The owner pushed; the first CI run passed on the
  macOS runner: the tasks validate, the build has no warnings, 146 + 943 tests pass.
- [x] **CI's Linux job** (`build-test-linux`): the build and tests, natively on x86_64 Linux in the
  `swift:6.4.0-resolute` container. Its first CI run passed: mise installs the pinned xcsift there, the
  tasks validate, the build has no warnings, 146 + 943 tests pass with the real xcsift on the path.
- [x] **Run the x86_64 Linux binary.** It is inspected, never executed, on the owner's Mac; the release
  workflow runs it on a native x86_64 runner, and that run passed: `--version`, `support-write` and
  `support-check` through a `bin/` link.
- [x] **The release workflow run without releasing** (`gh workflow run release.yml --ref main`). Its
  first run built both Linux archives and failed to find them in its own artifact; with that fixed, the
  second run passed whole: both Linux binaries run natively on x86_64 and aarch64 runners, the macOS
  job tests, packages and smoke-tests, and the three archives match their checksums. It creates no
  release and no tag. Not covered by it: the Developer ID signature and notarization, which happen on
  the owner's Mac.
- [x] **The first release, `v0.1.0`**, published on the public repository (not a draft, not a
  prerelease) at the commit `main` points to. The whole `mise run release v0.1.0` ran in one go: scans,
  tag, atomic push of `main` and the tag, the workflow's draft, signing, notarization, publication and
  the check of what the public downloads. The assets are the three archives and `SHA256SUMS`, and the
  archives match it. The downloaded macOS binary is Developer ID signed with the hardened runtime and a
  timestamp, and Gatekeeper reports "Notarized Developer ID".
- [x] **The mise pin an app uses, documented** in the README and the app conventions:
  `"github:kikeenrique/armador" = "0.1.0"` in `[tools]`. Tried with mise 2026.12.6 on macOS arm64: mise
  picks `armador-aarch64-apple-darwin.tar.gz`, installs it in about two seconds, `armador --version`
  prints `armador 0.1.0`, and `armador support-write` writes the thirteen generated files in an empty
  folder, which `support-check` reports current. The pin on Linux is untried (open item above).
