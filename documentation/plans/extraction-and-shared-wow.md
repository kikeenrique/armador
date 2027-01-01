# Plan: armador as a standalone tool with a shared way of working

> **Note, 2026-12-12:** the configuration design below (the app's values as variables in the `[env]`
> table of its `mise.toml`, `APP_NAME` and the rest) is overtaken by three decision records:
> [ADR-0010](../decisions/0010-armador-declares-no-configuration.md) (armador declares no
> configuration; `generate` gathers the app's facts into one file),
> [ADR-0011](../decisions/0011-armador-works-on-schemes.md) (armador works on schemes) and
> [ADR-0012](../decisions/0012-developer-values-in-armadors-own-file.md) (the developer's values live in
> armador's own file). Where this plan and those records differ, the records and the specs hold.

- Date: 2026-12-05
- Status: steps 1 to 10 done, with step 6's follow-ups listed under it: `v0.1.0` to `v0.1.9` are
  released, and the second app pins the published armador; its session reports its tests and
  tag-first releases for iOS and macOS, upload included, run with it, and a third app's session reports
  its first release. Step 11 investigated and its
  default-platform question settled (first by `APP_PLATFORMS`, now by the default scheme's platforms);
  watchOS is built as a test-and-build platform and released in `v0.1.3`; tvOS is
  built and tested, by a fourth app's report of its own runs, its launch and its screenshot are seen in
  a run there, and its release and snapshots are written with no run seen. What is open, and on whom it
  waits, is on the board [`../roadmap/standalone-tool.md`](../roadmap/standalone-tool.md)
- Authors: the human owner (decisions), laia-LLM (survey and drafting)

## Goal

One armador and one way of working (WoW) for every Apple app that adopts it. Until now armador was
developed inside an app's repository and copied by hand into others, and the WoW was written into each
app's `AGENTS.md`. Both drifted. This repository becomes the only home of the tool and of the shared
WoW.

## Final design

### The tool

- armador lives in this repository, which is public. It starts from the most complete existing copy,
  with the additions made in a diverged copy merged back.
- An app's configuration is the `[env]` table of its own `mise.toml`, for the simulator matrix and the
  Xcode pin. The app's name, and the workspace, project, scheme, artifact and folder names that derive
  from it, come from its Tuist manifests, as the note above says. The first design had a separate
  `armador.toml`; reading the sources showed every existing setting already arrives through the
  environment, so a second file and a parser for it would duplicate that.
- armador ships as a prebuilt binary in a GitHub release. An app pins the version in its `mise.toml`
  through mise's `github:` backend. No app builds armador in its `postinstall` hook.

### History

- The history of the tool is imported from the private repository it was developed in, not started
  from zero. Only the tool's folder is taken; changes to the app in the same commits are left behind.
- The imported history is washed before it is published:
  - each commit message is replaced from a per-commit map: the subject stays, and the body keeps only
    the reasoning about the tool;
  - tool-added trailers are stripped;
  - app-specific identifiers are replaced by placeholders in every old version of the files.
- The unwashed import is kept in a separate scratch repository, never as a branch of this one, so no
  push from this repository can carry it.
- The source repository's own history is not touched.
- Import and wash are repeatable. Running them again after new commits land in the source gives the
  same public history plus the new commits.
- The wash map and the list of private words used by the privacy gate are private material and are
  never stored in this repository.

Old commits of the washed history are not required to build.

### Privacy checks

A gate runs on the washed history before the first push, and again whenever history is re-imported:

| Check | Covers | Tool |
|---|---|---|
| Secrets | Every commit's added lines and an export of the tracked files | Gitleaks 8.30.1, as pinned in [manzanero](https://github.com/kikeenrique/manzanero) |
| Secrets in commit messages | Every commit message | Betterleaks v2 release candidate, one extra run; Gitleaks does not read messages |
| Machine identifiers | Added lines and commit messages, searched for the Mac's device ids, simulator ids, signing details, account name, home path and git identity, read live and never written down | A port of manzanero's `check:identifiers`, adapted to scan whole history |
| Private words | All messages and all file versions | A search against the private word list |

The secrets and identifiers checks then stay in this repository as release checks, as in manzanero.
Both tools move to Betterleaks v2 together once it has a stable release.

Trial scans of the unwashed source history on 2026-12-05 found no secrets with Gitleaks 8.30.1, with
Betterleaks 1.10.1, or, including commit messages, with Betterleaks 2.0.0-rc.17.

### Support files

- The WoW text and the mise task shims are plain files in this repository, in the support folder
  `Support/`, holding `wow.md` and `tasks/`.
- The folder is declared as a SwiftPM resource of the armador target, so a resource bundle sits beside
  the executable in a local build and in the release archive, and the code finds it through
  `Bundle.module`.
- They are support files, not text compiled into the binary. If the bundle is missing, the command
  fails with a message naming the folder it expected.

### The WoW in an app

- The app's `postinstall` hook runs armador to write a tracked `.armador/wow.md`, copied from the
  support files of the pinned version. The file carries a "generated, do not edit" header.
- The app's `AGENTS.md` carries one fixed line, `@.armador/wow.md`, and otherwise holds only
  app-specific content (architecture, domain, app-only rules).
- The same hook writes the shared mise task shims into the app's `mise/tasks`. App-own tasks live
  beside them and are not touched.
- `armador machine`, the first step of every lane, fails when `.armador/wow.md` or a shared shim
  differs from what the pinned version writes.
- Personal standing rules stay in each developer's own agent instructions; they are not part of the
  shared WoW.

Consequences:

- The files are fully determined by the armador pin. A pin bump followed by `mise install` changes
  them, and the bump and the resulting diff belong in one commit.
- A fresh clone, a new worktree and CI have the files without running `mise install`.

### Docs

The layout is standard: `decisions`, `design`, `plans`, `reference`, `releases`, `roadmap`, `specs`.
The name of the docs root is a config value. The default is `documentation`, which this repository
uses for its own docs, so armador's docs commands run here with no configuration.

### How an app adopts armador

1. Set the Xcode and simulator pins in the `[env]` table of `mise.toml`
   ([the variables](../reference/environment.md)). The app's name and its other facts are not set there:
   `mise run generate` gathers them from the Tuist manifests.
2. Pin the armador release in `mise.toml` and run `armador support-write` from the `postinstall` hook.
3. Run `mise install`, commit `.armador/` and the shared task shims, and run `mise run generate`.
4. Add the line `@.armador/wow.md` to `AGENTS.md` and keep only app-specific content there.
5. Remove any vendored copy of armador.

## Decisions and the alternatives rejected

| Question | Decision | Rejected, and why |
|---|---|---|
| Where armador lives | Own public repository | One copy per app: the copies diverged |
| How apps get it | Prebuilt binary pinned through mise | Building in `postinstall`: a cold build took about 4 minutes on CI |
| How the repository starts | Imported, washed history | A single initial commit: loses file-by-file blame and the reasons, and later source changes would be carried over by hand |
| How messages are made safe | A reviewed per-commit map | Subjects only: discards reasoning about the tool. Word replacement: a body that narrates app work still narrates it |
| Which secrets scanner | Gitleaks 8.30.1 now, Betterleaks v2 when stable | Betterleaks v1: same result as Gitleaks on this history. Betterleaks v2 as the pinned check today: still a release candidate, and it rejects Gitleaks config and ignore files. TruffleHog: tests candidates against outside services |
| How the WoW reaches an app | `postinstall` writes a tracked `.armador/wow.md`; `AGENTS.md` imports it | See the next table |
| How support files are packaged | SwiftPM resource bundle beside the binary | Text compiled into the binary: the human owner wants them to be support files |

Ways of delivering the WoW that were considered and dropped:

| Option | Why dropped |
|---|---|
| A generated section synced into each `AGENTS.md` | The human owner does not want `AGENTS.md` rewritten by a tool |
| An untracked link `.armador/wow.md` to the installed file | The human owner does not want an untracked file in the design |
| A git submodule of this repository | A second pin beside the binary version, and every new worktree needs the submodule initialised |
| An import line pointing into mise's install folder | The version is written twice, and it assumes mise's default data folder |
| An import from a fixed place in the home directory | One version per machine, not pinned per app; absent on CI |
| A session-start hook that prints the WoW | Does not reach delegated agents |
| A skill | Loads on demand, so always-on rules are not guaranteed to be in effect |

## Steps

Each step ends with the stated check passing. Later steps depend on earlier ones unless noted.

### 1. Test the import line

Confirm that Claude Code loads a file imported from inside an `AGENTS.md` that is itself imported by
`CLAUDE.md`. The WoW delivery depends on this. Independent of steps 2 to 5.

- Done when: a marker sentence placed in a scratch `.armador/wow.md` is visible to a fresh session and
  to a delegated agent.
- If it fails: put the import line in `CLAUDE.md` directly and keep a plain "read `.armador/wow.md`"
  line in `AGENTS.md` for other agents.
- Result, 2026-12-05, Claude Code 2.1.337: passed. In a scratch project whose `CLAUDE.md` imports
  `AGENTS.md`, which imports `.armador/wow.md`, a fresh session and a subagent it spawned each quoted
  the marker with every file-reading tool disabled.

### 2. Import the history

Clone the source repository into a scratch repository and reduce it to the tool's folder with
`git filter-repo --subdirectory-filter`. The scratch repository keeps the original messages; it is not
a branch of this repository and is never pushed.

- Done when: the scratch repository holds every commit that touches the folder, with the folder's
  content at the repository root.
- Result, 2026-12-05: done. 165 commits, 17 of them merges, the first dated 2026-07-20. The tree at
  the tip is identical, by git tree id, to the tool's folder at the source commit. The source
  repository was only read.

### 3. Write the wash map

Draft a washed message for each imported commit, and the list of private words for the gate. The human
owner reviews both. They are stored outside this repository.

- Done when: the human owner has approved the map and the word list.
- Progress, 2026-12-05: all 165 messages are drafted, together with the rules that replace
  app-specific names and one real signing team identifier in old file versions. The import also
  carried the app's release tags; the wash excludes tags. Awaiting review.
- Trial, 2026-12-05, in scratch repositories only: two wash runs gave the same tip id; a search of
  every message and every file version found none of the private words; Gitleaks 8.30.1 and
  Betterleaks 2.0.0-rc.17 (with commit messages) found no leaks. The identifiers check was not run.
- The washed tip builds. Its tests give the same result as the unwashed tip in a standalone checkout:
  17 of 910 tests fail in both, all because they read files of the surrounding app repository (test
  plans, the test-parts file, Tuist manifests, `mise.toml`). The wash changes no test outcome. Those
  17 tests check an app, not the tool, and step 6 has to move them out or make them configurable.

### 4. Wash

Produce the public history from the scratch repository with `git filter-repo`: messages from the map,
trailers stripped, identifiers replaced. Bring the result into this repository and place this plan's
commit on top.

- Done when: running import and wash twice gives identical commit ids.
- Result, 2026-12-05: done with the drafted map, ahead of its review. This repository now holds the
  165 washed commits with the plan's commit on top, on `main`, with no tags and no remote. Nothing is
  pushed. If the review changes a message or a rule, the wash is run again and the later commits are
  replayed on the new history.
- Second run, 2026-12-05: the wash now also replaces an app's suite and test-method names that the
  test fixtures carried, with distinct generic names so fixtures that tell two tests apart still do.
  Two runs gave the same tip; the later commits were replayed, the tests pass and the gate of step 5
  finds nothing.
- Third run, 2026-12-05: every commit now carries one author and committer address. File contents
  are unchanged by this run.

### 5. Privacy gate

Run the four checks of the table above on the washed branch.

- Done when: all four find nothing. Nothing is pushed before this.
- Result, 2026-12-05: all four find nothing on the washed history. The secrets and identifiers checks
  are in this repository as `mise run check:secrets` and `mise run check:identifiers`, each with
  `--all` for whole history. The identifiers check reads the simulators that exist on the Mac today,
  so it could not see four simulator identifiers of devices deleted since; a search for
  identifier-shaped values found them in old file versions, and the wash now replaces them. That
  search is part of the gate from now on. The gate is run again before the first push.

### 6. Replace the hard-coded app values

Read from the app's configuration every value that names one app.

- Done when: no app-specific name remains in the sources, `swift build` and `swift test` pass on
  macOS, and the package still compiles on Linux.
- Result, 2026-12-05: done on macOS. The Linux compile passes too: `mise run linux` cross-compiles the
  whole package with the Static Linux SDK (musl), with no error and no warning, the merged release
  flow of step 7 included. `swift build` also passes on glibc Linux, in the `swift:6.4.2-noble`
  container on arm64 with zlib's headers installed, and so does `swift test` there (2026-12-06): 930
  tests, none failing; the suites that need xcsift or an app's checkout are skipped. The first Linux
  run found two faults, both fixed: the header check skipped every file of a checkout that sits under
  a directory named `tmp`, and one test of Darwin-only reads ran off Darwin.
  - `AppIdentity` reads `APP_NAME`. Workspace, project, the `-Workspace` and `-Tests` schemes, release
    artifact names, the results-archive folder, the DocC setting prefix and the docs landing page all
    derive from it. `TEST_SCHEME_MACOS` names the default scheme of a native macOS test run, and
    `BUNDLE_ID_<scheme>` the bundle id of a scheme other than the app's.
  - With `APP_NAME` unset the name is the placeholder `ExampleApp`, so commands that need no app and
    the package's own tests still run; `armador machine` fails on the unset variable.
  - The suites that read an app's files (test plans, the test-parts file, Tuist manifests) guarded
    an app, not the tool, and no longer ran by themselves once armador left the app. They are now
    the command `armador check-test-plans`, which an app runs in its own checks; its rules are
    unit-tested on fixtures. The container is `container:<APP_NAME>.xcodeproj`, and the Contract tag
    is read from the Contract plan itself.
  - Configuration stays in the app's `mise.toml` `[env]`; there is no separate armador file.
- Still open under this step:
  - `armador check-test-plans` has not been run against a real app.
  - An app's layout is configurable through `[env]`: `WORKSPACE_DIR` (the folder of the generated
    workspace, default the repository root) and `MODULES_DIR` (the folder of the modules, default
    `Projects`). Unverified, since no real app was run with them set: that tuist accepts the
    relative `--path`, and any command with a non-default modules folder beyond its pure tests.
    Not yet moved with `WORKSPACE_DIR`: the code-style default paths (`Tuist`, `Project.swift`,
    `Tuist.swift`), the `--manifests` default of `test-matrix`, and the plans and manifests
    `check-test-plans` reads, all still taken from the root. The rule is not "everything moves":
    an app with its workspace in a subfolder can keep `Tuist.swift` and `Tuist/` at the root and
    its `Project.swift` files in the subfolder. To be decided by running armador against such an
    app, not before.
  - Rules the command dropped because they were one app's choices, for that app to keep as its own
    test: which devices each `TestParts.json` group runs and in which order, the labels of those
    runs, and that the app's showcase UI test reads the capture switch.
  - The app module's name comes from `APP_MODULE` (default `Application`); the help text and two
    doc examples of `modules-graph` still say `Application.docc`. Status, 2026-12-09: fixed; the help
    and the docs name the app module's catalog.
  - Both docs build directories state their reason: the check deletes its own before each run, and
    the full build's archives are read back from a fixed path and deleted as a whole by `--clean`.
  - `armador commands-graph` in an app without armador's sources draws tasks → subcommands only.
    The pure logic is tested; the reduced mode has not been run in a real app.
- Decided by the owner on 2026-12-06 and done: the third-party targets not held to DocC
  warnings-as-errors come from the app's `DOCC_SKIP_TARGETS`, and `commands-graph` defaults to
  armador's own `Sources`. The per-feature `<feature>.log.md` stays; `Support/wow.md` § Docs was
  reworded around it (the log never repeats a commit, and it is rotated).
- Resolved on 2026-12-06: the documents the source comments cite are in `documentation/`
  (`specs/build-and-commands.md`, `specs/testing-strategy.md`, `specs/testflight-delivery.md`,
  `specs/docc-documentation.md`, `reference/commands.md`, `reference/gotchas.md`,
  `ways-of-working.md` and decision records 0001, 0002, 0003, 0004, 0005 to 0008 and 0009). They
  carry the current text only, washed with the history's rules, reduced to what concerns armador and
  brought in line with the standalone tool: the tag-first release, the support files, the prebuilt
  install. Every section a source comment cites exists. Option names, defaults, exit
  codes and the release flow were checked against the code; other behavioural detail (banner texts,
  the macOS App Store requirements, the simulator traps) is carried over from the originals unchecked.
- Status, 2026-12-09, from `git log` and the code:
  - Done since: every environment variable is listed in `reference/environment.md`, kept complete by
    a test; the conventions an app follows are `reference/app-conventions.md`; the file header's owner
    and notice are the app's `COPYRIGHT_OWNER` (no default) and `COPYRIGHT_NOTICE`; an unset
    `DEVELOPMENT_TEAM` stops `archive`, `export` and `release-all`; an app declares its platforms with
    `APP_PLATFORMS` (unset, every platform armador knows); `check-test-plans` and `test-matrix` share
    one module rule (a folder holding `Sources/`) and read the Tuist helpers with their subfolders;
    `test-parts` checks the parts file it is given; failures that are not about the command line exit
    1 without the usage text.
  - The read-only commands (`machine`, `check-test-plans`, `support-check`, `commands-graph --check`,
    `test-matrix --check`) ran from the local binary in a second app on 2026-12-09, with nothing
    changed in its checkout; the defects it found are fixed. No build, test or release has run in an
    app.
  - Decided by the owner on 2026-12-08 and 2026-12-09: every app declares all four test kinds, with at
    least one test of each, and one target per kind; a showcase plan keeps its macOS configuration;
    the platforms are not forced on an app (`APP_PLATFORMS`); where an app differs from the
    conventions by habit, the app adapts, and armador changes only for a real property of an app; an
    app without a test plan fails `check-test-plans`; no variable is renamed and no two-app repository
    is supported until an adopting app shows the need.
  - Still open: which paths follow `WORKSPACE_DIR` (above), and the single-platform commands
    (`build`, `test`, `run`, …) still accept a platform outside `APP_PLATFORMS`.

### 7. Merge the diverged copy

Bring the release commands that exist only in the diverged copy into the tool, and reconcile any
release behaviour where the two differ.

- Done when: every command the diverged copy offered exists here with the same name and arguments.
- Result, 2026-12-05: done; the diverged copy's flow, the more recent one, is now the only flow.
  - `armador tag` starts a release: it tags `HEAD` `v<marketing>_<build>`, records the version and
    stops for the push. It refuses uncommitted changes and an existing tag.
  - `release-all [tag]` builds exactly the pushed tag: `ReleaseGate` stops it unless `HEAD` is the
    tag's commit, nothing tracked is uncommitted and GitHub has the same tag (asked through `gh`).
    Per platform it archives with the tag's version, exports and validates; then `retain` creates the
    GitHub Release, before the upload, and `upload-all` uploads. `--no-upload` stops after the
    Release, `--skip-validate` skips validation.
  - Each exported artifact records its build beside it (`<artifact>.build`). A run for one platform
    keeps another platform's artifact of the same build, `retain` leaves out an artifact of another
    build, and `upload-all` refuses artifacts of different builds.
  - `retain` publishes the Release (a draft only with `--draft`), verifies the tag, and keeps a
    record's creation time when the same build is retained again.
  - Two steps only some apps have are named by the app and run as mise tasks:
    `RELEASE_ARCHIVE_AUDIT_TASK` after each archive, with the platform appended, and
    `RELEASE_UPLOAD_CHECK_TASK` once before any upload (`--skip-upload-check` skips it). Unset, they
    do not run. The diverged copy's `--skip-schema-check` is this `--skip-upload-check`.
  - `mise run test`: 929 tests, none failing. No release was run with the merged flow: that needs an
    app, its signing and a pushed tag, and comes with the first app's migration.

### 8. Write the shared WoW

Separate the shared rules from the app-specific ones in the existing `AGENTS.md` files and write the
shared text as `Support/wow.md`.

- Done when: the human owner has approved `Support/wow.md`.
- Result, 2026-12-06: approved by the human owner after a review that reworded several rules and
  added the delegation flow, the hand-over check, the limits on docs and roadmap growth, the
  build-directory rule and the branch-tracking rule. Branching models, work ids and roadmap boards
  stay in each app's own `AGENTS.md`.

### 9. Add the support files, their commands and the release checks

Declare `Support/` as a resource. Add the command that writes `.armador/wow.md`, the command that
writes the shared task shims, and the `machine` check that compares both against the support files.
Decide which task shims are shared and which stay app-own. Port the secrets and identifiers checks from
manzanero as release checks.

- Done when: unit tests cover the writer and the check, including the missing-bundle message, and both
  release checks run clean.
- Result, 2026-12-06: done.
  - `Support/` is the target `ArmadorSupport`: `wow.md` and `tasks/` are its resources and one source
    file names the bundle. The bundle (`Armador_ArmadorSupport.bundle`) is built beside the
    executable on macOS and on Linux; armador finds it there itself, so a missing bundle is an error
    that lists the folders it looked for, not a trap.
  - One command writes both kinds of file: `armador support-write` writes `.armador/wow.md`, under a
    "generated" header, and the shims into `mise/tasks`, and reports only what changed. An app's
    `postinstall` hook runs it. `armador support-check` fails on a missing, edited or non-executable
    file, and `armador machine` runs the same check after the toolchain pin.
  - Shared shims, ten: `machine`, `release-tag`, `release-all`, `archive`, `export`, `validate`,
    `publish-release`, `testflight`, `upload-all`, `status`. Build, test, docs and code-style tasks
    stay app-own for now: the existing apps give them different arguments, and they join the shared
    set as each app migrates.
  - The secrets and identifiers checks were already ported in step 5 and run clean on every commit.
  - `mise run test` on macOS and `swift test` on glibc Linux: 938 tests, none failing. The commands
    were also run against a scratch folder: write, check, check after an edit, and a binary copied
    away from its bundle.
  - `support-write` installs, updates and removes. A tracked `.armador/files` lists every generated
    file; a file an earlier armador listed and this one no longer ships is removed on the next write
    and reported by the check until then. Only listed paths inside the app are ever removed, so an
    app's own task never is.

### 10. Publish and cut the first release

Run the gate once more, make the first public push, and add the release lane: build, package the
binary with its resource bundle side by side, publish a GitHub release.

- Done when: `mise install` of the pinned version in a scratch project leaves a working `armador` and
  the bundle is present beside it.
- Observed on 2026-12-06, ahead of the release: mise keeps the other files of a release archive
  beside the binary for a `github:` tool. Installed tools on this Mac show it, among them a Swift
  tool whose SwiftPM resource bundle sits beside its executable, the same shape armador ships.

- Decided by the owner on 2026-12-06:
  - **Licence: MIT**, as manzanero. A `license` file, a `ThirdParty/` folder with the dependencies'
    notices, and file headers without "All rights reserved"; the header check changes with them.
  - **First version `0.1.0`**, tag `v0.1.0`.
  - **The release follows manzanero's rules.** A pushed `vX.Y.Z` tag runs one mise task in CI that
    builds, packages and creates a draft prerelease, with no signing or notary credential in CI. The
    owner's Mac signs the macOS binary with the Developer ID, notarizes it, replaces the archive and
    publishes. The same task runs locally when no workflow run comes.
  - **Assets**, named `armador-<triple>.tar.gz` and written with `gzip -n`:
    `aarch64-apple-darwin`, `aarch64-unknown-linux-musl` and `x86_64-unknown-linux-musl`. No Intel
    macOS slice (armador drives Xcode and simulators on Apple silicon) and no glibc slice. The musl
    job follows the pattern of the owner's other tools: the Swift container with the Static Linux
    SDK, one mise task, a smoke test of the archive before upload.
  - **Two install routes from the one archive.** Apps install through mise's `github:` backend; a
    formula in the owner's Homebrew tap serves use outside an app, installing into `libexec` with a
    symlink in `bin` so the support bundle stays beside the executable.
- Unverified: which Linux asset mise's `github:` backend picks when a release has several; with musl
  only there is nothing to choose.
- Built on 2026-12-07, ahead of the first release:
  - `license`, `ThirdParty/` (refreshed by `mise run third-party`) and one version source,
    `ArmadorVersion.swift`, which `armador --version` prints.
  - `mise run package`, `package-linux-musl` and `smoke-test`. Observed: the three archives build;
    the macOS one and the arm64 Linux one run `--version`, `support-write` and `support-check`
    through a `bin` symlink into `libexec`, the layout Homebrew makes; the x86_64 Linux one was
    inspected, not executed.
  - `mise run release`, `release:ci`, `release:notarize`, the two workflows and
    `documentation/reference/releasing.md`, ported from manzanero. Checked for syntax only.
  - A formula draft exists in the tap's checkout, uncommitted, with placeholder checksums.
- Still open before `v0.1.0`:
  - Nothing of the release flow has run: the workflows, the draft, signing, notarization and
    publication are first exercised by the first release. Known risks are listed in the releasing
    document's sources: the toolchain install on the runner, the arm64 Linux runner label, and
    whether the notary service accepts the unsigned support bundle.
  - The licence texts of the ten C libraries the Static Linux SDK links (its SBOM lists them) are
    in `ThirdParty/static-linux-sdk/`, with their sources, and travel in the Linux archives only.
    The SBOM gives no version for BoringSSL and bzip2; theirs come from the SDK's public build
    script. NOTICE files of those projects were not looked for.
  - The source file headers keep "All rights reserved" beside the MIT `license` for `0.1.0`; the
    owner accepted that on 2026-12-07. The `license` file is what grants the rights.
  - The release itself is not scheduled: the owner said on 2026-12-07 that armador is not being
    released yet. The app migrations need a published version to pin, so they wait on it.

### 11. Platform coverage

The simulator matrix armador knows today names iOS, visionOS and macOS. Check whether it can drive
tvOS and watchOS simulators and their UI tests, and add what is missing.

- Done when: a UI-test lane passes through armador on each of the five platforms.
- Investigated on 2026-12-08, by reading the code and listing this Mac's simulators; nothing built:
  - **One enum drives everything**: `ReleaseCore.Platform` (`ios`, `macos`, `visionos`). About 14
    exhaustive switches and about 10 "is not the Mac" tests hang off it, across the destinations, the
    simulators, the test defaults, the test matrix, the simulator logs, the snapshot record flags
    and the release.
  - **tvOS is close.** It has the shape of visionOS: a named simulator per worktree, a destination
    by UDID, its own archive. A first slice, one tvOS UI-test run through `armador test`, is about
    15 mechanical sites plus `SIM_DEVICE_TVOS` and `SIM_DEVICE_TYPE_TVOS`.
  - **watchOS is far.** A watch app is usually embedded in an iOS app, its simulator is paired with
    a phone, and it has no release of its own. None of that is modelled, and watchOS cannot simply
    join the enum, because every case is released by default.
  - **Observed on this Mac**: tvOS 27.2 and watchOS 27.2 runtimes and their device types are
    installed; there is no tvOS device, and four default watchOS devices. On 2026-12-08 the listing
    showed an iOS 27.3 runtime and no 27.3 of another platform; on 2026-12-09 all four platforms have
    27.2 and 27.3. Runtimes of the platforms do differ in version: Xcode 13.4 shipped iOS 15.5 with
    tvOS 15.4 and watchOS 8.5. So a single `SIM_OS_VERSION` pin cannot always serve every platform;
    `armador machine` reports such a gap today.
  - **Decisions to take before coding**:
    1. One platform enum, or a build-and-test set (with tvOS and watchOS) apart from a release set.
    2. Whether `release-all`, `upload-all` and the matrix columns default to every platform armador
       knows or to the platforms the app declares; with tvOS added, "every platform" would pull
       tvOS into apps that have none. `armador machine` requires the iOS and visionOS runtimes by
       a fixed list for the same reason. Status, 2026-12-09: settled and built. The app declares its
       platforms in `APP_PLATFORMS`; `release-all`, `upload-all`, the matrix columns and the runtimes
       `machine` requires follow it, and unset it is every platform armador knows.
    3. One `SIM_OS_VERSION`, or a pin per platform that falls back to it.
    4. Whether the whole workspace is tested on tvOS, or a `TEST_SCHEME_TVOS` as macOS has.
    5. For watchOS: embedded, standalone or both, and whether a paired phone per worktree is
       acceptable.
  - **Checked on 2026-12-09** against `man xcodebuild`, `simctl help` and `altool --help` of Xcode
    27.2, Apple's documentation and release notes, and Tuist's source:
    - **Destinations**: the platforms `tvOS Simulator` and `watchOS Simulator` take `id=`, so
      `platform=tvOS Simulator,id=<UDID>`. The archive forms `generic/platform=tvOS` and
      `generic/platform=watchOS` follow from the stated `generic/` prefix rule; only the iOS one is
      printed as an example.
    - **tvOS export** produces an `.ipa`, and ad hoc distribution exists for tvOS. No table says
      which export `method` values a tvOS archive accepts.
    - **`altool`**: this version's `--upload-package` and `--validate-app` show no platform option;
      `appletvos` is a value only of the status and listing commands. An older man page reads as if
      the platform were required on upload. Unsettled without a real upload.
    - **UI tests on tvOS** are supported and driven by focus and `XCUIRemote`; `tap()` and the swipes
      are not available there. An app's UI-test helpers written for touch do not carry over.
    - **UI tests on watchOS** are supported (since Xcode 12.5, watchOS 7.4), with taps, swipes and
      Digital Crown rotation, run from the watch app's scheme on a watch destination.
    - **Pairing**: `simctl pair <watch> <phone>`, `unpair`, `pair_activate`, `list pairs`; `create`
      takes no pairing argument, and unpaired watch simulators exist on this Mac.
    - **A watch app's release** goes through an iOS app record, also for a watch-only app, whose
      root target is an iOS stub. So watchOS is not a release platform of its own.
    - **Parallel clones** are documented for tvOS simulators; nothing is said for watchOS.
    - **Tuist**: `Destination` has `.appleTv` and `.appleWatch`; `DeploymentTargets` has `.tvOS(_:)`
      and `.watchOS(_:)`.
  - **Left for a real run**: whether a watch test needs its simulator paired and the phone booted,
    whether an unpaired watch boots, parallel clones on watchOS, the exact generic destinations
    (`xcodebuild -showdestinations`), `altool` on a tvOS package, and where a companion watch app
    sits in the iOS archive.
  - **Order proposed**: the tvOS test slice; tvOS run, screenshots and snapshots; the tvOS release;
    per-platform runtime pins; watchOS build and unit tests; watchOS pairing and UI tests.
  - **Status, 2026-12-16**: watchOS went first, at the owner's call, because the second app's watch
    UI-test task ran the tools directly. Done and released in `v0.1.3`: watchOS is a test-and-build
    platform apart from the release set (decision 1), refused by every release, run and capture command;
    its runtime has a pin of its own, `SIM_OS_VERSION_WATCHOS`, with no fallback to `SIM_OS_VERSION`
    (decision 3); the watch app is the one an iOS app embeds, and the watch pairs once with the
    checkout's iPhone or with a companion phone of the app's own choosing (decision 5). A real run
    answered part of what was left: the pair was active with no activation step, a watch run boots the
    phone then the watch, and armador never uses clones on watchOS. The second app's watch UI suite
    passed through armador on the released `v0.1.3`. Still open: tvOS (decisions 1, 3 and 4 for it,
    and every step of its order), and a cold boot of the pair, never seen. The specs hold what is built
    ([build and commands](../specs/build-and-commands.md) § Simulator boot and preparation, and
    [the conventions](../reference/app-conventions.md) § 3.1). The owner closed the watchOS half of
    these decisions as built; the tvOS half stays open.
  - **Status, 2026-12-25**: the tvOS test slice is written, because a fourth app that builds for tvOS is
    about to migrate. Its choices were decided for the first slice by laia-LLM under the owner's go, open
    to the owner's revision:
    - tvOS joins the one platform enum as a test-and-build platform outside the release set, as watchOS
      did; every release, run and capture command refuses it (decision 1). TASK-0013.86 has since put it in
      the release set, and TASK-0013.91 lets `run` and `shot` take it; `crashes` and `sim-logs` go on
      refusing it.
    - The runtime has a pin of its own, `SIM_OS_VERSION_TVOS`, with no fallback to `SIM_OS_VERSION`; the
      device is `SIM_DEVICE_TVOS`, created from `SIM_DEVICE_TYPE_TVOS` (decision 3).
    - No scheme variable: the scheme is typed or the default test scheme, and tvOS must be a platform its
      gathered facts hold (decision 4).
    - No clones: a run uses the checkout's one device, serially.
    - tvOS counts only when the default scheme or the tests scheme builds for it, so an app without tvOS
      sees no new requirement.

    Since then a fourth app's session reports, from its own runs and not seen by armador, a tvOS build, a
    unit plan and a UI class passing. Not seen: whether the light
    `sim-reset` works on a tvOS simulator and what `ScreenCapture` keeps there. The conventions hold what
    an app declares ([§ 3.2](../reference/app-conventions.md)).

## Not yet verified

- Any tvOS release step, snapshot, launch or screenshot in an app (step 11): they are written and only
  their logic is tested. A fourth app's session reports a tvOS build, a unit plan and a UI class passing.
- An upload to App Store Connect for visionOS or tvOS through the published armador. The sessions of the
  second app and of a third app each report one for iOS and one for macOS, not seen by armador. What else
  has and has not run in an app is on the board.
- That Gitleaks is in maintenance mode, as search results say; its own README was not read.
