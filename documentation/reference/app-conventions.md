# What an app looks like to armador — the conventions

armador reads an app's tree and manifests as files, not through Tuist, so its test commands work only on
an app that has the shape below. The rule for a difference: where an app differs from a convention out of
habit, the app changes; armador changes only where the difference is a real property of the app.

Each convention names the command that depends on it and, where one exists, what moves it. The app's
names, platforms and folders are not variables: `mise run generate` (`armador generate`) gathers them
from the Tuist manifests and the `.xcscheme` files Tuist generates into `build/armador.json`, and every
command that needs them reads that file. The default scheme is the workspace's name, else the project's;
its platforms are the app's platforms. The Tuist folder is the repository root when it holds
`Workspace.swift` or `Project.swift`, else the one subfolder that does; the `Tuist/` folder serving it
is found as Tuist finds it, the first one from the Tuist folder up to the repository root. The variables
that remain (defaults, where each is read) are listed once, in
[`environment.md`](environment.md). The closing section, *Fixed today*, collects what nothing moves.

armador itself reaches the app through its `mise.toml`: `"github:kikeenrique/armador" = "2026.12.102"` in
`[tools]` (the version without the `v`), then `mise install`. The `postinstall` hook runs
`armador xcode-pin && armador support-write`. `xcode-pin` is optional there: it rewrites only its own
`DEVELOPER_DIR` line in the untracked `.env.local`, and an app that treats that file as hand-written runs
`armador xcode-pin` by hand instead;
[the README](../../README.md#support-files-the-way-of-working-and-the-shared-tasks) has the full lines.
The tools armador runs by name, xcsift and manzanero, are pins of the app's `mise.toml` too, never a
Homebrew install. What an app changes when it moves its pin is in the sections
[Upgrading from 0.1.0](#upgrading-from-010), [Upgrading from 0.1.1](#upgrading-from-011),
[Upgrading from 0.1.2](#upgrading-from-012), [Upgrading from 0.1.3](#upgrading-from-013),
[Upgrading from 0.1.4](#upgrading-from-014), [Upgrading from 0.1.5](#upgrading-from-015),
[Upgrading from 0.1.6](#upgrading-from-016), [Upgrading from 0.1.7](#upgrading-from-017),
[Upgrading from 0.1.8](#upgrading-from-018), [Upgrading from 0.1.9](#upgrading-from-019) and
[Upgrading from 2026.12.100](#upgrading-from-202612100).

## Upgrading from 0.1.0

Moving the pin from `0.1.0` to `0.1.1` takes these steps, in the commit that bumps the pin:

- **`mise install`, then `mise run generate` once.** The `postinstall` hook rewrites `.armador/wow.md`
  and the shared tasks. A `build/armador.json` gathered by another armador version is refused by every
  command that reads it (`✗ build/armador.json was gathered by armador <old>; this is armador <new>.`),
  with the remedy `mise run generate`. From then on a change to `mise.toml` or a
  task file prints one note and the facts are used as gathered; only a change to a Tuist manifest
  stops a command.
- **The first `mise run code-style-fix` rewrites every Swift file's header once.** The header gains
  the app's name beside the module and a licence line read from the licence file (§ 1, *The header*
  *and the licence file*); the year is kept. Until then `code-style-headers --check` lists every file. Commit
  the rewrite on its own.
- **The UI-test task calls `armador sim-reset <platform>`** where it called `armador sim-erase`, then
  `sim-prep` as before. The light reset (the default on iOS) leaves the device booted; visionOS still
  gets the full reset. `sim-erase` stays as the owner's repair command.
- **A parts file's `erase: true` now resets the app in place** on the booted device (uninstall, privacy
  grants, keychain). A run that truly needs a factory-clean device writes `erase: "device"` (§ 4.5).
- **The `release-archive-audit` task can read the archive it audits** from `ARMADOR_ARCHIVE_PATH`, with
  `ARMADOR_PLATFORM`, `ARMADOR_SCHEME`, `ARMADOR_MARKETING_VERSION` and `ARMADOR_BUILD_NUMBER`
  ([`environment.md`](environment.md)); a task that guessed its archive drops the guess. A lone
  `armador archive` runs no audit, and now ends by saying how to run it.
- **The app's own xcsift pin goes to `1.7.6`** in its `mise.toml`, the version armador is tested with.
- **A release checks its Xcode.** With `XCODE_VERSION` set, `archive`, `export` and `release-all` stop
  when the Xcode under `DEVELOPER_DIR` is another version, so the pin and `.env.local` agree first.

## 1. The folder layout

```text
<repository root>/
├── mise.toml
├── Project.swift                      ← or inside the one Tuist subfolder
├── Tuist/ProjectDescriptionHelpers/   ← the helpers test-matrix reads (§ 2)
├── Logic.xctestplan                   ← the plans, at the root (§ 4)
├── Snapshot.xctestplan
├── Accessibility.xctestplan
├── UITests.xctestplan
├── Contract.xctestplan                ← optional
├── Showcase.xctestplan                ← optional
├── OnRequest.xctestplan               ← optional
├── TestParts.json                     ← optional (§ 4.5)
├── mise/tasks/                        ← one file per task (§ 5)
├── documentation/reference/
│   ├── commands.md                    ← the commands page (§ 5)
│   └── test-matrix.md                 ← the page test-matrix writes into (§ 5)
├── build/armador.json                 ← the gathered facts (mise run generate)
└── Projects/                          ← the modules folder
    └── Feature/                       ← one folder per module
        ├── Sources/
        │   └── Feature.docc/          ← the module's DocC catalog
        ├── Tests/                     ← unit tests        → FeatureTests
        ├── SnapshotTests/             ← snapshot tests    → FeatureSnapshotTests
        │   └── __Snapshots__/…/*.png  ← reference images
        ├── AccessibilityTests/        ← accessibility     → FeatureAccessibilityTests
        │   └── __Snapshots__/…/*.png
        └── UITests/                   ← UI tests          → FeatureUITests
```

- **The modules folder.** Every module is a folder directly under it: the common parent of the
  module folders the manifests name (for example `Sources/Modules`, or `Apps` when the manifests sit
  there too), `Projects/` when none is found. A module folder is the one holding a target's `Sources/`
  or test folder (`Apps/App/UITests/iOS` names `Apps/App`); a source folder whose module would sit at
  the repository root, such as a Swift package's `Package/Sources/<target>` that a command-line target
  compiles, names none and does not move the folder.
  `check-test-plans`, `test-matrix` (its `--projects` option too), the DocC commands,
  `code-style-headers` and `measures` all read it.
- **A module is a folder that holds `Sources/`.** `check-test-plans` derives targets only from such
  folders, and `test-matrix` measures tests only in them; a folder without `Sources/` (a `tools/` folder
  with tests, for example) is not a module to either. `test-matrix` fails, naming the folder and
  `build/armador.json`, when the modules folder is missing.
- **The four test folders** sit beside `Sources/`, with these exact names. Each is one *kind* of test,
  and each kind runs in one plan:

  | Folder | Kind | Target name | Plan |
  |---|---|---|---|
  | `Tests/` | unit (logic) tests, offline, in parallel | `<Module>Tests` | `Logic` |
  | `SnapshotTests/` | views compared with committed images | `<Module>SnapshotTests` | `Snapshot` |
  | `AccessibilityTests/` | accessibility checks | `<Module>AccessibilityTests` | `Accessibility` |
  | `UITests/` | UI tests that drive the app (Swift Testing, or XCTest) | `<Module>UITests` | `UITests` |

  A module may have any subset of them. `test-matrix` reads every `.swift` file under them;
  `check-test-plans` expects one target per folder present.
- **Reference images** are `.png` files under `<Module>/SnapshotTests/__Snapshots__/` and
  `<Module>/AccessibilityTests/__Snapshots__/` (the folder directly under the kind folder). `test-matrix`
  files each snapshot reference by the last slug of its name: `-ios`, `-macos`, `-visionos` (component
  canvases), `-visionOS` or `-visionOS-main` (visionOS window), `-tvos` (tvOS: § 3.2), none (iOS device
  canvas); the slug may also follow a `.`. The case counts. macOS, visionOS and tvOS have a column and a
  count only in an app that tests on them. A name that ends in a platform the page has no column for, or in
  a platform's name in another case or with one letter wrong, is counted as an iOS device canvas, and a
  line under the table names that slug, its module and how many there are. Every accessibility reference
  counts as iOS.
- **The snapshot library armador recommends is the fork `kikeenrique/swift-snapshot-testing`** of Point-Free's
  `swift-snapshot-testing`. It adds what an app on more than iOS needs and upstream lacks: the visionOS
  platform in the package's manifest, without which the library does not build for visionOS, and a strategy
  that draws a SwiftUI view into an image on the Mac
  ([ADR-0001](../decisions/0001-multiplatform-snapshot-testing.md)). It is a recommendation: armador checks
  no library, and `--record-snapshots` sets the record mode of the fork and of upstream alike.
- **The DocC catalog** of a module is a `<Module>.docc` folder at most three levels below the modules
  folder, normally `<Module>/Sources/<Module>.docc`. The DocC commands document exactly the modules that
  have one; the catalog's name is the module's name, and so is the scheme that doc-builds it, except the
  app's own module (the app target the default scheme builds, default `Application`), whose scheme is
  the default scheme. In a Swift package the place is the target's own folder
  (`Sources/<Target>/<Target>.docc`), `docs --check` alone runs, building for the Mac, and a full check
  names the library and executable targets that have no catalog without failing on them
  ([`docc-documentation.md`](../specs/docc-documentation.md) § A Swift package). A Swift package nested
  at the app repository's first level keeps the same place, inside its own folder; `docs --check`
  builds that package once for the Mac with `swift package dump-symbol-graph` and converts each of its
  modules that has a catalog with `docc convert`, from the module's own symbol graphs, after the app's
  own modules, and names none that has no catalog
  ([`docc-documentation.md`](../specs/docc-documentation.md) § A Swift package nested in an app).
- **Special folder names.** `<modules folder>/tools/` counts as tooling (`measures`) and takes the header
  module `Tools` (`code-style-headers`); a module's `Testing/`, `Example/` and `AccessibilityHost/`
  folders count as test code in `measures`. A header's module is the first folder under the modules
  folder; a file under `Sources/<Target>/` or `Tests/<Target>/` of a Swift package nested at the
  repository's first level is `<Target>`; files under `scripts/` are `Scripts`; the Tuist manifests
  where the gathered facts place them (everything under the `Tuist/` folder, and `Workspace.swift`,
  `Project.swift`, `Tuist.swift` and `Package.swift` in the Tuist folder, each project's folder and
  beside `Tuist/`) are `Manifests` and count as tooling in `measures`; the rest takes the default
  scheme's name.
- **The header and the licence file.** Every Swift file's header names the app and the module
  (`<App> · <Module>`, or `<App>` alone when the module is the app's name), the copyright year and
  owner, and a licence line that follows the licence file at the repository root (`LICENSE`,
  `LICENCE`, `COPYING`, with or without `.md` or `.txt`, any case): an SPDX identifier for a
  recognised licence, a pointer to the file otherwise, `All rights reserved.` with none.
  `copyright_notice` replaces that line. The rules are in `../specs/build-and-commands.md` § Style,
  docs, housekeeping. The first `code-style-fix` after upgrading armador rewrites every file's header
  once. `armador code-style-fix` always writes the headers, before it runs the formatter: it has no
  option that skips the step (read in `CodeStyleFixCommand`), and it stops with exit 1, before any file
  is read or written, when no copyright owner resolves. What an app can set today is the owner
  (`COPYRIGHT_OWNER`, `copyright_owner` in the developer's armador file, or the project's
  `organizationName`) and the notice (`COPYRIGHT_NOTICE` or `copyright_notice`), which replaces the
  licence line verbatim. An app whose owner and notice are not decided calls the formatter directly
  until they are, and then runs no `armador code-style-fix`.
- **The lint settings.** The app's root `.swiftlint.yml` is its own, and starts with
  `parent_config: .armador/swiftlint.yml`: that generated file holds the whole shared rule set, which is
  the opt-in rules and the thresholds, on top of the rules SwiftLint enables by default, and the custom
  rules behind `.armador/wow.md` (`positive_platform_conditions`, `logger_message_prefix`,
  `no_machine_local_paths`, `no_work_ids_in_comments`). SwiftLint adds the app's own rules beside them:
  the app's `opt_in_rules` and `custom_rules` join the shared ones, so its file lists only what it adds.
  Its file may differ from the shared one in four ways, and `armador swiftlint-config-check` prints each
  one it finds:
  - **Where the code is.** `included:` and `excluded:` say which folders are read and which hold code
    nobody in the app wrote: generated files, vendored code, build output. Every Swift file git does not
    ignore in a target's source folder (from the gathered facts), or in `Sources` or `Tests` of a package
    nested at the first level, stays read. Generated code inside a source folder is therefore ignored by
    git, sits in a `Derived` folder, or moves out. An entry is a path inside the repository, with `*` or
    `**` at most.
  - **Custom rules of its own**, with any `included:`, `excluded:` and pattern.
  - **Stricter settings**: a tighter threshold than the shared one, a severity raised to `error`, or a
    further opt-in rule, configured as the app likes. The app's block replaces the shared one whole, so
    it repeats the shared options it keeps: a `line_length` with only a `warning` loses the shared
    `ignores_comments` and is refused, and so is a `type_body_length` that leaves out the `error` limit.
  - **A named file out of one rule**: single Swift files under the `excluded:` of `file_name` or
    `file_name_no_space`, the two rules that take such a list. The `excluded:` of `identifier_name` and
    the other name rules lists names, not files, and keeps the shared value.

  Everything else fails the check, one line per problem with the shared value: a missing
  `parent_config`; an `only_rules` list, which makes SwiftLint run the rules it names and no other; any
  rule the shared set runs under `disabled_rules`, SwiftLint's defaults among them; a shared custom rule
  redefined; a looser threshold; another value for any other option; a block that sets nothing stricter
  for a rule the shared file leaves to its default; and any other key (`baseline`, `child_config`). A
  single line is exempted in the code, with
  `// swiftlint:disable:next <rule>` and the reason. Over the manifests (the Tuist manifests and every
  `Package.swift`) `code-style-check` runs the custom rules alone, the shared ones and every one of the
  app's own: a rule that is not for manifests leaves them out with its own `excluded:`.
- **The style tasks.** `mise run code-style-check` and `mise run code-style-fix` are shared tasks, written
  by `support-write` and never edited; each is one call of the armador command of that name. The check
  reads the two tools' versions, then runs the generated-files check, `swiftlint-config-check`, the
  header check, `markdown-check` without the frozen archive, the warnings of `roadmap` when
  there is a board, `test-matrix --check` when there is a page, SwiftFormat and SwiftLint, all of them
  even after one fails
  ([`build-and-commands.md`](../specs/build-and-commands.md) § Style, docs, housekeeping). Both read the
  same paths, from the gathered facts: the modules folder, the Tuist manifests, `scripts`, `tools`, each
  package nested at the first level, and any other source folder of a target. An app declares no path:
  Swift code outside the targets goes under `tools/`. A check of the app's own (`commands-graph --check`,
  `manifest-check`, a workflow lint) goes in a task under another name.
- **The formatter settings.** The generated `.armador/swift-format` holds the shared SwiftFormat
  options. `armador code-style-fix` runs SwiftFormat with `--config .armador/swift-format`, or with
  `--config .armador/swift-format,.swift-format` when the app has a root `.swift-format` of its own,
  and `armador code-style-check` runs it with the same value and `--lint`. Both pass
  `--exclude 'Tuist/.build,**/Derived,tmp'`: the glob form skips the `Derived/` folder Tuist
  writes inside each project's folder, which a bare `Derived` matches only at the top. The app's
  file is for what the shared one does not decide: a formatting option the shared file does not set, a
  further rule under `--enable`, and an `--exclude` that leaves out none of the app's own code.
  SwiftFormat reads the files in order and the later one wins, so `armador swiftlint-config-check`,
  which reads this file too, fails on an option the shared file sets, with any value and in either
  spelling (`--maxwidth`, `--max-width`), on any `--disable`, on an `--enable` of a rule the shared file
  names, and on anything `swiftformat --options` does not list.
- **The lint and formatter pins.** The app pins SwiftFormat and SwiftLint in `[tools]` of its
  `mise.toml`, at exactly the versions the pinned armador names:
  `swiftformat = "0.64.8"` and `swiftlint = "0.65.1"`. No other version will do, a later patch release
  included, because two patch releases of SwiftFormat format the same file differently under the same
  settings. `mise run machine` asks the two tools on `PATH` for their versions and fails on another one
  (exit 5) with the line to write, `code-style-check` fails a part of its own, and `code-style-fix`
  changes no file under another SwiftFormat. The versions move only with armador: a bump there changes
  `StyleTool.version`, armador's own `mise.toml` and this paragraph together, which its tests hold to
  each other, and each app follows in the commit that bumps its armador pin.

## 2. The Tuist manifests

**The signing team comes from `TUIST_DEVELOPMENT_TEAM`.** The manifests read the team from
`TUIST_DEVELOPMENT_TEAM` (`Environment.developmentTeam`), which armador sets for every `tuist` it starts,
resolved from `DEVELOPMENT_TEAM` or the developer's armador file
([`environment.md`](environment.md) § The developer's armador file). The app does not derive it, in
`mise.toml` or anywhere else; a `tuist generate` run by hand outside armador gets no team.

**The app's Info.plist reads the two version settings**: `CFBundleShortVersionString` is
`$(MARKETING_VERSION)` and `CFBundleVersion` is `$(CURRENT_PROJECT_VERSION)`. A release computes both
values and stamps them as build settings; the values the manifests set serve development builds only.
Without the references the stamp silently does nothing, and no armador command notices
([`../specs/testflight-delivery.md`](../specs/testflight-delivery.md) § Versioning).

`test-matrix` does not evaluate the manifests: it reads the text of every Swift file under
`Tuist/ProjectDescriptionHelpers/` (subfolders included; `--manifests` names another folder) and looks for
fixed call shapes. A helper reshaped away from them fails the measurement; it is never guessed. That text
gives one destination list per kind; the platforms a test counts on are its own target's, from the gathered
facts, so two targets of one kind may build for different platforms (run `mise run generate` after changing
a target's destinations).

**One `target(name: <property>, …)` call per kind.** For each of the four kinds there must be a call
written `target(name: <property>,` — `name:` first, the property name, then a comma, with any spaces or
line breaks a formatter puts between them — where `<property>` is:

| Kind | Property |
|---|---|
| unit | `unitTestsTargetName` |
| snapshot | `snapshotTestsTargetName` |
| accessibility | `accessibilityTestsTargetName` |
| UI | `uiTestsTargetName` |

All four calls must exist, even in an app with no tests of a kind; the first file (by path) that contains
a call wins. A missing one fails with `no `target(name: <property>, …)` call declares the test targets`.
An app that does not declare all four kinds yet, as during a migration, sees `test-matrix` and
`test-matrix --check` fail with that line, and `check-test-plans` fail as long as a test folder its
modules hold has no plan (§ 4.1).

**What is read from each call:** its `destinations:` and `deploymentTargets:` arguments. When the call
does not pass one, the default in the helper's `func target(name: String …` declaration is read: its
parameter list is split at its top-level commas, as a call's arguments are, and the parameter
`destinations: Destinations = ` or `deploymentTargets: DeploymentTargets = ` gives its value, up to its
comma or the parenthesis that closes the list, however the lines are broken. A comma, parenthesis or
bracket inside a double-quoted string is not read as structure. A value that is a bare identifier is
followed (up to four hops) to a `var <name>: Destinations {` / `var <name>: DeploymentTargets {` whose
body, up to the line that starts with `}`, is the literal (`return` allowed).

- **Destinations** must end as an array literal of `.iPhone`, `.iPad`, `.mac`, `.appleVision`,
  `.appleWatch`, `.appleTv`; any other destination (or a preset such as `.iOS`) is an error.
- **Deployment targets** must be
  `.multiplatform(iOS: "…", macOS: "…", watchOS: "…", tvOS: "…", visionOS: "…")` (any subset of labels) or
  `.iOS("…")`, `.macOS("…")`, `.visionOS("…")`, `.watchOS("…")`, `.tvOS("…")`.
- **A kind that leaves out a platform says why.** A kind's destinations that do not cover every one of
  the app's platforms (the default scheme's, plus watchOS or tvOS when the tests scheme builds it) need a
  `// Platform scope (<R1|R2|R3|Variant>): <why>` comment directly above the line that declares the
  literal; a kind that covers all of them must not carry one, and a destination on a platform outside
  them is an error. The same rule applies to every `#if` in a test file that keeps a test off one of
  the app's platforms ([`../specs/testing-strategy.md`](../specs/testing-strategy.md) § *Platform scope*
  *comments*).

A helper that satisfies all of this (the versions are examples):

```swift
import ProjectDescription

public struct Module {
    public let name: String

    public var unitTestsTargetName: String { name + "Tests" }
    public var snapshotTestsTargetName: String { name + "SnapshotTests" }
    public var accessibilityTestsTargetName: String { name + "AccessibilityTests" }
    public var uiTestsTargetName: String { name + "UITests" }

    public var testTargets: [Target] {
        [
            target(name: unitTestsTargetName, product: .unitTests, folder: "Tests"),
            target(name: snapshotTestsTargetName, product: .unitTests, folder: "SnapshotTests"),
            target(name: accessibilityTestsTargetName, product: .unitTests, folder: "AccessibilityTests"),
            target(name: uiTestsTargetName,
                   product: .uiTests,
                   folder: "UITests",
                   destinations: uiTestDestinations),
        ]
    }

    // Platform scope (R2): XCUITest does not drive this app on the Mac or in visionOS.
    var uiTestDestinations: Destinations {
        [.iPhone, .iPad]
    }

    func target(name: String,
                product: Product,
                folder: String,
                destinations: Destinations = allDestinations,
                deploymentTargets: DeploymentTargets = minimumVersions
    ) -> Target {
        .target(name: name,
                destinations: destinations,
                product: product,
                bundleId: "com.example.\(name)",
                deploymentTargets: deploymentTargets,
                sources: ["Projects/\(self.name)/\(folder)/**"])
    }
}

var allDestinations: Destinations {
    [.iPhone, .iPad, .mac, .appleVision]
}

var minimumVersions: DeploymentTargets {
    .multiplatform(iOS: "18.0", macOS: "15.0", visionOS: "2.0")
}
```

**What `check-test-plans` reads in the manifests:** each project's `Project.swift` and `Tuist.swift`
where the gathered facts place them (at the repository root when everything sits there), and every
`.swift` file under the `ProjectDescriptionHelpers/` folder of the located `Tuist/` folder (subfolders
included). None of them
may contain `skippedTests` or the `-skip-testing:` flag in its code or string literals: a test is never
held back below armador. A `//` or `/* */` comment that names either is not read.

## 3. Target and scheme names

- **The suffix rule.** A test target is `<Module>` followed by its folder's name: `FeatureTests`,
  `FeatureSnapshotTests`, `FeatureAccessibilityTests`, `FeatureUITests`. armador reads a target's kind
  and module back from its name, trying the longer suffixes first.
- **The default scheme** `<app>` (the workspace's name, else the project's) names the generated files:
  `<app>.xcworkspace` (inside the Tuist folder), `<app>.xcodeproj`, and the schemes below.
- **Schemes are what Tuist generated.** armador reads every shared `.xcscheme` of the workspace and of
  each project after `tuist generate`; what a scheme builds, archives and tests is what its file says.
  With no scheme declared, Tuist groups test targets by name, not by dependency: the app target's own
  scheme may test nothing while `<X>Tests` and `<X>UITests` sit in a scheme named `<X>` that no target
  is named after.
- **`<app>-Tests`** is the one scheme that holds the test plans. `snapshot-record` and `showcase` run
  it with their plan; the app's lane tasks do the same.
- **`<app>-Workspace`**, the scheme Tuist generates for the workspace, is what `armador test` runs on
  every platform when no scheme is typed; `docs` doc-builds it. A typed scheme is checked against its
  own platforms, so an app whose whole workspace does not build for the Mac types the scheme that does.
- **The app's module** (the app target the default scheme builds, default `Application`): its UI-test
  target `<app module>UITests` holds the showcase flow, the test class `ShowcaseUITests`.

### 3.1 A watch app

watchOS is a test-and-build platform: `armador test watchos <scheme>`, `armador build watchos <scheme>`
and `sim-ensure`, `sim-reset`, `sim-erase` drive a watch simulator. It is never archived, exported,
uploaded or run on its own, since a watch app ships inside its iOS app: every other command refuses it
([the table](commands.md#the-platforms-each-command-takes)), and `release-all` leaves it out of its default.

- **The watch UI tests are a kind folder like any other.** They sit in the watch module's own
  `UITests` folder, one target per kind folder (`<WatchModule>UITests`, destination `.appleWatch`),
  on the tests scheme `<app>-Tests`, and listed in its `UITests` plan beside the iPhone app's UI-test
  target; the four plans stay disjoint. The run is `armador test watchos <app>-Tests -testPlan UITests`.
  The tests scheme's platforms then include watchOS, and so do the runtimes and simulator pins
  `machine` checks (the default scheme's platforms plus the tests scheme's) and the test matrix's
  columns. Releases follow the default scheme alone.
- **The app's `mise.toml` `[env]` declares** `SIM_DEVICE_WATCHOS` (this checkout's watch, named like the
  other checkout devices), `SIM_DEVICE_TYPE_WATCHOS` (its model) and `SIM_OS_VERSION_WATCHOS` (the
  watchOS runtime version, a pin of its own: `SIM_OS_VERSION` never stands in for it, and a watch run,
  a watch `sim-*` command and `machine` stop naming it when it is missing).
- **The app chooses the phone the watch pairs with.** With `SIM_DEVICE_WATCHOS_PHONE` set, the watch
  pairs with a phone of its own under that name, created like any checkout device from
  `SIM_DEVICE_TYPE_IOS` on `SIM_OS_VERSION`. Unset, it pairs with the checkout's iPhone,
  `SIM_DEVICE_IOS`. armador pairs the two once (`simctl pair`) and keeps the pair; a watch found paired
  with another phone stops the command before anything is created (the dedicated phone included), and
  armador never unpairs. The choice shows in the iOS UI
  run: on an iPhone that has a paired watch, xcodebuild also runs the plan's watch UI-test target, on
  that watch, and counts its tests in the iOS result; on an iPhone with no pair it says it cannot
  test that target there and runs the iPhone tests alone. A dedicated phone therefore keeps the iOS
  run to the iOS tests.
- **A watch run** boots the phone first, then the watch, leaves both running, and never uses parallel
  clones, as with `--no-parallel`. `sim-reset watchos` gives the watch the light reset by default,
  uninstalling the watch app the iOS app embeds, its extensions and its UI-test runner, and the phone
  the light reset too, uninstalling there the default scheme's iOS app, extensions and runner. The watch
  app is found because its bundle identifier starts with the iOS app's, as Apple requires;
  `sim-erase watchos` erases the watch only.
- **An app whose iPhone app embeds a watch app builds its simulator targets for `arm64` only**:
  `"EXCLUDED_ARCHS[sdk=*simulator*]": "x86_64"` in the base settings of its projects and of its
  package dependencies (`PackageSettings(baseSettings:)` in `Tuist/Package.swift`), so the libraries
  the watch app links carry it too. An iOS build builds the embedded watch app for every simulator
  architecture, while a watch run builds only the one it runs on and writes its link stubs for that
  one; an iOS build that then finds such a library up to date stops at link time on
  `missing required architecture x86_64`. With one architecture the two builds agree, and an iOS run
  builds half as much for the watch. Changing `Tuist/Package.swift` changes the `originHash` of
  `Tuist/Package.resolved`, which goes in the same commit.
- **The test matrix has a watchOS column when the app has a watch** (the default scheme or the tests
  scheme builds for watchOS), under the same rules as the other platforms: `.appleWatch` in a kind's
  destinations counts as watchOS, `.watchOS("…")` and a `watchOS:` label are read as deployment
  targets, and a kind or a `#if` that leaves the watch out says why. `os(watchOS)` and
  `canImport(WatchKit)` admit watchOS; `canImport(UIKit)` admits iOS, visionOS, watchOS and tvOS.
  `test-matrix` then requires `SIM_OS_VERSION_WATCHOS` and `SIM_DEVICE_TYPE_WATCHOS` in `mise.toml`.

### 3.2 A tvOS app

armador builds, tests, runs, pictures and releases a tvOS app, on a named tvOS simulator of the checkout, as
for visionOS; which command takes `tvos` is in [the table](commands.md#the-platforms-each-command-takes).
What the app provides for launching it, for its snapshots and for its release is below (*Running it*,
*Its snapshots*, *Releasing it*).

- **tvOS counts only when the app builds for it**: the default scheme or the tests scheme `<app>-Tests`
  has it among its platforms. An app without tvOS sets nothing, and `machine`, `test-matrix` and
  `check-test-plans` ask nothing new of it.
- **The app's `mise.toml` `[env]` declares** `SIM_DEVICE_TVOS` (this checkout's device, named like the
  other checkout devices), `SIM_DEVICE_TYPE_TVOS` (its model, as `simctl list devicetypes` names it) and
  `SIM_OS_VERSION_TVOS` (the tvOS runtime version, a pin of its own: `SIM_OS_VERSION` never stands in for
  it). There is no default for any of the three.
- **There is no scheme variable for tvOS.** The scheme is the typed one, else the default test scheme, and
  tvOS must be one of the platforms its gathered facts hold.
- **A tvOS run is serial, on the checkout's own device**, and never on parallel clones, as with
  `--no-parallel`.
- **`sim-reset tvos` gives the light reset by default**; `--full` erases the device instead.
- **The app's UI tests are written for focus and the remote.** On tvOS they move the focus and press
  buttons through `XCUIRemote`; `tap()` and the swipes do not exist there, so helpers written for touch do
  not carry over.
- **The test matrix has a tvOS column when the app tests on tvOS**, under the same rules as the other
  platforms: `.appleTv` in a kind's destinations counts as tvOS, `.tvOS("…")` and a `tvOS:` label are read
  as deployment targets, and a kind or a `#if` that leaves tvOS out says why. `os(tvOS)` admits tvOS, and
  so does `canImport(UIKit)`. `test-matrix` then requires `SIM_OS_VERSION_TVOS` and `SIM_DEVICE_TYPE_TVOS`
  in `mise.toml`.

One app has built for tvOS and passed a unit plan and a UI class there through armador, by its own
session's report; the UI run selected the `ScreenCapture` configuration (§ 4.3). The light reset is
untried on a tvOS simulator.

**Running it.** `armador run tvos` has launched one app on its Apple TV simulator and `armador shot tvos` has
pictured it, a system sheet over the app included. The app provides nothing more for it than the simulator
variables above. A tvOS app target may be the app's one multiplatform target or a
target of its own, under a name, a product name and a bundle id of its own: armador takes the app the scheme
builds for tvOS. A scheme that builds two apps for tvOS needs `--bundle-id`.

**Its snapshots.** `armador snapshot-record <Module> --tvos` records the module's missing tvOS references and
verifies them, and `armador test tvos <app>-Tests -testPlan Snapshot --record-snapshots=never` verifies the
whole plan. No tvOS snapshot has been recorded or checked through armador yet. What the app provides:

- **`.appleTv` in the snapshot kind's destinations**, with the tvOS deployment target. Until then the kind
  leaves tvOS out and says why, as any kind does.
- **TV layouts under `#if os(tvOS)`**, and a `Platform scope` comment above a guard that keeps a test off
  tvOS.
- **The `tvos` slug**, last in each tvOS reference's name: `<name>-tvos.png` or `<name>.tvos.png`, in
  lowercase, in the same `__Snapshots__/<Suite>/` folder as the other platforms'. The app's canvas helper
  writes it. `test-matrix` then counts the references in a tvOS column and in its line by platform; both
  appear only in an app that tests on tvOS.
- **`--tvos` in its own `test-snapshot` and `test-record` tasks**, if it has them.
- **A snapshot library that builds and renders for tvOS**: armador does not check it.

The Accessibility plan is no part of this: whether an accessibility snapshot library supports tvOS is not
known, so an app keeps the scope comment that leaves tvOS out of that kind.

**Releasing it.** One app has released for tvOS, for the App Store, by its release records and its session's
report. An app's first tvOS release still starts with
`mise run release-all --trial --platforms tvos --skip-validate`. What the app provides:

- **tvOS on the default scheme.** `release-all` and `upload-all` then release it by default, with no flag to
  opt in; `--platforms` narrows a run. An app with tvOS on its tests scheme only does not release it.
- **One bundle id for the scheme's app.** The facts hold one per scheme, and `status` finds the app in App
  Store Connect by the default scheme's, so a tvOS app target of its own carries the same bundle id.
- **Release tasks that accept `tvos`.** `release-archive-audit` gets it as its argument and in
  `ARMADOR_PLATFORM`; `release-upload-check` gets it in the variable when tvOS alone is uploaded.
- **tvOS in the app's App Store Connect record**, before the first validation.
- **The tvOS app icon and Top Shelf images**, and a Top Shelf extension if there is one: armador checks none
  of them.

## 4. The test plans

The plans are checked-in `.xctestplan` files beside the manifest that declares their scheme: with
everything at the root, beside `Project.swift` and the generated project, so one container spelling
resolves for both Tuist and Xcode
([`../specs/testing-strategy.md`](../specs/testing-strategy.md) § *The lanes are five test plans on ONE
scheme*). `check-test-plans` reads the plans by the names below, and `test-matrix` every plan, where the
generated scheme that names each one points; a plan no scheme names is looked for in the Tuist folder.
**There is no plan under another name**: `check-test-plans` fails on one, in either place, with a line that
names the file and the plans there are, since no rule would read its tuning or its capture configuration.

### 4.1 Which plans exist

| Plan | Lists | Required |
|---|---|---|
| `Logic` | every `<Module>Tests` | when any module has `Tests/` |
| `Snapshot` | every `<Module>SnapshotTests` | when any module has `SnapshotTests/` |
| `Accessibility` | every `<Module>AccessibilityTests` | when any module has `AccessibilityTests/` |
| `UITests` | every `<Module>UITests` | when any module has `UITests/` |
| `Contract` | targets whose live tests carry one tag | no; checked when present |
| `Showcase` | `<app module>UITests` alone | no; checked when present |
| `OnRequest` | `<Module>UITests` targets whose tests include some run only on request | no; checked when present |

### 4.2 What every plan must contain

- **Membership (the four structural plans):** every target the folders imply, in exactly one plan; no
  target listed twice; no target the folders do not produce; the four plans disjoint.
- **No disabled target:** no entry says `"enabled" : false`, which is what unticking a target in Xcode's plan
  editor writes; without the key a target is enabled. A test held back for a reason is skipped in its
  source, with the reason.
- **No test held back by name:** no `selectedTests` and no `skippedTests` in any entry.
- **File shape:** `version` 1; `defaultOptions.codeCoverage` `true`; every entry's `containerPath`,
  read from the plan's folder, a gathered project's `.xcodeproj` that holds the entry's target (with
  everything at the root, `container:<app>.xcodeproj`); and a non-empty `identifier`.

### 4.3 The tuning every plan carries

A run with `-testPlan` takes its tuning from the plan alone, so each of the seven plans must have, in
`defaultOptions`:

| Key | Value |
|---|---|
| `testTimeoutsEnabled` | `true` |
| `defaultTestExecutionTimeAllowance` | `120` |
| `maximumTestExecutionTimeAllowance` | `300` |
| `diagnosticCollectionPolicy` | `"Never"`, exactly |
| `testRepetitionMode` | absent, here and in every configuration |
| `testInteropMode` | `"complete"`; a configuration that sets it sets the same |

and on every entry `parallelizable`, stated: `true` in `Logic`, `false` in every other plan.

`testInteropMode` is Xcode's *Swift Testing and XCTest Interoperability Mode* setting. Absent, it is
`limited`: an assertion of the other framework that fails is only a warning and its test passes, so a
shared helper stops guarding unnoticed. `complete` makes that assertion fail the test; `strict` would
also stop the runner at any XCTest call in a Swift Testing test, a passing helper included, and `none`
turns the bridge off.

The `UITests` plan, and the `OnRequest` plan when there is one, carries two configurations, by these names,
which `armador test` selects one of by platform on every run of the plan:

| Configuration | `options` | Selected for |
|---|---|---|
| `ScreenCapture` | none of its own: XCTest's default capture, a video kept for a failed test | iOS, visionOS, watchOS, tvOS |
| `NoScreenCapture` | `"uiTestingScreenshotsLifetime" : "keepNever"` | macOS |

On macOS XCTest's automatic screen capture records the whole desktop of the Mac running the tests, not
the app, so no macOS run may keep it; the Showcase plan's `Window`, which the Mac's canvas selects, sets
the same `"uiTestingScreenshotsLifetime" : "keepNever"` (§ 4.4). `check-test-plans` fails a plan missing either of
the two configurations or the `keepNever` of `NoScreenCapture` or `Window`.

### 4.4 The Contract, Showcase and OnRequest plans

- **Contract:** at least one entry; every entry selects exactly one tag in `selectedTags`, the same tag
  everywhere, and carries no `skippedTags`; every target is one the folders produce. When it exists, every
  `Logic` entry skips that tag in `skippedTags` and carries no `selectedTags`. Tags are written with their
  leading dot (`".integrationContract"`). Every test target whose sources use the tag is listed: the
  Logic plan skips it everywhere, so a tagged suite in an unlisted target would run in no plan. A use is
  the tag with its dot, not followed by a letter, digit or `_`, on a line that does not start with a
  comment; the problem names the target and a file that uses it.
- **Showcase:** lists `<app module>UITests` alone; `defaultOptions.arguments` is exactly
  `-showcaseCaptures YES`, and no other plan passes it; its configurations are exactly `Portrait`,
  `Landscape` and `Window`: `Portrait` and `Landscape` pass `-showcaseCaptures YES` and
  `-showcaseOrientation portrait` / `landscape`, `Window` passes nothing and sets
  `"uiTestingScreenshotsLifetime" : "keepNever"` in its `options`. The `macos`, `tvos` and `visionos`
  canvases all select `Window`, so an app that adds the last two changes nothing in its plan. What its
  `ShowcaseUITests` flow needs there: its target builds for the platform; with no `-showcaseOrientation` it
  turns nothing, and the code that does sits under `#if os(iOS)`, since `XCUIDevice.orientation` exists on
  iOS and iPadOS only; on tvOS it moves by focus with `XCUIRemote` (§ 3.2); on visionOS it attaches the
  app's screenshot, `XCUIApplication.screenshot()`, and not the screen's, which is a single pixel there
  ([the gotchas](gotchas.md) § *Picture the visionOS sim with `simctl`*). No tvOS or visionOS canvas has run
  in an app yet.
- **OnRequest:** for UI tests that run only when someone asks for them. It lists at least one target, each
  once, and only targets a `UITests/` folder produces, which stay in the `UITests` plan too; its
  `defaultOptions` pass at least one launch argument the `UITests` plan does not pass, and a configuration
  with arguments of its own repeats it, since those replace the plan's. The app names the argument, and
  its on-request tests skip without it: so the `UITests` lane skips them, and a plan with no argument of
  its own would be that whole lane again. An argument the plan disables does not count. The plan gates
  nothing; it runs with `armador test <platform> <app>-Tests -testPlan OnRequest`, and it runs its
  targets' other tests as well unless they skip when the argument is there or the caller types an
  `-only-testing:`.

### 4.5 The parts file

`armador test-parts <group> --file <path>` runs the groups of a parts file, after checking that file, under
any name, by the rules `check-test-plans` applies; a broken file stops it with exit 1 before any simulator
starts. `check-test-plans` checks the one named `TestParts.json` at the repository root when it exists, so
a parts file under another name is checked only when `test-parts` runs it. Its shape:
`{ "scheme": …, "groups": [ { "name": …, "parts": [ { "name": …, "runs": [ { "label": …, "plan": …,
"device": …, "erase": …, "recordSnapshots": …, "onlyTesting": [ … ] } ] } ] } ] }`, where `device`
(default `iphone`), `erase` (default `false`), `recordSnapshots` and `onlyTesting` (default empty: the
whole plan) are optional. Each `onlyTesting` entry is an `-only-testing:` selector,
`<Target>[/<Class>[/<method>]]`: one to three non-empty `/`-separated components without whitespace, or
the file is broken. Every run is an iOS run. The rules are in
[`../specs/build-and-commands.md`](../specs/build-and-commands.md) § Tests.

### 4.6 Posing the iPhone Duo from the UI tests

armador never folds or turns a simulator. A `--device duo-cover` or `duo-inner` run (directly, through a
parts file, or from a Duo showcase canvas) sets `TEST_RUNNER_ARMADOR_DUO_DISPLAY` to `cover` or `inner`
for the test process, and clears it on every other run; inside the test process the variable reads as
`ARMADOR_DUO_DISPLAY`. The app's UI tests do the rest with Apple's XCUITest APIs:

- before each launch, when the variable names a display, set `XCUIDevice.shared.hinge` to that display's
  angle (closed for the cover, open for the inner display) and the device to `.portrait`; a test that
  wants landscape turns after launching;
- after the launch, wait until the app's window has that display's shape — in portrait the cover's window
  is taller than wide and the inner display's wider — and fail the test otherwise; read the window, not a
  screenshot, since a screenshot of the unlit display fails the test;
- a test that folds or turns puts the hinge and the orientation back in its teardown, since both persist
  into the next test and the next run;
- launch untouched when the variable is absent.

The showcase flow does the same: its Duo canvases reach it through `--device`, and it turns every iOS device
with `XCUIDevice.shared.orientation` after the launch.

A test the time allowance stops skips its teardown, so the next test or suite also resets, at its start,
what a test changes on the device ([the gotchas](gotchas.md) § *A test cut off by its time allowance
skips its teardown*). Typing, a rotation or a fold can leave XCTest waiting 60 s at a time for the app to
be idle, above all on the iPad ([the gotchas](gotchas.md) § *Typing on the iPad simulator can stall a
UI test 60 s at a time*).

### 4.7 Fresh data for each launch of the UI tests

A UI test that launches the app on a fresh copy of tracked data (a "profile") copies that data itself,
at each launch. No task copies fixtures, and no variable is exported around `armador test`.

- The tracked folder sits with the UI tests that use it (the shared rules: what a test reads lives with
  the test), and the test finds it from its own source location (`#filePath`), never from a path a task
  hands over.
- Before each launch, the test copies the folder into a new folder under its own test process's
  temporary folder (`FileManager.default.temporaryDirectory`), so every launch, and every parallel clone,
  gets a copy no other launch touches, and the tracked folder is never changed.
- The test passes the copy's path to the app at launch (for example in `launchEnvironment`), and the app
  opens that path instead of its usual data.
- This works on the iOS and watch simulators and inside the macOS test runner's sandbox, which can
  read the repository but cannot write into it: the copy goes to the runner's own temporary folder,
  not to the checkout.
- On macOS the host app must be signed with the team's development certificate: an ad hoc signed host
  is denied reading the copy in the runner's container, so a CI run with no team cannot use this route
  ([the gotchas](gotchas.md) § *An ad hoc signed macOS UI-test host cannot read fixtures*).

## Upgrading from 0.1.1

Moving the pin from `0.1.1` to `0.1.2` takes these steps, in the commit that bumps the pin:

- **manzanero is pinned in the app's `mise.toml`**, at `0.5.0` or later:
  `"github:kikeenrique/manzanero" = "0.5.0"` in `[tools]`, beside armador and xcsift. `armador crashes`
  runs it and stops on an older or missing one; inside `mise run` the pinned copy is the one found,
  whatever Homebrew installed. An app that already pins an older manzanero for `axquery` moves that pin.
- **Two shared tasks arrive with `mise install`**: `crashes` (the app's crashes, read by manzanero) and
  `result-uploads` (which result bundles a failed CI job uploads). The workflow steps that call
  `result-uploads` are the app's own to add
  ([testing strategy](../specs/testing-strategy.md#result-bundle-uploads)).
- **The iPhone Duo's inner showcase pictures are taken again once**: a capture is now divided to the
  nearest point, so those pictures gain the point they were short of.

## Upgrading from 0.1.2

Moving the pin from `0.1.2` to `0.1.3` takes these steps, in the commit that bumps the pin:

- **The `UITests` plan gets its two configurations** (§ 4.3): the existing one renamed `ScreenCapture`,
  its options left as they are, and a second, `NoScreenCapture`, with
  `"uiTestingScreenshotsLifetime" : "keepNever"` in its `options`. The Showcase plan's `Window`
  configuration gains the same option (§ 4.4). Without them `check-test-plans` fails, and
  `armador test` stops a run of the plan before it creates or boots a device.
- **Every plan sets `"testInteropMode" : "complete"`** in its `defaultOptions` (§ 4.3), in Xcode the
  plan's *Swift Testing and XCTest Interoperability Mode*. Without it `check-test-plans` fails, and an
  XCTest assertion inside a Swift Testing test only warns.
- **A macOS UI run goes through a plan.** `armador test macos` refuses a run that names a UI-test target
  outside the `UITests` and `Showcase` plans, and a typed `-only-test-configuration` or
  `-skip-test-configuration` on the `UITests` plan; a task or a habit that used either form moves to
  `-testPlan UITests`, narrowed with `-only-testing:` if needed.
- **The test-matrix page is regenerated** (`armador test-matrix`, or the app's task for it). Its banner
  now names `armador test-matrix`, the note under *What runs where* no longer cites a section the page
  lacks, and *Tests that don't run on every platform* lists each test once, with the platforms its
  target builds for narrowed by its own guard; the UI kind is named `UI`, true of XCTest and Swift
  Testing UI tests alike. Until then `test-matrix --check` fails on those sections.
- **An app with a watch app declares the watch's variables** in its `mise.toml` `[env]`:
  `SIM_DEVICE_WATCHOS`, `SIM_DEVICE_TYPE_WATCHOS`, `SIM_OS_VERSION_WATCHOS` and, for a companion phone
  of its own, `SIM_DEVICE_WATCHOS_PHONE` (§ 3.1). Its watch UI-test target joins the `UITests` plan, and
  a task that ran the watch tests with the tools directly becomes `armador test watchos`.
- **An app whose iPhone app embeds a watch app builds its simulator targets for `arm64` only**
  (§ 3.1), in its projects and its package dependencies, with `Tuist/Package.resolved` in the same
  commit.
- **The shared rules that arrive in `.armador/wow.md` change how the app commits and files its docs.**
  A commit header is `type(scope): subject`, the scope a task's id or an area the app's `AGENTS.md`
  lists; work is tracked as tasks with ids; the docs root is `documentation/`, with a how-to page and
  raw evidence under `reference/`, and one board and one log per feature under `roadmap/`. The change
  applies forward from the pin bump: earlier commits and archived boards stay as they are.
- **UI tests are written with Swift Testing** wherever every Xcode they must run on, the pinned one
  and the CI's, supports it; a suite moves with its helpers. Swift Testing UI tests need Xcode 27.3
  ([the gotchas](gotchas.md) § *UI tests written with Swift Testing run from Xcode 27.3*). A UI test
  that launches the app on tracked data copies that data itself (§ 4.7). A Swift Testing UI test can
  start inside the previous test's teardown and lose every wait about 30 s in; a suite waits for that
  teardown before each test ([the gotchas](gotchas.md) § *A Swift Testing UI test can start inside*
  *the previous test's teardown*).

## Upgrading from 0.1.3

Moving the pin from `0.1.3` to `0.1.4` takes these steps, in the commit that bumps the pin:

- **The board's shape and the id rules are now in `.armador/wow.md`** § Docs: the `<KIND>-NNNN` id and
  its one sequence, a task's `<ID>.n`, the branch names, a board's frontmatter, and an open item's
  line with its state in backticks. `armador roadmap` checks the states: it exits 1 on an open item
  with no state or an unknown one, so a board that went without them gets them in the same commit.
- **Every public symbol carries `///` and every module keeps a DocC catalog** (`.armador/wow.md`
  § Code), and `armador docs --check` passes before a rename or a documentation change is finished. The
  check doc-builds, for the iOS Simulator and with warnings as errors, only the modules that have a
  catalog; it does not check `///`, it passes an app with no catalog, and no command checks that
  `DOCC_SKIP_TARGETS` names only third-party targets. The app adds a catalog per module, the missing
  `///` comments, and writes a link to another module's or a non-public symbol as a code literal.
- **The document rules are in § Docs**, and no command checks them: a decision record is earned and
  has the sections Status, Date, Context, Decision, Alternatives, Consequences and References;
  evidence sits in a folder beside the document that cites it, named `<ID>-<topic>`, so evidence a
  spec cites moves out of `reference/` and beside the spec; plain names, not codenames; a hard-won fact
  goes on `reference/gotchas.md`. `armador markdown-check` fails only a relative link or picture path
  to a file git does not track. An existing decision record is immutable and keeps its form.
- **The test and command rules are in § Commands and § Tests.** `armador machine` (exit 5) and
  `mise run generate` stop when the installed Tuist is older than armador's lowest; `check-test-plans`
  fails on a plan that sets a repetition mode, and, when a `Contract` plan exists, on a Contract entry
  that does not select its one tag or a Logic entry that does not skip it; whether a live-service test
  carries the tag is left to review. `armador test` refuses a forwarded flag that repeats or retries
  tests (`-retry-tests-on-failure`, `-run-tests-until-failure`, `-test-iterations`,
  `-test-repetition-relaunch-enabled`) with exit 64, before anything is built or booted. No command
  checks that every device boots headless; `armador test` prints a `flaky` line for a test that passed
  only on a retry, without changing the exit status.
- **Five code rules join § Code and § Tests**, and no armador command checks them: a `switch` over a
  set the app owns has no `default:`; a log message that floods on every tick moves to `.debug` only
  when the owner asks; an id that names no person is logged with `privacy: .public`; a test finds the
  files it reads from `#filePath`; a control shown on several hosts carries one accessibility
  identifier; a comment carries no informal id. The app removes each `default:` over its own enums,
  listing the cases, moves a test's bundle or working-directory reads to `#filePath`, and drops board
  labels and checklist codes from its comments; the shared lint rule `no_work_ids_in_comments` (next
  step) fails on those labels and on a date.
- **The shared lint rules arrive in `.armador/swiftlint.yml`** (§ 1, *The lint settings*). The app adds
  `parent_config: .armador/swiftlint.yml` at the top of its root `.swiftlint.yml`, removes its own copies
  of the four shared rules from `custom_rules`, and fixes or exempts, line by line, what they now find.
- **The app's own `code-style-check` names the four shared rules, each with `--only-rule`.** This step
  is easy to miss, and an app with no lint file before it must do it too. The task's custom-rules pass
  over the Tuist manifests selects rules by id, and `--only-rule custom_rules` selects nothing, silently,
  so a shared rule the task does not name does not run on the manifests. `armador swiftlint-config-check`
  fails until the task holds one `--only-rule <id>` line for each of the four
  (`positive_platform_conditions`, `logger_message_prefix`, `no_machine_local_paths`,
  `no_work_ids_in_comments`).
- **The shared formatter settings arrive in `.armador/swift-format`**
  (§ 1, *The formatter settings*). An app whose root `.swift-format` holds the same options deletes
  it; one that keeps options of its own keeps only those. The `swiftformat --lint` step of its
  `code-style-check` passes `--config .armador/swift-format`, followed by `,.swift-format` when the
  app keeps that file. An app that had no formatter settings now gets the shared ones: its first
  `code-style-fix` reformats its sources, in a commit of its own. The formatter also renames tests: its
  `swiftTestingTestCaseNames` rule drops the `test` prefix from a Swift Testing test function. A
  snapshot test's reference image is named after its function, so the image is renamed with the
  function, or recorded again under the new name (`.armador/wow.md` § Tests, on recording). The second
  app's session reports that its verifying run failed until it renamed the reference images; armador
  has not seen it.
- **`BUILD_ENV` is gone.** armador no longer adds its pairs to a `tuist` or `xcodebuild` launch, and
  `armador machine` no longer checks it, so a value left in `mise.toml` `[env]` is ignored without a
  word. An app that set it stops relying on it and removes it: a manifest that read one of its pairs
  no longer gets that variable from armador.

## Upgrading from 0.1.4

Moving the pin from `0.1.4` to `0.1.5` takes these steps, in the commit that bumps the pin:

- **Swift 6 is the minimum for every target** (`.armador/wow.md` § Code), of an app, a package or a
  tool: a package manifest declares a Swift 6 tools version (`// swift-tools-version: 6.0` or later),
  and no target sets an earlier language mode. A Tuist target still in Swift 5 mode moves to Swift 6
  with complete strict concurrency. No armador command checks it.
- **SwiftLint and SwiftFormat are pinned in the app's `mise.toml`** at armador's versions or later
  (§ 1, *The lint and formatter pins*). armador's pins are a floor and do not follow each release of
  those tools. No armador command checks the pins.
- **The log prefix may carry `privacy: .public` on either half** (`.armador/wow.md` § Code), which
  keeps it readable in a log read off a device. Nothing to do unless the app wants it.
- **The formatter skips Tuist's generated sources at any depth** (§ 1, *The formatter settings*). The
  app's `code-style-check` passes `**/Derived` in its `--exclude` list where it passed `Derived`.
- **`check-test-plans` fails on a contract-tagged target outside the Contract plan** (§ 4.4): a
  test target whose sources use the plan's tag. The app adds the target to the Contract plan, or moves the tagged suite.
- **An app's own task that still calls `xcodebuild` can move to `armador build`** when it checks a
  device slice or builds a variant ([`commands.md`](commands.md) § Build): `--generic-device` with
  `--allow-provisioning-updates` checks the iOS or watchOS device slice, and `--configuration <name>`,
  build settings after `--` and `--print-products-dir` build a variant into Xcode's own products
  folder for that configuration and print the folder, so the task can run what it built.
- **`no_work_ids_in_comments` accepts standard names with a number** (`AES-256`, `UTC-03`, `CRC-32`).
  A line exempted from the rule only for one of them can lose its exemption.
- **The header step reaches a Swift package nested at the repository's first level**
  (§ 1, *Special folder names*), and a file under its `Sources/<Target>/` or `Tests/<Target>/` names
  `<Target>` as its module. An app with such a package runs `mise run code-style-fix` once in the bump commit, which
  rewrites those files' headers and formats the package; until then the header check lists them. A
  default path the app does not have, such as `scripts`, no longer stops the step.

## Upgrading from 0.1.5

Moving the pin from `0.1.5` to `0.1.6` takes these steps, in the commit that bumps the pin:

- **`docs --check` judges the catalogs of a Swift package nested at the repository's first level**
  ([`../specs/docc-documentation.md`](../specs/docc-documentation.md) § A Swift package nested in an
  app): the package is built once for the Mac with `swift package dump-symbol-graph`, and each of its
  modules with a catalog is converted with `docc convert` from its own symbol graphs, with warnings as
  errors, after the app's own modules. A dependency's documentation is not judged, and the package needs
  no DocC plugin. An app whose own task judged that package's documentation can
  drop the task once `mise run docs --check` passes.
- **The logging rules change** (`.armador/wow.md` § Code), and they replace what the two sections above
  say about logs. No committed log carries `privacy: .public`; `privacy: .private` marks a personal or
  secret value the system would print in clear; a log added to trace one bug is removed when the bug is
  fixed. The app removes its `privacy: .public` marks, the prefix's among them, at its own pace: the
  lint rule on the prefix accepts both forms, and no armador command checks the rest.

## Upgrading from 0.1.6

Moving the pin from `0.1.6` to `0.1.7` takes these steps, in the commit that bumps the pin:

- **The log prefix lint rule judges a logger whose name ends in `Logger`** (`logger_message_prefix`,
  `.armador/wow.md` § Code): a call such as `probeLogger.info(…)` or `self.networkLogger.error(…)` is
  judged as `logger.info(…)` is, so such a log without the `\(#fileID)/\(#function)` prefix becomes a
  lint error. The app adds the prefix to each one the rule now finds.
- **The iPad's showcase pictures are taken again once**: the status bar now shows a fixed day, Tuesday
  9 January 2007, beside the 09:41 it already showed, so the committed pictures stop carrying the day
  they were taken. Each simulator canvas's README names that day at its next run.
- **`mise run generate` runs once after `mise install`**, and the refreshed `mise/tasks/generate` goes in
  the same commit. A plain run launches the same Tuist commands as before. New: it first stops when a
  package checkout links to nothing, naming the step to take by hand
  ([the gotchas](gotchas.md) § *An emptied user cache leaves `Tuist/.build/checkouts` pointing at*
  *nothing*).
- **CI calls the task, not Tuist.** An app whose CI calls `tuist install`, `tuist cache` or
  `tuist generate` moves those lines to `mise run generate --install`, `--warm` and `--generate`. When the
  warm and the generate are separate steps, both name the same `--cache-profile <name>`: only in one run
  does the generate take the warm's. No armador command checks the CI files.
- **A plain run does not warm the binary cache.** An app whose own `generate` task did, or whose pages say
  so, names `mise run generate --install --warm --generate` for the full repair. A warm needs
  `DEVELOPER_DIR`, which `armador xcode-pin` writes.

## Upgrading from 0.1.7

Moving the pin from `0.1.7` to `0.1.8` takes these steps, in the commit that bumps the pin:

- **`.armador/swiftlint.yml` carries the whole lint rule set** (§ 1, *The lint settings*): the opt-in rules
  and the thresholds too, where it held four custom rules. The app deletes from its root `.swiftlint.yml`
  what now repeats the shared file, its own `opt_in_rules` entries and thresholds of the same value, and
  keeps what it adds.
- **An `only_rules` list is deleted.** SwiftLint runs the rules such a list names and no other, so an app
  that named the four shared rules there was linted for those alone. `armador swiftlint-config-check` now
  fails on any `only_rules` list, and on a shared opt-in rule under `disabled_rules`, with one line per
  problem that names the fix.
- **The full set's findings are fixed, or exempted line by line** with
  `// swiftlint:disable:next <rule>` and the reason. An app that linted for less meets them all at once, in
  the commit that bumps the pin.
- **The `--only-rule` pass over the Tuist manifests does not change**: it still names the four shared
  custom rules beside the app's own.

## Upgrading from 0.1.8

Moving the pin from `0.1.8` to `0.1.9` takes these steps, in the commit that bumps the pin:

The app must:

- **Run `mise install`, then `mise run generate` once.** A facts file another armador version wrote is
  refused, and the refreshed `.armador/` files and `mise/tasks/release-all` go in the same commit.
- **Delete the one-line `identifier_name` exemptions on `x` and `y`.** The shared lint file allows
  the two coordinate names (§ 1, *The lint settings*), so SwiftLint reports a
  `// swiftlint:disable:next identifier_name` left above one of them as `superfluous_disable_command`,
  which fails a `--strict` lint. Any other one-letter name is still a finding.
- **With tvOS, declare its simulator** in the `mise.toml` `[env]`: `SIM_DEVICE_TVOS`,
  `SIM_DEVICE_TYPE_TVOS` and `SIM_OS_VERSION_TVOS` (§ 3.2). `machine` and `test-matrix` then require
  them, and `test-matrix` gains a tvOS column, so the page is regenerated. An app without tvOS does
  nothing.

The app may:

- **Drop an `-only-testing:<target>` that only keeps other platforms' runners off the device.**
  `armador test --without-building` selects the plan's targets for its platform itself, and stops with
  exit 64 when the plan has none
  ([`build-and-commands.md`](../specs/build-and-commands.md) § Build once, test elsewhere); a typed one
  still stands.
- **Try a release first** with `mise run release-all --trial`, which builds and validates every platform
  and tags, publishes and uploads nothing
  ([`testflight-delivery.md`](../specs/testflight-delivery.md) § The trial).
- **Ask `armador test-preflight` whether the Mac is ready** before a macOS UI run is planned or
  delegated, as `.armador/wow.md` § Tests now asks.

These need no step:

- **The full `armador docs` build** asks for the scheme name the app has and creates the folder of its
  merged archive ([`docc-documentation.md`](../specs/docc-documentation.md) § Tasks). An app that
  created the folder by hand need not.
- **`release-all` with no tag typed** releases the release tag at `HEAD`, whatever a lone `archive`
  recorded; with several there it asks for one to be typed
  ([`testflight-delivery.md`](../specs/testflight-delivery.md) § The pipeline).
- **The release tasks print more**: whether each of the app's own tasks ran, and the version `archive`
  stamps ([`testflight-delivery.md`](../specs/testflight-delivery.md)).
- **`test-parts` and `showcase`**: a GitHub workflow command a run prints under `test-parts` keeps the
  start of its line, and a showcase canvas whose flow did not run leaves its folder unchanged
  ([`build-and-commands.md`](../specs/build-and-commands.md) § Tests; § Run, screenshot, inspect).
- **The run summary's note on a build for testing** says that it fails on a warning, no longer on any.

## Upgrading from 0.1.9

Moving the pin from `0.1.9` to `2026.12.100` takes these steps, in the commit that bumps the pin:

The app must:

- **Pin SwiftFormat and SwiftLint at exactly the versions armador names**, no longer at those or later
  ones: the two lines of § 1, *The lint and formatter pins*, in its `mise.toml`. One that has them already
  changes nothing. Under another version `mise run machine` stops every test run and release, and
  `code-style-fix` refuses to run. A CI job that installs only some of the tools and runs
  `mise run machine` installs these two as well.
- **Run `mise install`, then `mise run generate` once.** A facts file another armador version wrote is
  refused, and the refreshed `.armador/` files and shared tasks go in the same commit.
- **Move what its own style scripts did beyond the shared ones.** `mise/tasks/code-style-check` and
  `mise/tasks/code-style-fix` become shared tasks (§ 1, *The style tasks*): `mise install` replaces the
  app's two files with one call each, without a question; the diff shows what they held. A step
  armador's check does not run (`commands-graph --check`, `manifest-check`, a workflow lint) moves to a
  task of the app's own under another name, which its CI calls beside the shared one. The lists of paths
  and of `--only-rule` go. Both tasks read the gathered facts, so `mise run generate` comes before them in
  a fresh checkout and in a CI job.
- **Fit its `.swiftlint.yml` and `.swift-format` to the four allowed differences** (§ 1,
  *The lint settings* and *The formatter settings*). `armador swiftlint-config-check`, a part of the style
  check, prints the allowed differences and names each refused one with the shared value. The app deletes
  what it refuses: a shared or default rule under `disabled_rules`, a rule's option of its own, a
  formatter option the shared file sets, any formatter `--disable`. It tightens a looser threshold or
  deletes it, and repeats the shared options in a block it keeps. It narrows an `excluded:` entry, or
  widens an `included:` list, that leaves out its own code.
- **Rename a test plan under a name of its own**, or `check-test-plans` fails. The names are in § 4.1. A
  plan of UI tests run only on request becomes `OnRequest` (§ 4.4), in its file name, in the manifest that
  lists it and in the tasks that pass `-testPlan`; it then needs the tuning and the two capture
  configurations of § 4.3. `mise run generate` and `armador test-matrix` follow, since the page now
  mentions that plan in a note instead of the UI row.
- **Enable or remove each target a plan disables**, or `check-test-plans` fails (§ 4.2). For each entry with
  `"enabled" : false` the app enables the target, or removes the entry if the target is gone; a test held
  back for a reason is skipped in its source, with the reason.
- **Regenerate its test-matrix page** with `armador test-matrix`, unless it tests on macOS and visionOS and
  not on tvOS. The reference table gains a tvOS column in an app that tests on tvOS, and loses the macOS and
  visionOS columns in an app that does not test on them; until then `test-matrix --check` and the style check
  fail. In any app, a new line under that table names each reference slug it does not know: the app renames
  those references, with what writes their names, or leaves them and commits the line.
- **With tvOS on its default scheme, choose whether it is released.** `release-all` and `upload-all` without
  `--platforms` now include `tvos`, which `0.1.9` left out. To go on without it, the app names the others:
  `mise run release-all --platforms ios,macos,visionos`, and the same list for `upload-all`. To release it,
  § 3.2, *Releasing it*, says what the app provides and which trial comes first.
- **Send every build through a release tag.** `testflight` and `upload-all` refuse a staged build that no
  release tag names, for one platform too. `testflight` no longer takes `--artifact`, so a task that passes
  it drops it. `publish-release` refuses such a build as well, no longer creates a missing tag, and refuses
  a typed tag that is not the last archive's. What goes to TestFlight starts with `release-tag` and is
  built by `release-all`
  ([`testflight-delivery.md`](../specs/testflight-delivery.md) § Staged artifacts and their builds).
- **Pass `--bundle-id` for a scheme that builds several apps for one simulator platform**, in the tasks that
  call `armador run` or `armador shot` with it, where `0.1.9` launched the first in silence. A scheme with
  one app for each platform does nothing.
- **Run `mise run code-style-check`** last. It now also fails on a stale test-matrix page, a board warning
  and a hand-edited generated file, which the app's own task may not have looked at.

The app may:

- **Launch and picture its tvOS app** with `armador run tvos` and `armador shot tvos` (§ 3.2,
  *Running it*).
- **Record tvOS snapshots** with `armador snapshot-record <Module> --tvos` (§ 3.2, *Its snapshots*).
- **Photograph its tvOS and visionOS apps** with `armador showcase tvos` and `armador showcase visionos`
  (§ 4.4, *Showcase*). `showcase all` now runs these canvases too when the default scheme builds for their
  platforms: an app whose flow is not ready there names its canvases one by one instead.
- **Drop a board item kept open only to pass `armador roadmap`.** A board with nothing open now prints a
  note that names the rotation, and the exit status is 0
  ([`build-and-commands.md`](../specs/build-and-commands.md) § Style, docs, housekeeping).

These need no step:

- **The release flow by tag** changes nothing, a later `upload-all` or `testflight <platform>` after
  `--no-upload` included; `archive`, `export` and `validate` still take a build made by hand.
- **`code-style-fix` formats `tools`** and a target's source folder outside the modules folder too, so its
  first run may change files there.
- **A run without building** leaves out a target its plan disables and says so
  ([`build-and-commands.md`](../specs/build-and-commands.md) § Build once, test elsewhere).
- **The docs build** ends by naming `armador docs-serve`, a command every app has.
- **`armador roadmap` without a roadmap folder** fails and names the folder, where it printed an empty
  report. The style check still leaves its roadmap part out there.
- **`armador roadmap rotate --directory`** takes an absolute folder too, and exits 1, where it exited 2, on a
  folder that does not exist. The heading of `armador roadmap` names the folder it reads.

## Upgrading from 2026.12.100

Moving the pin from `2026.12.100` to `2026.12.101` takes these steps, in the commit that bumps the pin:

- **Run `mise install`, then `mise run generate` once.** A facts file another armador version wrote is
  refused, and the refreshed `.armador/` files and shared tasks go in the same commit.
- **A shared task arrives with `mise install`: `mise/tasks/release`**, the whole release in one command. The
  owner runs it from a terminal; an agent session is refused
  ([`testflight-delivery.md`](../specs/testflight-delivery.md) § The pipeline). `release-tag` and
  `release-all` stay as single steps. An app with a task of its own named `release` renames it first, since
  `mise install` replaces that file without a question and fails on a folder of that name. An app that keeps
  the commands graph lists the task on its commands page and draws the graph again.
- **The app's own xcsift pin goes to `1.7.7`** in its `mise.toml`, the version armador is tested with. By
  its release notes it counts the XCTest tests that failed where `1.7.6` counted their failures, so a UI
  test that records several failures is one failed test.

## Upgrading from 2026.12.101

Moving the pin from `2026.12.101` to `2026.12.102` takes these steps, in the commit that bumps the pin:

- **Run `mise install`, then `mise run generate` once.** A facts file another armador version wrote is
  refused, and the refreshed `.armador/` files go in the same commit.
- **An app with test targets of one kind on different platforms runs `armador test-matrix`.** A test now
  counts only on the platforms its own target builds for, and the table of targets by kind gives a row to
  each group of targets that build alike, so `test-matrix --check` refuses the page until it is written
  again, and a sentence written by hand about a count being too high comes out.
- **A new script is written in Swift where Swift can do the job**, by the way of working that arrives with
  `mise install`. Nothing checks it, and no existing script has to change in the commit that bumps the pin.
- **Nothing to do, and worth knowing:** a macOS snapshot run on a Mac whose main display has a scale of 1
  prints a `⚠︎ preflight:` warning and goes on; a failed tag push of `mise run release` names the push by
  hand as a way on, and says when the run had no terminal for ssh to ask on; the options that name a file
  or a folder of the repository take an absolute path too.
- **An app with Game Center resources can run `armador game-center`.** It compares the app's `.gamekit`
  bundle with App Store Connect and writes nothing; `--offline` checks the file alone, and `--apply`,
  which only the owner runs, writes what differs ([`commands.md`](commands.md)).
- **An app that keeps the commands graph draws it again.** It lists `armador game-center` on its commands
  page first, whether or not it has Game Center resources: until then `commands-graph --check` fails,
  with the new command drawn under Other.

## Upgrading from 2026.12.102

Moving the pin from `2026.12.102` to the next release takes these steps, in the commit that bumps the pin:

- **Run `mise install`, then `mise run generate` once.** A facts file another armador version wrote is
  refused, and the refreshed `.armador/` files go in the same commit.
- **Rewrite each open `owner` and `blocked` item of the boards in its form**, which `.armador/wow.md` § Docs
  gives: an `owner` item is a decision or an action owed, and a `blocked` item has its `Waits on` and
  `Done when` lines. In a `blocked` item the facts stay in the prose; only what it waits on and what closes it
  move to the lines. Until then `armador roadmap` exits 1 and `code-style-check` fails on its
  roadmap part; each warning names the item and the line to write. `armador roadmap --open` then prints
  those lines, each cut at 130 columns.
- **Nothing to do, and worth knowing:** `armador game-center` takes a `.gamekit` bundle that holds activities.
  It checks them, compares them and their links to leaderboards, and `--apply`, which only the owner runs,
  writes what differs ([`commands.md`](commands.md)).
- **`armador sim-logs` reads the checkout's simulator for the platform**, as `run`, `shot` and `crashes` do,
  so a task or a habit that passed `--udid` only because several simulators were booted can drop it. An app
  run on another simulator, from Xcode for example, now needs `--udid`: with the checkout's own not booted
  the command stops and names it, where it used to read the single booted one.

## 5. Files outside the manifests

- **`mise.toml` at the repository root, read as text.** `test-matrix` reads `SIM_OS_VERSION`,
  `SIM_DEVICE_TYPE_IOS` and `SIM_DEVICE_TYPE_VISIONOS` from the file, never from the environment, so a
  one-off override cannot reach the generated page. Each must sit on a line that starts with the key and
  a space, with a value `"…"` or a template holding `default(value='…')`. Only the pins of the app's
  platforms (the default scheme's) are required: `SIM_DEVICE_TYPE_IOS` with iOS, `SIM_DEVICE_TYPE_VISIONOS`
  with visionOS, `SIM_OS_VERSION` with either; an app that tests on watchOS or tvOS needs that platform's
  own pair too (§ 3.1, § 3.2). Every other `[env]` key is read from the environment mise
  exports ([`environment.md`](environment.md)).
- **`documentation/reference/test-matrix.md`** (`--document`) must exist and hold the five headings whose
  sections `test-matrix` writes: `### Test targets by kind`, `### Tests per module`,
  `### What runs where`, `### Tests that don't run on every platform`,
  `### Reference images by platform`. The rest of the page is the app's. Without the page the command
  stops with exit 1 and a message that lists those headings; it never creates the page.
- **`documentation/reference/commands.md`** (`--document`) is the commands page `commands-graph` draws one
  diagram per `##` section of; each section lists its tasks on lines starting `mise run <task>`. The
  diagrams go to `documentation/reference/commands-graph/` (`--output`, a folder below the page's).
- **The shared tasks are generated into `mise/tasks/`**, so their names are taken: `machine`, `generate`,
  `code-style-check`, `code-style-fix`, `release`, `release-tag`, `release-all`, `archive`, `export`,
  `validate`, `publish-release`, `testflight`, `upload-all`, `status`, `crashes` and `result-uploads`. `release`
  is the owner's one-command release.
- **`mise/tasks/`** (`--tasks`) holds one file per task; `commands-graph` reads tasks only from there, not
  from a `[tasks]` table in `mise.toml`. A task that runs `mise run <task>` or depends on one needs that
  task's file there.
- **`Sources/` at the repository root** is, to `commands-graph`, armador's own sources (`--sources`):
  when the folder exists the command reads it as armador's code.

## 6. Who depends on what

| Convention | Commands | Moved by |
|---|---|---|
| Modules folder | `check-test-plans`, `test-matrix`, `docs`, `measures`, headers | the manifests' source folders |
| Test folder names, suffix rule | `check-test-plans`, `test-matrix`, `snapshot-record` | — |
| Helper call shapes and properties | `test-matrix` | — (`--manifests` moves the folder) |
| Platform scope comments | `test-matrix` | the app's platforms (the baseline) |
| Plan names, place and contents | `check-test-plans`, `test-matrix`, `snapshot-record`, `showcase` | — |
| `TestParts.json` | `check-test-plans` | — (`test-parts --file` names any file, and checks it) |
| Workspace and project names | every build and test command | the manifests' names, the Tuist folder |
| Default test scheme | `test` | — (a typed scheme) |
| Showcase target | `check-test-plans`, `showcase` | the default scheme's app target |
| DocC catalog place and scheme | `docs`, `docs --check` | the modules folder, the app target, a nested package's targets |
| Simulator pins in `mise.toml` | `test-matrix` | the app's platforms (which pins are required) |
| Commands page, `mise/tasks/` | `commands-graph` | — (`--document`, `--tasks`) |

## Fixed today — nothing moves these

- The four test folder names (`Tests`, `SnapshotTests`, `AccessibilityTests`, `UITests`), the target
  suffix rule, and `Sources/` as what makes a folder a module.
- The four helper properties, the `target(name: <property>,` call shape, the `func target(name: String`
  defaults and the `var <name>: Destinations {` / `DeploymentTargets {` bodies; the call for every kind
  must exist.
- The destinations `.iPhone`, `.iPad`, `.mac`, `.appleVision`, `.appleWatch`, `.appleTv`, and the
  platforms armador knows (iOS, macOS, visionOS, watchOS, tvOS); which of them a kind must cover or
  explain is the app's platforms (the default scheme's, plus watchOS or tvOS when the tests scheme builds
  it, § 3.1, § 3.2).
- `ProjectDescriptionHelpers/` as the helpers' folder inside the `Tuist/` folder.
- The plan names, the container spelling, the tuning values and the `parallelizable` split; the
  `<app>-Tests` and `<app>-Workspace` scheme names. A plan's place follows the scheme that names it
  (§ 4).
- The Showcase test class `ShowcaseUITests`, its launch arguments and its three configurations.
- `TestParts.json` as the name `check-test-plans` checks.
- `mise.toml` at the root and the names of the `SIM_*` keys `test-matrix` reads from it (which of them
  are required follows the app's platforms, as above).
- The five headings of the test-matrix page; `__Snapshots__` as the reference-image folder.
