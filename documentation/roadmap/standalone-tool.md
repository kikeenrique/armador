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
- [x] **Two later changes of the source are ported**: `axquery` reads the tree with manzanero, not AXe,
  and armador no longer folds or turns the Duo. The app's UI tests pose it with XCUITest, told which
  display by `ARMADOR_DUO_DISPLAY`; a parts file can narrow a run with `onlyTesting`.
- [ ] `blocked` **The source still changes.** Until the app armador came from migrates, each change it
  makes to its own copy is ported here by hand. Done when that app pins a published armador and its
  copy is deleted.

## The shared way of working

- [x] **`Support/wow.md` is written and approved**, the roadmap rules included (two files per feature,
  the log never repeats a commit, the log is rotated).
- [x] **The support files reach an app**: `support-write` installs, updates and removes them,
  `support-check` and `machine` report drift.
- [ ] `blocked` **The variable names, and a repository with two apps.** The owner decided to change
  nothing until an adopting app shows what is needed. On the table for then: `BUNDLE_ID_<scheme>` (for
  example schemes) dropped in favour of `--bundle-id`, or renamed `APP_BUNDLE_ID_<scheme>`;
  `SIM_DEVICE_TYPE_IOS` meaning the iPhone, which an app's own `mise.toml`, tasks and CI files also
  read. armador releases one app per repository; a second app would be a mise config environment
  (`mise -E <name>`, a `mise.<name>.toml` overriding the identity values; unverified with armador),
  plus a tag prefix if the two must release separately.
- [x] **One complete environment reference**, [`reference/environment.md`](../reference/environment.md),
  kept complete by a test that scans the sources.
- [x] **The file-header owner and notice come from the app**: `COPYRIGHT_OWNER`, with no default, and
  `COPYRIGHT_NOTICE`. An adopting app must set the owner, or the header commands stop.
- [x] **An unset `DEVELOPMENT_TEAM` stops `archive`, `export` and `release-all`** before anything is
  built.

## An app's layout

- [x] **`WORKSPACE_DIR`, `MODULES_DIR`, `APP_MODULE`, `BUILD_ENV` and `DOCC_SKIP_TARGETS`**, each with
  the behaviour so far as its default.
- [x] **`armador check-test-plans`** replaces the test suites that read an app's files.
- [x] **`commands-graph` works without armador's sources**, drawing tasks to subcommands only.
- [x] **The read-only commands ran in a real app** on 2026-12-09: one that has never used armador's
  build and test half, with its workspace in a subfolder and no test plans. `machine` verified the
  toolchain pin, and `support-check` listed the generated files the app lacks, as it should before a
  migration. The run found the four items below.
- [x] **The conventions an app follows are written down**, in
  [`reference/app-conventions.md`](../reference/app-conventions.md), from the code. `test-matrix`
  requires `target(name: unitTestsTargetName, …)` and three sibling names in
  `Tuist/ProjectDescriptionHelpers`; the owner decided this and the like stay conventions: an app adapts
  where its difference is a habit, and armador changes only for a real property of an app. A looser
  parser and reading `tuist graph` were both set aside.
- [x] **The owner decided which conventions an app must meet.** Every app declares all four test
  kinds, with at least one test of each. A kind has one target. A showcase plan keeps its macOS
  configuration: every app covers macOS, or will. The platforms are the exception: armador cannot
  force them on every app.
- [x] **An app declares its platforms with `APP_PLATFORMS`**; unset, every platform armador knows. It
  sets the baseline of `test-matrix` and its columns, the simulator pins `mise.toml` must carry, the
  runtimes `machine` requires, and the default of `--platforms` in `release-all` and `upload-all`,
  which refuse a platform outside the set. This also settles the release default of step 11.
- [x] **Every command that takes one platform refuses a platform outside `APP_PLATFORMS`**, before it
  does any work. `test-parts` refuses when the app has no iOS.
