# Build & command reference

Every command armador offers, and the behaviour behind it. In an app that adopts armador, **Tuist**
generates the project; **mise** pins every tool and owns every task (`mise.toml`); the **`armador`**
Swift CLI ([ADR-0003](../decisions/0003-mise-swift-tooling-migration.md)) is the single implementation
behind the build, test, run, screenshot, release, code-style, DocC and housekeeping tasks. The app's
`mise/tasks/*` are
thin shims over it, with no shared shell library behind them. The release, machine, generate, code-style,
`crashes` and `result-uploads` shims are shared support files that armador writes (§ *The support files*);
the build, test and docs shims are still the app's own.

The shared way of working (`Support/wow.md`, which an app receives as `.armador/wow.md`) carries the
short rules; this file is the full surface. Test *strategy* (what to test, the run profile, CI lanes) is
[`testing-strategy.md`](testing-strategy.md); release *flow* and auth is
[`testflight-delivery.md`](testflight-delivery.md). The option tables and sample output are in
[`../reference/commands.md`](../reference/commands.md).

## Hard rules

- Always generate with `mise run generate`, which runs `tuist generate --no-open` (never letting it
  open Xcode) and gathers the facts; a bare `tuist generate` gets no signing team. Re-generate after
  adding or removing files.
- **Never run `xcodebuild` or `tuist test` directly, and never inline `xcodebuild test` or a hardcoded**
  **`-destination` in a task.** Every test path goes through `armador test`, the one chokepoint that
  forwards the lane's test plan (whose tuning then decides parallelism and timeouts), applies the
  memory-aware worker cap and per-test timeout only to a run without a plan or with a typed override, and
  streams live raw logs to the console and `build/xcodebuild-<label>.log`.
- **The app describes itself in its Tuist manifests; armador carries no app's name.** `mise run generate`
  (`armador generate`, § *`armador generate`*) runs `tuist install` (when `Tuist/Package.swift` exists) and
  `tuist generate`, then `tuist dump` and `mise tasks ls --json`, reads the `.xcscheme` files Tuist
  generated (the schemes are what those files say, never inferred from target dependencies), and writes
  what it gathers to
  `build/armador.json`, stamped with armador's version and the inputs' state. It stops first when
  `tuist version` is below the lowest supported Tuist, 4.217.0. Every command that needs
  the app reads that file; a missing, unreadable, stale or other-version file stops the command with exit
  1 and the line to run (`FactsAccess`, `GeneratedFactsError`). When the running armador is **older** than
  the one that gathered the file, the line does not send the reader to `mise run generate` first: the usual
  cause is a shell opened before the checkout's pin moved, so it says to open a new shell or run
  `mise x -- armador …`, and to generate only if the checkout does pin the older one. A version that cannot
  be compared, or the same number with another suffix, gets the plain advice. Stale means a Tuist
  input changed: the stamp hashes the Tuist side and the mise side (`mise.toml`, the task files) apart,
  and a change on the mise side alone prints one `⚠︎` note on stderr and goes on with the facts as gathered
  (`GeneratedFactsFreshness`). On the mise side a TOML file counts whole and a task script only by its
  path, so an edit of a script's text, which cannot change the gathered task names, gives no note.
  `ARMADOR_FACTS` names another file. A handful of commands that need no app (`generate`, `machine`, the support and Xcode
  pin commands, among others) never read it.

  | Fact | Where it comes from |
  |---|---|
  | The default scheme | The workspace's name, else the project's |
  | Platforms per scheme | The destinations of the targets each scheme builds; `<name>-Workspace` all of them |
  | Bundle id per scheme | The bundle id of the first app target each scheme builds; `run`, `shot` and `showcase` take that of the app it builds for their platform (§ Run, screenshot, inspect) |
  | The app's module | The app target the default scheme builds; `Application` when none |
  | The modules folder | The common parent of the module folders, a module folder being the one holding a source folder's `Sources/` or test-kind folder below some folder (a package's `Package/Sources/<target>` names none); `Projects` when none |
  | The Tuist folder | The repository root when it holds `Workspace.swift` or `Project.swift`, else the one subfolder that does |
  | The app's tasks | `mise tasks ls --json`, for the release hooks |
  | The copyright owner, when the developer's app section names none | The project's `organizationName` |

  The values that belong to the developer, not the app (the signing team, the copyright owner and
  notice) live in the developer's armador file, `~/.config/armador/config.toml` (`[general]`, and
  `[app.<name>]` over it for one app; `armador config`), never in an app's `mise.toml`; the variables
  `DEVELOPMENT_TEAM`, `COPYRIGHT_OWNER` and `COPYRIGHT_NOTICE` override it, as on CI. The App Store
  Connect key lives in `~/.appstoreconnect/private_keys/` or the `ASC_*` variables. The variables that
  remain:

  | Variable | Meaning |
  |---|---|
  | `DOCC_SKIP_TARGETS` | Third-party targets, comma-separated, exempt from DocC warnings-as-errors |
  | `XCODE_VERSION` | The toolchain pin (§ *The Xcode pin*) |
  | `SIM_OS_VERSION`, `SIM_OS_VERSION_*`, `SIM_DEVICE_TYPE_*`, `SIM_DEVICE_*` | The simulator matrix; watchOS and tvOS have a runtime pin of their own |
  | `DEST_MACOS` | The macOS destination; default `platform=macOS,arch=<host architecture>` |
  | `DEVELOPMENT_TEAM`, `ASC_*` | The release ([`testflight-delivery.md`](testflight-delivery.md)) |
  | `COPYRIGHT_OWNER`, `COPYRIGHT_NOTICE` | The Swift header's copyright line (§ *Style, docs, housekeeping*) |

  The complete list, with every default and the variables armador reads from CI and mise or sets for
  its children, is [`../reference/environment.md`](../reference/environment.md).

  The workspace (`<name>.xcworkspace`), the project, the workspace scheme (`<name>-Workspace`), the
  test scheme (`<name>-Tests`), the release artifact names, the results-archive folder, the DocC
  setting prefix (`<NAME>_DOCC_`) and the docs landing page all derive from the default scheme's name
  (`AppIdentity`, ReleaseCore, read from `AppContextStore`). In a test run no facts are loaded and the
  name is the placeholder `ExampleApp`.

  The workspace sits in the Tuist folder (`Apps/<name>.xcworkspace` when that folder is `Apps`). Every
  `-workspace` argument (build, run, shot, test, archive, docs) and every `tuist` command that needs the
  Tuist project's folder (`docs-setup` adds `--path <folder>`, `modules-graph` passes it as its `--path`)
  takes the location from `WorkspaceLocation` (ReleaseCore); at the root, no `--path` is added.
  `tuist xcodebuild` is given the same `-workspace` path.

  Each module lives at `<modules folder>/<Module>/` (`Sources/`, `Tests/`, `SnapshotTests/`, …), and
  every `Projects/` path below means that folder: `ModulesLocation` (ReleaseCore) reads it from the facts,
  and a folder of several components (`Sources/Modules`) is matched component by component.

  The app's own module (`AppIdentity.moduleName`, `Application` when none is gathered) names the showcase
  flow's UI-test target (`<app module>UITests`), the module the DocC check builds through the app's
  scheme, the catalog `modules-graph` writes into and the flow folder a showcase README names.
- **Simulator destinations are not in `[env]`**: armador composes
  `platform=<iOS|visionOS|watchOS|tvOS> Simulator,id=<udid>` from the device `SimulatorEnsure` just resolved or
  created, and logs it once per run. There is no `DEST_IOS`/`DEST_VISIONOS`, because a name-based
  destination fails outright (*multiple devices matched*, zero tests run) as soon as two devices share
  a name. Only `DEST_MACOS` lives in `[env]`, and only to override the default, the running Mac's
  `platform=macOS,arch=<arm64|x86_64>`; macOS has no simulator to identify.
