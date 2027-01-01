# Commands — the full index

> **Reference — every armador subcommand, grouped by activity, with its form, the flags that matter and
> one line of purpose.** It also lists the sixteen mise tasks armador ships to every app and the tasks of
> this repository. An app's other tasks are the app's own, and the app's own commands index lists them.
> `armador <subcommand> --help` is the authoritative list of a subcommand's flags; when one is added or
> changed, its line here changes in the same commit.

Command text is copy-paste exact. Everything that names the app comes from `build/armador.json`, which
`mise run generate` gathers from the app's Tuist manifests and mise tasks: the default scheme (the
workspace's name, else the project's; the workspace, project, schemes, artifacts and folders derive
from it), each scheme's targets, platforms and bundle id (read from the `.xcscheme` files Tuist
generated), the modules folder and the task names. Every
command that reads an app fact stops with exit 1, no usage text and the remedy `mise run generate`
when the file is missing, was gathered by another armador, or a Tuist manifest changed since (gathered by
a newer armador than the one running, the remedy is a new shell or `mise x -- armador …` instead); a
changed `mise.toml` or task file only prints a note (see `generate` below). Commands that read no app
fact run without it: `generate`, `config` (with the facts
current, the app's table of the developer's file applies; without them only `[general]`),
`machine` (it reports the file as one of its checks), `support-write`, `support-check`, `xcode-locate`,
`xcode-pin`, `roadmap`, `clean-scratch`, `markdown-check`, `deps-outdated`, `commands-graph`,
`axquery`, `manifest-check`, `measures`, `sim-grant-microphone`, `sim-restart-core`,
`test-report`, `test-session`, `version` and `game-center --offline`. The simulator models and `XCODE_VERSION`
stay in `mise.toml` `[env]`; every variable, with its default, is in [`environment.md`](environment.md).