- [x] **The owner decided armador declares no configuration of its own.** `armador generate` runs
  `tuist generate` and gathers what armador needs into one generated, untracked file: the app's
  facts from the Tuist manifests (`tuist dump project|workspace|config`), its tasks and its few
  `[env]` values from mise. Secrets stay in the environment and never enter the file. A Tuist plugin
  was considered and set aside: one armador command fits better.
- [x] **The mechanism was tried on a second app**, reading only. `tuist dump` of its project,
  workspace and config needs no installed dependencies, takes about half a second, and changes nothing
  in the checkout; `tuist graph` fails until the dependencies are installed. The dump gives the
  project and workspace names, the organisation name, the workspace's project paths, and every target
  with its product type, bundle id, destinations and deployment targets. `mise tasks ls --json` gives
  every task. That app declares no scheme (Tuist generates them), carries four targets of product
  `app`, and holds a second project the workspace lists, which needs its own dump.
- [x] **The mechanism was tried on the app armador came from**, reading only: one project with no
  `Workspace.swift`, 76 targets of which 14 build an app (the app, the examples, the test hosts), 30
  declared schemes, no organisation name. Its app target is not named after the project, so "the `app`
  target named as the workspace" does not identify the app; the scheme named after the project does.
- [ ] `owner` **The rules that turn the dump into armador's values**, before building it. Agreed: the
  platforms are the destinations of the targets a scheme builds, and Tuist's generated scheme names
  serve when the app declares none. Open: whether armador has "the app" at all, or works on schemes
  with the one named after the project as the default; and where the developer's own facts live (the
  team, the store credentials, the organisation and copyright owner), for which the owner proposes
  one configuration per developer, outside every repository.
- [x] **`armador generate` gathers the facts**, beside the old variables: it dumps the workspace, the
  config and each project, lists the mise tasks, and writes `build/armador.json` with a stamp of its
  inputs; a missing or stale file says to run `mise run generate`. A scheme resolves to its targets,
  platforms, bundle id and test targets by kind; a destination armador does not support is kept by
  name. The per-developer file `~/.config/armador/config.toml` is parsed, with the environment taking
  precedence. Gathering was tried on both apps with `--gather-only`; `tuist generate` itself was not
  run, and no command reads the facts yet.
- [x] **Every command reads the gathered facts; thirteen app variables are gone**: the app's name,
  bundle ids, module, platforms, the Tuist and modules folders, the macOS test scheme, the release
  scheme, the two hook variables and the two copyright ones. The Tuist folder is found at the root or
  one level down. A command checks that its scheme builds for the platform asked. The release hooks
  are the tasks `release-archive-audit` and `release-upload-check`, run when the app defines them.
  `armador developer-config` shows where each developer setting comes from and `--init` writes the
  template. The Xcode version stays in `mise.toml`, by the owner's decision.
- [x] **What the switch left is closed**: the conventions page, four specs and the shared ways of
  working describe the gathered facts; the store key is read from the developer file after the
  environment, never pairing the file's issuer with the environment's key; `test` given a scheme
  checks that scheme.
- [x] **armador has no developer file of its own**, by the owner's decision: `developer-config`, the
  parser and `~/.config/armador/config.toml` are removed. The team (`DEVELOPMENT_TEAM`) and the
  copyright owner and notice (`COPYRIGHT_OWNER`, `COPYRIGHT_NOTICE`) are set once in the developer's
  own mise configuration; the app's Tuist organisation name wins for the copyright owner. The store
  key is found in the environment, then in Apple's standard key folder.
- [ ] `owner` **An app's own header template.** The header check finds and replaces only a header of
  the fixed shape and takes the year from it, so a free Tuist template would be stacked on every run.
  It needs the template matched as a pattern, its macros as wildcards and the year captured: a design
  to decide, and no app sets a template today.
- [ ] `owner` **The variables with no gathered source**: the simulator models, `BUILD_ENV` and
  `DOCC_SKIP_TARGETS` stay in the app's `mise.toml` until decided.