- **The per-worktree device name comes from `WORKTREE_TAG`, and its override input is**
  **`SIM_WORKTREE_TAG`.** `SIM_DEVICE_IOS`/`SIM_DEVICE_VISIONOS` default to `<model> (<checkout dir>)`
  through `WORKTREE_DIR` → `WORKTREE_TAG`; a CI configuration sets `SIM_WORKTREE_TAG` (for example to
  the service's name) so the CI device's name cannot collide with CoreSimulator's own `<name> (clone)`
  shape. Exporting `WORKTREE_TAG` itself has no effect, since its template reads `SIM_WORKTREE_TAG`.
  The rest of the matrix takes a **one-off override** from the environment:
  `SIM_OS_VERSION=<version> mise run …`, `SIM_DEVICE_IOS='<name>'` (taken verbatim, unsuffixed),
  `SIM_DEVICE_TYPE_IOS='<model>'` and the visionOS twins; a permanent change is an edit to `mise.toml`.
  See [`../reference/gotchas.md`](../reference/gotchas.md) § *Every checkout gets its OWN simulator*.
- **The watch runtime has its own pin.** watchOS versions are not iOS's, so a watch device lives on
  `SIM_OS_VERSION_WATCHOS`, never on `SIM_OS_VERSION`; a watch command and `machine` stop naming the
  variable when an app that tests on watchOS (the default scheme's or the `<app>-Tests` scheme's
  platforms) does not set it. The variable per platform is `SimulatorList.runtimeEnvironmentVariable`.
- **The tvOS runtime has its own pin**, `SIM_OS_VERSION_TVOS`, by the same rule and with no fallback:
  Xcode 13.4 shipped iOS 15.5 with tvOS 15.4. The device is `SIM_DEVICE_TVOS`, created from
  `SIM_DEVICE_TYPE_TVOS`; an app that does not test on tvOS needs none of the three.
- Platform is an **argument** to every task that works on one; which command takes which is in
  [one table](../reference/commands.md#the-platforms-each-command-takes). No
  privileged default platform. Two rules decide the refusals, which come before any other:
  `Platform.isReleasable` for the release commands, false for watchOS alone, and
  `Platform.supports(_:)` for each `AppRunCommand` apart (`run`, `shot`, `crashes`, `sim-logs`,
  `sim-prep`), false for watchOS in all of them and for macOS in
  `shot` and `sim-prep`
  ([`../reference/app-conventions.md`](../reference/app-conventions.md) § 3.1, § 3.2).
  `PlatformCommand` joins them into the platforms of each command, from which its help and its shell
  completion are made. A command refuses a platform it does not take with the reason, not as an unknown word.
- **`--help` prints the help and nothing else.** ArgumentParser runs a command's `validate()` before it
  looks for the flag, when every argument is typed or has a default, so what a validation prints would stand
  above the help. `HelpRequest` reads the flag from the command line first, and a missing
  `build/armador.json` is then not reported.
- Don't re-wrap a `mise run` task: it already emits a structured TOON summary
  (errors/warnings/passed_tests/slow_tests, never coverage, because xcsift's coverage reader is
  SwiftPM-only; gotchas § *xcsift's `-c` produced NO coverage*). Piping it through `xcsift` or
  redirecting to a log file swallows or duplicates that formatting. The xcsift flags apply **only** to
  RAW `xcodebuild`/`tuist`/`swift build|test` invocations (`xcsift -f toon -q`; add `--xcbeautify` when
  piping from `tuist` without `--verbose`, whose output is formatted, while with `--verbose` it is raw;
  `-q` silences a run that succeeded with no warnings, so drop it for a test run whose counts matter).
- `mise install` installs the pinned toolchain. **Read `mise.toml` for the live versions**: a copied
  version list in a doc is stale the day a pin moves.

## armador — installation, the Xcode pin, output

### armador is installed by `mise install`

`armador` is a **command on PATH**. It lives in its own repository and ships as a prebuilt binary in a
GitHub release, with its support files as a SwiftPM resource bundle beside it. An app pins the release
in its `mise.toml` through mise's `github:` backend, so `mise install` installs it the way it installs
every other tool, and nothing compiles:

```toml
[tools]
"github:<owner>/armador" = "<version>"

[hooks]
postinstall = "armador xcode-pin && armador support-write"
```

(`[hooks]` needs mise's `experimental` setting.) The hook pins the Xcode (§ *The Xcode pin*) and writes
the support files (§ *The support files*). `xcode-pin` is optional there: it rewrites only its own
`DEVELOPER_DIR` line in the untracked `.env.local`, and an app that treats that file as hand-written
leaves it out of the hook and runs `armador xcode-pin` by hand instead.

- **`mise install` is the bootstrap.** A task run before it fails with `command not found: armador`,
  the honest message; the task shims carry no per-task guard.
- **A prebuilt binary, not a build in the app.** A cold build of the package in an app's `postinstall`
  hook took minutes on CI; a release asset installs in seconds and is the same binary on every machine.
  An app never vendors a copy of armador.
- **A pin bump is one commit**: the new version in `mise.toml`, and the diff `support-write` makes to
  the generated files after `mise install`.
- **CI adds no step.** `mise install` already runs first in every job.

### The support files: `support-write` and `support-check`

armador's `Support/` folder holds the files every app receives: `wow.md`, the shared way of working;
`swiftlint.yml`, the shared SwiftLint rule set (the opt-in rules, the thresholds, and the custom rules
behind the way of working: `positive_platform_conditions`, `logger_message_prefix`,
`no_machine_local_paths`, `no_work_ids_in_comments`); `swift-format`, the
shared SwiftFormat options; and `tasks/`, the shared
mise task shims (`machine`, `generate`, `code-style-check`, `code-style-fix`, `release`, `release-tag`, `release-all`, `archive`,
`export`, `validate`, `publish-release`, `testflight`, `upload-all`, `status`, `crashes`,
`result-uploads`). They are the resources of
the `ArmadorSupport` target, so the bundle sits beside the executable in a local build and in the release
archive; a binary copied away from its bundle fails with a message listing the folders it looked in.

- **`armador support-write`** (run by the app's `postinstall` hook) writes `.armador/wow.md`,
  `.armador/swiftlint.yml` and `.armador/swift-format`, each under a "generated" header, and the shims
  into `mise/tasks`, and reports only what changed. The app's root `.swiftlint.yml` names
  `.armador/swiftlint.yml` as its `parent_config`, and `swiftlint-config-check` holds it to that
  (§ Style, docs, housekeeping). SwiftFormat reads `.armador/swift-format` first and the app's own root
  `.swift-format` after it, when there is one, which the same check holds to adding only. A Swift
  package receives the three files and only the shims `generate`, `machine`, `code-style-check` and
  `code-style-fix` (§ A repository that is a
  Swift package). A tracked `.armador/files` lists every generated file; a file an earlier armador listed and this one no longer
  ships is removed on the next write. Only listed paths are ever removed, so an app's own task never is.
  A task of the app's own under the name of a shared one is replaced without a question, and its former
  text stays in git.
- **`armador support-check`** fails when one of those files is missing, edited, not executable or left
  over, and names the remedy: run `mise install` and commit the result. It exits 1 with that report on
  stderr and no usage text, because the checked tree is at fault, not the command line.
- **`armador machine`** runs the same check after verifying the toolchain pin (§ Style, docs,
  housekeeping).

The app tracks the files and imports the way of working from its `AGENTS.md` with the line
`@.armador/wow.md`. They are never edited in the app: a change is made in armador and arrives with the
next pin bump.

### The version and the release archives

`Sources/ArmadorCore/ArmadorVersion.swift` is the single version source: `public let armadorVersion =
"<version>"`. `armador --version` prints `armador <version>`,
the packaging tasks read the same line, and a release is tagged `v<version>`.

The version has the shape of an app's marketing version
([`testflight-delivery.md`](testflight-delivery.md) § *Versioning*): `YYYY.MM.MICRO`, the year, the
month with two digits, and a counter of the releases of that month that starts at 100, as in
`2026.07.100`. Decided by the owner, so that armador and the apps are numbered alike. The tag carries
no build number: a tool is pinned by its version alone. The releases up to `0.1.9` keep their numbers.
A test and the release tasks hold the shape only as three numbers separated by dots, with an optional
suffix after a hyphen for a prerelease.

`mise run release` with no version computes the year, the month and the counter; a version the owner types
wins. `armador version --next --declared <version>` gives the answer: `VersionComputer.nextMarketing`
decides it from the month in UTC (the clock of an app's version), the local tags, the tags at `HEAD` and the
version the task reads from `ArmadorVersion.swift`. The command serves any repository whose releases are
tagged `v<version>`, a Swift package among them, needs no gathered facts, and prints the version alone. An
app's release tags carry a build number, so they never count. The rule and a rerun are in
[releasing](../reference/releasing.md) § *The flow*.

The packaging tasks write to `tmp/dist/<version>/`, one archive per target triple plus `SHA256SUMS`
over every archive there:

- **`mise run package`**: `armador-aarch64-apple-darwin.tar.gz`, a release build for Apple silicon,
  its debug map stripped (it names every object file by absolute build path), ad hoc signed. Developer ID
  signing and notarization are not part of it.
- **`mise run package-linux-musl`**: `armador-aarch64-unknown-linux-musl.tar.gz` and
  `armador-x86_64-unknown-linux-musl.tar.gz`, fully static, built on the Mac with the Static Linux SDK
  and the same toolchain and zlib overlay as `mise run linux`.
- **`mise run smoke-test [archive]...`** checks the checksums and each archive's contents, then unpacks
  it into a `libexec/` with `bin/armador` a relative link to it, and runs `--version`, `support-write` and
  `support-check` in a scratch app. A Linux archive runs only for the Mac's architecture, in the
  `container` tool with an image already present; otherwise it is checked but not executed, and says so.
- **`mise run third-party`** refreshes `ThirdParty/` from the resolved checkouts after a dependency
  changes.

Every archive holds, at its root, `armador`, the support bundle `Armador_ArmadorSupport.bundle`,
`license` and `ThirdParty/` (each dependency's licence and NOTICE, the Swift runtime's licence, and
`Package.resolved`). The Linux archives also hold `ThirdParty/static-linux-sdk/`: the verbatim licence
texts of the C libraries the Static Linux SDK links into static binaries (musl, curl, BoringSSL, zlib and
the rest of the SDK's `sbom.spdx.json`), tracked in the repository so packaging needs no network; the
macOS archive leaves that folder out, its binary linking none of them. The bundle sits beside the binary
because that is where armador looks for it (§ *The support files*), and one archive serves both
installers: mise's `github:` backend unpacks it and runs the binary in place; a Homebrew formula installs
it all into `libexec/` and links the binary into `bin/`. armador resolves the link before it looks, so the
bundle beside the real file is found. The macOS bundle has the `Contents/Resources` shape the build
makes; a Linux one is flat. `tar` runs without macOS metadata and with a neutral owner (`root`, not the
builder's account), then `gzip -n`, which leaves the name and time out of the compressed stream; the
entries' modification times still differ between builds.

### manzanero is a mise pin too, installed as a binary

manzanero is what `armador axquery` and `armador crashes` run by name; armador calls no AXe. `crashes`
needs manzanero `0.5.0` or later and checks the installed version first. No `armador test`, showcase
or test-parts path runs it: test infrastructure drives devices only through `XCUIDevice`, from inside
the UI tests. An app pins it in `mise.toml` `[tools]` through the `github:` backend, like xcsift:
`mise install` downloads the release tarball (`manzanero-aarch64-apple-darwin.tar.gz`), nothing
compiles, and the pinned copy wins on `PATH` over a Homebrew one inside every `mise run` / `mise exec`
(`mise which manzanero` names the mise install). The binary ships signed with a Developer ID, so the pin
needs no `postinstall` step (no ad hoc `codesign`).

### The Xcode pin: `xcode-pin` and `xcode-locate`

A host and every CI runner carry several Xcodes, so the one a lane runs on is set by the branch, never
inherited from the machine. The **version** is pinned in `mise.toml` `[env]` (`XCODE_VERSION`, beside
`SIM_OS_VERSION`); the **path** is derived once per machine and lives in the untracked `.env.local`,
because the same Xcode sits at a different path on every machine.

- **`armador xcode-pin`** (run by the `postinstall` hook, or by hand where the app leaves it out of the
  hook) resolves `XCODE_VERSION` and writes
  `DEVELOPER_DIR=<path>` into `.env.local`, which `[env] _.file` loads into every `mise run` and
  `mise exec` (an already-running activated shell keeps the values mise's hook last exported —
  § Configuration). The rewrite is minimal and idempotent: it replaces an existing uncommented
  `DEVELOPER_DIR=` line in place, or appends one with a generated-by note, and creates the file when it
  is missing; every other byte (`DEVELOPMENT_TEAM`, `TUIST_FULL_HANDLE`, comments) survives. A
  commented-out `# DEVELOPER_DIR=` is left alone. The transformation is pure
  (`ArmadorCore/EnvLocalPin.swift`, unit-tested); the command prints
  `✓ DEVELOPER_DIR pinned: <path> (Xcode <version>) → .env.local`. With `XCODE_VERSION` unset it refuses
  and says to run it as `mise install`.
- **`armador xcode-locate <version>`** is the read-only query both commands share
  (`ArmadorCore/XcodeInstallations.swift`, unit-tested). It lists `/Applications`, `/Applications/Xcode`
  (the Xcodes.app layout) and `~/Applications`, keeps bundles that carry
  `Contents/Developer/usr/bin/xcodebuild`, reads `CFBundleIdentifier` and `CFBundleShortVersionString`,
  and matches the version **in full** (`27.2` does not match `27.2.1`). Matches are distinct
  **bundles**: every symbolic link in a candidate's path is resolved first, so a hosted image's aliases
  of one Xcode are one match and the resolved real path is what is printed or written. Zero matches and
  two real bundles of one version are both errors (**ambiguity is refused, never resolved**), so a pin
  naming an Xcode the host lacks fails the `mise install` that would have written it. It prints only
  the path on stdout (diagnostics on stderr, exit 1 on failure). It is a directory walk because Apple
  ships no command that finds an Xcode by version (`xcode-select -p` and `xcrun` report only the
  selected one).
- **No pin, no run.** A missing `.env.local` is a silent no-op for mise, so a fresh checkout or CI VM has
  no `DEVELOPER_DIR` until the hook writes it; armador treats unset and empty alike as an error naming
  `mise install` (`DeveloperDirectory.required`) and refuses to spawn any toolchain child.
- **armador chooses nothing.** It reads `DEVELOPER_DIR` as required, prints
  `▶ xcode: Xcode <version> (XCODE_VERSION pin) — <path>` before spawning anything, and hands the value
  to every child explicitly as well as by inheritance. There is no `--developer-dir` option and no
  `xcode-select` shell-out; `xcode-pin` and `xcode-locate` are the subcommands that do not read
  `DEVELOPER_DIR` first, because it is what they produce
  ([ADR-0007](../decisions/0007-armador-has-no-xcode-fallback.md)).
- **A release is built by the pinned Xcode.** `archive`, `export` and `release-all` run the Xcode half of
  `machine`'s pin check before any work (`XcodePinGate`, `ToolchainPinCheck.xcodeFailure`): with
  `XCODE_VERSION` set they print the `▶ xcode:` line, run `xcodebuild -version` from `DEVELOPER_DIR` by
  absolute path, and on another version stop with exit 5 and `machine`'s own
  `✗ Xcode version: XCODE_VERSION pins …` line. Without `XCODE_VERSION` they check nothing.
- **One accepted gap.** A second Xcode of the same version installed after the pin was written is not
  noticed until the next `mise install`: ambiguity is refused when the pin is generated, not when it is
  read. The pinned path still names a real Xcode of the right version.

How CI derives the same pin, the `mise run machine` tripwire that checks it at the start of every lane,
and the bump procedure: [`testing-strategy.md`](testing-strategy.md) § Pin CI Xcode.

### armador output

Every status line armador writes goes through Apple's **swift-log** and one handler of its own,
`ArmadorLogHandler` (ReleaseCore), bootstrapped once in armador's `main()`. The line format is in
[`../reference/commands.md`](../reference/commands.md) § *armador output*.

- **UTC, ISO-8601, second precision**, then the level word for `warning` / `error` / `critical` only;
  `info` and `notice` carry none. A multi-line message gets the prefix on every non-empty line (fixed
  width, so aligned blocks stay aligned); blank lines stay blank. The level is `.info`, with no flag to
  change it.
- **The stream is the logger's, not the level's.** `ArmadorLog.output` writes stdout;
  `ArmadorLog.diagnostics` writes stderr (the `→ <command>` echo, the `▶ xcode:` / `▶ machine:` /
  `▶ allowances:` banner, the timing line, warnings and errors). A `warning:` can be on stdout and an
  info line on stderr.
- **Raw and un-prefixed on purpose**: output another program reads, or a generated view whose columns
  are its format. That is the `--json` of `machine` and `measures`; both views of `roadmap`; `axquery`'s
  TSV; the checkers' findings (`markdown-check`'s `<file>:<line>: …` lines, the failure blocks of
  `swiftlint-config-check` and `code-style-headers`, whose summary and pass lines are status lines);
  `diagrams --list`; `version`'s value and `xcode-locate`'s path; a child process's own bytes that
  `Shell` passes through (xcodebuild, xcsift's TOON, `log show`); and everything written to a file: the
  run summary and its record, the session report, `.env.local`, the sim-logs archive, the release
  manifests, the code-measures page. armador emits one GitHub workflow command of its own, the stall
  alert's `::warning`, which is all the alert shows on GitHub; it posts no PR comment
  (§ *`armador test` — options, banner, exit codes*). The `::error` lines in a log are xcsift's.
- **Piped into a program that stops reading** (`armador … | head -1`), armador drops what that stream no
  longer takes and goes on to its own exit code: a test run whose console was cut still writes its
  summary. It does not stop early, so a long command runs to its end. Text for stderr goes through
  `ArmadorLogStream.write`, never `FileHandle.write(_:)`, which crashes on a failed write.
- An app's SwiftLint rule that requires a log-message prefix does not apply to armador: these lines are
  the CLI's user-facing output.

### armador's `Shell`

Every program armador starts goes through `Shell` (ReleaseCore): `Shell.run` for one command,
`Shell.pipe` for `first 2>&1 | second`. It is built on swiftlang's **swift-subprocess** and it is
**async**: every subcommand that shells out is an `AsyncParsableCommand`, dispatched by the root
`Armador` command (itself async), and no code bridges back to a blocking wait. The launch-declaration
guard keeps it the only launcher (§ *Style, docs, housekeeping*, *The commands graph*, its *Declared,
not derived* item); `timeoutRun` (`deps-outdated`) is a thin wrapper over `Shell.run` that turns every
failure into `nil`.

- **Program lookup.** A name without `/` is looked up on the child environment's `PATH`; a name with a
  `/` is run as that path (`armador machine` runs the pinned Xcode's `xcodebuild` this way).
- **Environment.** `run`'s `environment` is merged over armador's own (empty inherits it unchanged).
  Both ends of a `pipe` inherit armador's environment unchanged, so `GITHUB_ACTIONS` reaches Tuist on a
  build (§ *The xcodebuild route*).
- **stderr.** By default `run` captures stdout and stderr merged, in order. `mergeStandardError: false`
  captures stdout only and passes the child's stderr straight through to armador's stderr, for a
  capture that must hold only data (the sim-logs archive, xcsift's JSON, `xcresulttool`, `gh`).
  `stream: true` (the default) also copies the captured output to armador's stderr as it arrives, so
  every call whose output is data to parse or that armador prints itself passes `stream: false` (the
  `-showBuildSettings` lookup behind `run`/`shot`, git's `ls-remote`/`rev-list`/`rev-parse`/`status`,
  `xcresulttool`'s JSON); a failing call still carries its captured output in `CommandError`.
  `input:` feeds a file to the child's stdin; without it stdin is inherited. `inputLineFilter:` feeds
  only the file's lines a `ShellLineFilter` admits; the file itself is not changed.
- **No size limit.** The output is read as a stream to its end and kept whole; an 8 MB capture is in
  the test suite.
- **Timeout** (`run` only): a child still running at the deadline gets SIGTERM, then SIGKILL 5 s later,
  and the call throws `CommandError` with `timedOutAfter` set. The signals go to **the launched process**
  **only, not its process group**: no caller needs the group stopped. A cancelled task stops its child
  the same way.
- **Pipe.** armador sits between the two children, with a line filter or without one: it reads the
  producer's merged output and writes it on to the consumer, byte for byte, each piece as it arrives. The
  consumer sees end-of-file when the producer exits, even if a process the producer left behind still
  holds its output. The consumer's merged output streams to armador's stderr and is returned. Pipefail
  order: a failing **producer** is the error reported, even when the consumer failed too; the consumer's
  failure is reported only when the producer succeeded.
- **A consumer that stops reading**, because it exited or closed its input, never ends armador. Without a
  filter it ends a producer that keeps printing (SIGPIPE), as in a shell pipe; with one, the producer runs
  to its end. armador still waits for the consumer's exit, as a shell does, and the pipefail order
  stands. When both programs exit 0 but part of the output found no reader, the call throws a
  `CommandError` that names the consumer, says that it closed its input before the end and carries
  SIGPIPE's number, 13. Output small enough to sit unread in the pipe goes unnoticed, as in a shell. A
  command `run` feeds through `inputLineFilter:` is judged by its exit code alone, as with a plain file.
- **SIGPIPE** is ignored in armador, from the first line of its `main()` (`BrokenPipe`, ReleaseCore), so a
  write to a closed pipe fails instead of ending the process. `Shell` does not set it, because the setting
  belongs to the whole process: another program that uses ReleaseCore calls `BrokenPipe.failsTheWrite()`
  itself. Children do not inherit it: swift-subprocess gives each the default dispositions back.
- **Line filters** (`pipe`'s `lineFilter:`, `run`'s `inputLineFilter:`). With one, armador
  reads the producer's merged output to its end, splits it into lines
  (`ShellLineForwarding`, pure and unit-tested), and writes on only the lines the `ShellLineFilter`
  admits, byte for byte, unless the filter's `replacement(for:)` rewrites an admitted line's text, which
  then goes on with the line's own terminator (a line that is not valid UTF-8 is never rewritten). A
  refused line is printed nowhere. The exit codes and the pipefail order are unchanged: the filter
  decides only what the consumer reads. The filters are `XcodebuildOutputBoundary`, on a build
  `AssetCatalogTraitSetFilter` over it (§ *Build once, test elsewhere*) and, on the via-tuist
  test line, `PresignedURLRedactingFilter` (§ *The xcodebuild route*).
- **Exit codes.** A non-zero exit throws `CommandError` with the code and the captured output; a child
  ended by a signal carries the signal number. A program that cannot be launched is exit **127** (not
  found) or **126** (found but not runnable), as `env` reports them, with the launch error's text in
  the output (`run`) or on armador's stderr (`pipe`). The launch-failure text is swift-subprocess's
  wording.
- **A grandchild is not waited for**, by `run` or by either end of a `pipe`: the read ends once the child
  has exited and the pipe is drained, so output a leftover process writes after that is lost.
- **The echo shows no account value.** `echo: true` (the default) logs `→ <program> <arguments>` on
  stderr before the launch: the arguments, never the environment. The shown line, and a
  `CommandError`'s description, go through `CommandEchoRedaction` (ReleaseCore): a `DEVELOPMENT_TEAM=`
  or `TUIST_DEVELOPMENT_TEAM=` argument shows `[REDACTED]` as its value, the argument after `--api-key`,
  `--api-issuer` or `--p8-file-path` (the key file, whose name holds the key's id) shows `[REDACTED]`, and the home folder at the start of a path shows as `~`. A name
  matched only in part (`MY_DEVELOPMENT_TEAM=`, a scheme that contains the team's characters) and a
  home-like prefix of another path are shown as given. The program receives every argument unchanged.
  What the child prints is not rewritten: `xcodebuild archive` repeats its own command line and its
  command-line build settings, team included, in its output, which streams to the console as it is.

## Project & build

```bash
mise run generate                        # tuist install when needed, tuist generate --no-open, the facts
mise run build <platform> [Scheme]       # compile-only check; warning policy + output format live in armador
```

`armador build <platform> [scheme]` builds a scheme for the platform's canonical destination; the
scheme defaults to the app's (the default scheme in `build/armador.json`), and the platform must be one
of the scheme's own.

The build is `tuist xcodebuild build --verbose … | xcsift -w -W -E -f toon -q` by default, xcsift fed
only up to xcodebuild's terminal marker; `--xcodebuild direct` makes it
`xcodebuild build | xcsift -w -W -E -f toon -q` (§ *The xcodebuild route*). Either way xcsift reads raw
xcodebuild output. The zero-warnings policy's first enforcement is the compiler itself,
`SWIFT_TREAT_WARNINGS_AS_ERRORS = YES` in the app's project (§ Configuration), so a Swift warning fails
`xcodebuild` before any log is parsed. `-W` (warnings fail the build) stays as the second net, and the
only one for warnings the Swift compiler does not emit (a script phase, the asset compiler, the linker)
and for the ones it will not promote (a main-actor warning on an Objective-C SDK declaration,
§ Configuration). `armador build` compiles no test target; `armador test --build-for-testing` reads its
log the same way (§ Build once, test elsewhere). It holds on both routes and on any CI service: with
`--verbose` Tuist prints xcodebuild's lines verbatim instead of rendering them through its xcbeautify
formatter, so neither the formatter's dropped actool line nor its GitHub renderer (`::warning` lines,
switched on by `GITHUB_ACTIONS`) is in the path, and the producer inherits armador's environment
unchanged. Under `-q` a green build prints nothing; a warning-only build prints the failure TOON (the
warning under `errors`, as `-W` promotes it), plus xcsift's own `::error` annotations on GitHub, and
exits 1. See gotchas § *xcsift's `--xcbeautify` on RAW xcodebuild output…*. One line is exempt, the asset
catalog tool's trait-set warning: armador keeps it away from xcsift, so the build stays green, and prints it
after the build (§ *Build once, test elsewhere*, *One warning is let through*).

`armador build --clean` first runs `xcodebuild clean` of the workspace scheme (§ Configuration, *Nor is
a warning replayed*), naming the build's `--configuration` when one is given.

Five options of `armador build` alone (not of `run` or `shot`) let an app's own tasks drop their
direct `xcodebuild` lines; the reference page lists them with their exact behaviour
([`commands.md`](../reference/commands.md) § Build):

- `--generic-device` builds for `generic/platform=<OS>` (`BuildDestination.genericDeviceDestination(for:)`)
  and resolves no simulator; macOS is refused.
- `--allow-provisioning-updates` adds the signing arguments `archive` adds, from one composition
  (`AutomaticProvisioning`), with the team resolved as `archive` resolves it.
- `--configuration <name>` adds `-configuration <name>`. Two variants coexist because Xcode builds each
  configuration into its own products folder, never because the build gets a folder of its own
  (§ Hard rules; `.armador/wow.md` § Commands, *Build where the tools build by default*).
- Arguments after `--` must each be a `KEY=VALUE` build setting (`BuildSettingArguments`); a flag, a
  bare word and a setting that moves the build folder are refused, so no build directory comes in
  that way. They are appended last, after the signing settings.
- `--print-products-dir` prints `BUILT_PRODUCTS_DIR` after a green build, raw, as the last line on
  standard output. `AppLocator`'s `-showBuildSettings` query carries the build's destination,
  configuration and typed settings, so it names the folder that variant built into; it leaves out the
  signing arguments, which move no folder.

### `armador generate`

The run is decided from the flags before anything starts (ArmadorCore `GeneratePlan`), and the command
does the plan's steps as they come. The flags, the table of what each runs and the refused combinations
are in [`commands.md`](../reference/commands.md) § Setup & support files. The order is fixed:

1. Find the kind of repository and the Tuist folder. A Swift package with a phase flag or a profile stops
   with one line.
2. Check the package checkouts (`TuistCheckoutLinks`): a broken symbolic link in `.build/checkouts` of the
   `Tuist/` folder serving the manifests stops the run with exit 1, naming the entries and the hand step
   ([gotchas](../reference/gotchas.md) § *An emptied user cache leaves `Tuist/.build/checkouts`*
   *pointing at nothing*). A missing folder passes, and armador deletes nothing.
3. For a warm, require the pinned Xcode (`ToolchainEnvironment`).
4. Check the Tuist version against the floor.
5. Resolve the signing team, which every `tuist` that follows receives.
6. Install, warm, generate: the selected ones, always in this order (`GeneratePhase`).
7. Gather the facts, only when the generate ran.

`--gather-only` does only the version check, the team and the facts: `tuist dump` needs no installed
package.

- **A plain run does not warm.** An app that does not use Tuist's binary cache pays nothing for it. The
  full repair of a checkout is `mise run generate --install --warm --generate`; an app that wants a short
  name for it adds a task of its own.
- **The facts follow a generate only.** After an install alone a fresh checkout has no scheme file to
  read, and after a warm alone the workspace lacks the test scheme, so the facts would be wrong. A warm
  alone does not make the facts on disk stale either, so it ends with a line naming the generate to run.
- **The warm and its generate name one profile.** With none typed the warm uses `only-external`, and a
  generate in the same run is given it too, so a default set in the app's Tuist configuration cannot part
  the two. A generate without a warm names none and keeps that default. The name is passed as typed:
  Tuist judges it.
- **A warm requires the pinned Xcode** because it compiles, and a binary's hash includes the toolchain.
  Other runs do not ask for `DEVELOPER_DIR`.
- **CI calls the task**, one step per phase if it wants them apart, never `tuist install`, `tuist cache`
  or `tuist generate`: a direct call skips the link check, the version check and the team, and leaves no
  facts. armador does not check an app's CI files for it.

### A repository that is a Swift package

armador also serves a repository that is a plain Swift package, under the same rules an app gets: no
exemption, no other configuration. The kind is read from disk (ArmadorCore `ProjectKind`): a Tuist
manifest that `TuistFolder` locates makes a Tuist app; otherwise a `Package.swift` at the root makes a
Swift package. Tuist wins when both exist; Tuist's own `Tuist/Package.swift` decides nothing.

`armador generate` on a package runs no Tuist, and stops with one line when given a phase flag or
`--cache-profile`. It reads `swift package --package-path <root> dump-package`
(`SwiftPackageDump`: the name, each target's name, type and `path:`, the products' names) and
`mise tasks ls`, and writes the same `build/armador.json` with `"kind": "swift-package"` and a `package`
object: the name, the products, and each target with its folder, the `path:` set in the manifest else
SwiftPM's default (`Tests/<name>` for a test target, `Plugins/<name>` for a plugin, `Sources/<name>`
otherwise). The app's name and default scheme are the package's name; there is no Tuist folder,
workspace, project or scheme. Both fields are optional, so a file gathered from a Tuist app reads as
one; no format version rises, since a file gathered by another armador version is gathered again
anyway. The stamp covers `Package.swift` and `Package.resolved`, which decide the targets, so a change
there makes the file stale, and `mise.toml` and the task files, which are only noted, as for an app.
`build/` must be ignored by git in a package as in an app.

A file's module is the target whose folder holds it, the longest folder winning (`GatheredPackage`):
`Sources/<Target>/…` is `<Target>`, `Tests/<Target>Tests/…` is `<Target>Tests`, a target with
`path: "Support"` owns `Support/…`. The root `Package.swift` is `Manifests`; anything else is the app's
name. `measures` counts a test target's files as tests, every other target's as production, the rest
(`Package.swift` among it) as tooling. The default surface of `code-style-headers`, `code-style-fix` and
`code-style-check` is every target's folder, then `Package.swift`; SwiftFormat runs with the same configuration as in an
app (`.armador/swift-format`, then a root `.swift-format` when there is one) and excludes
`.build,**/Derived,tmp`.

- **Works on a package:** `generate`, `code-style-check`, `code-style-headers`, `code-style-fix`,
  `swiftlint-config-check`, `measures`, `machine`,
  `support-write`, `support-check`, `markdown-check`, `roadmap`, `config`, `docs --check` (any other
  `docs` stops with its own line, exit 1: the merged archive is built only for an app; see
  [`docc-documentation.md`](docc-documentation.md) § A Swift package); and `clean-scratch`,
  `commands-graph`, `deps-outdated`, `xcode-locate`, `xcode-pin`, `version` and `help`, which read no
  project.
- **Stops on a package:** every other command: `build`, `test`, `run`, `shot`, `archive`, `export`,
  `validate`, `upload`, `release-all`, `manifest-check`, `check-test-plans`, the `sim-*` commands,
  `docs-export`, `docs-serve`, `docs-setup`, and the rest.

`machine` on a package prints the host's shape, the crash-dialog line, the gathered facts
(`✓ gathered facts: Swift package <name>`), the style tools' versions and the generated-files check; the
Xcode and simulator runtime pins and the Tuist floor are skipped with one line saying the repository is
a Swift package.

A command that needs an app stops through one guard, before any fact is read (ArmadorCore
`SwiftPackageGuard`, run from the executable's `main`), with exit 1 and one line:

```text
✗ <command> needs an app built with Tuist (a scheme, a simulator, an archive or Tuist itself); this repository is a Swift package.
```

**The delivered subset.** `support-write` and `support-check` read the kind (`ProjectKind.detect`; a
repository of no known kind is served as an app) and deliver to a package the three generated files
under `.armador/` and only the shims whose armador command the guard lets run there: `generate`,
`machine`, `code-style-check` and `code-style-fix`
(`SupportFiles.packageTasks`, `SupportFiles.tasks(for:available:)`). The other twelve (`archive`,
`export`, `validate`, `release`, `release-tag`, `release-all`, `publish-release`, `testflight`, `upload-all`,
`status`, `result-uploads`, which sizes an app's CI result bundles, and `crashes`, which reads an app's
crashes through manzanero) would only stop through the guard, so they are not written. `.armador/files` lists what was
delivered, and a shim an earlier write listed and this kind no longer receives is removed by the same
rule that removes one armador no longer ships; `machine`'s generated-files check follows the same
subset. A unit test holds the subset to the guard: the shipped shims whose command
`SwiftPackageGuard.commands` allows are exactly `packageTasks`.

**The style tools.** `code-style-check` and `code-style-fix` are the shared tasks here too (§ Style, docs,
housekeeping). The check leaves out the test matrix, which reads an app's test plans, and gives SwiftLint
the full rule set over the targets' folders and the custom rules alone over `Package.swift`, the
package's manifest. armador's own repository is such a package (README § Build and test).

## Tests

The test tasks are the app's own shims over `armador test`, one per lane; a typical set:

```bash
mise run test <platform> [Scheme]        # full local loop (default <name>-Workspace)
mise run test-unit [--macos|--visionos|--device <device>]  # -testPlan Logic: logic targets only, no renders (fast)
mise run test-snapshot [--visionos|--macos|--tvos]   # -testPlan Snapshot: the snapshot suites (SERIAL on iOS)
mise run test-accessibility              # -testPlan Accessibility: hosted accessibility suites, serial
mise run test-uitests [--macos|--visionos|--device <device>]   # -testPlan UITests: every UI-test target, any platform
mise run test-parts <group> --test-products=<path>   # one group of a parts file: its parts at once, each on its own simulator
mise run test-live [macos|ios|visionos]  # -testPlan Contract: suites that talk to a live service (scheduled, not a gate)
mise run test-record [--visionos|--macos|--tvos] [Scheme]   # re-record snapshots + report ref changes
mise run sim-restart-core                # reset the HOST CoreSimulator world
mise run test-cleanup [--dry-run]        # end the test processes THIS checkout left running (owner, by hand; no lane)
```

Two test-side tasks are shared rather than the app's own: `mise run result-uploads <bundle>…`, the CI
step before a failed job's `.xcresult` upload, which passes on only the bundles of at most 200 MB
([`testing-strategy.md`](testing-strategy.md) § *Result bundle uploads*), and
`mise run crashes <platform> [scheme]`, the app's crashes read by manzanero (§ Run, screenshot, inspect).

Behaviour worth knowing before running them:

- **`mise run test <platform>` is the full local loop**; CI runs the per-suite split (Unit → Snapshot
  → Accessibility → UI), whose union equals `<name>-Workspace`. Every one of those shims runs the
  **one** test scheme `<name>-Tests` and selects its lane with `-testPlan <Plan>`: a lane is a test
  plan, not a scheme ([ADR-0004](../decisions/0004-xcode-primitives-carry-the-test-strategy.md);
  [`testing-strategy.md`](testing-strategy.md) § *The lanes are five test plans on ONE scheme*).
- **`test-unit --macos`** runs the same `Logic` plan natively on the host (no simulator) and catches
  iOS-only API assumptions the simulator run is structurally blind to. **`--visionos`** runs it on the
  visionOS simulator.
- **A lane's tuning is its PLAN's, not the task's or armador's**
  ([ADR-0004](../decisions/0004-xcode-primitives-carry-the-test-strategy.md)): each plan carries its
  targets' "Execute in parallel", the test timeouts (120 s default / 300 s maximum),
  `diagnosticCollectionPolicy: Never`, no test repetition and `testInteropMode: complete`. With
  `-testPlan` forwarded, `armador test` writes none of the parallel, timeout, allowance or diagnostics
  flags; the lane tasks accept no tuning flag at all (an unknown argument exits 2). Typed on a direct
  `armador test` / `mise run test` call, `--max-workers`, `--no-parallel`, `--default-allowance` or
  `--max-allowance` still override the plan;
  without a plan armador's own defaults apply ([`testing-strategy.md`](testing-strategy.md) § *The plans*
  *carry the lane's tuning*).
- **`--device iphone|ipad|duo-cover|duo-inner` is a destination, not a tuning flag.** Like `--macos` /
  `--visionos` it says where the plan runs and moves no bound, so the iOS lanes that run on a device
  take it: `test-unit` and `test-uitests` (`test-uitests` passes it to its `sim-reset` and `sim-prep`
  too). The default, `iphone`, is the canonical device and changes nothing: not the command, not the
  label. The value goes to `armador test --device` (§ *`armador test` — options, banner, exit codes*),
  which appends `-iPad`, `-DuoCover` or `-DuoInner` to the lane's label: `Unit-iPad`,
  `UITests-iOS-iPad`, `UITests-iOS-DuoCover`, `UITests-iOS-DuoInner`, so each device's
  `TestResults-` / `xcodebuild-` / `TestSummary-` / `TestRun-` files sit beside the iPhone's. With
  `--macos` / `--visionos` it is refused (exit 64), every value included. On `test-unit` the Logic plan
  runs on clones of the chosen device; only UI tests set the Duo's hinge and no logic test reads the
  display, so `duo-cover` and `duo-inner` differ there in label only. **The reference lanes**
  **refuse it**: `test-snapshot`, `test-accessibility`, `snapshot-record` and `test-record` exit 2 on
  `--device`, because every iOS reference is recorded and verified on the canonical iPhone, and other
  iOS layouts are rendered as canvases on that device, not as devices; another platform's references are
  recorded on that platform
  ([`testing-strategy.md`](testing-strategy.md) § *Simulator identity — one device per worktree*).
- **`test-uitests` is ONE run of the `UITests` plan on every platform**: iOS by default, `--visionos`,
  `--macos`, labelled `UITests-iOS` / `UITests-visionOS` / `UITests-macOS` (and, on iOS,
  `UITests-iOS-<Device>` with `--device`, the bullet above). On a simulator it
  first runs `armador sim-reset` (light on iOS, watchOS and tvOS, a factory erase on visionOS) and boots the
  device,
  **granting no permission** (a pre-install permission grant does not apply on the current
  simulators; tests that depend on one reset and answer the prompt themselves —
  [`testing-strategy.md`](testing-strategy.md) § UI-test lane), then runs the plan serially on the one
  device, with no retry. `--macos` runs natively with no preparation beyond the preflight below.
- **The macOS UI preflight.** XCTest drives the real app on this Mac's real desktop; on a locked screen
  or a sleeping display it cannot bring the app to the foreground and every test fails after its own
  timeout (gotchas § *A macOS UI run on a locked or sleeping Mac fails in bulk*). So before a macOS run
  that runs tests and is a UI run (the `UITests` or `OnRequest` plan, or an `-only-testing` selector naming
  a `<Module>UITests` target: `MacUITestPreflight.applies`, ArmadorCore) `armador test` reads the Mac
  (`MacUITestConditionsReader`) and decides (`MacUITestPreflight.verdict(for:startsRun:)`), before the toolchain,
  the build or xcodebuild. It covers `test-uitests --macos`, its `--without-building` half and a direct
  `mise run test macos … -testPlan UITests`; a build-for-testing run, the other plans and the simulator
  platforms never get this check (the Snapshot plan has one of its own, below). `test-parts` runs only iOS. What it reads, and from where:
  - **the console user**: `SCDynamicStoreCopyConsoleUser` (SystemConfiguration: "the user currently
    logged into the system, or `NULL` if no user is logged in"); it must be armador's own user
    (`NSUserName()`). `nil` or `loginwindow` is "nobody logged in", another name is fast user switching.
  - **the window-server session**: `CGSessionCopyCurrentDictionary` (Core Graphics: `NULL` "if the
    caller is not running within a Quartz GUI session") and its documented `kCGSessionOnConsoleKey`
    (Window Server Session Properties).
  - **the screen lock**: the session dictionary's `CGSSessionScreenIsLocked`. **This key is**
    **undocumented**: Apple's Window Server Session Properties list only the user, console-set, on-console
    and login-done keys, and no public API reports the lock. Observed in both states, the session
    carries the key (value 1) while the screen is locked and omits it while unlocked, so a session
    without the key reads as **unlocked**; only a missing session dictionary leaves the lock unknown.
    It is a known fragility: a release that renames or stops writing the key makes a locked screen read
    as unlocked, the preflight passes, and the run fails in bulk ("Failed to activate application …
    (current state: Running Background)").
  - **the displays**: `CGGetOnlineDisplayList` (every display with framebuffer hardware connected,
    asleep included) and `CGDisplayIsAsleep` per display ("in sleep mode … not drawable"). Every online
    display asleep blocks; a Mac with no online display is unknown, a warning.

  A failed condition prints one line and exits **75** (`EX_TEMPFAIL`: the same command passes once the
  Mac is usable), every failure on it:
  `error: ❌ preflight: macOS UI tests cannot drive this Mac — the screen is locked (unlock this Mac); the display is asleep (wake the display: press a key or move the mouse). XCTest needs an unlocked, awake console session of <user>; nothing was built or run`.
  It writes no result bundle and no run summary. A ready Mac prints
  `▶ preflight: ok — <user> on the console, screen unlocked, 1 of 1 display awake`; an unreadable
  condition (no session dictionary, no online display) prints a `⚠︎ preflight:` warning and runs. The
  verdict's rules are unit-tested with fakes (`MacUITestPreflightTests`); the reader is Darwin-only
  behind `#if os(macOS)` and reads nothing on Linux. **Then the display is kept awake** for the run: a
  `kIOPMAssertionTypePreventUserIdleDisplaySleep` assertion ("Prevents the display from dimming
  automatically"), taken with `IOPMAssertionCreateWithName` ("any process may activate a power
  assertion") under the name `armador test — a macOS UI-test run drives the desktop`, which
  `pmset -g assertions` lists, and released with `IOPMAssertionRelease` when `armador test` returns, red
  or green (`DisplaySleepAssertion`). A long run on an unattended Mac otherwise reaches the
  display-sleep idle timer, and the screen then locks on the user's setting, part-way through
  (inferred: nothing documents XCTest's synthesized events as user activity, and the bulk reds came
  from unattended runs). The banner prints
  `▶ display: kept awake until the run ends (PreventUserIdleDisplaySleep, id <n>)` and the run ends with
  `▶ display: assertion released (id <n>)`. Whether the assertion also holds back a screen saver set to
  start before display sleep is unverified. Nothing prevents a lock taken by hand (⌃⌘Q, the lid, a hot
  corner) mid-run: that still fails the remaining tests.

  **The same runs stop on a UI-test runner an earlier run of this checkout left running**, which keeps
  the app from the foreground just as a lock does (gotchas § *Every test of a macOS UI run fails to*
  *activate the app*). The preflight lists the processes and builds `test-cleanup`'s own selection
  (`LeftoverTestProcessPlan`, the run's own process and its ancestors spared), then keeps only the
  runners: the main executable of a `<Target>-Runner.app` that runs from this checkout's build products
  or a test-products bundle in its `build/` (`MacUITestPreflight.leftoverRunners(in:)`, ArmadorCore). A
  runner exists only while a UI run is under way, so one alive before this run starts is never this
  run's. The rest of the cleanup's selection does not stop a run: an `xcodebuild` naming the workspace
  may be a live run of another platform from the same checkout, a copy of the app opened from the build
  products is ended by XCTest's own launch (`XCUIApplication.launch()`: "If the application is already
  running, this call terminates the existing instance"), and an app extension of a debug build can be
  started again by the system after any cleanup. One line names at most three runners by name and pid
  and counts the rest, with exit **75**:
  `error: ❌ preflight: a UI-test runner of an earlier run is still running from this checkout — <Target>-Runner (pid <pid>). A runner left running keeps the app from the foreground, so every test would fail to activate it; run armador test-cleanup, then run again. Nothing was built or run`.
  `armador test` ends nothing: ending processes stays the explicit `test-cleanup`. A process list that
  cannot be read prints a `⚠︎ preflight:` warning and the run goes on. The check costs one `ps` and is
  unit-tested over fake process tables (`MacUITestPreflightLeftoverRunnersTests`).

  **A macOS UI run of another checkout stops the run too.** Two macOS UI runs at once fail each other's
  tests, since both drive the one pointer and front window; the measurement is on
  [the gotchas page](../reference/gotchas.md). From the same process list, every macOS UI-test runner that is not one of this checkout's
  left-over ones (`MacUITestPreflight.otherRunners(in:besides:)`) is named the same way, with exit **75**:
  `error: ❌ preflight: a macOS UI-test run of another checkout is under way — <Target>-Runner (pid <pid>). Two macOS UI runs at once fail each other's tests, since both drive the one pointer and front window; wait for it to end, or end it if its run is over, then run again. Nothing was built or run`.
  A runner
  of a simulator's run is not counted: its bundle has no `Contents/MacOS`, and it drives the simulator.
  `test-cleanup` is not named, since it ends this checkout's processes alone; a runner another
  checkout's run left behind is ended there, or by its pid
  (`MacUITestPreflightOtherRunnersTests`).

  **The same verdict can be asked alone, with `armador test-preflight`**, which builds nothing, runs
  nothing and takes no display assertion. Both commands run one check (`MacUIPreflightCheck`), so the
  lines are the same but for the warning on an unreadable condition, which says "a run would go on"
  where `armador test` says "the run goes on". It exits **0** when a run would start, a warning
  included, and **75** when it would be refused (`MacUITestPreflight.exitCode(for:)`, unit-tested in
  `MacUITestPreflightRefusalTests`). It takes no scheme and no plan, but it needs the gathered facts:
  the left-over runners are found through the workspace's name. Without them, and in a Swift package, it
  stops with exit 1 as every command that needs an app does. On Linux, where `armador test macos` gets no
  verdict from the preflight and goes on, it prints a `⚠︎ preflight:` line saying that nothing was read,
  and exits 0. The shared way of working (`Support/wow.md` § Tests) says when it is asked and what a
  refused run means. Its exit status answers for a UI run only: when the main display's scale is 1 or
  cannot be read, on which a Snapshot run goes on with a warning (next bullet), it prints one more
  `⚠︎ preflight:` line and the status does not change (`MacSnapshotPreflight.standaloneNotice(for:)`).
- **The macOS Snapshot preflight.** macOS references hold 2x pixels
  ([ADR-0001](../decisions/0001-multiplatform-snapshot-testing.md)), and on a main display of scale 1 the
  pictures may come out blurred against them (gotchas § *macOS snapshots fail in bulk on a Mac whose main*
  *display has a scale of 1*). So before a macOS run that runs tests and is a snapshot run (the `Snapshot`
  plan, or an `-only-testing` selector naming a `<Module>SnapshotTests` target:
  `MacSnapshotPreflight.applies`, ArmadorCore) `armador test` reads the main display's scale and says what
  it found (`MacSnapshotPreflight.verdict(for:)`), before the toolchain, the build or xcodebuild. The scale
  is the pixels over the points of `CGDisplayCopyDisplayMode(CGMainDisplayID())`, read by the same
  `MacUITestConditionsReader`. A scale of 1 prints
  `⚠︎ preflight: the main display's scale is 1, one pixel per point — the run goes on`, and the line then says
  that pictures may come out blurred against references in 2x pixels, what to do (a Retina display or a 2x
  resolution as the main display), and not to keep a reference recorded there unless it was checked.
  One that cannot be read prints a `⚠︎ preflight:` warning too, and a greater one
  `▶ preflight: ok — the main display's scale is 2`. **The check never stops a run**, a recording one
  included, and changes no exit status: it rests on one app's report from one virtual display, an app may
  draw its pictures at 2x whatever the display, and what a CI Mac's display reports is not known. A
  build-for-testing run, the other plans, a run with neither the plan nor such a selector, the simulator
  platforms, and a UI run, which compares no pixels, print no such line. The decision is unit-tested with
  fakes (`MacSnapshotPreflightTests`).
- **`test-parts <group>` runs one group of a parts file, its parts at once, each on a simulator**
  (`armador test-parts <group> --file <parts file> --test-products <path>`). The file, at the
  repository root beside the test plans, names the scheme and groups of parts. A **part** is one of
  this worktree's simulators (the iPhone, the iPad or the iPhone Duo, the devices `--device` already
  resolves, one per model per worktree, § *`armador test` — options, banner, exit codes*) and an
  ordered list of **runs** on it; a run is one
  `armador test ios <scheme> --label <label> --device <device> --without-building --test-products <path> -testPlan <plan>`
  of the **whole** plan, with its own `--record-snapshots` mode when it names one. A run's optional
  `onlyTesting` list (`<Target>[/<Class>[/<method>]]` selectors) narrows it: each is forwarded as
  `-only-testing:<selector>` after the plan, which also arms the 0-test tripwire for that run. The Duo's
  two displays are one simulator, so its cover run and its inner run are one part, the second starting
  when the first has ended, each child's UI tests setting the hinge for its display. A group might run
  the `UITests` plan on the iPhone, the iPad and the Duo's cover then inner display; three whole plans
  at once have lost tests to host load, so a CI group keeps to two whole plans, and may add a short run
  narrowed to a few classes on a third simulator, alone in its part and under a label of its own
  ([`testing-strategy.md`](testing-strategy.md) § UI-test lane, *The UI plan on several devices at*
  *once*). What it does, in order:
  - reads the file and runs on it the parts-file check of `check-test-plans`
    (`TestPlanCheck.partsFileProblems`, ArmadorCore), whatever the file's name, before any simulator or
    build starts; when the file does not decode or breaks a rule (`TestPartsFile.problems`): a
    duplicated group or part name, a run label (`TestPartRun.runLabel`, the label with `--device`'s
    suffix) used twice in a group, two parts of one group on one simulator, a part whose runs land on
    two simulators, a label that is not a plain file-name word, no plan, an unknown device or recording
    mode, an `onlyTesting` selector that is not one to three non-empty `/`-separated components
    without whitespace, or a run with a recording mode off the canonical iPhone (the reference lanes refuse
    `--device`), it prints one `✗ <file>: <problem>` line per problem on stderr and exits 1, with no
    usage text: the file is at fault, not the command line. A group the file does not have is a usage
    error (exit 64);
  - refuses a missing `--test-products` bundle: **runs never compile**, since runs at once would
    build into one DerivedData, so the bundle is built first (`--build-for-testing`, § Build once,
    test elsewhere);
  - prepares every part's device for its first run **one after another** (the bounded boot, then
    `SimulatorAppResetPlan` when the run says `erase: true`: `simctl uninstall` and
    `simctl privacy … reset all` for each bundle identifier the scheme installs, then
    `simctl keychain … reset`, all on the booted device with no shutdown; only `erase: "device"` runs
    `SimulatorErase` before the boot, after a line saying so), so no two simulators boot at once and
    each run's own pre-boot finds its device booted; a device that cannot be prepared (not created on a
    host without its model's runtime, a boot that does not finish) reds every run of its own part
    without starting one, logged `❌ part <name>: device not prepared …`, and the other parts still run;
    a later run that says `erase` gets its device prepared the same way inside its part;
  - starts every part together; each run is a child `armador test` (this same binary) whose console
    lines are prefixed `[<label>]` (`TestPartLinePrefix`), except a line that starts with `::`. That is
    a GitHub workflow command, which GitHub reads only at the start of its line, so the stall alert's
    `::warning` and xcsift's `::error` and `::notice` pass unchanged, with no label. A `::group::` would
    pass too, and its fold would swallow the other runs' lines, so no run may print one (armador prints
    none). Each run writes its own `build/TestResults-<label>.xcresult`, `xcodebuild-<label>.log`,
    `TestSummary-<label>.md` and `TestRun-<label>.json` in the task's test session, under the labels
    `test-uitests --device` gives (`UITests-iOS`, `UITests-iOS-iPad`, `UITests-iOS-DuoCover`,
    `UITests-iOS-DuoInner`), so `test-report` and the PR comment list every run; a red run does not stop its part's next run;
  - prints `▶ part <name>: … wall` as each part ends, one closing line per run in file order
    (`✓ UITests-iOS-DuoCover — duo-cover, green, wall 7:41`, `❌ … exit 65 …`) and the group's wall,
    and exits with the first red run's code (`TestPartOutcome`), 0 when all are green.

  It forwards `--archive-results`, `--xcodebuild` and `--slow-threshold` to every run and takes no
  tuning flag: each run's tuning is its plan's. `test-cleanup` needs nothing new for it: every run's
  `xcodebuild` and `tuist` name paths in `build/`, and its runner runs from the bundle there.
  `armador check-test-plans` (next bullet) applies the same rules to `TestParts.json` without running
  anything; a parts file under another name is checked only when `test-parts` is given it.
  Which group runs which plan on which devices is the app's to pin, with a test of its own. The local
  default stays `mise run test-uitests [--device <device>]`: the whole plan, one device.
- **`check-test-plans` guards the plans themselves** (`armador check-test-plans`; the app runs it in its
  own checks, and it needs no generated project). It reads the `Logic`, `Snapshot`, `Accessibility`,
  `UITests`, `Contract`, `Showcase` and `OnRequest` plans where the generated schemes that name them point (the
  scheme's `container:` reference resolved against the folder of its `.xcworkspace` or `.xcodeproj`, as
  `build/armador.json` records it; `TestPlanLocation`), a plan no scheme names in the Tuist folder,
  the directories under `Projects/`, the `TestParts.json` when there is one, and
  the manifests where the gathered facts place them (`TuistManifestPaths`): each project's
  `Project.swift`, `Tuist.swift` in the Tuist folder and beside the `Tuist/` folder, and
  `ProjectDescriptionHelpers` in the `Tuist/` folder found from the Tuist folder upward; with everything
  at the root, `Project.swift`, `Tuist.swift` and `Tuist/ProjectDescriptionHelpers`. It prints one
  `✗ <problem>` line per broken rule and exits 1, or
  `✓ test plans: …` and exits 0. The rules (`TestPlanCheck`, ArmadorCore, unit-tested on in-memory
  fixtures): every target the folder convention implies is in exactly one structural plan; no plan
  disables a target it lists; no plan selects or skips a test by name; every plan enables coverage, is
  version 1, and names in each entry a container that, read from the plan's folder, is a gathered project's
  `.xcodeproj` holding that target;
  every plan carries its lane's tuning; no plan has another name, in either place, so none goes unread;
  the `UITests` and `OnRequest` plans have a `ScreenCapture` and a `NoScreenCapture`
  configuration, the second with `uiTestingScreenshotsLifetime: keepNever`, so the configuration
  `armador test` selects exists and a macOS run captures nothing; the Contract plan, when there is
  one, selects one tag and nothing else, Logic skips that tag, and every test target whose Swift files
  use the tag (its name with the dot, followed by no identifier character, on a line that is not only a
  comment; read only when the Contract plan exists) is listed in it; the Showcase plan, when there is
  one, lists only the showcase flow's target, is the only plan passing `-showcaseCaptures YES`, and its
  `Window` configuration keeps no capture either; the OnRequest plan, when there is one, lists UI-test
  targets only and passes a launch argument the `UITests` plan does not; the parts
  file breaks none of `test-parts`' rules; and no manifest generates a `skippedTests` list or builds a
  `-skip-testing:` argument, read in code and string literals, never in comments
  ([`testing-strategy.md`](testing-strategy.md) § *The lanes are five test plans on ONE scheme*).
- **A direct simulator run boots its device itself and leaves it booted.** `--no-parallel`, a worker
  cap of one, or a serial plan runs on the worktree device with no clone; `armador test` boots that
  device (bounded, fatal on failure, a no-op when it is booted already; the `▶ device:` header line
  says which) before xcodebuild starts, because xcodebuild shuts down a device it booted itself and
  that shutdown leaves simulator daemon crash reports behind. armador never shuts a device down; clone
  runs stay xcodebuild's ([`../reference/gotchas.md`](../reference/gotchas.md) § *Simulator daemon*
  *crash reports (SIGTERM_TIMEOUT)*). A `-testPlan` run with no typed parallelism reads the plan it
  names before the boot, in the same reading as the capture-configuration check of a UI plan: a plan with
  a `parallelizable` target tests on clones and is not booted, a plan whose every target is explicitly
  serial is a direct run, and a plan that cannot be located or read (no gathered facts,
  `--without-building`, an unreadable file) or that leaves a target's setting out is booted as before,
  with the plan-decides line (`TestDeviceBootPolicy`).
- **A parallel run creates, boots and deletes clones on every run.** On a simulator platform a run with
  no `-testPlan` and no option passes `-parallel-testing-enabled YES` and the memory-aware cap; unless
  that cap resolves to one, xcodebuild clones the device (`Clone N of <device>`), boots the clones and
  shuts them down and deletes them when the run ends, and each shutdown kills the clones' system
  services. `--max-workers 0` lets xcodebuild size the clones itself; `--no-parallel` or a cap of one
  runs direct on the device. A `-testPlan` run with no typed option writes no parallel flag, so the
  plan's targets decide: a `parallelizable` target gets clones. The default stays parallel, because a
  serial unit or snapshot lane costs its whole parallel speed-up in wall time.
- **`sim-restart-core`** shuts down all devices and stops CoreSimulatorService (graceful SIGTERM, never
  `-9`); it quits no GUI, because armador opens none. It is the reset reached for against RealityKit
  **drawable starvation**, whose state is thought to live in the *host* graphics stack (a device erase
  does not clear it); that it helps has never been measured. Idempotent. It is hand-run and in **no**
  **lane**: no mise task or CI step calls it, because it drops every booted device, including the
  owner's; the owner runs it by hand (a session or agent never does: the shared way of working,
  `Support/wow.md` § Commands). It is a reset, not a cure, and it cannot touch a host `coreaudiod`
  wedge.
- **No session or agent resets a simulator unasked.** Shutting down, erasing or deleting a device, or
  restarting CoreSimulator, are the owner's to run (the shared way of working, `Support/wow.md`
  § Commands); a lane prepares its own device with `sim-reset` / `sim-prep` (§ Simulator boot and
  preparation). `sim-erase` prints no warning, since the caller asked for the erase;
  `sim-restart-core` prints one neutral line before it acts, saying it shuts every simulator down.
  Crash dialogs for background processes come from the developer crash-report mode, which
  `armador machine` reports on macOS (`✓ crash dialogs: <mode or unset>`, or a warning naming
  `defaults delete com.apple.CrashReporter DialogType`; never a failure). The read's error stream is
  captured, since `defaults` prints a line there for the unset key, the normal case; a read that fails
  for another reason prints a warning with its exit and message instead of the line
  ([`../reference/commands.md`](../reference/commands.md)).
- **`test-live` is scheduled, never a gate.** It runs the `Contract` plan (the suites that talk to the
  real service with no fixture behind them) serially, macOS by default. A red is a third-party incident
  to triage, not a merge to block ([`testing-strategy.md`](testing-strategy.md) § The Contract lane).
- **`test-cleanup`** (`armador test-cleanup [--dry-run]`) ends what a test step of **this checkout**
  left running, and nothing else on the machine. It lists every process (`ps -axo pid=,ppid=,command=`)
  and selects, in ArmadorCore's `LeftoverTestProcessPlan` (unit-tested): an `xcodebuild`, `tuist` or
  `xcrun` whose arguments carry this checkout's workspace,
  `<repo root>/[<Tuist folder>/]<name>.xcworkspace`, as a whole argument (a sibling checkout's path that
  merely starts or ends with it does not match), or a path in
  its `<repo root>/build` (a test-without-building run names no workspace, only its `.xctestproducts`
  and result bundles there, § Build once, test elsewhere); and any process whose command line starts
  with this checkout's DerivedData build products, `<folder>/Build/Products/`, or with its
  `<repo root>/build/`, where such a run's products live: the macOS app and the UI-test runner, which
  the system's test service launches rather than xcodebuild. The folder is the `<name>-*` folder of
  Xcode's default DerivedData directory whose `info.plist` `WorkspacePath` is this workspace (a folder
  without one is skipped; no test lane passes `-derivedDataPath`); with none, only the argument rule
  applies. Its own process and every ancestor are never selected, since it is launched from inside the
  checkout. It sends SIGTERM, waits up to 5 s, SIGKILLs the survivors (same pid **and** same command
  line, so a reused pid is left alone), and prints one `✓ ended <pid> <name> — <reason>` line per
  process, or `✓ test-cleanup: nothing left running for this checkout`; `--dry-run` prints
  `· would end …` lines and signals nothing. Signals go through the `kill` command (`Shell`), so the
  source compiles on Linux. **It exits 0 once it has run**, since it runs after a job has already
  failed, and **1 only when `ps` cannot be run**; a usage error is ArgumentParser's. It does not touch a
  simulator, another checkout's processes, the DocC builds' own DerivedData (`build/docc-*`, whose
  `xcodebuild docbuild` names the workspace by a relative path), or an app running *inside* a
  simulator, which xcodebuild's own teardown owns. **It is the owner's hand-run tool, in no lane**,
  like `sim-restart-core`: CI kills no test process, so after cancelling a run by hand the owner runs it
  on the runner, `--dry-run` first ([`testing-strategy.md`](testing-strategy.md) § CI, *Leftover test*
  *processes*).
- **armador's own tests are not an `armador test` lane**: armador cannot be the chokepoint for testing
  itself. In armador's repository, `mise run build` is `swift build` (warnings are errors through
  `Package.swift`, § Configuration), `mise run test` is `swift test`, and `mise run linux`
  cross-compiles the whole package for `x86_64-swift-linux-musl` with the swift.org Static Linux SDK, a
  compile check only (the static binary cannot run on the Mac), its output read by
  `xcsift -w -W -E -f toon` so a warning fails it too. `linux` needs a one-time per-machine setup (a
  swift.org toolchain through swiftly, plus its SDK; the commands are in the task's header), exits 2
  naming the missing piece otherwise, and keeps its scratch in `.build/linux-static`, apart from the
  macOS products. No suite reads an app's files: the app's test plans, parts file and Tuist manifests
  are `armador check-test-plans`' to check, in the app. The suites that run the real xcsift run only
  when it is on `PATH`, and are skipped otherwise. These tests are the only guard on the logic every
  lane depends on: destination resolution, the worker cap, the timeouts, the results archive, the run
  record and summary, the session report and PR comment, the bounded simulator boot and the release
  logic. Why each piece of the Linux build is needed: gotchas § *armador must compile on Linux*. CI runs
  `build` and `test` on macOS and, natively, on x86_64 Linux in the official Swift container
  ([releasing](../reference/releasing.md) § The workflows).

### Snapshots: recording and diagnosing

- **One canonical device** verifies every iOS `__Snapshots__/` reference (the model `mise.toml` pins in
  `SIM_DEVICE_TYPE_IOS`). visionOS and tvOS references are verified on the checkout's one device of that
  platform, and macOS ones on the Mac; the file name's slug says which platform a reference is of
  ([the conventions](../reference/app-conventions.md) § 1). Local runs and every CI service must run the
  **same Xcode** or references diverge (the pin and the bump procedure are in
  [`testing-strategy.md`](testing-strategy.md) § Pin CI Xcode).
- **Both snapshot lanes run SERIAL on iOS**: `test-snapshot` and `test-record` both by the Snapshot
  plan's `parallelizable: false` (a `test-record <Scheme>` run names no plan, so it runs on armador's
  defaults; `snapshot-record <Module>` is the narrow path). Two app-hosted snapshot bundles run as two
  `xcodebuild` workers land on **one** simulator clone, so two host apps share a render server and a
  window-drawn capture can come back with its Liquid Glass never composited. `test-snapshot` would
  report that as a flake; **`test-record` would write it as the reference**, which is why the record
  lane is serial too. A direct `armador test … --max-workers=2` reproduces the flake on demand;
  visionOS is serial too, native macOS has no clones, and a watch run always tests on the paired watch
  itself, as with `--no-parallel` (a clone is not paired). A tvOS run is direct too, on the checkout's one
  device: clones are documented for tvOS simulators, and armador does not use them. No tvOS snapshot has
  been recorded or checked through armador yet.
- Prefer **`mise run test-record`**: it passes `--record-snapshots`, runs serial, doesn't abort on the
  expected record "failure", and reports exactly which `__Snapshots__` refs changed (empty =
  ref-neutral). Then run `mise run test-snapshot` to confirm new and existing are green.
- **`test-record` covers only the `Snapshot` plan's corpus.** An accessibility suite that keeps its
  own references has **no record task**; a visual change (font, colour, layout) moves both corpora.
  Re-record it with `mise run test-accessibility --record-snapshots=missing`, then verify with a plain
  `mise run test-accessibility` (which passes `--record-snapshots=never`).
- **Never export a recording variable: recording is a flag** (§ Recording flags; gotchas § *The test*
  *lane's `TEST_*` environment knobs are GONE*).
- **`snapshot-record <Module>`** records `missing` only and then verifies, so it never overwrites a
  reference nobody deleted; `--suite` narrows both passes to one suite or case. It records one module's iOS
  slice, or with `--visionos`, `--macos` or `--tvos` (one at most, `SnapshotRecordSlice`, ArmadorCore) that
  platform's ([ADR-0001](../decisions/0001-multiplatform-snapshot-testing.md)); `test-record` takes the same
  flags for the whole plan. The platform must be one the `<name>-Tests` scheme builds for, since both passes
  run it, and a command line `armador test` refuses stops the command before the record pass.
  **A nested suite**
  **needs its parent in the path**: `--suite <Parent>/<Inner>` records, while the bare inner name matches
  nothing and armador stops with
  `❌ -only-testing matched 0 tests — nothing ran (filter identifier wrong?).`
  (gotchas § *A `-only-testing` filter that matches nothing exits 0*). `test-record` given a scheme
  positionally passes no `-testPlan` (a plan belongs to `<name>-Tests`), and refuses the app scheme.
- **A failing snapshot's diff and `perceptualPrecision` detail are not in stdout**: they live only in
  the result bundle. Each run writes `build/TestResults-<label>.xcresult` (per lane: `-Unit`,
  `-Snapshot`, `-Accessibility`, `-UITests`). Read one with:

  ```bash
  xcrun xcresulttool get test-results summary --path build/TestResults-Snapshot.xcresult   # failureText
  xcrun xcresulttool export attachments --path build/TestResults-Snapshot.xcresult --output-path <dir>
  ```

### Runner-local results archive

`armador test --archive-results` copies each finished run's own `TestResults-<label>.xcresult`,
`xcodebuild-<label>.log` and `TestSummary-<label>.md` (the run summary) to the **runner's** disk, pass
or fail, after the summary is written and before it propagates the exit code; a file the run did not
produce is skipped. CI artifact uploads are typically kept for failures only, because stored artifacts
are billed, so this is how a green run's bundles survive.

- **Where:** `~/ci-results/<app name>`, the app's default scheme lower-cased: a constant, not a knob (it is
  stated in the flag's `--help`). One directory per run: `<GITHUB_RUN_NUMBER>-<GITHUB_RUN_ATTEMPT>`
  (labels are unique, so all suites share it), else a UTC timestamp. A re-run replaces same-named files
  instead of accumulating.
- **When:** only when the invocation passes `--archive-results` (the lane tasks forward the flag; a
  workflow passes it explicitly). No environment sniffing, so who archives is readable off the command
  line. A plain local run archives nothing, and an ephemeral CI VM has no reason to pass it.
- **Prune:** run directories directly under the root older than 7 days by mtime; never symlinks or
  dot-entries.
- It lives in the CLI, never in workflow YAML: `armador test` is the one `xcodebuild test` chokepoint
  and owns the result naming, so no per-job file list exists outside `ResultsArchivePlan`
  (ArmadorCore).
- Best-effort: any failure prints one `⚠︎ results archive:` line and never changes the exit code.
- Try it locally: `mise run test-unit --macos --archive-results`.
- A bundle over the artifact upload's 200 MB limit stays here only: `mise run result-uploads` passes the
  upload step the smaller ones and names this folder for the rest
  ([`testing-strategy.md`](testing-strategy.md) § *Result bundle uploads*).

### `armador test` — options, banner, exit codes

`armador test <platform> [scheme] --label <L> [options] [xcodebuild args…]` is the one `xcodebuild test`
chokepoint; it tees the raw stream to the console and `build/xcodebuild-<label>.log`, then runs xcsift
over the saved log. The option table is in [`../reference/commands.md`](../reference/commands.md)
§ *`armador test` options*; how the chokepoint applies the worker cap, the timeouts and the diagnostics
policy is [`testing-strategy.md`](testing-strategy.md) § *Tuning flags, not environment variables* and
§ *The plans carry the lane's tuning*.

- **Every switch is an option, never an environment variable.** An option is listed by
  `armador test --help` with its default and printed before every run, so a forgotten variable cannot
  silently disarm a bound. Nothing reads the retired `TEST_*` names (`RetiredEnvironmentKnobTests`;
  [ADR-0006](../decisions/0006-test-tuning-in-options-and-plans.md)).
- **A plan owns its lane's tuning.** With `-testPlan`, an untyped `--max-workers` / `--no-parallel` /
  `--default-allowance` / `--max-allowance` writes nothing and the plan's setting stands; a typed one
  overrides it (`TestInvocation.planOwnsTuning`). The lane tasks accept none of the four, only their
  own flags, `--archive-results`, `--slow-threshold=<s>`, `--xcodebuild` and the `-only-testing:` /
  `-skip-testing:` selectors (the `-testPlan` bullet below), and reject an unknown argument with exit 2.
  `mise run test` forwards everything verbatim. The default constants live once each:
  `TestInvocation.defaultAllowanceSeconds` / `.maximumAllowanceSeconds` / `.slowTestThresholdSeconds`.
- **A negative value is refused** on every numeric option (`--max-workers`, `--default-allowance`,
  `--max-allowance`, `--slow-threshold`): `TestCommand.validate()` hands the pairs to
  `NumericOptionValidation.firstNegativeValueMessage(_:)` (ArmadorCore) and the invocation exits with
  `--max-workers must not be negative (got -1). Use 0 for this option's documented off/auto-size behaviour, or omit the flag for its default.`
  A negative is a typo, and a typo must fail the run rather than disarm a bound; `0` keeps its
  documented meaning. (`--flag -1` already fails inside ArgumentParser as a missing value; only
  `--flag=-1` reaches the check.)
- **`--slow-threshold`** adds a `slow_tests[N]{test,duration}` table to the TOON summary. How many tests
  `1.0` s names is host- and cache-dependent, so read it as a per-run cost series, not a fixed list
  ([`testing-strategy.md`](testing-strategy.md) § *One `xcodebuild test` chokepoint*, the post-pass
  bullet). The post-pass asks for no coverage, since xcsift's coverage reader is SwiftPM-only; the
  xcodebuild-side instrument is `xcrun xccov view --report --json <bundle>.xcresult`.
- **`-testPlan <Plan>` is an ordinary xcodebuild argument** that armador forwards verbatim, so it works
  on any line; each lane task places it before any selector the caller forwards, so `-only-testing:` /
  `-skip-testing:` narrow inside the plan. `test-unit`, `test-snapshot`, `test-accessibility` and
  `test-live` forward both selectors (single-token form); `test-uitests` refuses them, being one run of
  the whole plan ([`testing-strategy.md`](testing-strategy.md) § UI-test lane).
- **A forwarded flag that repeats or retries tests is refused**, before anything is built or booted:
  `-retry-tests-on-failure`, `-run-tests-until-failure`, `-test-iterations <n>` and
  `-test-repetition-relaunch-enabled <YES|NO>`, also spelled with two dashes or as `-flag=value`.
  `validate()` prints one `✗` line naming each flag as typed and the rule (no run retries itself), and
  exits 64 (`TestRetryArguments`, ArmadorCore). `test-parts` forwards no xcodebuild argument of its
  own, and each of its children is an `armador test` that makes the same check.
- **Every run of the `UITests` or `OnRequest` plan gains `-only-test-configuration <name>`, chosen by**
  **platform.** `NoScreenCapture` (automatic screen capture off) on macOS, where the capture records the Mac's whole
  desktop; `ScreenCapture` (the default, video kept for a failed test) on iOS, visionOS, watchOS and
  tvOS, where it shows only the simulator (`UITestCaptureConfiguration`, ArmadorCore). armador appends it
  after the caller's arguments in all three build modes, so the lane, a scoped
  `armador test … -testPlan UITests` loop and every `test-parts` child carry it; without it the plan's
  two configurations would run every test twice. `validate()` refuses (exit 64) a typed
  `-only-test-configuration` / `-skip-test-configuration` on either plan, a macOS UI run outside those
  two and the `Showcase` plan, and a macOS `Showcase` run not selecting `Window` alone; the reasons
  are in [`testing-strategy.md`](testing-strategy.md) § UI-test lane. Before anything is created or
  booted, a run of the plan reads the plan file where `check-test-plans` finds it (a generated scheme's
  reference, else the Tuist folder) and stops with exit 64 when it lacks the configuration armador
  would select: `✗ UITests.xctestplan has no ScreenCapture configuration, which armador test ios`
  `selects on every run of the plan; nothing was created or booted. Add it as armador's conventions`
  `page says (app-conventions § 4.3) and run armador check-test-plans`. A plan or facts file it cannot
  read, and a `--without-building` run, leave the judgement to xcodebuild.
- **The banner.** Before the `→ xcodebuild …` echo every run prints the bounds it applies, so "which
  bounds did this run have, and did anyone change them?" is answerable from the log:

  ```text
  ▶ xcode: Xcode <version> (XCODE_VERSION pin) — <path>
  ▶ session: <id> (<where the id came from>)
  ▶ machine: workers=2 (perf cores 4 → cap 4, RAM 8 GB → cap 2, override none)
  ▶ allowances: default 120 s · max 300 s
  ▶ slow tests: listing tests slower than 1.0 s
  ▶ recording: off — snapshots: record missing (library default), replays: playback
  ▶ xcodebuild: direct
  ▶ screen capture: UITests configuration NoScreenCapture — automatic screen capture off
  ```

  The `▶ screen capture:` line is printed only by a run of one of those two plans; on a simulator it reads
  `ScreenCapture — automatic screen capture kept for failed tests`.

  A moved bound reads `override <n>`. A serial run names its mode on the `▶ machine:` line:
  `workers=n/a (… — native macOS, in-process)`, `(… — --no-parallel, direct on device)`, or a cap that
  resolved to one, which keeps its bounds beside the reason
  (`override 1 — resolved cap 1, direct on device`). A `-testPlan` run with no typed parallelism reads
  `workers=n/a (perf cores 8, RAM 32 GB — the test plan decides parallelism (no --max-workers))` and
  `▶ allowances: from the test plan (<Plan>)`. A simulator run that boots its device says what the boot
  found (§ Tests). A direct run (`--no-parallel`, a cap of one, a watch or tvOS run) prints
  `▶ device: booted by this run, left running (a direct run — xcodebuild leaves a device it did not boot`
  `running)` or `▶ device: was already running (a direct run — …)`; a watch run prints the same for its
  `▶ companion phone:` first. Which of the two is decided by the device's state in `simctl list devices`
  before the boot (`SimulatorBootPlan.outcomeBeforeBoot`): listed `Booted`, it was already running and
  no `simctl boot` is issued; `simctl boot`'s own answer is never what says so. A `-testPlan` run
  with no typed parallelism is decided by its plan: a plan that tests in parallel boots nothing and
  prints `▶ device: not booted by this run (the test plan`
  `tests in parallel, on clones, so the checkout's device is not booted first)`; a plan whose every
  target is serial prints the direct run's lines. When armador cannot read the plan, or a target leaves
  its setting out, the run is booted and promises nothing about the device afterwards, because a
  parallelizable plan tests on clones and xcodebuild may shut the original down to clone it:
  `▶ device: booted by this run (the test plan decides parallelism — a plan that tests`
  `in parallel runs on clones, and xcodebuild may shut this device down to clone it)`, or
  `▶ device: was already running (the test plan decides parallelism — …)` (`TestDeviceBootPolicy`). The
  `▶ machine:` line is the one-line rendering of the `MachineShape` that `mise run machine` prints in
  full (§ Style, docs, housekeeping); `armador machine --max-workers <n>` reports the cap a run would
  resolve to without starting one.
- **`--device iphone|ipad|duo-cover|duo-inner` picks the iOS device the run lands on** (`TestDevice`,
  ArmadorCore; unpassed is the canonical iPhone). Each value maps to a showcase display
  (`ShowcaseDisplay`), which names the mise `[env]` variable holding its model (`SIM_DEVICE_TYPE_IOS`,
  `SIM_DEVICE_TYPE_IPAD`, `SIM_DEVICE_TYPE_DUO`) and, for the Duo, its display. armador merges
  `SIM_DEVICE_TYPE_IOS=<model>` and `SIM_DEVICE_IOS=<model> (<WORKTREE_TAG>)` into the environment it
  resolves the simulator from (`ShowcaseSimulatorEnvironment`, the showcase's own swap), for that run
  only, so `SimulatorEnsure` creates or finds this worktree's device of that model and the destination
  is its UDID; nothing is exported. The banner prints
  `▶ run device: duo-inner — iPhone Duo (<WORKTREE_TAG>), model iPhone Duo (SIM_DEVICE_TYPE_DUO); label UITests-iOS-DuoInner`.
  The label gains `-iPad` / `-DuoCover` / `-DuoInner` (the suffix alone on an empty `--label`); the
  iPhone leaves it as typed. **armador never folds or turns the Duo**: for a Duo display it only names
  it to the test process, the way `--record-snapshots` reaches the snapshot library. It sets
  `TEST_RUNNER_ARMADOR_DUO_DISPLAY=cover|inner` on the xcodebuild it spawns, clears the name (both
  spellings) on every other run (`TestProcessVariables`), and prints
  `▶ duo display: inner — the UI tests set it with XCUIDevice.hinge`. The app's UI tests read
  `ARMADOR_DUO_DISPLAY` and pose the device themselves with Apple's APIs before each launch: they set
  `XCUIDevice.hinge` to that display's angle and the device orientation, launch, and check the app's
  window has that display's shape ([`app-conventions.md`](../reference/app-conventions.md)). A run that
  names no display, and every device without a hinge, launches untouched. Any `--device` is refused
  before anything is built off iOS (exit 64). `armador sim-reset`, `armador sim-erase` and
  `armador sim-prep` take the same option, so a scoped loop prepares the device it then tests on. The
  lane form is `mise run test-uitests --device duo-cover` (§ Tests); the direct form, which takes a
  selector and does not reset, is
  `mise run test ios <name>-Tests --label UITests-iOS --device duo-inner -testPlan UITests -only-testing:<Target>/<Class>`.
- **No in-lane kill.** armador ends no run on its own: a single hung test is ended by its plan's
  per-test allowance, and a run that never exits runs on to its CI service's own job limit
  ([`testing-strategy.md`](testing-strategy.md) § *CI time budget*). A step killed from outside takes
  armador with it, so it prints no timing line or summary and archives nothing.
- **The stall alert reports, and changes nothing.** While the test line runs, in every mode, armador
  polls the raw log every 30 s (`TestCommand+StallWatch.swift`); once it has had no new line for
  `LogStallDetector.threshold` (10 minutes, a constant, no option), it prints
  `<timestamp> warning: ⚠︎ stall: <label> — no new line in build/xcodebuild-<label>.log for 10 min; nothing is killed, the run continues. Last line: «<line>»`.
  On GitHub Actions it also writes the same message raw to stdout as a
  `::warning title=armador test stalled: <label>::…` workflow command. It posts no PR comment and reads
  no token, so no test step carries `GH_TOKEN`, which would reach xcodebuild, Tuist and their children.
  The next line after a stall prints
  `▶ stall: <label> — the log resumed after <n> min of silence` and re-arms the alert, so a later
  silence alerts again. No process is ended, the exit code is never changed, and the watch ends with
  the line ([`testing-strategy.md`](testing-strategy.md) § *CI time budget*).
- **Exit codes:** the launched program's own first: xcodebuild's (`65` when tests failed), or under
  `--xcodebuild via-tuist` Tuist's, which is `1` for the same failure (§ *The xcodebuild route*); `3`
  when an `-only-testing` run matched 0 tests (the tripwire against a vacuous green); otherwise xcsift's
  own exit code if xcsift itself failed. `75` comes before all of them, from the macOS UI preflight,
  with no summary written (§ Tests, *The macOS UI preflight*). The verdict is decided before the
  summary is written and thrown after it, so a red run publishes its summary too.

### Recording flags

`--record-snapshots never|missing|failed|all` and `--record-replays none|once|rewrite` are
`armador test` options. Neither library offers a global switch reachable from a command line
(swift-snapshot-testing's `record:` lives on in-process APIs, and Replay's trait takes no `record:` at
all), so each reads an environment variable, and the `TEST_RUNNER_` prefix is what gets a variable past
xcodebuild into the simulator test process. armador therefore sets
`TEST_RUNNER_SNAPSHOT_TESTING_RECORD` and `TEST_RUNNER_REPLAY_RECORD_MODE` **itself, from the flags**,
for the xcodebuild it spawns (`ArmadorCore/TestProcessVariables`). No task or document asks anyone to
export either. The decision is [ADR-0006](../decisions/0006-test-tuning-in-options-and-plans.md).

- **An unpassed flag CLEARS the variable**, not merely leaves it unset: armador decides a value for
  both names (and clears the unprefixed `SNAPSHOT_TESTING_RECORD` / `REPLAY_RECORD_MODE` spellings a
  library reads directly) on every run, so an exported value in a shell or a CI `environment:` block
  cannot decide whether a run writes into the repository, and `snapshot-record`'s verify pass never
  inherits its record pass's mode.
- **Modes, not selections.** Neither flag scopes anything or names a suite; which fixture a mode
  reaches is decided by the `-only-testing:` typed beside it. armador carries no project knowledge: no
  suite names, no skip lists (`WrapperHasNoProjectKnowledgeTests`;
  [ADR-0009](../decisions/0009-armador-carries-no-project-knowledge.md);
  [`testing-strategy.md`](testing-strategy.md) § *Replay fixtures record themselves*).
- **swift-snapshot-testing's own default is `missing`, not "verify"**: with nothing set, an assertion
  with no reference on disk **writes** a PNG and stays green. So the verify paths pass `never`
  explicitly (`test-snapshot`, `test-accessibility`, and `snapshot-record`'s second pass), which makes a
  missing reference a red test. A caller's own `--record-snapshots=…` on `test-snapshot` or
  `test-accessibility` replaces the default, which is how re-recording through those lanes works.
- **`once` is the safe Replay mode**: it leaves a present archive byte-for-byte alone and writes only a
  missing one. `rewrite` overwrites every archive the run reaches; unscoped, that is the whole fixture
  corpus. Record serially (`--max-workers=1`), or parallel tests' traffic lands in whichever archive is
  recording (gotchas § *Record Replay fixtures SERIALLY*). Recording hits the live service, so read a
  new HAR before committing it (`swift package replay inspect`) and check its `"creator"` is Replay.
- Each run states its side on the banner:
  `▶ recording: off — snapshots: record missing (library default), replays: playback`, or
  `▶ recording: snapshots never (set by armador, never by hand)` /
  `▶ recording: replays once (set by armador, never by hand)`.

### The xcodebuild route: `--xcodebuild direct|via-tuist`

**Every armador command that wraps xcodebuild in Tuist supports both routes.** `--xcodebuild direct`
runs `xcodebuild <action> …` itself; `--xcodebuild via-tuist` runs `tuist xcodebuild <action> …`, which
runs the same xcodebuild line and reports the run to Tuist. One enum carries it
(`ArmadorCore/XcodebuildRoute`, raw values `direct` and `via-tuist`); each command has its own default
(the table), and `--help` prints it. An unknown value is refused by ArgumentParser before anything runs
(exit 64); a task given a trailing `--xcodebuild` with no value exits 2. The decision is
[ADR-0005](../decisions/0005-xcodebuild-route-direct-or-via-tuist.md).

| command | default | forwarded by |
|---|---|---|
| `armador test` | `direct` | every test-lane task (`test-unit`, `-snapshot`, `-accessibility`, `-uitests`, `-live`, `-record`) |
| `armador test-parts` | `direct` (forwarded to every run) | `mise run test-parts` |
| `armador snapshot-record` | `direct` (forwarded to both of its `armador test` passes) | `mise run snapshot-record` |
| `armador showcase` | `direct` (its flow runs through the `armador test` line; the Mac warm-up builds with the same value) | `mise run showcase` |
| `armador build` | `via-tuist` | `mise run build` |
| `armador run` / `armador shot` | `via-tuist` | the app's run and screenshot tasks |
| `armador archive` | `via-tuist` | `mise run archive`; `armador release-all` (and its task) forwards it to every archive |

No other armador command launches `tuist` with `xcodebuild`: the commands graph's launch scan lists
`tuist` only at the three route-driven sites (`TestCommand+TestLine.swift`, `BuildLaunch+Run.swift`,
`ArchiveCommand.swift`). The other launches are `xcodebuild` (`-showBuildSettings`, `-exportArchive`,
`-version`) or `xcrun …` directly, with no Tuist form to choose.

#### On `armador test`

The **default for test is `direct`**. Every lane task forwards it (`--xcodebuild=<value>` or
`--xcodebuild <value>`), and `test-record`, whose run ends in `|| true`, checks the value itself and
exits 2. The banner line says which: `▶ xcodebuild: direct`, or
`▶ xcodebuild: via-tuist (tuist xcodebuild; …)`.

- **`direct`** launches `xcodebuild <action> …` with `TestInvocation.xcodebuildArguments`.
- **`via-tuist`** launches `tuist xcodebuild <action> --verbose --skip-quarantine <the same arguments>`
  (`TestInvocation.tuistArguments`); `build-for-testing` gets `--verbose` alone. `xcodebuildArguments`
  stays the single source of every xcodebuild flag; Tuist forwards them to `xcrun xcodebuild` verbatim
  and keeps armador's `-resultBundlePath`. After xcodebuild exits, Tuist uploads the result bundle for
  its test insights (`mise exec -- tuist test list` shows the run; the server names the scheme after
  the test plan, "Logic"). The tee'd log, the result bundle, xcsift, the run summary and the verdict
  are armador's either way.
- **Why `--verbose`:** without it Tuist pipes every xcodebuild line through its xcbeautify formatter,
  and armador's raw-log parse (xcsift with no `--xcbeautify`) breaks. Tuist strips `--verbose` from its
  argv before parsing, so it is valid on every action.
- **Why `--skip-quarantine`:** by default Tuist adds a `-skip-testing` for each test its server lists as
  quarantined, which can turn a red run green; armador owns the verdict and holds no test back. Only
  `test` and `test-without-building` accept the flag; `build-for-testing` runs no test and would forward
  it to xcodebuild.
- **The exit code is Tuist's:** on a failing test it exits `1` where xcodebuild exits `65`. armador
  passes the code on, so the run is still red with its failures in the summary; only the number
  differs.
- **The stream is redacted as it runs, console and raw log alike.** `--verbose` also prints Tuist's
  HTTP debug lines into the stream, and its storage upload responses carry presigned URLs
  (`X-Amz-Credential`, `X-Amz-Signature`, 2-minute expiry) that CI would publish twice: in the step log,
  which is the live console copy, and with the log artifact. Tuist's debug lines cannot be filtered
  out: they and xcodebuild's re-printed stdout lines are written to the same stdout, unprefixed, and the
  HTTP bodies span several lines. So on this route the test line runs as
  `tuist … 2>&1 | <redaction> | tee <raw log>`: `XcodebuildRoute.teeTestLine` (ArmadorCore) passes
  `PresignedURLRedactingFilter` to `Shell.pipe` as the line filter, and every line reaches `tee` (and
  through it both the console and `build/xcodebuild-<label>.log`) with the values of
  `X-Amz-Signature`, `X-Amz-Credential` and `X-Amz-Security-Token` replaced by `[REDACTED]`
  (`PresignedURLRedaction`, the one copy of the rules). Every other line, a blank one included, passes
  byte for byte; a value ends at whitespace, so redacting line by line never misses one. The direct
  route runs without a filter. `XcodebuildRouteTestLineTests` feeds a presigned line
  through the real pipe and checks the console copy and the saved log.
- **After xcodebuild's marker, xcsift reads only test-result lines.** Tuist's `--verbose` lines come
  after xcodebuild's `** TEST SUCCEEDED **` / `** TEST FAILED **` (or `TEST EXECUTE …`,
  `TEST BUILD …`) line: hundreds of them, the HTTP bodies with the HEAD commit message verbatim, and on
  a failure Tuist's reprint of xcodebuild's tail. A parallel run on simulator clones prints its results
  after the marker too, on both routes, and only there. So both xcsift passes (the printed TOON and the
  JSON that feeds the timing line, the near-allowance warning, the flaky reconciliation and the run
  summary) read the log through `XcodebuildOutputBoundary(afterMarker: .testResults)` (below), which
  after the marker admits a line only when the whole of it is one of these:
  - `Testing started`
  - `Test suite '<suite>' started on '<device>'`
  - `Test case '<test>' passed|failed|skipped on '<device>' (<n> seconds)`

  A diagnostic, a Tuist debug line and a result line with text around it are refused. A result line that
  Tuist reprints whole passes again and changes no failed count, since xcsift counts a test's name once.
  Limit: a commit-message line that is exactly a result line would be counted; the verdict stays
  xcodebuild's. A build-for-testing run reads through the same form, under the filter that holds back the
  one warning it lets through (§ *Build once, test elsewhere*), and prints no such block. The saved
  log is **not** truncated: it stays the whole, redacted record. The other readers of the run never use
  the boundary: the `.xcresult` reads (counts, attempts, test span) do not touch the log, and the
  relaunch line is looked for in the whole of it.
- **Test insights need credentials that may create runs:** a `tuist auth login` session, or a token
  with `project:runs:write` and `project:tests:write` (the scopes: § Configuration, *Creating the CI*
  *Tuist token*). On CI an app can pass `--xcodebuild via-tuist` on every test step
  ([`testing-strategy.md`](testing-strategy.md) § CI). **The local default stays `direct`.** A failed
  upload is a logged Tuist line, not a red run
  (`Failed to upload build: <account> is not authorized to create build` on a green step).
- `tuist xcodebuild test --help` does not print help: it runs a test (gotchas §
  *`tuist xcodebuild test --help` runs a test*).

#### On `armador build`, `run` and `shot`

`armador build`, and the build inside `armador run` and `armador shot`, default to **`via-tuist`**. The
whole launch (program, argv, xcsift flags, output boundary) is composed in one place
(`XcodebuildRoute.buildLaunch(for:)` → `BuildLaunch`, run by `BuildLaunch+Run.swift`), so `build`,
`run` and `shot` cannot drift; `XcodebuildRouteBuildTests` pins both compositions and that `run`/`shot`
go through it. `XcsiftActoolWarningTests` runs the xcsift on `PATH` (checked against the version
armador's `mise.toml` pins) over a recorded actool warning line with those flags and that boundary: it
must fail the run, and pass with one warning once `-W` is dropped. It does not see actool's or Tuist's
own output change shape; only a real build of a fixture catalog would. Outside mise, with no xcsift on
`PATH`, the suite is skipped. `mise run build` forwards every argument; the app's run and screenshot
tasks forward `--xcodebuild <value>` / `--xcodebuild=<value>` and keep the rest positional.

| | `--xcodebuild via-tuist` (default) | `--xcodebuild direct` |
|---|---|---|
| producer | `tuist xcodebuild build --verbose -scheme … -destination … -workspace …` | `xcodebuild build` + the same arguments |
| xcsift | `-w -W -E -f toon -q`, reading raw output | the same |
| xcsift's input | the producer's lines up to and including xcodebuild's `** BUILD … **` marker (`XcodebuildOutputBoundary`) | the producer's whole output (it ends at the marker) |
| producer environment | this process's, unchanged | this process's, unchanged |
| actool warning | **caught**: red, but for the trait-set line (`AssetCatalogTraitSetFilter`) | the same |

**Why via-tuist builds with `--verbose`.** Without it, Tuist formats every xcodebuild line through its
embedded xcbeautify: the formatter drops actool's warning line, so an asset-catalog warning would leave
the build green, and on `GITHUB_ACTIONS` it switches to a GitHub renderer whose `::warning` lines
xcsift's `--xcbeautify` does not parse. With `--verbose` Tuist prints each xcodebuild line verbatim, as
on the test side: xcsift reads the raw output with the direct route's flags, Tuist still records the
build, and the producer keeps its whole environment, so Tuist on CI keeps its GitHub attribution (with
`--verbose` Tuist prints no `::` lines even with `GITHUB_ACTIONS=true`).

**The guard: xcsift reads xcodebuild's output only.** `--verbose` also prints Tuist's own debug lines on
the same stream, and after xcodebuild exits there are hundreds of them: HTTP requests and responses,
presigned URLs, and the HEAD commit message verbatim. A commit-message line shaped like
`path/File.swift:12:3: warning: …` would be parsed as a diagnostic, and `-W` would fail a green build.
xcodebuild ends its own output with one terminal marker: `** BUILD SUCCEEDED **`, `** BUILD FAILED **`,
and on the other actions `** TEST … **` and `** ARCHIVE … **`. `XcodebuildOutputBoundary` (ArmadorCore,
pure) admits every line up to and including the first such marker and, in the form a build uses
(`afterMarker: .nothing`, the default), nothing after; with no marker at
all (a killed or crashed run) it admits everything, so a failure is never hidden. `BuildLaunch+Run.swift`
passes it to `Shell.pipe` as the line filter, inside the one that holds back the trait-set warning
(`BuildLaunch.lineFilter`), so armador reads the producer and writes on to xcsift only
the admitted lines. The lines after the marker are **printed nowhere**: a build prints only xcsift's
TOON and, when there was one, the warning let through. The verdict is the producer's exit status, then
xcsift's under `-W`/`-E`. The direct route runs without the boundary (xcodebuild prints nothing after its
marker), under the trait-set filter alone. Limit:
a Tuist line printed **before** xcodebuild starts is not bounded; on a via-tuist log that is one line,
`Running xcodebuild command: …`. `armador test` reads its raw log through the same type in its
test-run form, which also admits the clones' result lines (§ *On `armador test`* above).

- **DerivedData is shared: no `-derivedDataPath`.** Both routes pass `-workspace`, so both build the
  workspace's one `DerivedData/<name>-<hash>` folder, the one read by `AppLocator`'s
  `-showBuildSettings -workspace …` query; the gotcha about `tuist xcodebuild` building the *project* is
  about a bare call with no `-workspace`, which armador never makes. Switching routes is therefore an
  incremental build, not a cold one. A `-derivedDataPath` would split the folder from Xcode's own and
  from the lookup (gotchas § *`tuist xcodebuild` builds the project*).
- **No producer environment on either route**: both producers inherit armador's environment unchanged,
  `GITHUB_ACTIONS` included, because `--verbose` keeps Tuist's GitHub renderer out of the path. With
  `GITHUB_ACTIONS=true` xcsift adds its own `::error file=…::` annotation to a failing build.
- **`-W` gates on raw output, on both routes**: an asset-catalog image set whose `Contents.json` names a
  missing PNG fails the build on either route (`status: failed`, `errors: 1`, exit 1), and a
  script-phase `warning:` line fed raw to the same xcsift flags exits 1 too; the latter was checked on
  xcsift alone, not through a build with a script phase.

#### On `armador archive` and `armador release-all`

`armador archive` defaults to **`via-tuist`** (`tuist xcodebuild archive`); `--xcodebuild direct` runs
`xcodebuild archive` with the same arguments. The argv lives in `ArchiveInvocation.xcodebuildArguments`
(pure; `tuistArguments` prefixes `xcodebuild`) and the route picks the program
(`XcodebuildRoute.archiveCommand(for:)`); `XcodebuildRouteArchiveTests` pins the default argv
literally. `armador release-all --xcodebuild <route>` passes the route to every platform's archive. The
archive has no xcsift step, so the routes differ only in the program: Tuist formats the console output
and reports the run; direct prints xcodebuild's raw output. Both name the same workspace, signing
arguments and version settings. **Not verified** with a real signed archive through `direct` (unit
tests only; armador has no dry-run mode). Before anything else both check the pinned Xcode
(§ *The Xcode pin*, *A release is built by the pinned Xcode*), and the echoed archive line shows
`DEVELOPMENT_TEAM=[REDACTED]` and `~` for the home folder (§ *armador's `Shell`*).

### Build once, test elsewhere

Two `armador test` modes split a run: build once, then test, on the same machine or another. A CI job
that runs tests uses them so that its first test-side step builds the test products, where a build
warning fails, and its test steps run out of those bundles without compiling
([`testing-strategy.md`](testing-strategy.md) § *The matrix, as wired*). **Local lanes build as they
test**: a warning the compiler will not promote (§ Configuration) shows yellow in Xcode and in a local
lane's log, and the run goes on; CI's build step is where it fails. Typing the lane's
`--build-for-testing` locally runs the same gate.

- **`--build-for-testing --test-products <path>.xctestproducts`** runs
  `xcodebuild build-for-testing -testProductsPath <path>`: it builds the scheme's tests (scoped by the
  forwarded `-testPlan` / `-only-testing:`) into one bundle and runs no test: no tuning flag, no device
  boot, no 0-test tripwire. A bundle already at the path is replaced.
- **A build-for-testing run fails on a warning.** Its xcsift post-pass carries `-W -E`, which a running
  mode's never does: the log is build output alone, so a `warning:` in it is a build warning, and it
  turns the run red (exit 1, summary `❌ failed`) even though xcodebuild printed
  `** TEST BUILD SUCCEEDED **`. It is the one gate that reads every test target's build log for the
  warnings the compiler does not promote (§ Configuration). **The red names its warnings**: the printed
  TOON lists them under `errors`, and the second, silent JSON pass
  (`TestInvocation.xcsiftSummaryArguments`) carries `-W` in this mode too, so each one (message,
  repository-relative file, line) is in the record's `buildErrors`, the summary's *Build errors* table
  and the job's PR-comment section, both headings saying a build-for-testing run fails on a warning.
  Without that `-W` xcsift only counts a warning (`summary.warnings`) and lists no entry, which is how a
  red would read "❌ failed" with no table. `XcsiftBuildForTestingWarningTests` feeds a recorded
  main-actor warning line through the xcsift on `PATH` with both modes' arguments. The appintents
  processor's `Metadata extraction skipped` lines are not in xcsift's diagnostic shape and do not
  count.
- **One warning is let through**, in a build for testing and in `armador build`, `run` and `shot`: Apple's
  asset catalog tool (actool) saying that it knows no trait set for the device it thins for. The whole line
  must be `warning: Could not get trait set for device <model> with version <version>`, alone or after
  `<absolute path>.xcassets: `, the path with no colon and the model and version with no space
  (`AssetCatalogTraitSetWarning`). The tool prints it while it compiles a phone app's catalog with a
  watch, a TV or a headset as the thinning device; an app reported the form without the path from a call
  that compiles two catalogs. The device is an
  argument xcodebuild gives the tool, so armador takes it that an app cannot remove the line; that is not
  proven ([`../reference/gotchas.md`](../reference/gotchas.md) § *A watch build prints "Could not get trait*
  *set for device"*). Every other warning of the tool, a missing image among them, still fails the run.
  - `-W -E` stay as they are: `AssetCatalogTraitSetFilter` keeps the line out of what xcsift reads, in both
    passes of the run (`TestInvocation.xcsiftLineFilter`) and in the build's one
    (`BuildLaunch.lineFilter`). The raw log keeps it.
  - **The run says so**: one `⚠︎ warning let through (…):` message with each different line, in the console
    of either command, and for `armador test` also `letThroughWarnings` in the run record and a
    *Warnings let through* section in the summary. Neither changes the exit code.
  - A mode that runs tests filters nothing: there the line is a warning xcsift counts, which fails no run.
  - `XcsiftTraitSetWarningTests` feeds the line, alone and beside other warnings, through the xcsift on
    `PATH` with each command's own arguments and filter.
- **`--clean`** runs `xcodebuild clean` of the workspace scheme for the run's destination before the
  build (§ Configuration, *Nor is a warning replayed*). Refused with `--without-building`.
- **One bundle serves every plan when no `-testPlan` is forwarded.** The bundle's `Info.plist` lists one
  entry per test plan of the scheme (`Test Plan`, and its `.xctestrun` under `Tests/<n>/`), and a
  `--without-building` run selects its entry with the `-testPlan` its lane forwards. xcodebuild refuses
  `-testProductsPath` with more than one `-testPlan` ("Cannot specify -testProductsPath argument with
  more than one test plan"), so the scheme-wide build (no plan) is the one way to cover several plans
  with one build. Each build-for-testing copies the whole DerivedData `Build/Products` into its bundle
  (several GB for a multi-module scheme), so one build is also one copy.
- **The scheme-wide build can fail off iOS.** With a macOS or visionOS destination the scheme also
  builds its iOS-only targets (iOS-only test targets and their host apps) as an iPhone slice, which can
  fail to link; a job for such a platform builds one bundle per plan (`-testPlan` scopes the build to
  the plan's targets, which no such slice is part of).
- **A build-for-testing run records that it built only** (`buildOnly` in `build/TestRun-<label>.json`).
  Its summary's counts line reads `build for testing — test products only, no test run` instead of
  `0 passed · 0 failed`, and a passing one is in no test-report scope, so it never shows in a session
  report or a job's PR-comment section as a run of 0 tests; a failed one stays, to say why no test ran.
- **`--without-building --test-products <path>.xctestproducts`** runs
  `xcodebuild test-without-building -testProductsPath <path>`: the tests in that bundle, without
  compiling and without the workspace (`-workspace` and `-scheme` are not written, because
  `-testProductsPath` excludes them). Everything else is a normal run: the plan forwarded, the tuning,
  the `.xcresult`, the tee'd log, xcsift, the summary. A missing bundle fails before xcodebuild starts.
- **A run without building tests only the plan's targets of its platform.** The bundle holds the test
  runner of every platform the plan's targets build for, and xcodebuild tries to install each one on the
  run's device ([`../reference/gotchas.md`](../reference/gotchas.md) § *A run without building installs*
  *every platform's test runner*). So a `--without-building` run with a `-testPlan` gains one
  `-only-testing:<target>` per target of the plan whose `platforms` in `build/armador.json` include the
  run's (`PlanTargetSelection`, ArmadorCore), and says so before the run:
  `▶ test targets: <App>WatchUITests of the UITests plan; left out: <App>UITests, <App>UITestHostUITests (not for watchos)`.
  - **It adds nothing** when the caller typed any `-only-testing` (that selection stands), when the run
    builds, when there is no `-testPlan`, when the plan file or the facts cannot be read, and when every
    target of the plan is enabled and for the platform.
  - **A target the plan disables** (`"enabled" : false` in its entry) is never selected, and the line says
    so: `left out: <App>WatchUITests (not for ios), <Other>UITests (disabled in the plan)`.
  - **An enabled plan target the facts do not have** cannot be judged, so nothing at all is added and one line
    warns: `⚠︎ test targets: the gathered facts have no <target>, which the UITests plan lists, so the`
    `run is not narrowed to the targets for watchos`.
  - **A plan with no enabled target for the platform stops the run**, exit 64, before any device is
    created or booted: `✗ no test target of the UITests plan is for tvos: <App>UITests (ios),`
    `<App>WatchUITests (watchos). The run could only fail to install their test runners; nothing was run`.
    When the plan disables one, the message says `no enabled test target` and marks it.
  - **The added selectors count as typed ones** for everything that reads them after that: the 0-test
    tripwire (exit 3), the line for a selector that matched no test, the macOS UI preflight. The checks
    of the typed command line, made earlier, do not see them. Each `test-parts` run is such a run, and is
    narrowed the same way unless its `onlyTesting` list names tests. The tripwire's line then asks about
    no identifier, since none was typed: `❌ 0 tests ran in the plan's targets armador selected for the`
    `platform (<targets>)`, and it names what can leave a target without a test.
- The two exclude each other, each needs `--test-products`, and `--test-products` alone is refused
  (`TestBuildMode.resolve`, ArmadorCore). A relative path resolves against the repository root. The
  bundle is Xcode's unified test-product format, chosen over `-xctestrun` plus a copied
  `Build/Products` tree because it is one path to hand between machines.
- `test-unit`, `test-snapshot`, `test-accessibility` and `test-uitests` forward the three flags verbatim
  (single-token `--test-products=<path>`), so a split run keeps the lane's plan, label and strictness:
  the pixel lanes' `--record-snapshots=never` reaches the test runner through the `TEST_RUNNER_`
  environment, which xcodebuild passes to the runner in any test action (`man xcodebuild` § Environment
  Variables). A build-for-testing run is labelled `Build-<label>`, so it never overwrites the lane's own
  log or record, and `test-uitests` prepares no device for it (a test-without-building run still resets
  and boots).
- What a transfer between machines needs: prune the bundle to `Binaries/*/Debug` (build-for-testing
  copies the whole DerivedData `Build/Products`, every platform included); tar it, because an artifact
  upload can drop symlinks and both a macOS `.framework` and the `.xctestproducts` layout are built on
  them; and symlink the build machine's checkout path to the testing machine's checkout, because the
  snapshot suites find their references through `#filePath`, an absolute path compiled in on the build
  machine.

### After every run: the timing line, the near-allowance warning, the run summary

After the TOON summary, every run that reaches its end, green or red, prints the timing line, the
near-allowance line, the paths of the run record and the summary, and last the result bundle's counts
and failed tests (sample in [`../reference/commands.md`](../reference/commands.md) § Test).

- **The timing line.** *tests* is read from the lane's `.xcresult`: the summed duration of the action
  log's "Testing Configuration" sections (`xcrun xcresulttool get log --type action`, domain type
  `TestLogConfigurationGroup`), first bundle launch to last bundle end, build excluded. Not
  `get test-results summary`, whose start/finish bound the whole action, build included. A
  build-for-testing run, which executes no test, does not ask for that log: its bundle has none, and
  `xcresulttool` would print `Error: No action log available` on the console. When the
  bundle is missing or unreadable, xcsift's `test_time` is the fallback and the line says
  `tests <s> s (xcsift test_time)`; with neither, `tests n/a (…)`. The two sources measure different
  things (xcsift sums the `Test run … passed after N seconds` lines), so figures from different sources
  are not comparable. *wall* is armador's own monotonic measurement of the whole invocation; *outside*
  *tests* is plain `wall − tests`, not clamped (a negative says the fallback summed concurrent bundles).
  No baseline, no threshold, no gate.
- **The near-allowance warning.** Every **passing** test that took more than 70 % of the run's
  `--default-allowance` (120 s → 84 s, strictly over) is listed slowest first:
  `⚠︎ near allowance: N passing tests over 84 s (…):`, then
  `    <test> — 101.2 s, 84 % of the 120 s default allowance`, closed by
  `    (measured against the default; a test that sets its own executionTimeAllowance is not read)`. A
  failed test is listed only if a retry rescued it. `--default-allowance 0` prints
  `▶ near allowance: off`, and a run whose result bundle records no test `▶ near allowance: no test ran`.
  **Every test is measured against the default, never its own allowance**: a test that raises its own
  `executionTimeAllowance` can be listed while far from its real limit, so discount it. Its own value is
  not readable: xcsift does not report it, and `xcresulttool get test-results tests` carries no
  allowance field. **A warning only: it never changes**
  **the exit code.** The durations come from xcsift (its only per-test durations are `slow_tests` above
  the threshold, so the summary pass asks for the lower of the user's threshold and 84 s and filters),
  not the bundle, because a killed run leaves the bundle unreadable while the tee'd log exists up to the
  kill.
- **The run summary**: Markdown, always **replacing** `build/TestSummary-<label>.md`
  (`build/TestSummary.md` unlabelled): status (`✓ success` / `❌ failed`, armador's own verdict, the
  exit code, never xcsift's `status` field), the counts, the timing figures, the build errors of a run
  that did not compile, the **Failed tests** table, the **Expected failures**, flaky tests as checked
  against the `.xcresult`, the near-allowance list, and the 20 slowest tests over `--slow-threshold`
  with the total. **On GitHub the same Markdown is also appended to the job summary**: when
  `GITHUB_STEP_SUMMARY` is set and non-empty, `armador test` appends the section to the file it names
  and prints `▶ summary: appended to GITHUB_STEP_SUMMARY`, because a push or manual run has no PR to
  comment on. Appended, never replaced: the file is the *step's*, so a task that runs several passes in
  one step gets one section per pass. GitHub caps a step's summary at 1 MiB; a section that would cross
  it is cut at a line and closed by a *Truncated* notice naming the `build/` file, and when not even the
  notice fits nothing is appended and a warning says so (`StepSummarySection`). The variable is a
  delivery address GitHub's runner sets for every step, not a lane switch: it is read once by the
  command layer and passed into `TestRunSummaryDestinations`, it never changes what the run does or how
  it exits, and unset (a local run, another CI service) the run writes only the two `build/` files. The
  PR comment, rendered from the run record, is unchanged ([`testing-strategy.md`](testing-strategy.md)
  § *What a run page shows*). Writing is best-effort for every destination: a failure prints one
  `⚠︎ test summary:` line and the exit code is unchanged. With `--archive-results` the file is archived
  beside the bundle and log (§ Runner-local results archive).
- **The run record**: `build/TestRun-<label>.json` (`build/TestRun.json` unlabelled), written just
  before the summary: `TestRunRecord` (`schemaVersion: 1`, sorted keys, UTC ISO-8601 dates,
  repository-relative paths) holding every figure the summary shows plus label, platform, scheme, test
  plan, start/end, session id and, on GitHub, the `GITHUB_*` run/job/ref ids. The Markdown is rendered
  **from** it, so the two cannot disagree.
- **Counts and failures come from the `.xcresult`**: one bounded read of
  `xcrun xcresulttool get test-results tests --compact`, one entry per `Test Case` node by its final
  `result`, the same document the flaky check reads. xcsift's parse of the raw log can be wrong in both
  directions (a phantom "did not complete" failure; an expected failure counted as failed).
  - Counts: `**N passed · N failed** · N skipped · N expected failures` (plus `· N with another result`
    for a result spelling armador does not know). A retried test counts once, by its final result. They
    equal `get test-results summary`'s **top-level** figures; its per-configuration counts can differ.
  - **An `Expected Failure` is not a failure** (`XCTExpectFailure`, `withKnownIssue`): it is listed
    under **Expected failures (N)** with its reason, never in the Failed table.
  - Failed table: `| Test | Message | Location | Duration |`: the test as `Target.Class method`, its
    first `Failure Message` (`(+N more)` when several; a retried or parameterized test's messages are
    collected from its `Repetition` / `Arguments` children, duplicates once), that message's
    repository-relative `sourceLocation`, and `durationInSeconds` (`< 0.1 s` below a tenth). The first
    30 rows are tabled, then a `+N more — the full list is in …` line naming the `.xcresult` (the raw
    log for the fallback); the heading counts them all.
  - **Every table cell is bounded**: a cell over 400 characters keeps its first 399 and ends in `…`,
    cut at a character, never a byte, and the table closes with an
    `N messages cut at 400 characters — the whole text is in …` line naming the `.xcresult` (the raw
    log for the build errors and the fallback). A normal assertion message stays whole; a dumped value
    is cut. The bundle and the log keep everything; only the Markdown is bounded.
  - **Fallback, marked.** When the bundle is missing or unreadable (a failed compile writes none; a
    killed run leaves one with no `Info.plist`), the counts and the Failed table are xcsift's, each
    followed by `(from the log — result bundle unreadable)`, and no expected-failure claim is made. With
    neither source the counts line reads `**no test results** — …`.
- **Build errors are the build's, never a test's.** xcsift's `errors[]` holds every `error:` line of
  the log, test assertions included, so the bundle decides: a `.xcresult` that records at least one test
  is a build that compiled, and there is **no** Build errors section; a readable bundle with no tests is
  a failed build (the heading adds `the result bundle records no test, so the build failed`); an
  unreadable bundle shows the section with
  `result bundle unreadable, so the failed build is inferred from the log`. Entries are listed as
  message · repository-relative `file:line` (or the tool's name, `xcodebuild` or `clang`, when there is
  no location), the first 20 then `+N more — the full list is in the raw log`. Wherever shown, an entry
  that is a test issue is dropped: one opening with XCTest's issue prefix `-[Module.Class testMethod] : `,
  or one repeating a failure already listed. So a build-phase diagnostic that did not stop the build is
  not listed either; the compile-only `mise run build` is where those fail.
- **Flaky tests are reconciled with the `.xcresult`.** In the bundle a test that ran once has no
  children but its final `result`; one that ran more than once has a `Repetition` child per attempt
  (`First Run`, `Retry 1`, … or `Repetition 1…N`). A test is **flaky** when it has more than one
  attempt, at least one `Failed` and at least one not. Per name xcsift lists: confirmed → listed and
  printed as `⚠︎ flaky: <test> — failed, then passed (confirmed in the .xcresult)`; contradicted → not
  listed, stated once as `▶ not flaky: <test> — …` and in the summary as a "Not flaky, though xcsift
  listed it" line; not in the bundle, or the bundle unreadable → kept, marked
  `(unconfirmed — xcsift only)`. A flaky test xcsift missed is added. The TOON block above still shows
  xcsift's raw `flaky_tests`.
- **A press a UI-test helper repeats inside one attempt is not parsed by armador**: it is invisible to
  xcsift and to the retry count, so such a helper records plain activities that are read in the test's
  log and the `.xcresult` ([`testing-strategy.md`](testing-strategy.md) § UI-test lane).
- **Every figure says where it came from when it is not the bundle**: the build errors, the
  near-allowance list and the slow tests are headed `from xcsift's reading of the raw log`; the timing
  line marks its own fallback; the bundle's figures are unmarked. The TOON block above the summary is
  xcsift's own output; the summary, not that block, is the answer.
- **The result bundle has the last word on the console.** After the summary is written, the run prints
  the counts line `▶ results (result bundle): 41 passed · 3 failed · 0 skipped` (plus
  `· N expected failures` and `· N with another result` when not zero), so the last counts a reader sees
  are the bundle's and not the TOON block's, whose `failed_tests` can be `0` on a red run
  ([`../reference/gotchas.md`](../reference/gotchas.md) § *xcsift's closing block can say*
  *`failed_tests: 0` on a failed run*). When the bundle is unreadable the line reads
  `▶ results (xcsift's reading of the log — result bundle unreadable): N passed · N failed`; with
  neither source, `▶ results: none — …`. On a red run each failed test follows on its own line,
  `  ✗ <Target.Class method> — <repository-relative file:line>` (no location when the source gives
  none), the first 30 and then `  … and N more`, each part bounded like a summary cell. A green run
  prints the counts line only; a build-for-testing run, which runs no test, prints none.
  `TestRunConsoleLines` builds them; `armador test` prints them, and so every command that runs it: each
  `test-parts` run (prefixed with its label), `showcase` and `snapshot-record`. `test-session` runs no
  test and prints none.
- **A disagreement between xcsift and the bundle is stated.** When the bundle is readable and its failed
  count differs from xcsift's `summary.failed_tests`, one warning follows:
  `⚠︎ xcsift counted N failed tests; the result bundle records M`. The failed count only: xcsift's
  passed count miscounts routinely in both directions, so comparing it would warn on ordinary runs. A
  retried test's failed attempts stay in the log, so a retry-rescued run can also warn; the bundle's
  figure is the run's. When the raw log holds xcodebuild's `Restarting after unexpected exit, crash, or`
  `test timeout` line, the warning goes on: `— the test runner was relaunched once and the tests after`
  `the failing one ran again; the result bundle's figure is the one to trust`. When the bundle records
  more failures than xcsift and some are test runners, not tests (an entry named
  `<Target>-Runner encountered an error`, or a message with "Failed to install or launch the test
  runner": `XcresultTestCase.isRunnerError`), the warning says how many:
  `— 2 of them are test runners that could not be installed or launched, not tests: look at which`
  `targets the test plan lists for this platform, or select them with -only-testing:<target>`. A warning
  only: it never changes the exit code.
- **A relaunched runner is stated.** Whenever the raw log holds that line, mismatch or not:
  `⚠︎ the test runner was relaunched N times after an unexpected exit, crash or test timeout; the tests`
  `after the one it stopped in ran again in a new runner` (`XcodebuildRunnerRelaunch`).
- **Warnings on passed tests are listed.** A passed test's `Runtime Warning` nodes in the bundle, and
  its failure messages when no attempt of it failed (the shape of a warning-severity issue, such as an
  assertion of the other test framework under `limited` interoperability), follow the results. A test
  with several warnings has one `Runtime Warning` node named "Multiple Runtime Warnings". When it has
  children they hold the texts: each child is listed with its own place and the grouping text is not.
  Xcode's own bundles give it no children, so the texts are read elsewhere
  (`XcresultRuntimeWarningTexts`): `get test-results summary` lists the bundle's runtime warnings
  without naming a test, and `get test-results activities --test-id <id>` holds each of the test's as
  an activity titled with its text; an activity title that is one of the summary's messages is listed.
  That costs one summary call per bundle and one activities call per such test, at most 20. A group no
  read lists stays one line,
  `— several runtime warnings (the result bundle does not list them here)`, counted as two, and the
  count then reads `at least M`:
  `⚠︎ N passed tests recorded M warnings (a warning does not fail a test):`, then
  `  ⚠︎ <Target.Class method> — <message> — <file:line>`, the first 30 and then `  … and N more`.
- **An `-only-testing` selector that matched nothing is named**, on an `-only-testing` run with a
  readable bundle: `⚠︎ -only-testing:<selector> matched no test that ran`. A selector matches a test when
  its components lead the test's identifier URL path; an XCTest method's URL has no parentheses and a
  Swift Testing function's has them, so a selector with three components or more and no parentheses
  adds `— Swift Testing names a function with its parentheses: -only-testing:<selector>()` when that
  function ran, and `— if it names a Swift Testing function, add its parentheses: …` otherwise
  (`OnlyTestingCoverage`). A warning only; the 0-test tripwire still exits 3 when nothing ran.
- **The bundle reads are best-effort, bounded at 30 s, Darwin-only**, and cannot change the exit code.
- How it is built: a second, silent `xcsift -f json --slow-threshold <lower>` pass over the saved log
  (`TestInvocation.xcsiftSummaryArguments`), read as data. Types: `XcsiftTestReport`, `TestLaneTiming`,
  `NearAllowanceCheck`, `TestLaneStatus`, `TestRunSummary`, `TestRunSummaryDestinations`,
  `XcresultTestCases`, `FlakyTestReconciliation`, `TestRunConsoleLines` (ArmadorCore); the executable's
  `XcresultTestCasesPass` and `TestRunSummaryPublisher`. The summary is **the index, never the**
  **evidence**: triage from the raw log and the `.xcresult`.

### Test sessions and the session report

Sessions → records → report. Every mise test task opens a session first, each `armador test` run in it
writes its record, and `mise run test-report` (`armador test-report`) renders them into
**`build/TestReport.md`**.

- **`armador test-session start`** writes `build/TestSession.json` (a new id and its UTC start). It is
  the command's only subcommand.
- **Session id:** on GitHub Actions `<GITHUB_RUN_ID>-<GITHUB_RUN_ATTEMPT>-<GITHUB_JOB>`, whatever the
  file says (a self-hosted runner's shared `build/` can hold an earlier job's file); else the id in
  `build/TestSession.json`; else a fresh id for that one run. `armador test` prints it as `▶ session:`.
- **Which records.** `build/TestRun.json` and `build/TestRun-<label>.json` whose `sessionID` is the
  session's (`--session <id>` names another; `--all` takes every record whatever its session). A file
  it cannot read (not JSON, or another `schemaVersion`) is named in a `⚠︎ test report:` line and
  skipped.
- **It reports, it does not gate.** Exit 0 whatever the tests did; non-zero only for a usage error
  (`--session` with `--all`) or when no record matches
  (`✗ test report: no run record in build/ belongs to session <id>`). It prints
  `▶ report: <path> — N run record(s), session <id>`.
- **Layout** (built to read as a PR comment and on a phone): `## Test results — <short sha> · <branch>`
  from the records' GitHub run, or `local · <branch>` from the checkout's `HEAD`; one verdict line (✅
  all green, ❌ a run failed, ⚠️ green with a flaky test) with the session's wall time from the first
  run's start to the last run's end and the UTC finish; an overview table, one row per run (verdict,
  platform, tests as `passed · failed · skipped · expected failures`, flaky count, test time, wall);
  then one `<details>` per run (open when it failed or had a flaky test) listing failures (test,
  message, `file:line`, attempts), build errors, flaky tests, expected failures, the 5 slowest tests and
  the near-allowance list, empty sections omitted. Times read `m:ss`, or `h:mm:ss` from an hour; a
  test's duration reads in seconds.
- **Under GitHub's 65,536-character comment limit.** Each failure list shows 20, then
  `… N more — see build/xcodebuild-<label>.log`. Still over: the slowest lists go, then the
  near-allowance lists, then the failure lists shrink to 5 with messages cut to 200 characters, and
  last the per-run sections go.
- **`--post --job-name "<name>" --job-status <status>`** writes the session's runs, as this job's
  section, into the head commit's one PR comment instead of the file. Off GitHub Actions
  (`GITHUB_ACTIONS` not `true`) it prints a warning and posts nothing; it **never fails the job**: every
  problem is one `warning: ⚠︎ test report: …` line and exit 0. It prints
  `▶ comment: created|updated on PR #<n> (comment <id>) — <workflow> / <job>, attempt <n>`, or
  `▶ comment: no open PR has <branch> as its head — nothing posted`. It reads `GITHUB_REPOSITORY`,
  `GITHUB_RUN_ID`, `GITHUB_RUN_ATTEMPT`, `GITHUB_WORKFLOW`, `GITHUB_EVENT_NAME`, `GITHUB_EVENT_PATH` (a
  `pull_request` event's PR number and head sha), `GITHUB_SHA` and `GITHUB_REF_NAME` (other events),
  `GITHUB_HEAD_REF` and `GITHUB_JOB` (the default `--job-name`); `gh` authenticates from `GH_TOKEN`.
  `--job-status failure` marks the job ❌ even when every run passed. `--job-name` / `--job-status`
  without `--post`, or `--post` with `--output`, is a usage error. The comment's layout, the merge of
  concurrent jobs and the bounded `gh` calls: [`testing-strategy.md`](testing-strategy.md) § The PR
  comment.
- Types: `TestReport` (the pure renderer), `TestReportVerdict`, `TestReportDetail`, `TestReportScope`,
  `TestRunRecordStore`, `GitCheckoutBranch`; for `--post`, `CIComment`, `CICommentSection`,
  `CICommentStatus`, `CICommentJob`, `CICommentContext`, `CICommentPoster`, `GitHubCLIClient`,
  `GitHubComment`, `GitHubJob`, `CICommentError` (ArmadorCore); the command is the executable's
  `TestReportCommand` (`+Post`).

## Run, screenshot, inspect

```bash
armador run <platform> [Scheme] [launch args…]   # build + install + launch fresh (simulator by UDID; macOS opens the .app)
armador shot <ios|visionos|tvos> [Scheme] --output <png> [launch args…]   # build, launch, settle, screenshot the composited scene
armador showcase <canvas|all> [--appearance light|dark] [--native] [--date D]  # the app's states on one canvas
armador axquery <udid> [label]           # manzanero tree → "centreX  centreY  label  frame" (points)
armador sim-logs [ios|macos|visionos|tvos] <options>   # the app's unified log → tmp/{sim,host}-logs/
armador sim-grant-microphone [--apply]   # allow the simulator's microphone in the user's privacy database (dry run by default)
armador crashes <ios|macos|visionos> [Scheme] [--since D] [--fail-on-crash]   # the app's crashes, read by manzanero
```

An app wraps these in its own tasks (a run task per platform, a screenshot task, `showcase`, `axquery`,
`sim-logs`); the commands below are what those tasks run. `crashes` is the exception: its task is a
shared one, `mise run crashes`, which every app receives and a Swift package does not.

- **`armador run <platform>`** is the build → install → launch bridge for the **app** (scheme defaults
  to the app's); every unrecognised trailing argument is passed on to `simctl launch` (an app's own
  launch argument, say, that opens one item). On iOS
  it runs on this checkout's iPhone; a one-off `SIM_DEVICE_TYPE_IOS='<type>'` prefix makes armador
  create and boot this worktree's device of that type instead. It resolves the exact product from the
  same container its own build used (the workspace, which `BuildInvocation` pins on every platform) and
  installs **by UDID** on the pinned runtime, so the binary that launches is always the one just built
  and never lands on a co-booted simulator of another platform. `shot` reads the framebuffer through
  `simctl io <udid> screenshot`, so a spatial composite needs no window on screen. On an Apple TV
  simulator both work the same way: an app was installed and launched by UDID, and the picture, 3840 by
  2160 pixels, held a system sheet over the app.
- **Which app `run` and `shot` take.** The app target is the one the scheme builds for the platform
  (`GatheredFacts.apps(ofScheme:platform:)`), so a scheme with an app target per platform launches each
  platform's own. Its bundle id is the default of `--bundle-id`. On a simulator, a scheme that builds no
  app for the platform, or several with different bundle ids, stops before the build and asks for
  `--bundle-id`; a typed id also picks the target it belongs to. The product is that target's
  `FULL_PRODUCT_NAME` in its `BUILT_PRODUCTS_DIR`, both from its own block of the `-showBuildSettings`
  output (`AppLocator.builtAppPath(fromBuildSettings:scheme:target:)`), since the product's name may be
  neither the target's nor the scheme's. With no such target or block it is the app named
  `<scheme>.app`, else the only app in the settings, and settings that settle on none give
  `<scheme>.app`. On macOS `open` takes the product, so no bundle id is needed there.
- **`armador shot`** uses `simctl io <udid> screenshot` because it is the only capture of the
  **visionOS spatial composite**: XCUITest's `XCUIScreen` screenshot is a 1×1 pixel there, and its app
  and element screenshots are an app-layer render without the compositor (no glass, no room, layers
  mis-registered; gotchas § *Picture the visionOS sim with `simctl`*). This is how window placement and
  size get eyeballed. It needs the app installed.
- **`showcase <canvas>`** (`armador showcase`) photographs the shipped app in its canonical states on
  one canvas: `iphone-portrait`, `iphone-landscape`, `ipad-portrait`, `ipad-landscape`,
  `duo-cover-portrait`, `duo-cover-landscape`, `duo-inner-landscape`, `duo-inner-portrait`, `macos`,
  `tvos`, `visionos`, or `all` (each canvas of a platform the default scheme builds for, in turn, past a
  failed one; exit 1 names the failed ones; one line names the canvases left out and the platforms the
  scheme lacks, and they count as neither run nor failed). It is a lane, not a tool: the app's
  `ShowcaseUITests` flow runs through the same `armador test` chokepoint as every lane
  (`-testPlan Showcase`, `-only-test-configuration <Portrait|Landscape|Window>`, `-only-testing:` the
  class, label `Showcase-<canvas>`), and the pictures are its `XCTAttachment`s. The pre-orientation
  names `iphone`, `duo-cover`, `duo-inner` and `ipad` are deprecated aliases: each prints its
  replacement and runs it.
  - **Orientation is part of the canvas.** xcodebuild takes no test-runner launch argument on its
    command line, so the orientation rides the plan the way the capture switch does:
    `Showcase.xctestplan` has a `Portrait` and a `Landscape` configuration, each passing
    `-showcaseOrientation portrait|landscape`, and a `Window` one, for the canvases without a device
    orientation (`macos`, `tvos`, `visionos`), passing none and setting
    `uiTestingScreenshotsLifetime: keepNever`, so the Mac's desktop is never captured
    ([`testing-strategy.md`](testing-strategy.md) § UI-test lane) and no video of a failed test is kept on
    the other two; armador selects
    the canvas's with `-only-test-configuration`, so the plan offers both and fixes neither. A
    configuration's `commandLineArgumentEntries` REPLACE the plan's defaults (observed: a configuration
    listing only the orientation ran with the capture switch gone, and every test skipped), so each
    orientation configuration repeats `-showcaseCaptures YES`. The flow turns the device after each
    launch, never before (a launch on an already-turned simulator can stall), with
    `XCUIDevice.shared.orientation`, and waits until the picture of the app's screen has that shape.
  - **The Duo is posed and turned from inside the flow.** A Duo canvas passes its display as
    `--device duo-cover|duo-inner` (`ShowcaseFlowInvocation`), so its files carry the device's suffix
    (`build/TestResults-Showcase-duo-cover-landscape-DuoCover.xcresult`, the export folder likewise) and
    every launch of the flow sets the hinge with `XCUIDevice.hinge` (§ *`armador test` — options,*
    *banner, exit codes*); the flow then turns the display with `XCUIDevice.shared.orientation` like any
    device's. armador runs no tool and no `simctl launch` to pose or turn it. Trying each device
    orientation until the picture has the asked-for shape matters on the Duo's inner display, natively
    landscape, where `.portrait` gives the wide window.
  - **Shape check.** After writing the folder, armador reads every picture's size: one of the wrong
    shape fails the canvas (the turn never reached the app); one of the right shape but not the default
    model's 1x size (`ShowcaseDisplay.pointSize`, turned to the canvas) only warns, since
    `SIM_DEVICE_TYPE_*` can name another model. A `--native` run's pictures are compared in points too,
    each divided by the screen scale to the nearest whole point (`ShowcasePictureSize.downscaled(by:)`),
    so a capture a pixel short of the display passes. The Mac, tvOS and visionOS canvases have no known
    size (`ShowcaseCanvas.pictureSize` is nil), so their pictures are not checked.
  - **The device.** The iPhone canvases run on the canonical device. The other iOS canvases swap
    `SIM_DEVICE_TYPE_IOS` and `SIM_DEVICE_IOS` for that run only, to the model in `SIM_DEVICE_TYPE_DUO`
    or `SIM_DEVICE_TYPE_IPAD` (mise.toml `[env]`) and the name `<model> (<WORKTREE_TAG>)`, so the device
    is this worktree's own and is created on first use like any other. `tvos` and `visionos` swap nothing:
    each runs on the device every other command of its platform uses (`SIM_DEVICE_TVOS`,
    `SIM_DEVICE_VISIONOS`), created from `SIM_DEVICE_TYPE_TVOS` or `SIM_DEVICE_TYPE_VISIONOS`. `macos` runs
    on the host and needs the Automation Mode grant a macOS UI run needs. Having no orientation and running
    on the host are separate properties in the code (`ShowcaseCanvas.orientation`, `runsOnSimulator`).
  - **Before the run** the device is booted, a running instance of the app is ended (the device is not
    erased; the Duo's pose is the flow's, above), on iOS the status bar is overridden
    (`simctl status_bar … override`: 09:41 on Tuesday 9 January 2007, charged, full bars, from
    `ShowcaseStatusBar`) and cleared after, and on iOS and tvOS the system
    appearance is pinned (`simctl ui <udid> appearance`, set by `--appearance light|dark`, light unless
    typed) and left so: a device keeps the appearance it was
    last given, so an unpinned run would be light or dark by accident. The status bar's day is fixed
    because the iPad shows it beside the clock; the README's date stays the run's real day. The day and
    time go to simctl with the Mac's own zone offset (`2007-01-09T09:41:00.000+01:00` in Madrid), in a
    second call after the battery and signal one
    ([gotchas](../reference/gotchas.md) § *`simctl status_bar --time` takes a date in one shape only*).
    **The Mac's pictures follow the**
    **host's appearance:** there is no `simctl ui` for the host, `--appearance` pins simulators only, and
    armador never changes the owner's system setting. visionOS is not pinned, since Dark Mode is not
    supported there (Apple's Human Interface Guidelines, Dark Mode). No status bar is sent to tvOS or
    visionOS: neither Apple's documentation nor simctl's help says that the override works there. Apple
    documents `simctl ui … appearance` for iOS simulators (Xcode 11.4 Release Notes); whether a tvOS
    simulator takes it needs checking in a run, and one that refuses it fails the canvas before its flow.
  - **The Mac app is warmed up first.** The first activation of a freshly built Mac app can fail under
    XCUITest ("Failed to activate application … (current state: Running Background)", observed on the
    first state only). Before the flow, armador builds the app as `armador run macos` does, opens it,
    waits for it to come up, and quits it, so the flow's first `XCUIApplication.launch()` is not the
    app's first activation.
  - **After the run** `xcresulttool export attachments` unpacks the bundle into
    `build/Showcase-<canvas>[-<device suffix>]-attachments/` (the suffix only on a Duo canvas); every
    attachment named `NN-state` becomes `screenshots/NN-state.png` in
    `documentation/design/current/<ios|macos|tvos|visionos>/showcase-<canvas>/`, beside a README naming
    the canvas, its orientation and 1x size, device, runtime, the Duo display the flow set and how the
    turn was made, and a row in that folder's Capture Index. **The folder is fixed per canvas, overwritten by**
    **every run that exports**: the screenshots are replaced, not merged, and the canvas keeps one index
    row, refreshed in place; git history keeps the earlier runs. The run's day appears only in the README
    title and the row's Date column: it is the machine's own, and `--date` sets it. A red flow still
    writes the states it reached, then fails; a run that reached none writes nothing and fails.
  - **Only a result bundle this run of the flow wrote is exported.** `armador test` deletes the old
    bundle before xcodebuild starts and writes the canvas's run record
    (`build/TestRun-Showcase-<canvas>[-<device suffix>].json`) after it ends, so the bundle is this
    run's when the record changed across the flow (`ShowcaseExportDecision`, ArmadorCore). A flow that
    never started, such as one the macOS UI preflight refused, leaves the canvas's folder and index row
    as they were: armador prints
    `⚠︎ showcase <canvas>: nothing exported, the flow did not run; the canvas's folder is unchanged`
    and the canvas fails with the flow's own error. A flow that ran and left no bundle, as a failed
    build can, does the same with `the flow wrote no result bundle`.
  - **Committed at @1x.** The run folder's PNGs are the native captures with width and height divided
    by the device's screen scale (3 on the iPhone and both Duo displays, 2 on the iPad, the host
    display's backing scale on the Mac) and rounded to the nearest whole point, not truncated: on the
    iPhone Duo's inner display `XCUIScreen` returns a capture one pixel short of the framebuffer on each
    side, and truncating would drop a whole point
    (gotchas § *`XCUIScreen` returns the iPhone Duo's inner display one pixel short*). They are drawn
    through CoreGraphics and written with ImageIO (`ShowcaseImageScaler`, Darwin-only; on Linux armador
    compiles it and refuses), because a repository keeps every version of a binary it is given. The
    native export stays in
    `build/Showcase-<canvas>[-<device suffix>]-attachments/`; `--native` writes native resolution into
    the run folder instead, for the App Store. Each README names which it holds. **tvOS and visionOS are**
    **the exception:** the scale of their captures is not known, so their run folders always hold the native
    pictures (`ShowcaseCanvas.keepsNativePictures`) and the README says so.
  - **The pictures.** On iOS each is the screen the app is on, redrawn upright: on the iPhone Duo
    `XCUIScreen.main` is the cover even while unfolded, and the inner display's capture carries a
    quarter-turn that `pngData()` drops. On macOS it is the app's window, not the screen, which holds
    the rest of the desktop. On visionOS no XCUITest capture shows the spatial composite: `XCUIScreen`
    gives a 1×1 pixel and the app's own screenshot a render without the glass and the room
    ([gotchas](../reference/gotchas.md) § *Picture the visionOS sim with `simctl`*), so the `visionos` canvas
    shows the app's content and states, armador does not refuse a 1×1 picture, and `armador shot` stays the
    only capture of the composite. No tvOS or visionOS canvas has run in an app yet.
  - **Artifacts, not assertions.** Each test asserts only that its state was reached; the pictures are
    compared by eye and committed when they change on purpose, and the snapshot corpora stay the strict
    guards.
- **`axquery`** lists the labelled elements of `manzanero tree --compact --max-nodes 2048` as TSV — the
  centre and the `[x, y, width, height]` frame in points — as one allowlisted command with no per-call
  permission prompt (parser: `AXTree`, ArmadorCore). To act on an element, `manzanero press --label …`
  finds it itself; `manzanero tap` takes normalized coordinates, not these points. With only the Home
  Screen up, the tree can time out and the command fails with manzanero's "no snapshot data" message
  (observed on the Duo); launch the app first.
- **`crashes`** keeps to what armador alone knows: reading and grouping crash reports is manzanero's
  (`manzanero crashes`, from manzanero `0.5.0`). armador resolves the bundle identifiers of the app and
  extensions the scheme installs on the platform asked for
  (`GatheredFacts.installedBundleIdentifiers(ofScheme:platform:)`, the lookup `sim-reset` and
  `test-parts` use) and the target: `--mac` for macOS, `--simulator <udid>` for iOS and visionOS,
  the worktree's device found by name on the pinned runtime (`SimulatorEnsure.existingUDID`, never
  creating, booting or touching it; `--device` picks another iOS model, as for `test`). It builds the
  arguments in `CrashesInvocation` (ArmadorCore) and runs manzanero through the shell runner with the
  `→` echo on stderr; `--since`, `--limit`, `--symbols` and `--fail-on-crash` pass through verbatim, so
  manzanero validates them and owns their defaults. manzanero's JSON receipt is captured and printed
  raw on stdout, its stderr passes through, and its exit code becomes armador's, so `--fail-on-crash`'s
  exit 2 reaches a CI step with the receipt still printed. Before the run it reads `manzanero --version`;
  a missing manzanero, or one older than `0.5.0`, stops the command with one line naming both, exit 1.
  A scheme that installs no app, or a simulator not created yet, stops it with one line too. A report
  can arrive about half a minute after a fresh build's first crash
  ([`../reference/gotchas.md`](../reference/gotchas.md) § *A fresh build's first crash report can*
  *arrive late …*).
- **`sim-grant-microphone`** pre-allows the microphone for `com.apple.CoreSimulator.SimulatorTrampoline`
  (the process behind the "Allow SimulatorTrampoline.xpc to access your microphone?" prompt that makes a
  visionOS simulator's backboardd abort in a loop; gotchas § *The visionOS simulator's backboardd aborts*
  *in a loop …*). It writes the row GitHub's macOS runner image writes (`configure-tccdb-macos.sh`:
  service `kTCCServiceMicrophone`, client type 0 = bundle id, `auth_value` 2 = allowed, into the user's
  `TCC.db`, via `sqlite3`, no `sudo`) but names its columns, so macOS-version schema changes do not
  matter. **Dry run by default**: it reads the current row and prints the exact statement; only
  `--apply` writes, and it reads the row back afterwards. Idempotent (an allowed row is left alone). It
  checks the legacy path first (`access(2)`'s `errno`, `MicrophoneGrantDatabaseStatus`): a file that
  exists but macOS **refuses** to open (macOS 26 and earlier without Full Disk Access for the process
  running the command) fails with the reason and nothing changed; it never reports success it did not
  verify. **On macOS 27 the legacy file is missing**: the system moves the per-user `TCC.db` into a
  `tccd`-owned protected container
  (`/private/var/containers/Data/ProtectedSystem/<UUID>/Data/Library/Application Support/com.apple.TCC/TCC.db`)
  whose layout Apple calls an undocumented implementation detail; Apple's supported remedy is answering
  the prompt once in the VM image before it is snapshotted. **As a CI fix** (for a CI image that leaves
  the prompt undecided), the command then does what GitHub's macOS 27 image script
  (`configure-tccdb-macos-27.sh`) does, but only through **non-interactive sudo** (`sudo -n`): `find`
  the container database at a fixed depth (several → keep the one `lsof -c tccd` shows open; anything
  but exactly one is an error, `ProtectedTCCDatabasePlan`); read the microphone row; with `--apply`,
  write it as GitHub does (all 17 columns named, `TCCAccessStatements`), read it back, then
  `killall tccd` so launchd relaunches it and it reads the new row. The dry run reads through the same
  `sudo -n` and prints every command `--apply` would run. Without password-free sudo it fails with
  "password-free sudo is required on macOS 27; nothing changed". This **weakens a macOS consent**
  **control** by writing its database directly; it exists only for ephemeral CI VMs, and is never run
  with `--apply` on a personal Mac. On a CI image with password-free sudo, one container database is
  found, and after the write the host's TCC log shows SimulatorTrampoline requests and no
  `AUTHREQ_PROMPTING`, with no backboardd aborts: the grant alone is enough, no prompt clicker is
  needed. The decision is
  [ADR-0008](../decisions/0008-sim-grant-microphone-writes-protected-tcc-database.md).
- **`sim-logs`** archives what a debug session already emitted. It neither builds nor launches, so it
  is safe against a session in progress. **One command, two arms**, chosen by the leading platform
  argument (`ios` | `visionos` | `tvos` | `macos`, default `ios`):
  - **`ios` / `visionos` / `tvos`: the checkout's simulator.** `xcrun simctl spawn <udid> log show` on the
    platform's `SIM_DEVICE_*` device, found as `crashes` finds it (`SimulatorEnsure.existingUDID`), however
    many others are booted. It is never created or booted: one that does not exist yet, or is not booted,
    stops the command with exit 1 and a line that names it, since a device booted now holds no debug or info
    lines of an earlier session. `--udid` reads another device, such as one an Xcode run used, and is taken
    as typed. Where the environment does not give the platform's device, model and runtime, as in a call
    without mise's environment, it reads the single booted simulator, of whatever platform; none or several
    is then a usage error asking for `--udid`.
    The choice is `SimulatorLogPlan.device(udid:checkout:booted:)` (ArmadorCore). Archive: `tmp/sim-logs/`.
  - **`macos`: this Mac's own unified log.** Plain `log show` on the host, because the macOS app is an
    ordinary host process and no simulator ever holds its trace. `--udid` does not apply. Archive:
    `tmp/host-logs/`, a sibling folder, not a shared one, because the filename is only a capture
    instant and both are routinely captured minutes apart while chasing the same bug.

  Everything else is identical on both arms: `--subsystem <name>` to narrow to one of the app's own
  `Logger` subsystems (an unqualified capture is mostly system noise), `--since 45m` (last 30 min by
  default), `--process`, and `--style syslog` (readable but metadata-lossy; the `ndjson` default carries
  subsystem, category, threadID, activityIdentifier, formatString, backtrace, bootUUID).

  **Two ceilings apply to BOTH arms, and both are load-bearing:** `print()` output never enters os_log
  (only `Logger` is retrievable); and `.debug`/`.info` entries are off by default in `log show`, so the
  command always passes `--info --debug` (drop them from a hand-rolled command and the capture reads as
  "the app logged nothing" when the app's trace is almost entirely `.debug`).

  **The arms differ on after-the-fact recovery.** On the **simulator**, `.debug`/`.info` lines are
  never persisted: the app must still be **running** and the interactions must fall inside `--since`,
  which is a request against a ring buffer, not a guarantee (gotchas § *A sim session's debug logs*
  *CANNOT be collected after the fact*). On the **host**, `log show` **can recover** a finished macOS
  session's `.info`/`.debug` lines (observed), which is why this arm exists; how far back it reaches
  depends on the host store's retention. **A CRASHED macOS session is the exception**: debug messages
  sit in the process's in-memory buffer until it exits normally, so a capture taken after a crash keeps
  the `.default`/`.error`/`.fault` lines but almost no `.debug`. When the question needs debug-level
  detail, reproduce with the app kept alive and capture before it dies.

  **Neither arm reaches a physical device**; a device's log is collected by hand
  (§ *A physical device, by hand* below).

  ```bash
  mise run sim-logs -- --subsystem <subsystem> --since 45m   # the checkout's iOS simulator
  mise run sim-logs -- macos --since 2h                      # this Mac, after the fact
  ```

- **An Xcode Run's console is archived in that run's result bundle, `.debug` lines included.** Every
  Run from Xcode leaves `<DerivedData>/<name>-<hash>/Logs/Launch/Run-<name>-<timestamp>.xcresult`, and
  the console session in it holds every line Xcode's console showed, so a finished session's `.debug`
  trace is recoverable from it when `log show` (either `sim-logs` arm) returns none of it (observed on
  macOS). The obvious reader does not see it:
  `xcrun xcresulttool get log --type console --path <bundle>` returns an **empty list** for a launch
  bundle. The legacy object graph names the session instead:

  ```bash
  xcrun xcresulttool get object --legacy --format json --path <bundle>     # find "consoleSessionRef" → its "id"
  xcrun xcresulttool export --legacy --type file --path <bundle> \
      --id <consoleSessionRef id> --output-path tmp/<name>.bin              # the session, a flat serialised text
  grep -a '<text>' tmp/<name>.bin                                           # the log lines are greppable in it
  ```

  The export is a binary-framed serialisation, not a log file: `grep -a` (or `strings`) reads it; the
  lines carry no os_log metadata beyond what the console printed.

### A physical device, by hand

No armador command targets a paired device; hardware checks are a person's hands and
`xcrun devicectl`'s eyes. What it does and does not give (observed):

```bash
xcrun devicectl list devices                                   # paired devices; the Duo lists as one device with two displays
xcrun devicectl device info apps --device <udid>               # the installed build's marketing and build numbers
xcrun devicectl device info displays --device <udid>           # which display is active, its orientation, backlight and uniqueId
xcrun devicectl device process launch --device <udid> --terminate-existing --console <bundle id>   # launch; --console streams stdout only
xcrun devicectl device capture screenshot --device <udid> --display-unique-id <id> --destination <png>  # one display, native pixels
xcrun devicectl device info processes --device <udid>          # is the app alive
```

- **A screenshot goes to the primary display unless `--display-unique-id` names another.** On the Duo
  the primary is the cover, so an unfolded device returns a black picture without the inner display's
  id, and a folded one returns black for the inner id: read `info displays` first and capture the
  display whose backlight is on. A single-display device needs no id. The destination's folder must
  already exist, and the picture comes out in the orientation the device reports, which for a device
  lying flat is its last one.
- **No taps, no accessibility tree, no fold.** `devicectl` has no input verb and no hinge verb, and
  `orientation set` turns the scene, not the device. manzanero's `fold` and `unfold` are simulator-only;
  its tree and taps on a paired device have not been tried in this procedure (unverified), so it stays
  hand-driven.
- **After an Xcode Run, verify the install before trusting a running process**: `info apps` must show
  the worktree's build version and a container path that changed since the previous install.
- **The console carries stdout only.** `--console` showed a library's `print` lines and nothing from
  `os_log`; it also dropped on the first fold, while the app kept running.
- **The device's unified log is `log collect --device-name "<name>"`, root only.** Read the archive
  with `/usr/bin/log show --archive <path> --predicate 'process == "<name>"' --info --debug`, by its
  full path, because zsh has a builtin named `log` that swallows the arguments and prints nothing.

### Simulator boot and preparation

Each checkout gets its own simulator ([`testing-strategy.md`](testing-strategy.md) § *Simulator
identity*); `armador sim-ensure <platform>` creates it explicitly and prints what it resolved to, and
`build` / `test` / `sim-erase` / `sim-reset` / `run` / `shot` / `sim-prep` do the same implicitly and
idempotently.

- **Nothing opens a simulator GUI.** `armador sim-prep <platform>` is `simctl` only: `simctl boot` →
  `simctl bootstatus`, then one line naming what it booted
  (`✓ sim booted (headless): <device> (<worktree>) — <runtime> (<udid>)`). Every `xcodebuild` /
  `simctl` command boots the device it needs by itself. A person who wants to watch a device opens
  Device Hub (*Xcode ▸ Open Developer Tool ▸ Device Hub*); gotchas § *Xcode 27 has no Simulator.app*.
- **`armador sim-reset <platform> [--full | --light] [--scheme <s>] [--device <d>]`** prepares the
  worktree's device for a UI-test run, before `sim-prep`, and prints one line naming the reset and why
  (`▶ sim-reset: light reset (…) — the default for ios`, `… — forced by --full`). The light reset, the
  default on iOS, watchOS and tvOS, boots the device if it is off, never shuts it down, and runs `SimulatorAppResetPlan`
  for the bundle identifiers the scheme installs on that platform's device (the default scheme unless
  `--scheme` names another; from `build/armador.json`,
  `GatheredFacts.installedBundleIdentifiers(ofScheme:platform:)`), the same in-place reset as
  `test-parts`' `erase: true`. Those are the scheme's apps and extensions, every bundle under an app's
  identifier that the app embeds (an app counts only when it runs on none of its host's platforms: a
  watch app inside its iOS app), and the runner xcodebuild installs
  for each UI-test target a scheme building one of those apps tests (`<UI-test bundle id>.xctrunner`),
  each kept only when it runs on the device's platform. The full reset,
  the default on visionOS, is `SimulatorErase` then the bounded boot. `--full` / `--light` force
  either; both together, or `macos`, are refused before anything runs (`SimulatorResetDecision`). In a
  Swift package it stops with the guard's line, like every simulator command
  ([`testing-strategy.md`](testing-strategy.md) § UI-test lane). On `watchos` the light reset is the
  default: the watch loses the watch app, its extensions and its UI-test runner, and the companion phone
  is booted first and given the light reset too, for what the default scheme installs on iOS, whatever
  the watch's own kind; the phone is never erased. On `tvos` the light reset is the default too, untried
  on a tvOS simulator.
- **`armador sim-erase <platform>`** factory-resets the platform's canonical simulator (by the pinned
  runtime's UDID) to a CI-equivalent clean state: the explicit full reset, run when a caller asks for it,
  with no warning line. On `watchos` it erases the watch, never its phone.
- **A watch simulator is paired once.** Ensuring the watch (`sim-ensure watchos`, and implicitly every
  watch command) ensures its companion phone first (`WatchCompanion`: `SIM_DEVICE_WATCHOS_PHONE` when
  set, created from `SIM_DEVICE_TYPE_IOS` on `SIM_OS_VERSION`, else the checkout's iPhone), then the
  watch, then reads `simctl list pairs -j` and runs `simctl pair <watch> <phone>` only when the watch has
  no pair (`SimulatorPairDecision`). A watch paired with another phone stops the command with a line
  naming both phones and the pair; armador never unpairs. That refusal is decided from the listings
  before anything is created (`SimulatorWatchEnsurePlan`): an existing watch paired with a phone other
  than the checkout's stops the command first, and when the checkout's phone does not exist yet, any
  pair the watch has is with another phone. A watch test run boots the phone, then the
  watch, through the bounded boot, leaves both running, and never runs on clones.
- **Nothing grants a permission before the app is installed**: a grant made then is not applied on the
  current simulators, and UI tests that need a permission reset and answer the prompt themselves
  ([`testing-strategy.md`](testing-strategy.md) § UI-test lane).
- **The boot fails fast instead of hanging.** A failed `simctl boot` is fatal unless
  `simctl list devices` reports the device `Booted` already. Every boot, of any platform's device and
  of a watch's companion phone, first prints
  `→ making sure <name> is booted (<udid>; boot + wait bounded at 300 s)`, true whether the device is
  off or running; then it reads the device's state in `simctl list devices`. A device listed `Booted`
  gets no `simctl boot`: a warm run prints `✓ <name> is already booted` and carries on, and the run
  reads it as already running (`SimulatorBootPlan.outcomeBeforeBoot`), whatever `simctl boot` would
  have answered for it. A cold one prints
  `→ waiting for <name> to finish booting (<n> s left)`. An already-running device still gets the
  bounded `bootstatus` check, after the line
  `→ checking that <name> has finished booting (<n> s left)` (`SimulatorBootPlan.startLine`,
  `.alreadyBootedLine`, `.waitLine`, `.checkLine`). The state read, `simctl boot` and
  `simctl bootstatus` share one **300 s** deadline (`SimulatorBootPlan.bootWaitLimit`), and each of the
  two commands is bounded by what is left of it. The deadline is on the continuous clock, as
  `Shell.run`'s bound is: a change of the Mac's date does not move it, and time the Mac spends asleep
  counts. Any failure exits non-zero with the UDID, simctl's exit status and text, and the device's
  listed state. An expiry (`SimulatorBootError.timedOut`) names the command that was stopped and the
  bound it had, or the command the spent budget left no time to start; when `bootstatus` is stopped on a
  device listed `Booted`, it says the device is listed as booted and that `bootstatus` did not confirm
  the boot finished. armador's stdout is line-buffered, so
  its `→` / `✓` lines reach a CI log in order with the children's stderr (gotchas § *`simctl boot`*
  *failing with EINVAL, then silence*).
- **A direct `armador test` run boots its own device** through the same bounded boot (§ Tests,
  `TestDeviceBootPolicy`), so `sim-prep` is not needed to boot before a direct run. `armador run` and
  `armador shot` boot the same way and wait for `bootstatus` before installing.
- **`sim-restart-core`** is a hand-run host reset in no lane (§ Tests). It is not the remedy for a
  visionOS simulator whose `backboardd` crash-loops in `AURemoteIO`: that is a host `coreaudiod` wedge
  (gotchas § *visionOS sim backboardd crash-looping on AudioToolbox = HOST coreaudiod wedge*).

## Style, docs, housekeeping

```bash
mise run code-style-fix           # module-aware Swift headers + SwiftFormat
mise run code-style-check         # tool versions + support files + lint config + headers + Markdown + board + test matrix + SwiftFormat + SwiftLint
mise run swiftlint-config-check   # validate .swiftlint.yml without running source lint
mise run markdown-check [paths…]  # Markdown spans Xcode's preview breaks + dead relative links (every tracked *.md, or those paths)
mise run commands-graph [--check] # how the commands depend on each other → reference/commands-graph/ (--check verifies)
mise run test-matrix [--check]    # the tests measured from the tree → reference/test-matrix.md's generated sections (--check verifies)
mise run deps-outdated            # freshness report; always exits 0
mise run machine [--json]         # this host's shape + the style tools' versions + the toolchain-pin tripwire + the support-file check
mise run measures [--json|--record]   # this commit's code measures
mise run clean-scratch [--build|--tmp|--all] [--dry-run] [--keep NAME]   # prompt-free scratch reset
mise run roadmap [--open]         # the roadmap board + dependency order, or every open item by state tag; warnings exit 1
mise run roadmap-rotate <board> <id> [--dry-run]   # close-out: a board's done items + log narrative → archive/<board>/<id>.md
```

**`code-style-check`** is a shared task over `armador code-style-check`, which changes no file and runs
these parts in this order (ArmadorCore `CodeStyleCheckPart`):

| Part | What it runs | When |
|------|--------------|------|
| style tool versions | SwiftFormat and SwiftLint are the versions armador names (below), since the parts that run them mean nothing under others | always |
| support files | the `support-check` comparison, since the lint and format settings below are those files | always |
| lint and format settings | `swiftlint-config-check` | always |
| file headers | `code-style-headers --check` | always |
| Markdown | `markdown-check` over every tracked page but `documentation/roadmap/archive`, which is frozen, so a finding there could not be corrected | always |
| roadmap | the warnings of `roadmap`, without the board | the repository has `documentation/roadmap` |
| test matrix | `test-matrix --check` | an app with `documentation/reference/test-matrix.md` |
| SwiftFormat | `swiftformat --lint` with the paths, settings and exclusions of `code-style-fix` | always |
| SwiftLint, sources | the full rule set, `--strict`, over every Swift file that is no manifest | there is one |
| SwiftLint, manifests | the custom rules alone, `--strict`, over the Tuist manifests and each `Package.swift` | there is one |

Every part runs even after one fails, so one run reports everything; the last lines count the failed
parts and give one line with the remedy for each, and the exit status is then 1. A missing
`swiftformat` or `swiftlint` stops the run first, one line per tool. The command needs the gathered facts
and does not gather them: like every command that reads them, it stops and names `mise run generate`.
Paths typed after the command narrow the run to the headers, SwiftFormat and SwiftLint over them, after
the tool versions, and the last line says that this was not the full check.

**The style tools' versions.** armador names one version of each tool, the one its shared settings are
written for (ArmadorCore `StyleTool.version`; a unit test holds armador's own `mise.toml` and the
conventions page to it). The match is exact: patch releases of SwiftFormat format the same file
differently under the same settings. armador asks the copy found on `PATH` (`swiftformat --version`,
`swiftlint version`) and does not read the app's `mise.toml`: what counts is what runs, however the app
pins it. The line, one per tool, is the same in the three commands that check:

```text
✗ SwiftFormat version: swiftformat on PATH (<path>) is <found>; armador's shared settings need exactly <named>. Write `swiftformat = "<named>"` under [tools] in mise.toml and run `mise install`.
```

A missing tool reads `swiftformat is not on PATH; …`, and one that answers no version
`swiftformat on PATH (<path>) printed no version; …`. `machine` fails on either tool.
`code-style-check` fails its first part and still runs the rest. `code-style-fix` stops with exit 1
before it writes a header, on SwiftFormat alone, since it runs no SwiftLint: a formatter of another
version would rewrite files the check then refuses.

SwiftLint is given files, not folders: it reads a hidden folder such as `.build` below a folder it is
given. The files are the ones the header step reads under the shared surface. A manifest is one wherever
it sits, inside the modules folder too, so the full rule set reads no manifest. `--only-rule` does not accept the
`custom_rules` group id (it selects nothing, silently), so armador names every custom rule, the shared
ones and the app's own; SwiftLint applies a rule's own `included:` and `excluded:` in that pass, so a rule
that is not for manifests says so there. The argv are ArmadorCore `CodeStyleCheckInvocation`, the outcome
`CodeStyleCheckRun`, unit-tested.

Left to the app, in a task of its own: `commands-graph --check`, `manifest-check`, which needs Tuist and
an Xcode, and a workflow lint.

`code-style-fix` applies the
headers and SwiftFormat; it fixes no SwiftLint finding and no Markdown one. It is a shared task over
`armador code-style-fix`, which moves to the repo root, applies the headers in process (the `--fix`
mode of `armador code-style-headers`), then runs
`swiftformat --config <config> … --exclude <Tuist folder>/.build,**/Derived,tmp --cache ignore` over
the given paths or the default surface (the glob `**/Derived` skips a `Derived` folder at any depth,
where Tuist writes each project's generated sources); a missing path stops the run with exit 1, a
SwiftFormat failure with SwiftFormat's code. `<config>` is `.armador/swift-format`, the shared settings, or
`.armador/swift-format,.swift-format` when the app has a root `.swift-format`: SwiftFormat merges the
files in order and the later one wins on an option both set, so the config check below refuses an app's
file that repeats a shared one. The default surface, which
`code-style-headers` and `code-style-check` share, follows the gathered facts (`TuistManifestPaths`): the modules folder,
the `Tuist/` folder found from the Tuist folder upward, the `Workspace.swift` when the facts gathered
one and each project's `Project.swift`, both outside the modules folder, `Tuist.swift` beside the
`Tuist/` folder, `scripts`, and `tools`, where the shared way of working puts an app's own tools; with
everything at the root and no workspace,
`Projects Tuist Project.swift Tuist.swift scripts tools`. Each Swift package nested at the repository's first
level follows: a folder holding a `Package.swift`, apart from the `Tuist/` folder (whose `Package.swift`
is Tuist's dependency manifest) and the `build`, `.build`, `Derived` and `tmp` folders
(`NestedPackages.folders`). Last comes the source folder of any target that sits outside all of these,
such as a root `Sources` (`CodeStyleFixInvocation.foldersOutside`). A default path that does not exist in the checkout is left out
silently, a missing `scripts` among them (`CodeStyleHeaders.presentDefaultPaths`), so both steps run on
what remains; a path the caller names still stops the run when it does not exist. The paths and the argv
are ArmadorCore `CodeStyleFixInvocation`, unit-tested.

**The header check** (`armador code-style-headers --check|--fix [paths…]`) gives every Swift file of an
app one generic header:

```text
//
//  <File>.swift
//  <App> · <Module>
//
//  Copyright © <year> <owner>
//  <licence line>
//
```

`<App>` is the app's name from the gathered facts (the default scheme: the workspace's name, else the
project's; a Swift package's name). When the module is the app's name itself, the line names it once
(`//  <App>`), never `<App> · <App>`. `<Module>` is `<Module>` for `<modules folder>/<Module>/…`
(`Tools` for `<modules folder>/tools/…`; the modules folder is the gathered one, `Projects` by
default), `<Target>` for `<package>/Sources/<Target>/…` and `<package>/Tests/<Target>/…` of a package
nested at the first level (read from the path, since the gathered facts hold nothing of a nested
package; a file directly in `Sources` or `Tests`, and the nested `Package.swift`, take the app's name),
`Scripts` for `scripts/`, `Manifests` for a Tuist manifest, else the app's name. The
manifests are located from the gathered facts (`TuistManifestPaths`), not assumed at the root:
everything under the located
`Tuist/` folder, and `Workspace.swift`, `Project.swift`, `Tuist.swift` and `Package.swift` in the Tuist
folder, in each project's folder and beside the `Tuist/` folder, so `Apps/Workspace.swift` and
`Apps/Example/Project.swift` are manifests in an app whose manifests sit one folder down. A project
manifest inside a module's folder keeps that module's name. `measures` classifies the same manifests as
tooling (`SwiftFileCategory`). In a Swift package the module is the target whose folder holds the
file (§ A repository that is a Swift package). A header line is never wrapped, however long the names
make it.

A `#!` line and leading `// swiftlint:disable|enable` directives stay above the header; every stacked
Xcode template header is replaced, and a note below it is kept. The year is the old header's copyright
year, else its *Created by … on d/m/yy* year, else the current one; a year already in a header is never
updated. The owner is `COPYRIGHT_OWNER`, else `copyright_owner` in the app's table of the developer's
armador file, else the project's `organizationName` (gathered), else `[general] copyright_owner`, with no
default. With no owner, `code-style-headers`, `code-style-fix` and the header part of `code-style-check`
fail with exit 1 and a message naming the three places, before any file is read or written, so no header is written or accepted with an empty
or placeholder owner (ArmadorCore `CodeStyleCopyright`).

The licence line follows the repository's own licence file, so a header cannot contradict the licence
(ArmadorCore `CodeStyleLicence`). The file is the first of `LICENSE`, `LICENSE.md`, `LICENSE.txt`,
`LICENCE`, `LICENCE.md`, `LICENCE.txt`, `COPYING`, `COPYING.md`, `COPYING.txt` at the repository root,
matched without regard to case (`license` counts). Its title line and first paragraphs (the first 2000
characters) are matched against a small table (`LicenceSignature`): MIT, Apache-2.0, BSD-2-Clause,
BSD-3-Clause, MPL-2.0, GPL-3.0, LGPL-3.0, ISC and Unlicense.

| Repository | Licence line |
|------------|--------------|
| A recognised licence file | `SPDX-License-Identifier: <id> · see the <file name> file` |
| A licence file not recognised | `See the <file name> file for the licence.` |
| No licence file | `All rights reserved.` |

`COPYRIGHT_NOTICE`, else the app's table's `copyright_notice`, else `[general]`'s, overrides the licence
line: a non-blank value replaces it verbatim; blank or unset derives the line from the licence file
(`../reference/environment.md` § The developer's armador file).

The formatter reads the header armador wrote before the licence line (the five-line body whose
copyright line is `Copyright © <year> <owner>.`, with or without a notice after it) and the current
one, and rewrites the old shape to the new keeping its year; a file already in the current shape is left
byte-identical, and a second run changes nothing. An app's first run after upgrading therefore rewrites
every Swift file's header once, and until then `--check` lists every file. A header naming another app,
owner or licence line is a mismatch. Hidden entries and anything under a `.build`, `Derived` or `tmp`
directory, at any depth, are skipped; symbolic links to directories are not followed. `--check` prints,
raw on stderr, `Code style headers need updating:`, one `  - <path>` line per file and the
`mise run code-style-fix` advice, and exits 1; so do a missing mode and a missing path. The mode and
paths are read by hand (the first `--check`/`--fix` is the mode). Logic: ArmadorCore
`CodeStyleHeaderFormatter` / `CodeStyleHeaders`, unit-tested.

**The config check** (`armador swiftlint-config-check [config]`) reads `.swiftlint.yml` line by line:
the four rule lists (`opt_in_rules`, `disabled_rules`, `only_rules`, `analyzer_rules`) must be YAML
lists of rule-id strings, `custom_rules` a mapping, the root a mapping. Every listed id must be one
`swiftlint rules` knows (run in an empty temporary directory, so no config colours it), a custom rule,
or `all`; and `swiftlint rules --config <file> --enabled` must print no `warning:` and must enable every
opt-in rule the config or the shared file lists. It also holds the app to the shared lint
rules: the opt-in and custom rule ids are parsed from the `swiftlint.yml` in the support bundle beside the
binary, the file `support-write` copies to `.armador/swiftlint.yml` and `support-check` holds that copy
to. The check fails, one line per problem naming the fix, when the config's `parent_config` is not
`.armador/swiftlint.yml` (resolved from the config's own folder, as SwiftLint resolves it), when it has an
`only_rules` list, whatever the list names, when `disabled_rules` lists a rule the shared file runs
(SwiftLint's defaults among them), `custom_rules` or `all`, or when the config's own `custom_rules` redefines
a shared rule's key. Each of those drops
rules without a word from the pinned SwiftLint: with a parent, a child's `opt_in_rules` and
`custom_rules` add to the parent's, its `disabled_rules` switch the parent's off, its `only_rules` replace
the whole set, and its block for a rule's settings replaces the parent's block whole.

The rest of the app's file is compared with the shared one, and `.swift-format` with the shared format
file. An allowed difference prints as one line under a heading of its own, on a failed run too; a refused
one is an error that names the file, the key and the shared value:

- **A rule's options** are compared as SwiftLint applies them, from
  `swiftlint rules --config <file> --config-only`, once with the app's file and once with the shared
  one, so a shorthand and an option a block drops count. ArmadorCore's `SwiftLintOptionKind` is the
  table of what may change. A lower number is stricter for `warning` and `error` of
  `closure_body_length`, `cyclomatic_complexity`,
  `enum_case_associated_values_count`, `file_length`, `function_body_length`, `function_parameter_count`,
  `large_tuple`, `line_length`, `type_body_length` and the two levels of `nesting`, for `max_length` of
  `type_name`, `identifier_name` and `generic_type_name`, for `max_empty_lines` of `vertical_whitespace`
  and for `minimum_length` of `number_separator`. A higher one is stricter for the `min_length` of the
  three name rules. A `severity` may rise to `error`. The `excluded` of `file_name` and
  `file_name_no_space` may add single `.swift` file names. Any other option keeps the shared value. A
  block that changes nothing is refused for a rule the shared file has no block for: it would freeze
  SwiftLint's default.
- **Own rules**, custom or opted into, are listed, and an opted-in rule the shared set does not run is
  configured freely. A block of a rule that neither set runs, and a top-level key that is no rule, are
  refused.
- **Paths** (`SourcePathCheck`): each Swift file `git ls-files` lists, tracked or new and not ignored, in
  a source folder of the gathered facts, or in `Sources` or `Tests` of a nested package, must be covered by
  `included:`, when there is one, and by no `excluded:` entry; `.build`, `Derived` and `tmp` are left
  out at any depth. An entry that cannot be compared (an absolute or climbing path, a variable, a brace
  or bracket glob) is refused.
- **`.swift-format`** (`SwiftFormatConfigCheck`) may hold an option `swiftformat --options` lists and the
  shared file does not set, an `--enable` of a rule the shared file does not name, and an `--exclude`
  judged as `excluded:` is.

A per-line `swiftlint:disable` comment in the code is the intended exemption
and is not checked. The pass line counts the opt-in rules of both files. A
failure prints, raw on stderr, `SwiftLint config check failed for <path>:` and one `- <error>` line
each, and exits 1. It exists because a malformed rule list or a stale rule id silently *reduces*
coverage. Logic: ArmadorCore `SwiftLintConfigFile`, `SwiftLintRuleTable`, `SwiftLintConfigCheck` (the
shared rules in `SwiftLintConfigCheck+SharedRules.swift`, the differences in
`SwiftLintConfigCheck+Differences.swift`), unit-tested. The command reads the gathered facts, so it stops
as every such command does when they are missing.

**The manifest check** (`armador manifest-check`) holds the Tuist manifests to the zero-warnings policy
(§ Configuration). Tuist offers no way to: it compiles them with `-suppress-warnings`, `tuist dump` and
`tuist generate` print nothing and exit 0, and `tuist edit` only shows them in Xcode. So the check
type-checks them itself, from the repo root, as
`xcrun swiftc -swift-version 6 -warnings-as-errors -F <Tuist's directory> …`, in steps: the helpers
first, emitted as the `ProjectDescriptionHelpers` module into `build/manifest-check/` (emptied first,
so a stale module cannot stand in for a failed one); then `Project.swift`, `Tuist.swift` and
`Workspace.swift` when present, each `-typecheck`ed against that module; then `Tuist/Package.swift`
twice, as SwiftPM reads it and as Tuist does (`-D TUIST`, which imports the helpers), against the
toolchain's `PackageDescription` with its own `swift-tools-version` as the language mode and
`-package-description-version`. A step that prints anything has that output read by
`xcsift -w -W -E -f toon -q`, which lists each finding with file and line and fails on a warning
`-warnings-as-errors` does not promote (§ Configuration); a step that prints nothing passes without it,
because xcsift refuses empty input. After a failed helpers step the other steps are reported as not
checked. Any failure exits 1. **Where the manifests are found** (`TuistManifestCheckFiles`): without
gathered facts, since the check must work before a first `generate`, and without running Tuist. The
Tuist folder is located as `generate` locates it (`TuistFolder.locate`), and the `Tuist/` folder from
there upward (`TuistFolder.helpersFolder`). With the manifests at the root the files are the ones above.
With the manifests one folder down, the check reads `Workspace.swift` and `Project.swift` in that folder,
every `Project.swift` one level below it, `Tuist.swift` beside the `Tuist/` folder, and that folder's
helpers and `Package.swift`. The workspace's project list is a Swift expression only Tuist evaluates (it
is what `generate`'s `tuist dump workspace` returns), so the check takes every project one level below
instead; a project deeper down goes unchecked. A repository whose Tuist folder cannot be located is read
as the root layout. **Where the modules come from:** `PackageDescription` from
`xcrun --find swiftc` (`<toolchain>/usr/lib/swift/pm/ManifestAPI`), and `ProjectDescription` from
beside the `tuist` executable on `PATH`, links resolved, where a Tuist release ships
`ProjectDescription.framework` and where Tuist itself looks. **Known fragility:** that is Tuist's
internal layout, not a documented interface; if a Tuist release moves the module, the check fails with
the path it expected rather than passing, and `TuistManifestCheck.projectDescriptionDirectory` follows
the new layout. `Tuist/Templates/` is outside it. Cost: about 3 s. An unused `let` in a helper or in
`Project.swift` fails it with the file, line and message, and so does a nonisolated main-actor read
that `swiftc -warnings-as-errors` leaves a warning, through xcsift. Logic: ArmadorCore
`TuistManifestCheck`, unit-tested.

**The Markdown span check** (`armador markdown-check`) reads every tracked `*.md` file, or the files
and directories it is given (a directory means every `*.md` file in it and its subfolders, tracked or
not, and no option excludes a path; a tracked file deleted from the working tree but not yet staged is
skipped; one that exists but is not UTF-8 fails the run), and reports each line where a code, bold,
italic or GFM strikethrough (`~~`) span is still open at the end of the line and the next line is
indented. Xcode's Markdown preview renders each source line on its own, so that continuation breaks
the render: 1–3 leading spaces nest the following list items a level deeper, 4 or more show a gray
code block with the literal asterisks. The same span over a column-0 continuation renders fine, and
GitHub renders every case correctly, so only this shape is reported. The parse follows CommonMark per
paragraph: a backtick run closes only at the next run of the same length, emphasis pairs by the
flanking rules (`_` never intraword; a `~~` run flanks like `*` and pairs only with another `~~`), and
a span is reported only when its opener and closer match. Fenced and indented code, HTML blocks,
headings and table rows are not read. To fix a hit, close a bold, italic or strikethrough span at the
end of the line and reopen it on the next, which keeps the wording and the line breaks; reflow a code
span so the whole literal sits on one line, even past the usual width.

**A code span never contains a backtick.** Xcode's preview does not implement CommonMark's
longer-run code spans: a span opened by two or more backticks, which GitHub renders as code holding
the inner backticks, shows in Xcode as stray backticks around a broken span, and can nest the list
items after it. So the check reports every code span opened by a run of two or more backticks
(**backtick-in-code**), except in a DocC catalog (a path containing `.docc/`), where a double-backtick
span is DocC's symbol-link syntax. It also reports an **empty code span** (only whitespace inside),
which is what a literal holding a backtick run becomes when the inner run closes the outer one. Write
such a literal as escaped backticks in plain text: \`\`Symbol\`\` for a DocC link, \`\`\`bash for a
fence; a literal with no backtick inside is an ordinary one-backtick code span.

It also reports every **unmatched delimiter**: a `*`, `**`, `_`, `__` or `~~` run that the CommonMark
pass leaves without a partner in its paragraph, with its column. CommonMark and GitHub show such a run
as a literal character, but Xcode's preview does not: a stray right-flanking `**` has been seen pairing
with the next `**` in its paragraph, bolding the text between and nesting the next top-level list item
a level deeper. So "CommonMark renders it literally" is no exemption. Left out are only the runs that
are a delimiter in no renderer: whitespace on both sides (`3 * 4`), an intraword `_` (`snake_case`), a
list bullet, an escaped character, and anything inside code, HTML or a link destination. To fix one,
remove a stray marker, complete the emphasis it was meant to close, or make an intended literal
explicit with a backslash escape or a code span.

A backtick run with no closing run of the same length in its paragraph is reported the same way, with
its length and column: CommonMark shows it literally, but Xcode has opened a code span at a lone
\`\`\` in prose, rendering the rest of the line as code and nesting the following list items. Escape
every backtick of such a literal with a backslash, as above.

Two list shapes are reported as well, because they do not nest the way the source looks. An
**indent** finding is a line inside a list item indented 4 or more columns past the item's content
column (the column after `- `, which is 2 for a `- [x] ` task item, or after `1. `): CommonMark reads it
as an indented code block when a blank line precedes it, and otherwise as lazy text of the paragraph
above, so a `- ` sub-bullet there stays a literal dash instead of nesting. Indent continuation lines to
the content column, and a sublist's marker to that column too. A **marker** finding is a wrapped prose
line inside an item, following another prose line, that starts with `+ ` (a list in Xcode and on
GitHub) or `0. ` (a list in Xcode); rewrap it so the symbol is not the first thing on the line. Fenced
code is not read.

What it prints: each finding raw on stdout as `<file>:<line>: <message>` (the kind leads the message:
`indent`, `marker`, `<kind> span open …`, `backtick-in-code`, `empty code span`, `unmatched …`) with
the source line, trimmed, indented four spaces below it; then a timestamped summary,
`Markdown span check passed: <n> file(s)` or `… failed: <n> finding(s) in <f> of <n> file(s).` and a
pointer here. Exit 1 on any finding; exit 2 when a path does not exist, a file is not UTF-8 or git
cannot list the files. The parse is ArmadorCore (`MarkdownSpanCheck` and the `Markdown*` scanner
types), unit-tested.

**The Markdown link check** is the second pass of `armador markdown-check`, over the same files. Every
relative link target is resolved against its file's folder: inline links and images (`](target)`,
`](<target>)`, with or without a title) and reference definitions (`[id]: target`), with the
`#fragment` or `?query` dropped and percent-escapes decoded. A URL with a scheme (`mailto:` and DocC's
`doc:` included), a root-absolute path and an anchor-only target are not resolved, and neither is
anything in a code span or a fenced block. Anchors are not checked. A target is **dead** when it names
neither a file git tracks nor a folder holding one. The disk is not consulted, because a checkout
carries untracked and ignored files a clean CI checkout lacks; so a link to a new file fails until that
file is staged, as with the span check. A tracked file already deleted from the working tree counts as
gone, because the commit that stages its deletion would leave the link dead. Two kinds of file are
left to what resolves them:

- **A bare name in a DocC catalog page** (a target with no `/` in a path containing `.docc/`) is a
  catalog resource DocC finds by name, such as a diagram rendered into the gitignored `Resources/`
  folder; `mise run docs --check` reports one DocC cannot resolve. Path targets in a catalog page are
  still checked.
- **A converter's output** (any file under a folder named `<name>.pdf/` or `<name>.png/`) is
  generated, and its combined page names images by the bare names they carry in its per-page folders.

Each dead link prints like a span finding, `<file>:<line>: dead link → <target>` with the source line
below it, then the summary `Markdown link check passed: <n> file(s)` or
`… failed: <n> dead link(s) in <f> of <n> file(s).` A dead link exits 1, as a span finding does. To fix
one, re-point the target to where the file now lives; when the file is gone with no successor, keep
the link text and drop the link. The logic is ArmadorCore (`MarkdownLinkCheck`, `MarkdownLinkTargets`,
which a roadmap rotation shares to rewrite targets, and `MarkdownTrackedPaths`), unit-tested.

**The commands graph** (`armador commands-graph`, shimmed as `mise run commands-graph`) draws how the
commands depend on each other, one diagram per `##` section of
[`../reference/commands.md`](../reference/commands.md), and writes each as a Mermaid source plus the
SVG `mmdr` renders from it into `documentation/reference/commands-graph/<section>.mmd` / `.svg`. The
page embeds the SVGs because Xcode's Markdown preview shows an image and does not render a mermaid
fence. The diagrams are never hand-maintained; the page is, so the command verifies its image lines
and never writes them. Without the page both runs exit 1 naming its repository-relative path and what it
must hold (`##` sections listing `mise run <task>` lines); neither creates it. Without the task
directory (`mise/tasks`, `--tasks`) both runs exit 1 the same way, naming the folder and that it holds
one file per task. `--document`, `--output`, `--tasks` and `--sources` are read from the repository root,
or as they are when absolute, inside the repository or not. The page links the diagrams by their folder's
path from its own, so `--output` must be a folder below the one that holds the page; any other is a usage
error, given before anything is read or written. The logic is pure ArmadorCore (`CommandsGraph`,
`CommandsDocumentImages`, unit-tested in `ArmadorCoreTests`); the command reads the files, writes, and renders.

The command is mainly a development tool of armador's own repository, whose sources are in `Sources`
(the default of `--sources`). In an app, which installs the prebuilt binary and has no armador sources,
it draws a reduced graph: tasks to armador subcommands only, without the subcommand → tool arrows. The
subcommand names then come from the running binary's own command tree (`Armador.configuration`, through
`ArmadorCommandGraph(subcommandPaths:)`), so a task that runs a real subcommand is not reported as
unknown, and one info line says the reduced mode is in use and why. A passing `--check` then says the
diagrams match the task directory, this armador's subcommands and the page, not the armador sources.

- **Tasks** are read from `mise/tasks/*`: the `#MISE depends` header, then each simple command of a
  shell task (`MiseTaskScanner` over `ShellScript`, which sets aside comment lines, heredoc bodies,
  quoted text, `[[ … ]]` tests, arithmetic and `case` patterns). `armador <sub>` is a subcommand node,
  `mise run <task>` a task node, `swift <path>.swift` a script node, `xcrun <tool>` the tool it
  dispatches to, a command run through a variable is resolved from its assignment, and every other
  program is a tool node unless `ShellCommandWords.ignored` lists it as shell plumbing. A task in
  another language (a Python script, say) is drawn without what it runs.
- **armador** is read from its own sources. Subcommands come from `CommandConfiguration(commandName:)`
  and the `subcommands:` lists. What a type reuses is the set of the package's other types whose names
  appear in its code (a file belongs to the type it is named after, `Type+Purpose.swift` included).
  What each file launches is read from `Shell.run` / `Shell.pipe` calls, `timeoutRun([...])` and
  `Step(executable:arguments:)` literals (`ArmadorLaunchScanner`). Writing a type's name reaches its
  **core**: every file of the type except its **facets**, the `Type+Purpose.swift` extensions that add
  named members and no conformance (`ArmadorSourceFile.facetMembers`). A facet is reached only from
  code that names one of its members (`ArmadorTypeFiles.reach`), so `armador build`, which names
  `buildLaunch(for:)`, reaches `XcodebuildRoute+Build.swift` and its xcsift, and `armador archive`,
  which names `archiveCommand(for:)`, does not. A **flow** is a non-command type that two or more
  subcommands reuse directly and whose **core** launches something, itself or through the types it
  names; it gets a node so the shared work is drawn once. A type whose launches all sit in facets
  (`XcodebuildRoute`) is no flow: each subcommand draws the tools of the facets it names. An arrow
  between armador nodes is reuse of a type, so it can over-approximate what one run executes
  (`upload-all` reuses `release-all`'s platform parser).
- **Declared, not derived:** `ArmadorLaunchDeclarations` lists the three launch sites whose program is
  not a literal (`MachineCommand`'s `xcodebuild` path, `SimRestartCoreCommand`'s forwarding of its
  plan's steps, `timeoutRun`'s forwarding of its argv), the dispatcher (`xcrun`, drawn as the first
  argv element that is not an option, so `xcrun --find docc` is `docc`), the pipe plumbing left out
  (`cat`, `tee`), the extra argv launcher (`timeoutRun`) and the files that start programs themselves:
  `Shell+Run.swift` and `Shell+Pipe.swift`, the only callers of swift-subprocess. A direct launch is a
  Foundation `Process()`, swift-subprocess's `Subprocess.run(`, or its bare `run(.name(` / `run(.path(`
  form (`ArmadorLaunchScanner.launchesDirectly`). The scan fails on a launch site it cannot read that
  the table does not list, on a table entry that matches nothing (a declared launcher file that no
  longer launches included), on a direct launch anywhere else (a new way of running programs must be
  declared), on a task running an armador subcommand that does not exist, and on a `mise run` /
  `depends` naming a task with no file.
- **Grouping.** A task belongs to the section whose index entry (a line starting `mise run <task>`)
  names it, or else to the first section that mentions it; an armador subcommand no task reaches
  (`xcode-pin`, `sim-ensure`) is placed the same way by its `armador <sub>` lines. Anything the page
  never mentions goes to an `Other` diagram, with a warning: the page promises a line for every task.
- **Placement.** Each section's diagram sits in that section: the first content line under a `##`
  heading that has a diagram is exactly
  `![<section title> — how the commands depend on each other](commands-graph/<slug>.svg)`, with a
  blank line before and after; the colour and arrow key is in the page's introduction. Both the write
  run and `--check` exit 1, naming the section, when a section with a diagram lacks that line or has
  it below other content or more than once, when a section (or the introduction) links another
  section's diagram, or when an image link points at a slug no group draws, so a renamed section
  cannot leave a dead image. The write run still writes the diagrams first; it never edits the page,
  because the page is hand-maintained and the error gives the exact line to paste. Fenced code is not
  read.
- **`--check`** writes nothing and exits 1 when a committed `.mmd` differs from a fresh scan, when a
  committed `.svg` differs from what `mmdr` renders from its `.mmd`, when a diagram file is left that no
  section draws, or on any placement problem above. The SVG comparison is exact because mmdr's output
  was measured byte-identical run to run. An app that keeps the graph runs this in a task of its own, so
  a task, a subcommand or a launched tool added without `mise run commands-graph` goes red; regenerate, read the diagrams, commit
  both files. The generator needs `mmdr` on PATH (mise installs it); armador runs it as a plain child,
  so the package still builds on Linux.

**The test matrix** (`armador test-matrix`, shimmed as `mise run test-matrix`) measures which tests
exist, which platforms each compiles for and which plans run it, and writes the generated sections of
the app's `reference/test-matrix.md`. It reads only the tree (every `*.swift` file under
`<modules folder>/<Module>/{Tests,SnapshotTests,AccessibilityTests,UITests}` of each module, a folder
that holds `Sources/` as for `check-test-plans`, the modules folder being the gathered one (`--projects`
names another), every `*.swift` file under the helpers folder, by default
`ProjectDescriptionHelpers` in the `Tuist/` folder found from the gathered Tuist folder upward
(`--manifests` names another; subfolders included), every test plan a generated scheme names, where
the scheme points, plus any other `*.xctestplan` file in the Tuist folder, and `mise.toml`) and the
gathered facts, never a test run, so its numbers are exact and the same on every machine. The logic is pure ArmadorCore,
unit-tested in `ArmadorCoreTests`; the command reads the files and writes the page. The shapes it needs
in those files are gathered for an adopter in
[`../reference/app-conventions.md`](../reference/app-conventions.md).

- **Sources** (`TestSourceScan`): a test is an `@Test` line or a `func test…` method in a file that
  imports XCTest; each `#if` / `#elseif` / `#else` branch, nested, admits its parent's platforms that
  its condition admits (`PlatformCondition`: `os(…)`, `canImport(UIKit)` / `canImport(AppKit)` /
  `canImport(WatchKit)`, `DEBUG`, `true`, `false`, `!`, `&&`, `||`; anything else fails the run instead
  of being guessed).
- **Manifests** (`TestKindManifest`): for each kind, the `target(name: <kind>TestsTargetName, …)`
  call's `destinations:` and `deploymentTargets:` (or the defaults of `func target(name:…)`), followed
  through a property to its literal; the call and the signature are found across line breaks. They fill
  the table of targets by kind, for a kind whose targets all build alike, and decide whether the kind needs
  a scope comment.
- **Targets** (`TestMatrix.platforms(of:module:)`): a test counts on the platforms its own target builds
  for, which are the destinations the gathered facts hold for `<Module><kind folder>`. Two targets of one
  kind may build for different platforms: a watch module's unit tests count on watchOS alone, and another
  module's unit tests not at all there, as in a run, where xcodebuild skips a target that does not support the
  platform. A target the facts do not hold counts on its kind's destinations. In the table of tests that
  don't run on every platform, a target whose platforms are not its kind's has the class `—` and the reason
  *the target's own destinations*, since the kind's comment does not explain them.
- **The table of targets by kind** (`TestMatrixDocument.targetsTable`) has one row per kind and per
  tag-selecting plan while the row's targets share their destinations and lowest systems, with the values
  the kind's call declares. When they differ (`TestTargetBuild`), each group of targets that build alike has
  a row of its own, with its count and its gathered destinations, lowest systems and simulators, in one
  fixed platform order: iPhone, iPad, Mac, Apple Vision, Apple Watch, Apple TV. The largest group comes
  first, then the one with more platforms, then the first by name. In a kind's rows the first group keeps the
  `<Module>…` pattern, and the others name their targets, three at most and then a count. A tag-selecting
  plan's rows name the targets of each group, the first group's all of them. A target the facts do not hold
  takes its kind's declared values. The Plan column is the kind's in every row.
- **Plans** (`TestPlanFile`): the targets and the selected / skipped tags. The `OnRequest` plan is named in no row,
  since it gates nothing: a note under *What runs where* says what it lists, and that the UI row counts
  its tests, which the sources do not tell apart. **Pins** (`SimulatorPins`): `SIM_OS_VERSION` and the
  device types as `mise.toml` writes them, never the environment, and only those the app's
  platforms run on: the default scheme's, plus watchOS or tvOS when the tests scheme
  builds for it (`AppContext.testMatrixPlatforms`).
- **Platform scope** is enforced here, against the app's platforms: a guard that keeps
  a declared test off a platform its parent admits needs the `Platform scope` comment directly above it,
  and a kind whose destinations leave one of the app's platforms out needs it above the declaring
  property; a missing or malformed one, or one above a guard that scopes no test, fails both runs naming
  file:line before anything is written ([`testing-strategy.md`](testing-strategy.md) § *Platform scope*
  *comments*). A destination on a platform the default scheme leaves out fails the same way, naming
  the default scheme. The page's per-platform columns list the app's platforms only; the table of reference
  images always prints its iOS columns too, where a name with no slug is counted.
- **Reference images** (`ReferenceImageCorpus`) are filed by the slug that ends their name. One that reads as
  a platform's slug and files nowhere (a platform without a column, another case, one letter wrong, such as
  `-visonos`) is counted as an iOS device canvas, so the columns add up to the total, and a line under the
  table names the slug, its module and the count. It is no failure: a case may end in such a word. Being on
  the page, a new one makes `--check` fail until the page is regenerated and the line is read in the diff.
  A slug further from every platform's name is not told from a case's own word.
- **Sections are owned by their heading** (`MarkdownGeneratedSections`, reusable for any generated
  page). Xcode's preview prints HTML comments as text (gotchas § *Xcode's Markdown preview draws*
  *images but not Mermaid, and prints HTML comments as text*), so a section is the content under a
  heading the generator knows exactly, up to the next heading of the same or a higher level, and it
  opens with the visible italic banner *Generated by `armador test-matrix` — do not edit by hand.* A
  write replaces only those sections; everything else on the page is hand-written and untouched. A
  missing heading is an error, never an invented placement. A missing page is one too: the message says
  that the app writes it by hand first, where, and lists the headings it needs. `--document` names the page,
  from the repository root or by its absolute path (`RepositoryPath`). `--projects` and `--manifests` take
  both forms too, but only a folder inside the repository: their text starts every source path the
  measurement names, so an absolute one is read as its path from the root, and one outside is a usage error.
- **`--check`** writes nothing and exits 1 when a heading is missing, or a section's content differs
  from a fresh measurement: a hand edit, a stray note, or a test added, moved or re-guarded without
  regenerating. `code-style-check` runs it. It is pure Foundation, so it builds on Linux with the rest
  of armador.

**`deps-outdated`** (`armador deps-outdated`) reports mise tools, Tuist/`Package.resolved` pins (semver
tags and branch heads through `git ls-remote`), GitHub Actions pins, and the simulator and Xcode pins
(informational). A lookup that fails or times out degrades to `?` in the report rather than failing
it, and the failing command's stderr (a `git ls-remote` error, say) passes through to the terminal, so
the `?` comes with its reason. It always exits 0.

**`machine`** (`armador machine`) answers "what machine is this?" without starting a test run: model,
chip, cores, RAM, macOS, `DEVELOPER_DIR` and the resolved test worker cap (`--max-workers <n>` reports
the cap for an override; `--json` is the stable `Codable` form). A hosted VM label is not a shape, so
read each build's own line and never carry one build's numbers to another. Every shape read is
in-process (`sysctlbyname` / `ProcessInfo`). It then checks, in order:

- **The gathered facts load**: it prints the default scheme and its platforms, or warns with the
  reason and the `mise run generate` remedy and goes on (a fresh machine has none yet).
- **The style tools**: SwiftFormat and SwiftLint on `PATH` are exactly the versions armador names
  (*The style tools' versions*, above), in a Swift package too. It prints
  `✓ style tools: SwiftFormat <version>, SwiftLint <version>`, or one `✗` line per tool, and exits **5**
  once the toolchain pin below has reported as well.
- **The toolchain-pin tripwire**, which does shell out: `xcodebuild -version` under `DEVELOPER_DIR` and
  one `simctl list runtimes`, checking `XCODE_VERSION` and the runtime of each simulator platform the
  default scheme or the tests scheme builds for: iOS and visionOS at `SIM_OS_VERSION`, watchOS at
  `SIM_OS_VERSION_WATCHOS`, tvOS at `SIM_OS_VERSION_TVOS` (iOS and
  visionOS when no facts are gathered);
  `--service-xcode <version>` adds a CI service's own Xcode selector. Drift prints
  `✗ <subject>: …` naming both values and exits **5**; a green run prints
  `✓ toolchain pin: Xcode <version> — <path>`. The same report checks `tuist version` against the
  lowest supported Tuist (`TuistVersionFloor.lowest`, 4.217.0): a lower or missing Tuist is a
  `✗ Tuist version: …` failure naming both versions and the app's `mise.toml` as the place to pin it.
- **The support files** (`armador support-check`, § *The support files*): `.armador/wow.md` and every
  shared task must be what the running armador writes, the pinned one under `mise run`; both the
  `✓ generated files: <n> current, as this armador writes them` line and the failure's first line
  name the running armador, since a local build of it need not be the pin.

`--no-pin-check` prints the shape alone, and no lane may pass it. Every test run and every release
starts with `mise run machine`; CI runs it as a preamble step right after the tool install, in every
job that runs tests ([`testing-strategy.md`](testing-strategy.md) § Pin CI Xcode).

**`measures`** (`armador measures`) prints one row from two sources: **sitrep** for the type counts
(`--format json`, scoped by the tracked `.sitrep.yml`) and **`git ls-files '*.swift'`** for the
production / tests / tooling line split, so the numbers describe the tracked project, not `.build`.
sitrep is installed through Homebrew, not mise. Without it the report prints `?` in every sitrep cell,
and **`--record` refuses to write and exits 2**: a `?`-filled row is not a measurement. `--record`
appends to `documentation/reference/code-measures.md` (`--doc <path>`, from the
repository root or absolute, moves the target) and is
idempotent per commit. `--json` adds per-category file counts and the branch.

**`roadmap`** (`armador roadmap`) is the generated view over `documentation/roadmap/`: it reads every
`<feature>.md` there and in `archive/` (never a `*.log.md` changelog), writes nothing, and prints the
active boards grouped by derived status (planned, in progress, done but not archived), then the
shipped ones and the cross-feature dependency order from each board's `depends_on:` frontmatter. Each
active board's row ends with its open items' counts per state tag, non-zero states only, in the tags'
display order (`   ready 3 · owner 6 · ci 2`). `--open` prints instead every open item of the active
boards, grouped by state in that order with each state's meaning and count, one line per item (the
board's slug and the item's leading bold headline, joined across the boards' close-and-reopen wrap,
markdown stripped with a `*` inside a code span kept, cut with `…` to 130 columns), then items with no
valid tag under `untagged`, then a total. Under each `owner` item and each `blocked` one it prints the item's
labelled lines (`If yes:`, `Cost:`, `Recommended:` or `Owed:`; `Waits on:` and `Done when:`) in the
headlines' column, each joined into one line and then cut to the same 130 columns. Both views end with a
warnings block and exit 1 when there is any warning: an unknown `depends_on`, a dependency cycle (its
members still listed last in the order), an open item of an active board whose tag is missing or outside
the set, or an `owner` or `blocked` item that is not in its form, each item named by `<slug>:<line>` and
headline.

The forms are in `.armador/wow.md` § Docs. An `owner` item has one of two, and the headline tells them
apart: one that ends with `?` is a decision, any other an action the owner owes. A `blocked` item has one
form, whatever its headline. An item gets one warning for each line of its form that is missing or has no
text, which shows the line to write, and one when the lines of a decision or of a `blocked` item are
repeated or out of order; a decision gets one more when its recommendation's first word is neither yes nor
no. Only the lines indented under the item count, a nested checkbox item's and a fenced example's left out.
A label of another state's form, and any label in a done item, an archived board or an item of a state with
no form, is plain text, neither checked nor printed (`RoadmapItemForm`, `RoadmapItemLine`,
`RoadmapOpenItem+Form.swift`).

An active board with no open item is a note above the warnings, which names the
`armador roadmap rotate` to run and changes no exit status: a board is rotated at the close-out of its
work, and that work can still have a task open on another board, which the files do not say. The tag
set and its placement are in [`../ways-of-working.md`](../ways-of-working.md) § Roadmap item states.
A live board's length and its done items are never flagged: the shared rules set no size
for a board and rotate it only when its work is ready to merge. A shipped board is a flat
`archive/<feature>.md` or an `archive/<feature>/` folder of rotated chunks whose live board is gone,
named by the folder and described by the frontmatter its last chunk kept, so a `depends_on` on a
finished feature resolves either way; while the live board exists, its folder's archived done items
count toward its row. The logic is pure ArmadorCore (`RoadmapReport` and the `Roadmap*` types,
unit-tested); the command (`armador roadmap show`, the default, so `armador roadmap` alone runs it)
reads the folders and prints. `--directory` names another folder, relative to the repository root or
absolute, which the heading then names; one that does not exist, or is a file, stops the command with
exit 1 and one line naming it (`RoadmapFolder`), never an empty report. `roadmap rotate` takes its
`--directory` the same way.

**`roadmap-rotate`** (`armador roadmap rotate <board> <id>`) runs at a branch's close-out. It moves
every done item of `<board>.md` (with its continuation lines; one still holding an open item, or
sitting in a fenced block, stays) and the whole narrative of `<board>.log.md` (everything from its
first `## ` heading; the title and preamble stay) into the frozen chunk `archive/<board>/<id>.md`,
appends `- [<id>](<id>.md) — <UTC date> — <n> items` to `archive/<board>/README.md` (created when
missing), and adds one archive link under the board's title. Every relative link or image target in
the moved text (and in a finished board's frontmatter and leftover text) is recomputed to resolve from
the chunk's folder; URLs, anchors and code are left as written (`RoadmapLinkRebase`). With no open item
left the feature is finished: the chunk also keeps the frontmatter and the rest of the board's text,
and the live board and log are removed.

Removing them leaves no dead link behind (`RoadmapInboundLinks`). Every relative link that names
`<board>.md` or `<board>.log.md` is re-pointed, whether it sits in the chunk itself (the moved text, or
a continued chunk's earlier text), in the archive README, in a tracked `.md` under `documentation/`
(`git ls-files`, as `markdown-check` lists them), in `AGENTS.md` or in any `.md` under the
`--directory` folder. A link to the board goes to `archive/<board>/<id>.md`, and one to the log goes to
that chunk's `#log` heading, each path made relative to the linking file; a link inside the chunk keeps
only its anchor. A `#fragment` or `?query` already on the link is kept, because the board's headings
and the log's dated sections move into the chunk verbatim. Only the target changes; link text, titles
and prose stay byte for byte, and URLs, code spans and fenced blocks are left alone. While open items
remain nothing is removed and nothing is re-pointed.

A board reopened after a rotation and closed again under the same id continues its chunk. When
`archive/<board>/<id>.md` exists, is titled `# … — <id>` and has the `## Done items` and `## Log`
headings a rotation writes, the new history is appended after the chunk's text, which stays as
written:

```text
## Continued — <date>

Reopened under <id> and frozen again at its close-out on <date>: what the board and its log held since the text above. Never edited.

## Done items — continued <date>
## Board at the finish — continued <date>   (finished feature only)
## Log — continued <date>
```

Each section holds what the first close-out's section of that name holds. The headings stay at the
chunk's one level because the log narrative opens its own `## ` sections, and the dated suffix keeps
their anchors apart from the first close-out's. Done items are counted under every `## Done items`
heading. The README's line for the id is replaced rather than repeated:
`- [<id>](<id>.md) — <first date>, continued <date> — <total> items`, plus `— the feature finished`
when no open item is left. When a continuation finishes the feature and the chunk has no frontmatter,
the board's frontmatter goes on top, where the archive folder reads a finished feature's. Any other
file at the chunk's path is refused.

`<id>` is the work id of a branch or a task: one of the prefixes `FEAT`, `FIX`, `TASK` or `ADR`, a
hyphen and four digits; a dotted task counter (`TASK-0048.4`) is refused.
The command refuses a foreign file at the chunk's path and a rotation with nothing to move, honours
`--directory`, and `--dry-run` prints the plan, each re-pointed link as
`relink  <file>:<line>: <old> → <new>`, and writes nothing. The chunk and README lines name paths
relative to the roadmap folder; the other files' paths are relative to the repo. It never runs git
except `git ls-files` to list the tracked Markdown. The logic is ArmadorCore's `RoadmapRotation`; the
command does the file IO.

**`clean-scratch`** is the prompt-free way for an agent to reset a scratch directory: `rm -rf` is
typically prompt-gated by the owner's allowlist on purpose, while `mise` is allowlisted. It refuses any
path outside `build/` and `tmp/` under the project root. The default clears `tmp/`, all of it, the
owner's own files included, so an agent runs it only when the owner asks and otherwise deletes just the
scratch it no longer needs, by name (the shared way of working, `Support/wow.md` § Scratch files);
`--build`, `--tmp` and `--all` pick the scope and `--dry-run` prints what would go. **`--keep NAME`**
(repeatable, or `--keep=NAME`) spares `tmp/NAME` or `build/NAME`, so an unsent draft or a downloaded
artefact survives a sweep without reaching for a shell.

It shims `armador clean-scratch`; the arguments and the plan are ArmadorCore (`ScratchCleanOptions`,
`ScratchCleanPlan`), unit-tested against a described tree and against a real fixture directory. The
plan is made whole before the first delete, and every guard refuses rather than guesses, **exit 3**: a
root that is empty, relative, holds a `..` component or has no `.git` entry; a `build/` or `tmp/` that
is itself a symbolic link (emptying it would empty what it points at, outside the root); a listed entry
that is not a bare name. An entry that is a symbolic link is removed as the link, never its target. A
usage error (an unknown argument, a `--keep` with no name, or a name holding `/`, `..` or nothing, in
either spelling) exits **2**; a delete that fails exits 1. The root is `--root <path>` (for a fixture;
it passes the same guards), else `MISE_PROJECT_ROOT`, else `MISE_CONFIG_ROOT`, else the working
directory. Entries print in zsh's glob order (ASCII case folded, then bytes), as timestamped `kept:` /
`would delete:` / `deleted:` lines closed by `clean-scratch: dry run, nothing deleted`,
`clean-scratch: done (<scope>, <n> entries)` or `clean-scratch: nothing to delete (<scope>)`, where the
unflagged scope reads `default`.

DocC commands (`diagrams`, `docs`, `docs --check`, `docs-serve`, `docs-export`, `docs-setup`) are in
[`docc-documentation.md`](docc-documentation.md), an app's `docs --check` on a Swift package nested in
its repository among them (§ A Swift package nested in an app); an app's `docs`, `docs-export`, `docs-serve` and
`docs-setup` tasks shim the armador commands of the same names. `armador modules-graph` runs
`tuist graph --format png --skip-test-targets --skip-external-dependencies --no-open --path <Tuist folder> --output-path <modules folder>/<app module>/Sources/<app module>.docc/Resources`
(the app module's DocC catalog) and renames tuist's `graph.png` to `modules-graph.png` (the argv is
ArmadorCore `ModulesGraphInvocation`, unit-tested; a tuist failure exits with tuist's code).
The two skip flags make the rendered picture the **product** graph only: an edge that exists only
because a test bundle links a module its product does not never shows there. The PNG is generated and
gitignored.

`armador diagrams [Module]` and `armador diagrams --list` find every `.mmd` under
`Projects/<Module>/Sources/` (sorted by path) and run
`mmdr -i <source> -o <catalog>.docc/Resources/<name>.png -e png` for each, into the catalog that sits
in the same `Sources/`; a source with no catalog there, or one mmdr fails on, is a warning and the run
still exits 0. mmdr missing from `PATH` exits 1 before anything renders. `--list` prints
`  <Module>: <n> diagram(s)` raw. The arguments are read by hand: `--list` anywhere lists, else the
first argument not starting with `-` names the module. Discovery and the argv are ArmadorCore
`DiagramSources`, unit-tested.

## Release & TestFlight

The release flow is local-first ([ADR-0002](../decisions/0002-testflight-delivery-architecture.md))
and **tag-first**: `armador tag` names the version and tags `HEAD`; the owner pushes the tag;
`armador release-all` then builds exactly that pushed tag and does everything else. `armador release` runs
the three in one command, for the owner only. The mise tasks are shared support files (§ *The support files*):

```bash
mise run release [--micro N --build N] [--platforms <platforms>] [--no-upload] [--skip-validate] [--skip-upload-check]   # the owner's one command
mise run release-tag [--micro N --build N]                  # tag HEAD v<marketing>_<build>, record the version, stop
mise run release-all [tag] [--platforms <platforms>] [--no-upload] [--skip-validate] [--skip-upload-check]
mise run release-all --trial [--platforms <platforms>] [--skip-validate]   # HEAD, no tag, nothing published or uploaded
mise run archive <platform> [--build N --marketing V]       # archive one platform (type-agnostic .xcarchive)
mise run export <platform> <type>                           # app-store|ad-hoc|development|developer-id
mise run validate <platform>                                # altool --validate-app on the app-store artifact
mise run publish-release [tag] [--draft]                    # armador retain: the GitHub Release, before the upload
mise run testflight <platform>                              # armador upload: altool --upload-package
mise run upload-all [--platforms …] [--skip-upload-check]   # every requested platform's upload
mise run status [platform] [--build N --limit K]            # App Store Connect processing state
```

- **`armador release`** tags `HEAD` or reuses the release tag there, pushes that tag alone and runs
  `release-all` on it. It refuses an agent session (`CLAUDECODE` set) before anything is written, and is the
  only app command that pushes ([`testflight-delivery.md`](testflight-delivery.md) § The pipeline).
- **`armador tag`** refuses uncommitted changes to tracked files (the tag must be what gets built) and
  an existing tag. It computes the CalVer marketing version and a UTC date-time build number
  (`armador version` prints them without tagging), tags `HEAD` `v<marketing>_<build>` with an annotated
  tag, records the version under `build/`, and prints the `git push origin <tag>` to run next. It never
  pushes: **the tag is pushed by the owner, never by an agent**.
- **`armador release-all [tag]`** takes the release tag that points at `HEAD` unless one is given, else
  the recorded version's ([`testflight-delivery.md`](testflight-delivery.md) § The pipeline); with none,
  it says to start with `mise run release-tag`. `ReleaseGate` stops it unless `HEAD` is the tag's
  commit, nothing tracked is uncommitted and GitHub has the same tag (asked through `gh`). Per platform
  it archives with the tag's version (`--xcodebuild` forwarded, § *On `armador archive` and*
  *`armador release-all`*), exports the App Store artifact and validates it (`--skip-validate` skips
  that, for an app whose App Store Connect record does not exist yet). Then `retain` creates the GitHub
  Release, **before** the upload, so the bytes are kept even if the upload fails, and `upload-all`
  uploads. `--no-upload` stops after the Release and prints the `upload-all` to run later. `--trial` runs
  the per-platform steps alone, on `HEAD` and in `build/trial/`
  ([`testflight-delivery.md`](testflight-delivery.md) § The trial).
- **One build per release.** Each exported artifact records its build beside it (`<artifact>.build`,
  `StagedArtifact`). A run for one platform keeps another platform's artifact of the same build and
  clears anything staged under another build, `retain` leaves out an artifact of another build, and
  `testflight` and `upload-all` refuse artifacts of different builds and, for one platform too, a build that
  no release tag names or that was archived from another commit than its tag's (`StagedRelease`;
  [`testflight-delivery.md`](testflight-delivery.md) § Staged artifacts and their builds).
- **`armador retain [tag]`** publishes the GitHub Release with the artifacts, dSYMs and a manifest (a
  draft only with `--draft`); it refuses a typed tag that is not the recorded build's and a build the uploads
  would refuse, creates no tag, checks that the tag is on GitHub and is the local tag, and keeps a record's
  creation time when the same build is retained again.
- **Two steps only some apps have** are mise tasks of fixed names, run when the app defines them (the
  task list in `build/armador.json`, `ReleaseHook`); absent, they do not run, and a line says so.
  `release-archive-audit` runs after each archive in `release-all`, with the platform appended, before
  the next archive can replace what it reads; a lone `archive` does not run it and ends with a line saying so.
  `release-upload-check` runs once before any upload (`UploadCheck`); `--skip-upload-check` skips it.
  Both get the `ARMADOR_` variables that describe what they check (`ReleaseHookEnvironment`;
  [`testflight-delivery.md`](testflight-delivery.md) § App hooks).
- Each task is a thin shim over `armador`; the release logic lives in Swift, not shell
  ([ADR-0003](../decisions/0003-mise-swift-tooling-migration.md)).
- Gather the facts and generate the workspace first: `mise run generate`, which runs
  `tuist generate --no-open` itself.
- **Credentials:** a JSON file holding the key id and issuer id beside its `.p8` key in
  `~/.appstoreconnect/private_keys/`; `ASC_KEY_ID`/`ASC_ISSUER_ID` override it on CI. A macOS App Store
  `.pkg` needs a *Mac Installer Distribution* signing identity, and the tag check and the GitHub Release
  need `gh`, logged in. Full flow and auth: [`testflight-delivery.md`](testflight-delivery.md)
  § Authentication.
- Platform is an argument everywhere. iOS is universal (iPhone+iPad); macOS exports a `.pkg`; visionOS
  is the native slice; tvOS exports an `.ipa`, and one app has released for tvOS with the one command,
  by its release records and its session's report; armador's own session saw none of those runs.
  `status` reads App Store Connect through Bagbutik.
- A platform outside the scheme's platforms (the default scheme's, the scheme's the command is given, or
  for `snapshot-record` the `<name>-Tests` scheme's) is refused in the command's `validate()`, before it
  generates, builds, touches a simulator or the network, with the same usage error (exit 64) as
  `release-all --platforms`: every command that takes one platform, `status` only when given one, the
  default platform of `sim-logs` and `snapshot-record` included. `test-parts` is refused for an app
  without iOS, its only platform; `showcase` refuses one named canvas on such a platform, and `all`
  leaves that platform's canvases out, naming them in one line. A scheme the facts do not know stops
  the command with its own message.

## Configuration

What armador relies on in an app's configuration, and how armador itself is built.

- **Swift warnings are compiler errors** in the app: `SWIFT_TREAT_WARNINGS_AS_ERRORS = YES` in the
  project-level base settings, so the zero-warnings policy is enforced by the compiler in Xcode, in
  every local lane and on CI, independent of any log parser. Third-party packages are generated into
  their own projects and never see it. xcsift's `-W` over `armador build`'s log stays as a second net
  and is the only one for non-compiler warnings: on both routes xcsift reads the raw log, so a
  script-phase warning and an asset-catalog (actool) warning fail the build (§ *The xcodebuild route*;
  gotchas § *An asset-catalog (actool) warning does not fail a build whose output is*
  *xcbeautify-formatted*); a linker warning is not measured through this path.
  **The compiler does not promote every warning.** `-warnings-as-errors` and `-swift-version 6` reach
  every target's `swiftc` lines, test bundles included, yet a main-actor isolation violation against an
  **Objective-C SDK declaration** (`UIDevice.current`, `XCUIElement.identifier`,
  `NSApplication.shared`) stays a warning: Swift imports every Objective-C declaration as though it
  were `@preconcurrency` (SE-0337), which downgrades the Swift 6 error to a warning, and
  `-warnings-as-errors` does not promote a downgraded diagnostic. It carries no diagnostic group, so
  SE-0443's `-Werror <group>` cannot reach it either. The same violation against a Swift `@MainActor`
  type is an error. So for this class the log is the only net, and it is read on these paths:
  `armador build`'s `-W` (the app's targets), `armador test --build-for-testing`'s `-W -E` (every test
  target of the scheme, `TestInvocation.xcsiftArguments`; on CI, the build-for-testing step of every
  job that runs tests), and armador's own `mise run linux` build. It is **not** read by a test run that
  builds as it tests (every local lane does), nor in Xcode, where it shows as a yellow warning and the
  run goes on (gotchas § *A main-actor warning on an Objective-C SDK declaration survives*
  *`SWIFT_TREAT_WARNINGS_AS_ERRORS`*). So such a warning fails at CI's build step, not locally; type the
  lane's `--build-for-testing` to see it fail before pushing (§ Build once, test elsewhere).
  **Nor is a warning replayed**: xcodebuild and SwiftPM print a file's diagnostics only when they
  compile it, so an incremental re-run over an unchanged file is green. **So every CI step that gates**
  **on warnings compiles from clean:** `armador build --clean` and `armador test --clean` first run
  `xcodebuild clean -workspace … -scheme <name>-Workspace -destination <the build's destination>` as a
  process of its own (`XcodebuildClean`, banner `▶ clean:`, then `✓ clean: done in <n> s`).
  `<name>-Workspace` is Tuist's workspace scheme, whose build action holds every target, the test
  bundles included; the build's own test scheme cannot be cleaned: `<name>-Tests` holds its targets in
  its test action only, and xcodebuild refuses a clean of it alone or ahead of `build-for-testing` in
  the same line ("Supported platforms for the buildables in the current scheme is empty", exit 70).
  `--clean` is refused with `--without-building`, and the lane tasks forward it beside the build-once
  flags. The clean removes the app's own targets' products only: the externals stay the binary cache's
  prebuilt XCFrameworks, so no third-party source compiles. Locally nothing cleans unless typed, so the
  lanes stay incremental. The clean costs a cold compile of the app's own targets on every such step;
  without it, a re-run over an unchanged file with a main-actor warning is green with 0 files compiled,
  and with it the same command is red every time.
  **armador's own package** sets `treatAllWarnings(as: .error)` on every target (SE-0480, tools version
  6.2), not `unsafeFlags`, so the package stays consumable, and SwiftPM strips it from a remote
  dependency and silences that dependency's warnings instead. `mise run linux` reads its build's stdout
  and stderr with `xcsift -W -E`, uncoloured (`--no-color-diagnostics`: SwiftPM colours a diagnostic
  even into a pipe, and xcsift does not read a `warning:` behind an escape code). **Third-party code is**
  **out of scope by design:** an app's externals are prebuilt by the binary cache, and SwiftPM suppresses
  a remote package's warnings.
  **Tuist's manifests are covered by `armador manifest-check`, not by Tuist:** `tuist generate` compiles
  them with every warning suppressed and exits 0, so `armador manifest-check` (§ Style, docs,
  housekeeping, *The manifest check*) type-checks `Project.swift`, `Tuist.swift`, `Workspace.swift`
  when present, `Tuist/Package.swift` and `Tuist/ProjectDescriptionHelpers` with `-warnings-as-errors`
  and reads any output with `xcsift -W -E`. It runs locally and in a style step, never in Xcode or
  `tuist generate`. **Cost, accepted:** in Xcode a warning blocks a Run during development, and a new
  SDK's deprecations fail the build until they are fixed.
- **The untracked, per-machine `.env.local`** holds the values that may never be a literal in a
  tracked file, and `mise.toml`'s `[env] _.file` loads it into every `mise run` task and every
  `mise exec` command, which re-read it on each call, and into an activated shell through mise's hook,
  which holds the values the hook **last** exported, so a shell already running when the file changed
  (an agent tool's session shell included) keeps the old ones until the hook runs again; a bare `tuist`
  there can run with no handle and silently use only the local cache, so after an edit call it as
  `mise exec -- tuist …` or re-run the hook (gotchas § *A running shell keeps the `.env.local` values*
  *mise's hook last exported*). It may hold `DEVELOPMENT_TEAM`, an override of the team in the
  developer's armador file, which armador hands to the manifests as `TUIST_DEVELOPMENT_TEAM` either way
  ([`testflight-delivery.md`](testflight-delivery.md) § Signing team), `TUIST_FULL_HANDLE=<account>/<project>`
  (written by the developer: the Tuist server project handle; with it, and the machine logged in to
  the server, `tuist` uses the remote binary cache), and `DEVELOPER_DIR` (generated by
  `armador xcode-pin` at `mise install`, which rewrites only that line, so the hand-written ones
  survive). Each may be absent: a checkout without the handle generates locally, with no server
  features. **A handle WITHOUT a server login fails, it does not degrade:** with `TUIST_FULL_HANDLE`
  set and the machine's Tuist login lapsed, `tuist generate --no-open` stops with *"Token for Tuist was*
  *not found. Run 'tuist auth login' to authenticate yourself."* (observed). Fix it with
  `tuist auth login` (interactive; the developer runs it), or remove the handle line from `.env.local`
  (gotchas § *A Tuist handle with no login makes `tuist generate` FAIL*). CI has no `.env.local`; it
  exports `TUIST_FULL_HANDLE` and `TUIST_TOKEN` from the service's variables and secrets
  (`TUIST_TOKEN` is the name Tuist reads on CI), and `mise.toml` `[env]` defines neither, so `mise run`
  tasks see them unshadowed.
- **Creating the CI Tuist token.** `TUIST_TOKEN` is an **account** token, made by someone logged in to
  the Tuist server with rights on the account (project tokens are deprecated in favour of account
  tokens):

  ```bash
  tuist account tokens create <account> --name <name> \
      --scopes project:cache:read --scopes project:cache:write \
      --scopes project:runs:write --scopes project:tests:write --scopes project:builds:write \
      --projects <project> [--expires <n>d|<n>m|<n>y]
  ```

  The token is printed **once**; store it as a CI secret, never in the repository. A token with the two
  cache scopes only makes every Tuist step log `Failed to upload run metadata: forbidden(…)`. Uploading
  runs needs `project:runs:write` as well, plus `project:tests:write` for test insights and
  `project:builds:write` for the build record Tuist uploads beside them (without it each via-tuist step
  logs `Failed to upload build: <account> is not authorized to create build` and stays green). A CI
  whose test steps run `--xcodebuild via-tuist` (§ *The xcodebuild route*) needs all five scopes.
  `tuist account tokens list <account>` shows the existing tokens and
  `tuist account tokens revoke <account> <name>` retires one: create the replacement and update the
  secrets before revoking the old token.
- Deployment targets, Xcode version, and tool pins: `mise.toml`, `Tuist.swift`, `Project.swift`; read
  them rather than a copied list. CI Xcode pinning: [`testing-strategy.md`](testing-strategy.md) § Pin
  CI Xcode.

## Related

- [`testing-strategy.md`](testing-strategy.md): what to test, run profile, worker caps, CI lanes
- [`testflight-delivery.md`](testflight-delivery.md): release flow and App Store Connect authentication
- [`docc-documentation.md`](docc-documentation.md): documentation commands and the catalog standard
- [`../reference/commands.md`](../reference/commands.md): option tables and sample output
- [`../reference/gotchas.md`](../reference/gotchas.md): Tuist quirks, simulator/host resets, visionOS
- [`../ways-of-working.md`](../ways-of-working.md): how armador itself is worked on