Which platforms each command takes is in the table that closes this introduction
([The platforms each command takes](#the-platforms-each-command-takes)).

An app runs armador through mise tasks, never by calling the binary from a shell. Sixteen of those tasks are
shared: they are armador's support files (`Support/tasks/`), written into the app's `mise/tasks` by
`armador support-write` from the app's `postinstall` hook
(`postinstall = "armador xcode-pin && armador support-write"`), and never edited there. The rules for
running commands are in the shared way of working (`Support/wow.md`); the behaviour behind them is in
[`../specs/build-and-commands.md`](../specs/build-and-commands.md).

**How `armador commands-graph` reads an app's copy of this page.** In an app, the commands index sits
at `documentation/reference/commands.md` (the `--document` default) and the command draws one diagram
per section of it into `documentation/reference/commands-graph/` (`--output`). It relies on:

- **`##` headings as the groups.** A `##` inside a fenced block is not a heading. Text before the first
  heading belongs to no group; `###` headings do not start a group.
- **Index entries.** A line that, trimmed, starts with `mise run <task>` or `armador <subcommand>`
  places that command in its section, wherever the line sits, inside a code block included. A command
  with no such line goes to the first section that mentions it after `mise run ` or `armador `; one
  never mentioned is drawn under a last group, `Other`, with a warning. Only tasks that are files
  directly in `mise/tasks` count, and only subcommands no task runs are drawn on their own.
- **The image line.** Each section that has a diagram opens, as its first non-empty line outside a
  fenced block, with exactly
  `![<heading> — how the commands depend on each other](commands-graph/<slug>.svg)`, where the slug is
  the heading lowercased, `&` spelled `and` and every other run of non-alphanumerics a `-`. A section
  links no other section's diagram and its own only once. The page is hand-maintained: the command
  checks these lines and never writes them.

This page follows the same structure, but armador's own repository draws no graph, so its sections open
without the image line.

### The platforms each command takes

The other pages link here instead of repeating the list. For the commands that take the platform as their
argument, the table and each command's own `--help` come from one definition, and a test holds this table to
it. `--help` prints the help alone, also in a checkout whose facts are not gathered yet.

| Command | `ios` | `macos` | `visionos` | `watchos` | `tvos` |
|---|---|---|---|---|---|
| `build`, `test` | yes | yes | yes | yes | yes |
| `build --generic-device` | yes | refused | yes | yes | yes |
| `sim-ensure` | yes | nothing to do | yes | yes | yes |
| `sim-erase`, `sim-reset` | yes | refused | yes | yes | yes |
| `sim-prep` | yes | refused | yes | refused | yes |
| `run`, `crashes`, `sim-logs` | yes | yes | yes | refused | yes |
| `shot` | yes | refused | yes | refused | yes |
| `snapshot-record` | the default | `--macos` | `--visionos` | no | `--tvos` |
| `showcase` | iPhone, iPad and Duo canvases | the Mac canvas | the visionOS canvas | no | the tvOS canvas |
| `test-parts` | yes | no | no | no | no |
| `archive`, `export`, `validate`, `upload`, `status`, `upload-all`, `release-all`, `release` | yes | yes | yes | refused | yes |

- **macOS has no simulator**, so the commands that only manage or picture one refuse it, before they build
  anything.
- **watchOS is a test-and-build platform**, because a watch app ships inside its iOS app; the other commands
  refuse it before any other check ([`app-conventions.md`](app-conventions.md) § 3.1).
- **tvOS is refused by none of these commands.** What has and has not run on tvOS in an app is in
  [`app-conventions.md`](app-conventions.md) § 3.2.

**The scheme has to build for the platform too.** The app's platforms are those of the scheme a command
works on: the destinations of the targets that scheme builds. A platform outside them is refused before any
other work, naming the scheme, its platforms and that another scheme can be passed, with the usage error and
exit code `release-all --platforms` gives. The scheme is:

- for `build`, `test`, `run`, `shot` and `crashes`, the one they are given, else the default scheme;
- for `archive`, `export`, `validate`, `upload`, `upload-all`, `release-all`, `release`, `status` (when given
  a platform) and `sim-logs` (its default `ios` included), the default scheme;
- for `sim-ensure`, `sim-erase` and `sim-reset`, the default scheme or `<app>-Tests`, the simulators the app
  tests on; `sim-prep` accepts `tvos` by the same rule, and the other platforms by the default scheme alone;
- for `snapshot-record`, `<app>-Tests`, which it runs.

`test-parts` is refused in an app without iOS. `showcase` refuses a named canvas on a platform the app does
not have, while `all` leaves that platform's canvases out and names them in one line, never as failed.

---

## Repository tasks

armador's own tasks, run in this repository only.

```bash
mise run build                       # swift build; warnings are errors
mise run test                        # swift test
mise run docs --check [Module]       # armador docs --check: each module doc-built, warnings as errors
mise run linux                       # compile the whole package for Linux on a Mac (Static Linux SDK)
mise run check:secrets [--all | --since <revision>]       # Gitleaks over the commits to push
mise run check:identifiers [--all | --since <revision>]   # no machine or account identifier in them
mise run package                     # macOS arm64 release archive in tmp/dist/<version>, ad hoc signed
mise run package-linux-musl          # static Linux archives (aarch64, x86_64) in tmp/dist/<version>
mise run smoke-test [archive]...     # checksums, contents, and the binary run through a bin/ symlink
mise run third-party                 # refresh ThirdParty/ from the resolved checkouts
mise run release [tag]               # owner only: scans, version (computed when no tag is typed), tag and push, draft, notarize, publish
mise run release:ci <tag> [--no-release] [--linux-prebuilt]   # test, package all, smoke-test, draft
mise run release:notarize <tag> [--local] [--no-publish] [--restart]   # Developer ID sign, notarize, publish
```

- `test` reads no app's files (an app checks its test plans, test-parts file and Tuist manifests with
  `armador check-test-plans`); it runs the suites that run the real xcsift only when it is on PATH, and
  skips them otherwise.
- `generate`, `machine`, `code-style-check` and `code-style-fix`, in the sections below, are the shared
  shims `support-write` delivers here too. They run the `armador` this checkout has built, which
  `mise.toml` puts first on PATH, so `mise run build` comes first; the style tasks also read the gathered
  facts, so `mise run generate` comes before them in a fresh checkout. SwiftLint reads `.swiftlint.yml`,
  whose parent is the generated `.armador/swiftlint.yml`, and SwiftFormat the generated
  `.armador/swift-format`; this repository keeps no root `.swift-format`, as it adds no option.
- `docs` is this repository's own task, under the name an app gives it; a package runs only its
  `--check` form. It depends on `build` and gathers the facts first. It needs the
  pinned Xcode: `mise exec -- armador xcode-pin`, once per checkout and after a change of
  `XCODE_VERSION`, writes it into `.env.local` (no `postinstall` hook does it here, since `armador` is
  not built yet when `mise install` runs).
- `linux` is a compile check: its product is a static musl binary that does not run on the Mac. It
  needs a one-time setup per machine (a swift.org toolchain matching the installed Xcode's Swift and
  its Static Linux SDK), named in the task's header. A warning fails it.
- `check:secrets` scans the commits after `origin/main` (every commit when there is none) and the
  tracked files; `check:identifiers` searches added lines and commit messages for this Mac's device
  ids, account names and signing details. `--all` covers every reachable commit.
- `package`, `package-linux-musl` and `smoke-test`: what an archive holds and why are in
  `specs/build-and-commands.md` § The version and the release archives.
- `release`, `release:ci` and `release:notarize`: the flow, the one-time setup and how a stopped run
  continues are in `releasing.md`.

## Setup & support files

```bash
mise run machine [--json]          # shared task: armador machine
armador machine [--json] [--max-workers <n>] [--service-xcode <version>] [--no-pin-check]
mise run generate                  # shared task: armador generate; install when needed, generate, facts
mise run generate --install --warm --generate   # the full repair: install, warm the binary cache, generate, facts
armador generate [--install] [--warm] [--generate] [--cache-profile <name>]
                 [--gather-only] [--output <path>] [--root <path>] [--workspace-dir <dir>]
armador config [--init]            # the developer's file: each setting and its source; --init writes it
armador config get <key>           # one resolved value on stdout, for shell tasks; exit 1 when unset
armador support-write              # write, update and remove .armador/wow.md, swiftlint.yml, swift-format and the shared tasks
armador support-check              # fail when one of them is missing, edited, not executable or left over
armador xcode-pin                  # resolve XCODE_VERSION, write DEVELOPER_DIR into .env.local
armador xcode-locate <version>     # print the developer directory of that exact Xcode (stdout only)
```

- `machine` prints the host's shape, verifies that SwiftFormat and SwiftLint are exactly the versions
  armador names, the toolchain pin (Xcode and simulator runtimes) and the
  lowest supported Tuist (`tuist version` at least 4.217.0), and runs `support-check`, each passing
  check printing its own `✓` line (`✓ generated files: <n> current, …` for the last). It is the first
  step of every test run and every release. A pin that drifted, a style tool that is missing or of another
  version, or a lower or missing Tuist, exits 5;
  a generated file that differs exits 1, here and in `support-check`, without the usage text. The
  simulator runtimes it requires are those of the default scheme's and the tests scheme's platforms
  (iOS and visionOS when `build/armador.json` is missing or stale, which it reports as a warning, not a failure).
  `--max-workers <n>` reports the test parallelism cap as if `armador test --max-workers <n>` had been
  passed; `--service-xcode` checks a CI service's own Xcode selection against `XCODE_VERSION`;
  `--no-pin-check` prints the shape only. On macOS it also reads the crash-dialog mode
  (`defaults read com.apple.CrashReporter DialogType`; unset is the default) and prints
  `✓ crash dialogs: <mode or unset>`, or, in `developer` mode, a warning (never a failure) with the remedy
  `defaults delete com.apple.CrashReporter DialogType`; `--json` carries it as `crashReporterDialog`.
- `generate` with no phase flag installs when needed, generates and gathers the facts; it never warms the
  binary cache. `--install`, `--warm` and `--generate` run only the phases typed, always in that order:

  | Typed | What runs |
  |---|---|
  | nothing | install when needed, generate, facts |
  | `--install` | install only; with no `Tuist/Package.swift` it says there is nothing to install and exits 0 |
  | `--warm` | warm only, then a line saying a generate is needed before any test run |
  | `--generate` | generate, facts |
  | `--warm --generate` | warm, generate, facts |
  | `--install --warm --generate` | the full repair |
  | `--gather-only` | facts only |

  `--cache-profile <name>` goes to Tuist as typed: a built-in profile (`only-external`, `all-possible`,
  `none`) or one the app's Tuist configuration defines. With none typed, a warm uses `only-external` and
  a generate in the same run gets that same profile; a generate without a warm names none. A warm needs
  `DEVELOPER_DIR` (the pinned Xcode) and stops without it; no other run asks for it. Refused as usage
  errors (exit 64), before anything runs: `--gather-only` with a phase flag or a profile,
  `--cache-profile` when neither warm nor generate runs, and `--output` when no facts are gathered.
  A failing `tuist` ends the run with Tuist's exit code. The order of a whole run, and why, are in
  `../specs/build-and-commands.md` § `armador generate`.
- Before any phase, `generate` stops with exit 1 when an entry of `.build/checkouts` in the app's `Tuist/`
  folder is a link to nothing: it names the entries and the hand step
  ([gotchas](gotchas.md) § *An emptied user cache leaves `Tuist/.build/checkouts` pointing at nothing*)
  and deletes nothing. `--gather-only` and a Swift package skip this check.
- `generate` then checks `tuist version` against the lowest supported Tuist (4.217.0) and stops naming
  the found and the needed version, and the app's `mise.toml` as the place to pin it, when it is lower.
  It then takes the app's name from `tuist dump workspace` (when there is a `Workspace.swift`, else
  `tuist dump project`) and resolves the signing team for it (`DEVELOPMENT_TEAM`, `[app.<name>] team`,
  `[general] team`); every `tuist` that follows gets it as `TUIST_DEVELOPMENT_TEAM`, the variable the
  manifests read, unless that variable is already set. No team sets nothing and stops nothing; the value
  is never echoed.
  A plain run launches `tuist install --path <Tuist folder>` when the `Tuist/` folder serving the manifests
  holds a `Package.swift`, then `tuist generate --no-open --path <Tuist folder>`; a warm is
  `tuist cache warm --cache-profile <name> --path <Tuist folder>`, between the two. After a generate it
  gathers what armador needs about the app into the
  untracked `build/armador.json`: `tuist dump workspace` (when there is a `Workspace.swift`),
  `tuist dump config` (when there is a `Tuist.swift`), `tuist dump project` once per project, every shared
  scheme Tuist wrote (`<name>.xcworkspace/xcshareddata/xcschemes/*.xcscheme` and the same under each
  `<project>.xcodeproj`, Tuist's `Generate Project` left out), and `mise tasks ls --json --hidden`. The
  schemes are read from those files, never inferred from the manifests: a scheme's built targets, its
  archived app, its tested targets (skipped ones left out) and its test plans are what the file says. A
  workspace with no scheme file stops the command with the remedy `mise run generate`. The file holds
  the projects, their targets (product, bundle id, destinations, deployment targets, source folders) and
  generated schemes, the workspace's schemes, the default scheme (the workspace's name, else the
  project's), the task names, armador's version and a stamp: two SHA-256 digests, one over the Tuist
  side (every manifest and file of the `Tuist/` folder Tuist uses: the first one from the Tuist folder
  up to the repository root, with every `ProjectDescriptionHelpers` file, `Package.swift`,
  `Package.resolved`, `Tuist.swift` and `Config.swift`, and the `Package.swift` of each local package
  `Tuist/Package.swift` names by a literal `.package(path: "…")`), one over the mise side (`mise.toml`
  and the TOML files that define tasks, whole; of a task script, only its path, since the facts keep
  only the task names and a script's task is named by its path). The generated scheme files are not
  stamped: they are untracked output. It holds no team, key or path outside the repository.
  A reader refuses a missing file, one another armador gathered (or whose stamp has the single digest
  armador 0.1.0 wrote), and one whose Tuist side changed since, and says to run `mise run generate`. A
  change on the mise side alone does not stop the command: it prints one note on stderr
  (`⚠︎ mise.toml or a task file changed since build/armador.json was gathered; …`) and goes on with the
  facts as gathered, since such an edit (a comment, a tool version) rarely changes a fact. The Tuist
  folder is the repository root when it holds a `Workspace.swift` or `Project.swift`, else the one
  folder one level down that does (hidden folders, `build`, `tmp`, `Derived` and `Tuist` are not
  searched); none or several stop the command naming what was found. `--gather-only` launches no install,
  warm or generate and reads the scheme files already on disk; `--output` writes
  elsewhere;
  `--root` gathers another checkout and `--workspace-dir` names the Tuist folder when several qualify, from
  the root or by its absolute path; one outside the repository is refused.
  `ARMADOR_FACTS` points the other commands at a file written with `--output`.
- In a repository that is a Swift package (a root `Package.swift`, no Tuist manifest), `generate` runs no
  Tuist: it gathers the package's name and targets from `swift package dump-package` and the mise
  tasks, into the same file, and stops with one line (exit 1) when given a phase flag or
  `--cache-profile`. `code-style-check`, `code-style-headers`, `code-style-fix`, `measures`, `machine` (without the
  Xcode, simulator and Tuist checks), `support-write`, `support-check`, `markdown-check`, `roadmap`,
  `config`, `docs --check`, and the commands that read no project work there; every other command
  stops with one line saying what it needs and that the repository is a Swift package
  (`../specs/build-and-commands.md` § A repository that is a Swift package). `support-write` and
  `support-check` deliver a package the files under `.armador/` and only the `generate`, `machine`,
  `code-style-check` and `code-style-fix` shims, and remove a listed shim it no longer receives.
- `config` (also `config show`) prints the path of the developer's armador file
  (`$XDG_CONFIG_HOME/armador/config.toml`, default `~/.config/armador/config.toml`), whether it exists,
  the app whose `[app.<name>]` table applies (none without a current `build/armador.json`), and each
  setting with its source: the environment, the app section, the general section, the armador section,
  the app's `organizationName`, or unset (an unset notice says the licence line follows the licence
  file). The team, sign identity and notary
  profile print as `set`, never their value. `--init` writes a commented template, `[general]` with its
  keys empty, an `[app.<name>]` example commented out and `[armador]` with `sign_identity` and
  `notary_profile` empty (armador's own release only), when the file is missing, and refuses to
  overwrite one. `config get <key>` prints the resolved value of `team`, `copyright_owner`,
  `copyright_notice` (unset: the licence line the repository's licence file gives), `sign_identity` or
  `notary_profile` and nothing else; unset is exit 1 with the reason on stderr. A file that does not
  read stops every command that reads it, naming the line. The file's shape and the precedence are in
  [`environment.md`](environment.md) § The developer's armador file.
- `support-write` runs from the app's `postinstall` hook and reports only what changed. A tracked
  `.armador/files` lists every generated file, so a file an earlier armador wrote and this one no
  longer ships is removed; only listed paths are ever removed.
- `xcode-pin` runs at `mise install`, from the `postinstall` hook. It is optional there: it rewrites
  only its own `DEVELOPER_DIR` line in the untracked `.env.local`, and an app that treats that file as
  hand-written runs `armador xcode-pin` by hand instead. `xcode-locate 27.0` does not match `27.0.1`.

### armador output

```text
<YYYY-MM-DDThh:mm:ssZ> → xcrun simctl list devices available
<YYYY-MM-DDThh:mm:ssZ> ✓ sim ready: <udid>
<YYYY-MM-DDThh:mm:ssZ> warning: ⚠︎ results archive: could not create …
<YYYY-MM-DDThh:mm:ssZ> error: ✗ toolchain pin: …
```

Every status line armador prints carries a UTC stamp; machine-read output (`--json`, TSV, captured
values, files, a child process's bytes) stays raw.

## Build

```bash
armador build <platform> [scheme] [--xcodebuild via-tuist|direct] [--clean] [--generic-device]
              [--allow-provisioning-updates] [--configuration <name>] [--print-products-dir]
              [-- KEY=VALUE …]
```

Compile only, for the platform's canonical destination; a warning fails it as an error does, but for one
line of Apple's asset catalog tool (`build-and-commands.md` § Build once, test elsewhere). The platform (`ios`, `macos`, `visionos`, `watchos`, `tvos`) is required; the scheme defaults to the default scheme.

- `--xcodebuild via-tuist` (the default for `build`, `run` and `shot`) runs
  `tuist xcodebuild build --verbose`; `direct` runs `xcodebuild build` on the same workspace and
  DerivedData. xcsift reads xcodebuild's raw output either way.
- An incremental build prints no warning for a file it does not recompile, so a re-run over unchanged
  sources is green. `--clean` cleans the workspace's targets for the destination first, so every
  warning is printed again.
- `--generic-device` builds for `generic/platform=<OS>`, any device of the platform, instead of the
  checkout's simulator: the device-slice check. No simulator is resolved, created or booted. It takes
  `ios`, `visionos`, `watchos` and `tvos`; `macos` is refused in one line, its build already being for the Mac.
- `--allow-provisioning-updates` passes `-allowProvisioningUpdates`, `CODE_SIGN_STYLE=Automatic` and
  `DEVELOPMENT_TEAM`, the arguments `archive` passes; the team is `DEVELOPMENT_TEAM` from the
  environment, else the developer's armador file, and the command stops before building when neither
  sets one. The echoed line shows the team as `[REDACTED]`.
- `--configuration <name>` passes `-configuration <name>`. Each configuration builds into its own
  products folder in Xcode's layout (`Build/Products/<configuration>-<platform>`), so two variants of
  one target coexist with no build folder of their own. `--clean` then cleans that configuration.
- `--print-products-dir` prints, after a green build, the built products directory as the last line
  on standard output, alone on it and with no time stamp. It is read with
  `xcodebuild -showBuildSettings` on the destination, configuration and build settings the build used,
  so a task can run what it built.
- Arguments after `--` are build settings, each `KEY=VALUE`, appended to the xcodebuild line after
  everything else. Anything else after `--` is refused with exit 64 in one line naming it, and so is a
  setting that moves the build folder (`SYMROOT`, `OBJROOT`, `BUILD_DIR`, `BUILD_ROOT`,
  `CONFIGURATION_BUILD_DIR`): the build stays where Xcode builds by default.

```bash
armador build ios --generic-device --allow-provisioning-updates       # the iOS device slice compiles
armador build macos ExampleTool --configuration Variant --print-products-dir -- EXAMPLE_FLAG=YES
```

## Test

```bash
armador test <platform> [scheme] [options] [xcodebuild arguments…]   # one test run
armador test-session start                     # a new session id → build/TestSession.json
armador test-report [--session <id> | --all] [--output <path>]   # one report over a session's runs
armador test-report --post [--job-name <name>] [--job-status <status>]   # GitHub Actions only
armador test-parts <group> --file <parts file> --test-products <path> [--archive-results] \
  [--xcodebuild direct|via-tuist] [--slow-threshold <s>]   # a group's parts at once, one simulator each
armador test-preflight                         # whether this Mac can host a macOS UI run now; builds and runs nothing
armador test-cleanup [--dry-run]               # end the test processes this checkout left running
mise run result-uploads <bundle>…              # shared task: armador result-uploads
armador result-uploads <bundle>…               # CI: the listed result bundles at most 200 MB, for the upload step
armador check-test-plans                       # the plans cover every test target once, with their tuning
armador snapshot-record <Module> [--suite <Suite>[/<case>]] [--visionos | --macos | --tvos] \
  [--xcodebuild direct|via-tuist]               # record MISSING references only, then verify
```

- `test`'s scheme defaults to the `<app>-Workspace` scheme on every platform; a run that needs another
  passes it by name. Any argument it does not recognise (`-testPlan <Plan>`, `-only-testing:…`,
  `-skip-testing:…`) goes to xcodebuild verbatim.
- `test-report` reads `build/TestRun-<label>.json` and writes `build/TestReport.md`; it exits 0 whatever
  the tests did. `--post` writes this job's section of the commit's pull-request comment through `gh`
  instead, and a problem there is a warning, never a failure.
- `test-parts` runs every part of one group of the parts file at the same time, each on its own
  simulator of this worktree, and a part's runs one after another. Each run is a child
  `armador test ios <scheme> --label <label> --device <device> --without-building --test-products <path> -testPlan <plan>`,
  so it never compiles; build the bundle first with `--build-for-testing`. A
  run's optional `onlyTesting` selectors follow the plan as `-only-testing:<selector>`, narrowing it.
  Each line of a run is prefixed with `[<label>]`, except a GitHub workflow command (a line that starts
  with `::`), which passes unchanged; the exit is the first red run's code, in file order.
  Before any simulator or build starts it checks the `--file` it is given with `check-test-plans`' rules
  for a parts file, whatever the file's name, and on a broken file prints one `✗` line per problem and
  exits 1. A run's `erase` cleans its device first without shutting it down: `true` boots the device,
  then uninstalls the scheme's app and extensions (`simctl uninstall <device> <bundle id>`), resets their
  privacy grants (`simctl privacy <device> reset all <bundle id>`) and resets the keychain
  (`simctl keychain <device> reset`). Other apps' data, system settings, the pasteboard and a changed
  locale stay. `"device"` keeps the factory reset (shutdown and `simctl erase`, then boot) for a run that
  truly needs a clean device, and prints a warning first; `false`, the default, leaves the device as it is.
- `test-preflight` makes the check `test` makes before a macOS UI run (below) and prints the same lines.
  It exits 0 when a run would start, a `⚠︎ preflight:` warning included, and 75 when it would be
  refused. That status answers for a UI run only: when the main display's scale is 1 or cannot be read, on
  which a macOS Snapshot run warns (below), a further `⚠︎ preflight:` line says so and the status stays.
  Like `test-cleanup` it needs the gathered facts, for the app's name, and stops with exit 1
  without them or in a Swift package.
- `test-cleanup` sends SIGTERM, waits up to 5 s, then SIGKILLs what is left, touching nothing outside
  this checkout. It exits 0 once it has run and 1 only when the process list cannot be read.
- `result-uploads` is the step before a CI job's `.xcresult` upload: it measures each bundle listed
  (explicit paths, no globs) and writes those of at most 200 MB (`ResultBundleUploadPlan.limitBytes`,
  ArmadorCore) to the step output `paths`, one per line, empty when none qualifies. A larger bundle is
  withheld with a `⚠︎` log line and, on GitHub, a step-summary row naming where it stays: the runner's
  results archive `~/ci-results/<app name>/<run number>-<attempt>/` that `test --archive-results`
  writes. A bundle the run did not produce gets a line and nothing else. It exits 0 whatever it found
  and 2 only with no bundle listed. App-only: a Swift package does not receive the task. The workflow
  steps around it are the app's own
  (`../specs/testing-strategy.md` § Result bundle uploads, with an example step).
- `check-test-plans` reads the test plans in the Tuist folder (the repository root when the manifests
  sit there), the modules folder (the common parent of the gathered targets' module folders, default
  `Projects`; a folder in it is a module only when it holds `Sources/`), `TestParts.json` at the root,
  and the Tuist manifests where the gathered facts place them: each project's `Project.swift`,
  `Tuist.swift` in the Tuist folder and beside the `Tuist/` folder, and the helpers with their
  subfolders in the `Tuist/` folder found from the Tuist folder upward. It needs no generated project.
  It prints one `✗` line per broken rule and exits 1, or one `✓` line and exits 0. A target a plan
  disables (`"enabled" : false`) breaks one, in every plan.
- `snapshot-record` never overwrites a reference that was not deleted; to update one, delete the image
  first. Both of its passes run as `armador test` does, `--xcodebuild` default `direct`; with `--macos`, each
  warns about a main display of scale 1 (below). No tvOS snapshot has been recorded or checked through it yet.
- Every run of `test` ends on the result bundle's figures, after xcsift's TOON block and the summary
  paths, and so does each run of `test-parts`, `showcase` and `snapshot-record`. These are the counts to
  quote, not the TOON block's (`build-and-commands.md` § After every run):

  ```text
  ▶ results (result bundle): 41 passed · 3 failed · 0 skipped
    ✗ ExampleTests.ExampleTests testExample() — Tests/ExampleTests.swift:12
    ✗ ExampleTests.ExampleTests testOther() — Tests/ExampleTests.swift:20
    ✗ ExampleTests.ExampleTests testThird() — Tests/ExampleTests.swift:28
  ⚠︎ xcsift counted 0 failed tests; the result bundle records 3
  ```

  The names stop at 30, then `… and N more`; a green run prints the counts line alone; the `⚠︎ xcsift`
  line appears only when xcsift's failed count differs from the bundle's, names the test runner's
  relaunch when the raw log records one, and says how many of the failures are test runners that could
  not be installed or launched. An unreadable bundle reads
  `▶ results (xcsift's reading of the log — result bundle unreadable): …`. Other `⚠︎` lines can follow,
  none of which changes the exit code:

  ```text
  ⚠︎ 1 passed test recorded 1 warning (a warning does not fail a test):
    ⚠︎ ExampleUITests.LaunchTests opensTheList() — XCTFail: no list — UITests/LaunchTests.swift:12
  ⚠︎ the test runner was relaunched once after an unexpected exit, crash or test timeout; the tests after the one it stopped in ran again in a new runner
  ⚠︎ -only-testing:ExampleUITests/LaunchTests/opensTheList matched no test that ran — Swift Testing names a function with its parentheses: -only-testing:ExampleUITests/LaunchTests/opensTheList()
  ```

  A run that boots its device says whether it did or found it running. A direct run (`--no-parallel`, a
  cap of one, a watch or tvOS run) reads `▶ device: booted by this run, left running (a direct run — …)` or
  `▶ device: was already running (a direct run — …)`. A `-testPlan` run with no typed parallelism is
  decided by the plan: one with a parallelizable target tests on clones and reads
  `▶ device: not booted by this run (the test plan tests in parallel, on clones, …)`, one whose every
  target is serial is a direct run, and one armador cannot read reads
  `▶ device: booted by this run (the test plan decides parallelism — …)`, since xcodebuild may shut
  the device down to clone it. A run of the `UITests` or `OnRequest` plan whose plan
  file lacks the configuration armador selects stops before any device is created or booted,
  with a `✗` line naming it, exit 64.

### `armador test` options

- `--label <L>` (none): names the run's files, `build/TestResults-<L>.xcresult` and its log, summary
  and run record.
- `--max-workers <n>` (a memory-aware cap; with `-testPlan`, the plan's): parallel simulator clones;
  `0` lets xcodebuild size it, `1` runs on the device.
- `--no-parallel` (off): run on the destination device, no clones; overrides a plan.
- `--default-allowance <s>` (`120`; with `-testPlan`, the plan's): the per-test execution-time
  allowance; `0` omits it.
- `--max-allowance <s>` (`300`; with `-testPlan`, the plan's): the maximum per-test allowance; `0`
  omits it.
- `--slow-threshold <s>` (`1.0`): lists slower tests in the summary's `slow_tests`; `0` omits the
  listing.
- `--record-snapshots never|missing|failed|all` (unset): the snapshot reference policy for the run.
- `--record-replays none|once|rewrite` (unset, playback): the Replay HAR recording mode for the run.
- `--archive-results` (off): copy the run's bundle, log and summary to a runner-local archive, kept 7
  days.
- `--xcodebuild direct|via-tuist` (`direct`): `via-tuist` runs `tuist xcodebuild test`, which uploads
  the run to Tuist's test insights.
- `--device iphone|ipad|duo-cover|duo-inner` (`iphone`): iOS only; run on this worktree's simulator of
  that model, created on first use; suffixes the label. On the Duo it only hands the display to the
  test process (`TEST_RUNNER_ARMADOR_DUO_DISPLAY=cover|inner`); the UI tests set it with
  `XCUIDevice.hinge`, and armador never folds or turns the device.
- `--build-for-testing --test-products <p>.xctestproducts`: build the tests into one bundle and run
  none; a build warning fails it, with the same one exemption as `armador build`.
- `--without-building --test-products <p>.xctestproducts`: run the tests in that bundle without
  compiling; needs no workspace. With a `-testPlan` and no typed `-only-testing`, it tests only the
  plan's enabled targets for the platform and prints them on a `▶ test targets:` line; a plan with none
  stops with exit `64`.
- `--clean` (off): clean the workspace's targets for the destination first, so every warning prints
  again; refused with `--without-building`.

With `-testPlan <Plan>` forwarded, the plan owns the run's tuning (parallelism, timeouts, allowances,
diagnostics collection) and armador writes none of those flags, except an option typed on the command
line, which overrides the plan. Every test switch is one of these options; an exported environment
variable does nothing.

A macOS run that runs UI tests is checked first: no user at the console, a locked screen, every
display asleep, or a UI-test runner an earlier run of this checkout left running stops it before
anything is built, with exit `75`; the line names the runners by name and pid and says to run
`armador test-cleanup`, since `armador test` itself ends nothing. A run that starts holds a
display-sleep assertion until it ends.

A macOS run that runs snapshot tests (`-testPlan Snapshot`, or an `-only-testing` selector naming a
`…SnapshotTests` target), recording or verifying, goes on with a `⚠︎ preflight:` warning when the main
display's scale is 1: its pictures may come out blurred against references in 2x pixels, and a reference
recorded there is not kept unless it was checked. A scale that cannot be read is a warning too.

Every run of `-testPlan UITests` or `-testPlan OnRequest` (the UI tests run only on request,
[the conventions](app-conventions.md) § 4.4), in every build mode, gains
`-only-test-configuration NoScreenCapture`
on macOS (automatic screen capture off: on the Mac it records the whole desktop) and
`-only-test-configuration ScreenCapture` on the simulators (video kept for a failed test); the banner
prints it as `▶ screen capture: <plan> configuration <name> — …`. A typed `-only-test-configuration` /
`-skip-test-configuration` on either plan, a macOS UI run outside those two and the `Showcase` plan, and a
macOS `Showcase` run not selecting `Window` alone exit `64` before anything runs.

## Run, screenshot & simulators

```bash
armador run <platform> [scheme] [--bundle-id <id>] [--xcodebuild <route>] [launch arguments…]
armador shot <platform> [scheme] --output <png> [--settle <s>] [--bundle-id <id>] \
  [--xcodebuild <route>] [--no-build] [--terminate] [launch arguments…]
armador showcase <canvas> [--appearance light|dark] [--native] [--date YYYY-MM-DD] [--xcodebuild <route>]
armador sim-ensure <platform>                     # create this worktree's simulator if missing
armador sim-reset <ios|visionos|watchos|tvos> [--full|--light] [--scheme <s>] [--device <d>]  # prepare it for UI tests
armador sim-erase <ios|visionos|watchos|tvos> [--device <d>]   # factory-reset this worktree's simulator
armador sim-prep <ios|visionos|tvos> [--device <d>]    # boot it headless and wait for the boot
armador sim-grant-microphone [--apply]            # allow the simulator's microphone; dry run without --apply
armador sim-restart-core [--settle <s>]           # shut down every simulator and stop CoreSimulator
armador sim-logs [ios|visionos|tvos|macos] [--udid <u>] [--process <name>] [--subsystem <s>] \
  [--since 30m] [--style ndjson|syslog]           # the app's unified log → tmp/sim-logs/ or tmp/host-logs/
armador axquery <udid> [label]                    # "<centreX>\t<centreY>\t<label>\t<frame>" in points
mise run crashes <platform> [scheme] [options]    # shared task: armador crashes
armador crashes <ios|macos|visionos> [scheme] [--device <d>] [--since <d>] [--limit <n>] \
  [--symbols <path>] [--fail-on-crash]            # the app's crashes, read by manzanero crashes (JSON)
```

- `run` builds the scheme and launches it fresh: on a headless simulator found by the pinned runtime's
  UDID, or by opening the `.app` on macOS. The bundle id defaults to that of the app the scheme
  builds for the platform, from `build/armador.json`; on a simulator, a scheme that builds no app for it,
  or several, needs `--bundle-id`. The `.app` is found by the product's name in the build settings, so the
  target, the product and the scheme may be named apart.
- `shot` builds, launches, waits `--settle` seconds (default 12) and saves the simulator's composited
  scene as a PNG, with no GUI. iOS, visionOS and tvOS only; it finds the app as `run` does.
- `showcase` runs the app's Showcase UI flow on one canvas (`iphone-portrait`, `iphone-landscape`,
  `ipad-portrait`, `ipad-landscape`, `duo-cover-portrait`, `duo-cover-landscape`, `duo-inner-landscape`,
  `duo-inner-portrait`, `macos`, `tvos`, `visionos`, or `all`) and writes its screenshots to
  `documentation/design/current/`.
  `all` runs the canvases of the default scheme's platforms and names the ones it leaves out.
  `tvos` and `visionos` have no orientation, boot the platform's own simulator and always write native
  pictures. `--appearance` pins an iOS or a tvOS simulator; the Mac keeps its own and visionOS has no dark
  appearance.
  A canvas whose flow did not run, such as a macOS one the preflight refused, exports nothing, leaves its
  folder unchanged, says so in one `⚠︎` line and fails.
  A Duo canvas passes its display as `--device`; the flow sets the hinge with `XCUIDevice.hinge` and
  turns every iOS device with `XCUIDevice.orientation` itself, so armador drives no simulator from outside.
- `axquery` runs `manzanero tree` on the simulator and prints each labelled element's centre and
  `[x, y, width, height]` frame, in points.
- `sim-logs` reads the checkout's simulator for the platform, which must be booted, or the one `--udid`
  names; `macos` reads this Mac's own log
  ([build and commands](../specs/build-and-commands.md) § Run, screenshot, inspect).
  It passes `--info --debug`. Only `Logger` output is recoverable; `print()` never reaches the
  unified log. A simulator's debug and info lines are not persisted, so the app must still be running.
- `sim-reset` prepares the device for a UI-test run (the UI lane runs it, then `sim-prep`) and prints one
  line naming the reset and why. The light reset, the default on iOS, watchOS and tvOS, boots the device if it is off,
  never shuts it down, and uninstalls what the scheme (`--scheme`, default the app's) installs on that
  device: its apps and extensions, a watch app its iOS app embeds, and each UI-test runner
  (`<UI-test bundle id>.xctrunner`). It resets their privacy grants and resets the keychain; other apps'
  data, system settings, the pasteboard and the locale stay. The full reset, the default on visionOS,
  is `sim-erase` then a boot. `--full` / `--light` force either; both together are refused.
  `sim-reset watchos` resets on the watch the watch app, its extensions and its UI-test runner, and
  also gives the phone the watch pairs with the light reset, uninstalling there the default scheme's
  iOS app, extensions and runner; `sim-erase watchos` erases the watch only.
- The shared way of working keeps `sim-erase`, `sim-restart-core` and any simulator shutdown for the
  owner to run, outside the lane's own preparation. `sim-erase` prints no warning; `sim-restart-core`
  prints one line saying it shuts every simulator down.
- `crashes` runs `manzanero crashes` for the app a checkout builds: armador resolves the bundle
  identifiers of the scheme's app and extensions on that platform (from `build/armador.json`, the lookup
  `sim-reset` uses), never another platform's, and passes one `--bundle` for each; manzanero reads and
  groups the Mac's crash reports. `macos` reads the Mac's own processes (`--mac`); `ios` and `visionos` read
  this worktree's simulator (`--simulator <udid>`, `--device` picking another iOS model), found by name on
  the pinned runtime and never created, booted or otherwise touched; a device not created yet stops the
  command. `--since`, `--limit`, `--symbols` and `--fail-on-crash` pass through as typed: manzanero
  validates them and owns their defaults (`24h`, 5 frames). manzanero's JSON receipt goes to stdout
  unchanged and its exit code is armador's: 0 with or without crashes, 2 under `--fail-on-crash` when a
  crash of the app is in the window. It needs manzanero `0.5.0` or later: it reads `manzanero --version`
  first and stops with one line, exit 1, when manzanero is missing or older. A report can
  appear up to about half a minute after a freshly built app's first crash ([`gotchas.md`](gotchas.md)).
  App-only, a shared task a Swift package does not receive.

## Code style & housekeeping

```bash
mise run code-style-check [paths…]       # shared task: armador code-style-check; the whole style gate, changing no file
mise run code-style-fix [paths…]         # shared task: armador code-style-fix
armador code-style-check [paths…]        # settings, headers, Markdown, board, test matrix, SwiftFormat, SwiftLint
armador code-style-fix [paths…]          # module-aware Swift headers + SwiftFormat
armador code-style-headers --check|--fix [paths…]   # the header step alone
armador markdown-check [paths…]          # spans Xcode's Markdown preview breaks, and dead relative links
armador manifest-check                   # type-check the Tuist manifests; any compiler warning fails
armador swiftlint-config-check [config]  # the SwiftLint config is valid, every rule active; it and .swift-format keep the shared set
armador deps-outdated                    # newer mise tools, Swift packages, GitHub Actions; never fails
armador measures [--json] [--record] [--doc <path>]   # code measures (sitrep + a line split)
armador roadmap show [--open] [--directory <path>]    # the roadmap board; `armador roadmap` runs it
armador roadmap rotate <board> <id> [--dry-run] [--directory <path>]   # move done items to the archive
armador clean-scratch [--build|--tmp|--all] [--dry-run] [--keep <NAME>]… [--root <path>]
```

- `code-style-check` runs every part even after one fails, then prints one line per failed part with its
  remedy and exits 1. The roadmap and test-matrix parts run where the repository has the board and the
  page. With paths it runs only the headers, SwiftFormat and SwiftLint, over them, after the tool
  versions. The parts and their order are in `../specs/build-and-commands.md` § Style, docs, housekeeping.
- SwiftFormat and SwiftLint must be exactly the versions armador names (`app-conventions.md` § 1, *The*
  *lint and formatter pins*). On another one `code-style-check` fails its first part and runs the rest;
  `code-style-fix`, which runs SwiftFormat only, exits 1 before it changes a file. A missing tool stops
  each command that runs it.
- `code-style-headers`, `code-style-check` and `code-style-fix` stop before reading a file when no copyright owner is known:
  `COPYRIGHT_OWNER`, else `copyright_owner` in the app's table of the developer's armador file, else the
  app's Tuist `organizationName`, else `[general] copyright_owner`. The header's second line is
  `<App> · <Module>` (the name once when the module is the app's name; in a Swift package the module
  is the target whose folder holds the file), and the line under the copyright line follows the
  repository's licence file (`SPDX-License-Identifier: <id> · see the <file> file`,
  `See the <file> file for the licence.`, or `All rights reserved.` with no file); `COPYRIGHT_NOTICE`,
  else the app's table, else `[general]`, replaces it when non-blank. The header written before the
  licence line is read and rewritten keeping its year, so an app's first run after upgrading rewrites
  every file's header once, and `--check` lists every such file until then.
- `code-style-check`, `code-style-fix` and `code-style-headers` default to the modules folder, the `Tuist/` folder found
  from the Tuist folder upward, the `Workspace.swift` when there is one and each project's
  `Project.swift`, both outside the modules folder, `Tuist.swift` beside the `Tuist/` folder,
  `scripts` and `tools`: with everything at the root and no workspace,
  `Projects Tuist Project.swift Tuist.swift scripts tools`. A target's source folder outside all of these
  is read too.
  Each Swift package nested at the repository's first level (a folder with a `Package.swift`, apart from
  the `Tuist/` folder and the build and scratch folders) follows, and a file under its
  `Sources/<Target>/` or `Tests/<Target>/` names `<Target>` as its module. A default path the checkout
  does not have, such as `scripts`, is left out silently; a path named on the command line still stops
  the run when it does not exist. SwiftFormat leaves out that `Tuist/` folder's `.build`, and reads
  `.armador/swift-format`, then the app's root `.swift-format` when there is one, which only adds
  options: `swiftlint-config-check` fails on one it repeats.
  `markdown-check` defaults to every tracked `*.md` file, and it exits 1 on a finding. A path is given from
  the repository root, or absolute inside the repository; one outside it is refused with exit 64. A directory
  argument reads every `*.md` file in it and its subfolders, tracked or not; no option excludes a path,
  so a run that leaves some out names the files it reads. A failed run's last line says that it failed,
  whichever of the two passes found something.
  `swiftlint-config-check` defaults to `.swiftlint.yml`, and reads the root `.swift-format` too. It prints
  each allowed difference from the shared files (paths, own custom rules, stricter settings, a named file
  out of one rule) and fails on any other, with the shared value
  (`../specs/build-and-commands.md` § Style, docs, housekeeping).
- `manifest-check` type-checks `Project.swift`, `Tuist.swift`, `Workspace.swift` when present,
  `Tuist/Package.swift` and `Tuist/ProjectDescriptionHelpers` against the `ProjectDescription` module
  beside the `tuist` executable, with warnings as errors: `tuist generate` hides these warnings. It needs
  no gathered facts and runs no Tuist. With the manifests one folder down, it reads `Workspace.swift` and
  `Project.swift` there, every `Project.swift` one level below that folder, `Tuist.swift` beside the
  `Tuist/` folder, and the helpers and `Package.swift` of the `Tuist/` folder found from there upward.
- `measures --record` appends a row to `documentation/reference/code-measures.md` and exits 2 without
  sitrep. `--doc` names another page, from the repository root or by its absolute path.
- `roadmap show` exits 1 on a warning, such as an open item with no state, or an `owner` item that is
  neither a decision nor an action owed in the form of `.armador/wow.md` § Docs. `--open` prints an `owner`
  item's lines under its headline. The heading names the folder it reads. `roadmap rotate` edits files
  and runs no git command other than `git ls-files`. The `--directory` of both is relative to the repository
  root, or absolute, and both exit 1 on a folder that does not exist, which they name.
- `clean-scratch` deletes project-owned scratch: `tmp/` by default, `build/` with `--build`, both with
  `--all`. It is the prompt-free reset, run only when the owner asks.

## Docs & diagrams

```bash
armador diagrams [Module | --list]       # mmdr per .mmd → <Module>.docc/Resources/<name>.png
armador modules-graph                    # tuist graph → <app module>.docc/Resources/modules-graph.png
armador docs [--articles-only] [--clean] [--check [Module]]   # the merged DocC archive, or the check (a package: the check only)
armador docs-export [/base-path]         # static site → documentation/docc/site/
armador docs-serve                       # preview the merged archive on localhost:$PORT (default 8000)
armador docs-setup                       # one-time: warm Tuist's cache for external packages, regenerate
armador commands-graph [--check] [--tasks <dir>] [--sources <dir>] [--document <page>] [--output <dir>]
armador test-matrix [--check] [--document <page>] [--projects <dir>] [--manifests <dir>]
```

- How `docs`, `docs --check`, `docs-export`, `docs-serve`, `docs-setup` and `diagrams` behave:
  [`../specs/docc-documentation.md`](../specs/docc-documentation.md). In an app, `docs --check` judges
  the modules with a catalog, then each module with a catalog in a Swift package nested at the
  repository's first level, built once with `swift package dump-symbol-graph` and converted with
  `docc convert` from the module's own symbol graphs; its pass line names the judged
  modules, or says that nothing was judged.
- `commands-graph` writes one Mermaid source and its mmdr SVG per section of the app's commands index
  (see the top of this page); `--check` writes nothing and fails when they drift, when a section's image
  line is wrong, or when a task runs a subcommand armador does not have. `--sources` (default
  `Sources`) names armador's Swift sources, which it scans for what each subcommand runs; where that
  folder is absent, as in an app that installs the prebuilt binary, it takes the subcommand names from
  the binary and draws tasks to subcommands only, without the tools, and says so. A missing commands
  page is named, never created. `--tasks`, `--sources`, `--document` and `--output` are relative to the
  repository root, or absolute; `--output` must be a folder below the one that holds the page.
- `test-matrix` writes the generated sections of `documentation/reference/test-matrix.md`, measured from
  the test targets of the modules folder (the gathered one, the same module rule as
  `check-test-plans`; `--projects` names another), the test plans in the Tuist folder, and the Tuist
  helpers with their subfolders (`ProjectDescriptionHelpers` in the `Tuist/` folder found from the
  gathered Tuist folder upward; `--manifests` names another), over the default scheme's platforms; a test
  counts only on the platforms its own target builds for, by the gathered facts, and the table of targets by
  kind gives a row to each group of a kind's targets that share destinations and lowest systems;
  `--document` names another page, from the repository root or by its absolute path; `--projects` and
  `--manifests` take both forms too, and refuse a folder outside the repository;
  `--check` fails when one drifts. A missing modules folder is named, with the remedy; a missing page
  too, with the headings to write in it. The rest of that page is hand-written.
- mmdr, behind `diagrams` and `commands-graph`, panics on `rect rgb()` blocks and deeply nested
  `alt`/`else`.

## Release — TestFlight delivery

The tag comes first. A release needs the app's facts gathered and its workspace generated
(`mise run generate`); every task takes the platform (`ios`, `macos`, `visionos`, `tvos`) as an argument,
with no default platform where one is required. One app has released for tvOS, by its release records.
Ten of the shared tasks are the mise side; each is one line that runs its
subcommand.

```bash
mise run release [--platforms ios,macos] [--no-upload]   # shared task: armador release, run by the owner only
mise run release-tag [--build N] [--micro N]           # shared task: armador tag
mise run release-all [tag] [--platforms ios,macos] [--no-upload]   # shared task: armador release-all
mise run release-all --trial [--platforms ios,macos]   # a trial: tags, publishes and uploads nothing
mise run archive <platform> [--build N] [--marketing V]   # shared task: armador archive
mise run export <platform> <type>                      # shared task: armador export
mise run validate <platform>                           # shared task: armador validate
mise run publish-release [tag]                         # shared task: armador retain
mise run testflight <platform>                         # shared task: armador upload
mise run upload-all [--platforms ios,macos]            # shared task: armador upload-all
mise run status [platform] [--build N] [--limit K]     # shared task: armador status
```

Every shared task passes its arguments through, so each takes every flag of its subcommand:

```bash
armador version [--micro <n>] [--build-only | --marketing-only]   # the CalVer version a tag would get
armador version --next [--declared <V>]       # the version to release next where tags are v<version>
armador release [--micro <n>] [--build <N>] [--platforms <list>] [--xcodebuild via-tuist|direct] \
  [--skip-validate] [--no-upload] [--skip-upload-check]   # tag HEAD, push the tag, then release-all
armador tag [--micro <n>] [--build <N>]       # tag HEAD v<marketing>_<build>, record it, stop for the push
armador release-all [tag] [--platforms <list>] [--xcodebuild via-tuist|direct] [--skip-validate] \
  [--no-upload] [--skip-upload-check]          # the whole release of the pushed tag
armador release-all --trial [--platforms <list>] [--xcodebuild via-tuist|direct] [--skip-validate]
armador archive <platform> [--micro <n>] [--build <N>] [--marketing <V>] [--xcodebuild via-tuist|direct]
armador export <platform> app-store|ad-hoc|development|developer-id   # re-sign the archive for a type
armador validate <platform> [--artifact <path>]   # altool --validate-app on the app-store artifact
armador retain [tag] [--draft] [--skip-github]   # artifacts + dSYMs + manifest → the tag's GitHub Release
armador upload <platform> [--skip-upload-check]   # altool --upload-package on a release's artifact
armador upload-all [--platforms <list>] [--skip-upload-check]   # every platform's app-store artifact
armador status [platform] [--build <N>] [--limit <K>]   # App Store Connect processing state
```

- `release` is the whole release in one command: it tags `HEAD`, or reuses the release tag already there,
  pushes that tag and no branch, and runs `release-all` on it. A run that stopped is continued by running it
  again. It refuses an agent session, is the only task an app gets that pushes, and has no `--trial`. In
  armador's own repository `mise run release` is another task (§ Repository tasks).
- The same by single steps: `release-tag`, then the owner runs `git push origin <tag>`, then `release-all`,
  which checks the tag, archives, exports and validates each platform, creates the GitHub Release through
  `retain` and uploads through `upload-all`. Each step also runs by itself to redo it.
- With no tag typed, `release-all` releases the release tag that points at `HEAD`, whatever version a lone
  `archive` recorded since; with several there, it lists them and asks for one to be typed.
- `upload` (`testflight`) and `upload-all` send one release: they refuse artifacts of different builds, a
  build no release tag names (a lone `archive`'s) and one archived from another commit than its tag's.
- `retain` files the recorded build under its own tag, and refuses a typed tag that is another build's and
  a build the uploads would refuse. It creates no tag.
- A build of the lone `archive` and `export` is for looking at or installing on a device; `validate` takes
  it too, since validating uploads nothing.
- `release-all` runs the app's `release-archive-audit` task after each archive, and `upload` and
  `upload-all` run its `release-upload-check` task, each with `ARMADOR_ARCHIVE_PATH`, `ARMADOR_PLATFORM`,
  `ARMADOR_SCHEME`, `ARMADOR_MARKETING_VERSION` and `ARMADOR_BUILD_NUMBER` set where they apply (the
  upload check gets no archive path). One line at each place says what became of the task: it ran and
  passed, the app defines none, or `--skip-upload-check` skipped it. `archive` run by itself does not run
  the audit, and ends with one line: the `mise run release-archive-audit <platform>` that runs it, or that
  the app defines none.
- `release-all --trial` archives, audits, exports and validates every platform under one version and stops.
  It needs no tag, builds `HEAD` with any uncommitted changes, and keeps its files in `build/trial/`,
  which no release step reads. A tag, `--no-upload` and `--skip-upload-check` are refused with it.
- `archive`, alone or in `release-all`, prints the version and build it stamps and where they come from
  (the tag, the trial, the command line, or computed now); the manifests' own version settings are never
  the source.
- Uncommitted changes to tracked files stop `release`, `release-tag` and `release-all`. Every other release
  task, and `release-all --trial`, runs with them: `archive`, `export`, `validate`, `publish-release`,
  `testflight`, `upload-all` and `status` do not look at the working tree. Untracked files are never counted.
- `version --next` is for a repository tagged `v<version>`, with no build number, such as a Swift package;
  an app's tags never count. It prints one past the highest counter among this month's tags, or 100.
  `--declared`, the version the sources state, is printed instead while its release is unfinished: of this
  month, and with no tag or its tag at `HEAD`. The other options are refused with `--next`.
- `status` lists a build only some minutes after its upload, and an empty answer says so.
- `--platforms` defaults to the default scheme's platforms, tvOS among them and watchOS never, and a
  platform outside them is refused.
  `--no-upload` stops after the GitHub Release; `--skip-validate` skips altool validation;
  `--skip-upload-check` skips the app's `release-upload-check` task.
- `archive`, `release-all` and `release` take `--xcodebuild`: `via-tuist` (the default) runs
  `tuist xcodebuild archive`, `direct` runs `xcodebuild archive` with the same arguments.
- `archive`, `export` and `release-all` stop first when no signing team resolves (`DEVELOPMENT_TEAM`,
  else `team` in the developer's armador file); `release-all` checks it before the release gate and
  before staged artifacts are cleared, and `release` before it tags. Before that, with `XCODE_VERSION` set,
  they stop (exit 5, with `machine`'s message) when the Xcode under `DEVELOPER_DIR` is another version. The
  echoed command line shows the team as `DEVELOPMENT_TEAM=[REDACTED]`, altool's key and issuer ids as
  `[REDACTED]`, and the home folder as `~`.
- A failed upload check, a release the gate refuses and a version outside its limits print their
  message and exit 1, without the usage text.
- `retain --skip-github` writes the manifest and the record and does not call `gh`;
  `--skip-git-hub`, the spelling ArgumentParser derived before the flag was named, is still accepted.

→ [`../specs/testflight-delivery.md`](../specs/testflight-delivery.md), and its § Authentication for the
App Store Connect key.

## Game Center

```bash
armador game-center [--bundle <path>] [--offline] [--verbose]   # the .gamekit bundle against App Store Connect
armador game-center --apply [--yes] [--processing-timeout <seconds>] [--bundle <path>] [--verbose]   # writes what differs; the owner only
```

- `game-center` compares the app's Game Center resources file, the `.gamekit` bundle Xcode's Game Center editor
  writes, with App Store Connect, and tells which achievements, leaderboards, activities, localizations, pictures
  and links of an activity to leaderboards are new, changed, unchanged or only in App Store Connect. App Store
  Connect is asked about activities only when the bundle holds one. No shared task runs it.
- **Without `--apply` it only reads.**
- **`--apply` writes what the comparison calls new or changed, and only the owner runs it**: an agent session is
  refused before any request, as `release` refuses one. It prints the comparison and the plan with the app's id
  and bundle id, and asks on the terminal before the first write; only `yes` goes on. `--yes` skips the question;
  with neither a terminal nor `--yes` it exits 64. It does not go with `--offline`.
- `--apply` never deletes, archives, submits for review or releases, takes no link away, and armador cannot undo
  what it wrote. An entry whose newest version is not in preparation (`PREPARE_FOR_SUBMISSION`) and differs is
  named and skipped.
- A run with `--apply` that stopped is run again: it compares again and writes only what is missing.
- A request that times out or loses its connection is sent again up to three times, after 5, 15 and 30 seconds, each
  with a line, with `--apply` and without. A creation is not: the run stops and says that it may or may not have
  reached App Store Connect, which the next run finds out.
- `--processing-timeout` is the most seconds `--apply` waits for App Store Connect to process the pictures
  (default 600; 0 looks once).
- `--bundle` names the bundle, from the repository root or by its absolute path. Without it, the command takes
  the one `.gamekit` folder in the repository; with none or several it lists what it found and exits 64.
- The bundle is checked before anything is asked, and every problem is printed together: among others a picture
  file that is missing or is no PNG or JPEG of 1024 × 1024 pixels, one line per file with how many localizations
  use it, and a value App Store Connect does not know, such as a formatter, with those it does; and what breaks
  a limit Apple states, such as more than 100 achievements or an identifier over 100 characters. A localization
  of an achievement needs its picture; a leaderboard's may go without. An activity needs one default picture, a PNG
  or a JPEG of any size, and links only to leaderboards of the bundle; a picture per language and a fallback
  address of an activity are refused, since armador does not send them. `--offline` stops there, and needs
  neither the gathered facts nor a key.
- `--verbose` also shows what is unchanged, and every value a new entry and a new localization would be written
  with, one per line, a long text cut, and each new picture's file with its size in pixels. The question of
  `--apply` is printed under a line that says so.
- Exit status: 0 when the comparison ran, whatever it found, since a difference is not a failure; with `--apply`,
  0 only when App Store Connect then holds everything the file does; 1 for a bundle with a problem, a failed
  request, a question not answered `yes`, or a run with `--apply` that skipped something or left a difference;
  64 for a wrong command line, no bundle or several.

→ [`../specs/testflight-delivery.md`](../specs/testflight-delivery.md) § Game Center resources: what is
checked, what is compared, what is asked, and what `--apply` writes and in which order.