- [x] **First real run of the gathered configuration, in a second app**: `armador generate` ran Tuist's
  generation and wrote the facts, finding the Tuist folder one level down by itself; `build macos`
  built the default scheme; `build visionos` was refused with the scheme and its platforms named;
  `test ios` created the simulator and reached `xcodebuild`, which refused the scheme. Five findings
  follow.
- [ ] `ready` **The schemes are read from what Tuist generated, not inferred.** With no scheme declared,
  armador assumed the scheme of a target runs the tests that depend on it. Tuist groups by name
  instead: test targets named `<X>Tests` and `<X>UITests` go into a scheme `X`, which exists even when
  no target is named `X`, and the scheme of the app target has no test action. The generated
  `.xcscheme` files say which scheme tests what; `generate` has just written them.
- [ ] `ready` **The stamp misses helpers kept beside the Tuist folder.** With the manifests one level
  down and `Tuist/` at the root, the helpers and `Tuist/Package.swift` are not among the stamp's
  inputs, so a change to them does not make the facts stale.
- [ ] `ready` **`generate` does not install the dependencies.** `tuist generate` fails until
  `tuist install` has run; `generate` runs it first, or says so.
- [ ] `ready` **`DEST_MACOS` has no default.** A build stops asking for it; `platform=macOS,arch=arm64`
  serves on every current Mac.
- [ ] `ready` **The lowest Tuist that works is stated and checked.** With Tuist 4.213 `tuist xcodebuild
  --verbose` still prints formatted output, and armador's filter then reports the build "incomplete"
  although it succeeded; with 4.217 it works. `machine` checks the version.
- [ ] `owner` **An app whose generation needs a variable of its own.** The second app generates only
  with an app-specific variable exported, and it cannot be set for every task: its package manifest
  reads it too, and the package tasks need it off. Proposed: the app's own `generate` task exports it
  and then calls `armador generate`, so armador learns nothing about it; the same holds for a step
  the app runs before generating, such as rendering its icons.
- [ ] `owner` **An app's preparation before a test run.** The second app boots its simulator itself,
  copies a data profile to a folder named by the time, and passes that path to the tests through the
  environment. A task run before the tests is not enough: it has to hand variables back. Proposed: a
  task of a fixed name, `test-prepare`, given the scheme and the destination, whose `KEY=VALUE` lines
  on standard output armador passes to the test run.
- [ ] `owner` **armador and a simulator's life.** The second app's rule is that a test run never boots
  a simulator cold and never shuts one down. To check what armador does today against that rule,
  and to read the simulator's OS version from the app in every case.
- [ ] `owner` **Release hook arguments.** The second app's audit task takes the platform and the
  products; the fixed-name hook passes only the platform.
- [ ] `owner` **`showcase all` still runs every canvas**, also those of a platform the app does not
  have, and reports them as failed. Whether `all` means the app's platforms only is the owner's call.
- [x] **The two test checks read the app's tree one way.** A folder is a module only when it holds
  `Sources/`, and the helpers folder is read with its subfolders, in `check-test-plans` and
  `test-matrix` alike. `test-matrix` names a missing modules folder. A comment that mentions
  `skippedTests` no longer fails `check-test-plans`.
- [x] **`test-parts` checks the parts file it is given**, under any name, before a simulator starts.
- [x] **`check-test-plans` fails in an app with test targets and no `.xctestplan`**, and stays so by
  the owner's decision: an app has at least a default plan. Adding the plans is part of an app's
  migration.
- [x] **`commands-graph` names the missing commands page** and what it must hold, where it gave a raw
  file error.
- [x] **A failed generated-files check exits 1 without the usage text**, in `machine` and
  `support-check`.
- [x] **A failed upload check, a refused release and a version outside its limits exit 1** without
  the usage text, by the owner's decision. Missing configuration (`APP_NAME`, `BUILD_ENV`, the team)
  and bad arguments stay usage errors, exit 64. None of the three was run: each needs a real release.
