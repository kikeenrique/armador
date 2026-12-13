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

## Next: the first release, v0.1.0

- [ ] `owner` **The first release, `v0.1.0`**, not a release candidate: the owner's decision. Every
  step of the lane has run at least once: the release workflow without releasing (done, below), and the
  signature and notarization, rehearsed for `0.1.0` with `mise run package` and
  `mise run release:notarize v0.1.0 --local --no-publish`: a Developer ID signature with the hardened
  runtime and a timestamp, accepted by the notary service, which Gatekeeper reports as "Notarized
  Developer ID", and the signed archive passes the smoke test; nothing was released. What has never run
  is the whole `mise run release v0.1.0` in one go: the tag, the atomic push, the wait for the
  workflow's draft and the publication. The owner runs it from the owner's own terminal.
- [ ] `kept` **The source headers say "All rights reserved"** beside the MIT `license`, by the owner's
  decision for `0.1.0`.

## Right after the release

- [ ] `blocked` **The mise pin an app uses, documented**, on the release: the `github:` backend with
  the release tag. Once a release exists, the pin is tried, to verify that mise picks the macOS arm64
  archive.
- [ ] `blocked` **The Homebrew formula in the tap**, by hand, on the release. A draft with placeholder
  checksums sits uncommitted in the tap's checkout; it is filled from the release's `SHA256SUMS`.
- [ ] `blocked` **The second app's session is told the pin**, on the release and the documented pin.

## A second real run in an app

- [ ] `owner` **A second real run in an app, with the local binary**: `machine`, a full `generate`, a
  build and a test run. The first real run worked as far as `generate`, a macOS build and a platform
  refusal, and its five findings are fixed; this run tries the fixes for real. It is also the first run
  of the developer's file, of the team handed to Tuist, of `tuist install` inside `generate`, of the
  Tuist version check, and of the paths that follow the Tuist folder (the code-style defaults,
  `test-matrix` and `check-test-plans`), all changed since the first run. The owner runs it, or gives
  the word.

## Adoption

- [ ] `blocked` **The second app's switch**, on the release: the shared tasks written by
  `support-write`, its test scheme and plan, a release dry run, and its bundled copy of armador
  removed. Its own side is ready (Tuist and xcsift pinned, one package-manifest shape, the audit task
  renamed); until it adopts the four test kinds and the module folders, `check-test-plans` and
  `test-matrix --check` fail there.
- [ ] `blocked` **A real run in the app armador came from**, on that app's pending merge, then its
  migration. Its layout has no `Workspace.swift`, untried with the scheme files. Until it pins a
  published armador and deletes its copy, each change it makes to that copy is ported here by hand.

## Can be done now

- [ ] `ready` **A rehearsal's kept state can be taken for a release's.**
  `release:notarize --local --no-publish` leaves its signed files under `tmp/dist/<version>/notarize/`;
  a later real `release:notarize` for the same version reuses them instead of downloading the draft's
  archives, and stops because `SHA256SUMS` lacks the Linux archives. The fix: the kept state records
  whether it came from `--local`, and a run in the other mode discards it. Worked around for `0.1.0` by
  deleting the folder.
- [ ] `ready` **armador and a simulator's life.** An app's rule is that a test run never boots a
  simulator cold and never shuts one down. Read what armador does today against that rule and report;
  also whether the simulator's OS version is read from the app in every case.
- [ ] `ready` **Release audit hook arguments.** The `release-archive-audit` hook passes only the
  platform; the second app's audit task also takes the products.

## Decisions

- [ ] `owner` **The last values an app sets**: `BUILD_ENV`, `DOCC_SKIP_TARGETS` and the simulator
  models (`SIM_DEVICE_TYPE_IOS` and the like) stay in the app's `mise.toml` until decided.
- [ ] `owner` **The platforms** the plan lists under step 11: tvOS and watchOS (one platform set or
  two, the tvOS test scheme, how a watch app is modelled) and the runtime pin (one, or one per
  platform).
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
