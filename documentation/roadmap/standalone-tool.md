---
feature: armador as a standalone tool with a shared way of working
branch: main
---
# armador as a standalone tool

The design, the decisions and each step's result are in
[the plan](../plans/2026-12-05-extraction-and-shared-wow.md). This board holds the state of the work:
what is done, and what is open and on whom it waits. Item states are those of
[`ways-of-working.md`](../ways-of-working.md) § Roadmap item states.

## Extraction and history

- [x] **The import and the wash.** The history of armador is here, washed of the app's names and
  identifiers, with one author identity.
- [x] **The privacy gate.** `mise run check:secrets` and `check:identifiers` scan every commit.
- [x] **The app's values are configuration.** armador names no app; an app describes itself in its
  `mise.toml [env]`.
- [x] **The diverged copy is merged.** The tag-first release flow (`tag`, `release-all`, `retain`,
  `upload-all`) with its gate, its build records and its two app hooks.
- [x] **The documents the sources cite are here**: the four specs, the command index, the gotchas, the
  documentation convention and nine decision records.

## The shared way of working

- [x] **`Support/wow.md` is written and approved**, the roadmap rules included (two files per feature,
  the log never repeats a commit, the log is rotated).
- [x] **The support files reach an app**: `support-write` installs, updates and removes them,
  `support-check` and `machine` report drift.
- [ ] `owner` **Unify the variable names before the first release.** Proposed: `BUNDLE_ID_<scheme>`
  becomes `APP_BUNDLE_ID_<scheme>` now; `SIM_DEVICE_TYPE_IOS` (which means the iPhone), `DEST_MACOS` and
  `WORKTREE_TAG` after checking whether an app's own manifests and tasks read them.
- [ ] `ready` **One complete `[env]` reference.** The variables are described across
  `specs/build-and-commands.md`, `specs/testflight-delivery.md` and `specs/testing-strategy.md`; one
  table, and a test that fails when a variable read in the sources is missing from it.

## An app's layout

- [x] **`WORKSPACE_DIR`, `MODULES_DIR`, `APP_MODULE`, `BUILD_ENV` and `DOCC_SKIP_TARGETS`**, each with
  the behaviour so far as its default.
- [x] **`armador check-test-plans`** replaces the test suites that read an app's files.
- [x] **`commands-graph` works without armador's sources**, drawing tasks to subcommands only.
- [ ] `owner` **Run the local binary inside a real app.** Everything in this section is tested on
  fixtures only. Read-only commands first (`machine`, `check-test-plans`, `commands-graph --check`,
  `support-check`), nothing committed in the app. Waits on the owner naming the checkout.
- [ ] `blocked` **Which paths follow `WORKSPACE_DIR`.** The code-style default paths, the `--manifests`
  default of `test-matrix` and the plans and manifests `check-test-plans` reads are taken from the
  repository root. An app with its workspace in a subfolder can keep `Tuist.swift` and `Tuist/` at the
  root, so the rule is decided by the run above.
- [ ] `ready` **The help text and two doc examples of `modules-graph`** still say `Application.docc`
  where the module is `APP_MODULE`.

## The first release

- [x] **Licence, version and archives.** MIT, `ThirdParty/` with the dependencies' texts and those of
  the Static Linux SDK's C libraries, `armador --version`, and three archives (macOS on Apple silicon,
  static Linux for both architectures) that pass `mise run smoke-test`.
- [x] **The release lane is written**: `mise run release`, `release:ci`, `release:notarize`, the two
  workflows and [`contributing/releasing.md`](../contributing/releasing.md).
- [ ] `owner` **Release `v0.1.0`.** Not scheduled. Needs the public repository as `origin`, the two
  signing values in `.env.local`, and `mise run release v0.1.0` from the owner's terminal. Nothing of
  the lane has run: the workflows, the draft, signing, notarization and publication are first exercised
  here.
- [ ] `blocked` **The Homebrew formula.** A draft with placeholder checksums sits uncommitted in the
  tap's checkout; it is filled from the release's `SHA256SUMS`.
- [ ] `blocked` **Run the x86_64 Linux binary.** It is inspected, never executed, on the owner's Mac;
  the release workflow runs it on a native runner.
- [ ] `ready` **NOTICE files of the Static Linux SDK's libraries** were not looked for; and the SDK's
  component list gives no version for BoringSSL and bzip2, taken from its public build script.
- [ ] `kept` **The source headers say "All rights reserved"** beside the MIT `license`, by the owner's
  decision for `0.1.0`.

## Adoption

- [ ] `blocked` **Migrate the apps**, one at a time, each pinning a published armador: the pin, the
  `postinstall` that runs `armador support-write`, the `[env]` values, and `@.armador/wow.md` in its
  `AGENTS.md`. Waits on the release.
- [ ] `blocked` **The first tag-first release of an app** through the merged flow; it has shipped none.

## Platform coverage

- [ ] `ready` **tvOS and watchOS.** Find out whether armador can drive those simulators and their UI
  tests today, then add what is missing. Done when a UI-test run passes through armador on each of the
  five platforms.