- [x] **`commands-graph` names a missing `mise/tasks` folder**, where it gave a raw file error.
- [ ] `owner` **One build and one test run of the local binary in that second app.** Not yet tried:
  `tuist` given the workspace folder, and `BUILD_ENV` reaching `tuist` and `xcodebuild`. It writes
  build output in the checkout and may create a simulator. Waits on the owner's word. Done when one
  `armador build` and one `armador test` pass there.
- [ ] `blocked` **The same build and test run in the app armador came from.** Waits on that app's
  pending merge.
- [ ] `blocked` **Which paths follow `WORKSPACE_DIR`.** The code-style default paths, the `--manifests`
  default of `test-matrix` and the plans and manifests `check-test-plans` reads are taken from the
  repository root. An app with its workspace in a subfolder can keep `Tuist.swift` and `Tuist/` at the
  root, so the rule is decided by the build and test run above. The plans are a known contradiction:
  the testing spec wants them beside `Project.swift`, and both checks read them at the repository root.
- [x] **`modules-graph` names the app module's catalog**, not `Application.docc`.

## The first release

- [x] **Licence, version and archives.** MIT, `ThirdParty/` with the dependencies' texts and those of
  the Static Linux SDK's C libraries, `armador --version`, and three archives (macOS on Apple silicon,
  static Linux for both architectures) that pass `mise run smoke-test`.
- [x] **The release lane is written**: `mise run release`, `release:ci`, `release:notarize`, the two
  workflows and [`contributing/releasing.md`](../contributing/releasing.md).
- [x] **The package compiles for Linux**: `mise run linux` builds it with the Static Linux SDK, and its
  tests pass on glibc Linux.
- [ ] `owner` **Release `v0.1.0`.** On hold by the owner's decision; not scheduled. Needs the public
  repository as `origin`, the two signing values in `.env.local`, and `mise run release v0.1.0` from the owner's terminal. Nothing of
  the lane has run: the workflows, the draft, signing, notarization and publication are first exercised
  here.
- [ ] `blocked` **The Homebrew formula.** A draft with placeholder checksums sits uncommitted in the
  tap's checkout; it is filled from the release's `SHA256SUMS`.
- [ ] `blocked` **Run the x86_64 Linux binary.** It is inspected, never executed, on the owner's Mac;
  the release workflow runs it on a native runner.
- [x] **The Static Linux SDK's libraries have no separate notice file** at their recorded versions.
- [x] **curl's three per-file licence texts are included**, since which of its files are linked was
  not determined.
- [ ] `kept` **The source headers say "All rights reserved"** beside the MIT `license`, by the owner's
  decision for `0.1.0`.

## Adoption

- [ ] `blocked` **Migrate the apps**, one at a time, each pinning a published armador: the pin, the
  `postinstall` that runs `armador support-write`, its `[env]` values (`APP_NAME`, `APP_PLATFORMS`,
  `COPYRIGHT_OWNER` and the rest of `reference/environment.md`), the four test kinds with at least one
  test each, one target per kind, its test plans, and `@.armador/wow.md` in its `AGENTS.md`. Waits on
  the release. Done when each app's `machine`, `check-test-plans` and `test-matrix --check` pass.
- [ ] `blocked` **The first tag-first release of an app** through the merged flow; it has shipped none.

## Platform coverage

- [x] **Investigated what tvOS and watchOS need** (the plan, step 11): tvOS is close, watchOS is far.
- [ ] `owner` **The remaining platform decisions** the plan lists under step 11: one platform set or
  two, one runtime pin or one per platform, the tvOS test scheme, and how a watch app is modelled. The
  default platforms of a release are settled by `APP_PLATFORMS`.
- [x] **The tvOS and watchOS facts were checked** against Apple's tools and documentation and Tuist's
  source; the plan, step 11, lists what is confirmed and what only a real run settles.
- [ ] `blocked` **tvOS, first slice**: one UI-test run through `armador test`, about 15 sites. Waits on
  the decisions above. The app's UI tests must be written for focus and the remote: `tap()` does not
  exist on tvOS.
- [ ] `blocked` **tvOS run, screenshots, snapshots and release**, then **watchOS**. Done when a
  UI-test run passes through armador on each of the five platforms.
