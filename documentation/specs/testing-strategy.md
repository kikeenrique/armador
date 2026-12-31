# Testing strategy — spec

> **Spec — current behavior.** The testing strategy armador implements and every app that adopts it
> follows: the lanes as test plans on one scheme, where their tuning lives, the per-worktree simulator,
> recording as a mode, retries and flaky tests, the result bundle and summaries, CI's time bounds, the
> pull-request comment and the Xcode pin. An app's own suites, modules, fixtures and measurements are
> described in that app's docs. The mechanics of each command — options, banner, exit codes, the run
> summary, the session report, the simulator boot — are [`build-and-commands.md`](build-and-commands.md).

Names below follow the facts `mise run generate` gathers from the app's Tuist manifests into
`build/armador.json`: `<app>` is the default scheme (the workspace's name, else the project's), the test
plans hang off the `<app>-Tests` scheme, and `<app>-Workspace` is the scheme that holds every target.

## The lanes

A **lane** is one kind of test run — unit, snapshot, accessibility, UI, and the scheduled live tests —
and each is an Xcode test plan. The rule that every platform runs the same suites, and the rule that a
new test target joins its plan in the same change, are the shared way of working (`Support/wow.md`,
§ Tests and § Commands).

### The lanes are five test plans on ONE scheme

**A lane is an Xcode test plan, not a scheme name.** One scheme, `<app>-Tests`, carries five
checked-in plans in the Tuist folder (the repository root, or the folder one level down that holds the
manifests), beside `Project.swift` and the generated `<app>.xcodeproj` (see the `containerPath` behaviour
below); every task and every CI step picks its lane with
`xcodebuild -testPlan <Name>`. Xcode's own primitives carry the test strategy; Tuist and armador are
enablers, not the place the strategy lives
([ADR-0004](../decisions/0004-xcode-primitives-carry-the-test-strategy.md)).

| Plan | What runs | Where |
|---|---|---|
| **Logic** | every logic `<Module>Tests` target, skipping `.integrationContract` | every push |
| **Snapshot** | the `<Module>SnapshotTests` targets, by target *name* | every pull request |
| **Accessibility** | the hosted `<Module>AccessibilityTests` targets | every pull request |
| **UITests** | the `<Module>UITests` UI-test bundles (Swift Testing or XCTest) | every pull request |
| **Contract** | `selectedTags: [".integrationContract"]` and nothing else | scheduled, **never a gate** |

Each gating lane runs on every platform whose destinations its targets declare; a target-level platform
scope says why it leaves one out (§ *Platform scope comments*).

A sixth plan, **Showcase**, is no lane: it lists the app's UI-test target, passes the launch argument the
showcase flow needs, and is run by `armador showcase` only; it **never gates** (§ *UI-test lane*).

A seventh, **OnRequest**, is no lane either: it holds the UI tests an app runs only when someone asks for
them, and it **never gates**. It has the Showcase plan's shape: it lists UI-test targets the `UITests` plan
lists too, and passes a launch argument of the app's own that those tests skip without. It carries the
`UITests` plan's tuning and its two capture configurations, and `armador test` treats a run of it as a UI
run (§ *UI-test lane*). Both plans are optional; what each must hold is in
[`../reference/app-conventions.md`](../reference/app-conventions.md) § 4.4. No other plan exists:
`check-test-plans` fails on a plan under any other name.

`Logic` is listed first and is therefore the plan a bare `-scheme <app>-Tests` runs.
`<app>-Workspace` still runs everything in one action — a developer convenience, never a gate,
since it puts several app-hosted bundles in one run.

**How a task picks a lane.** Each lane task calls
`armador test <platform> <app>-Tests -testPlan <Plan>`, with `-testPlan` placed **before** any
selector the caller forwards, so `-only-testing:` / `-skip-testing:` keep working *inside* a plan.
armador forwards every argument it does not know to `xcodebuild` verbatim. With `-testPlan` it leaves
the run's tuning to the plan (§ *The plans carry the lane's tuning*). A run reads the plan it names
only to decide whether to boot the device (a plan with a parallelizable target tests on clones), which
`UITests` capture configuration it selects ([build and commands](build-and-commands.md) § Tests) and,
without building, which of its targets are for the platform (§ Build once, test elsewhere there);
`check-test-plans` checks every plan, and `armador test-matrix` reads each plan's targets and tag
filters (§ *Platform scope comments*). Both CI services call the same tasks, so a lane cannot drift
between them. A plan belongs to `<app>-Tests`: naming one against another scheme is an xcodebuild
error.

**Membership semantics — what a plan selects, and what rots.** A plan lists **targets**; every test in a
listed target runs by default. Three key pairs narrow that, and they behave very differently under
change:

| Key | Selects by | Survives a rename? |
|---|---|---|
| `skippedTests` | test **identifier** | no — a renamed test silently stops being held back |
| `selectedTests` (+ `useTestSelectionWhitelist`) | test **identifier** | no — a renamed test silently stops |
| `selectedTags` / `skippedTags` | **tags in source**, at run time | yes — the filter names a property |

- **Both identifier lists stay EMPTY in every plan.** A by-name hold-back list rots without saying so.
- **Adding, renaming or removing a TEST needs no plan edit.** Under a tag filter nothing about a test's
  membership is written outside its own source file.
- **Adding a test TARGET does need a plan edit, and is silent if forgotten** — the target runs in no lane
  and every lane stays green. That is the one failure mode checked-in plans create, and the reason for
  the membership guard below.
- **A target a plan lists is never disabled.** One unticked in Xcode's plan editor stays in the file with
  `"enabled" : false` (no key means enabled), so it still looks like a member while the plan runs none of its
  tests and stays green. The guard below fails on one in any plan: the target is enabled, or its entry is
  removed when the target is gone. A test held back for a reason is skipped in its source, with the reason.
- **A target listed in a tag-filtered plan with no matching test is harmless** — it is built and loaded
  and contributes 0 tests. So such a plan may list targets generously: "filter by tag only, never narrow
  the target list by hand" is a safe rule.

**The membership guard (`armador check-test-plans`).** It is an armador command the app runs in its own
checks, not a test in a module's target, because it must run without a generated project (a fresh checkout
has no `project.pbxproj`). It reads the repository at the root armador works in (the plans and the
manifests where the gathered facts place the Tuist folder, `TestParts.json` at the root), prints one
`✗` line per broken rule and exits 1, or one `✓` line and exits 0. Its source of truth is the **folder**
**convention** the app's Tuist helpers encode: a `Tests/`, `SnapshotTests/`, `AccessibilityTests/` or
`UITests/` directory under a `Projects/<Module>/` that holds `Sources/` (the modules folder: the common
parent of the module folders, `Projects` by default). It asserts that each such target appears in **exactly
one** structural plan, that the four structural plans are disjoint (a structural plan file may be absent
only when the convention implies no target for it), that no plan disables a target or
carries a by-name test list, and that every plan enables coverage and names in every entry a container
that, read from the plan's own folder, is a gathered project's `.xcodeproj` holding that target
(with everything at the root, `container:<app>.xcodeproj`). When a
`Contract` plan exists, every entry selects exactly one tag, the same tag throughout, and nothing else, and
the `Logic` plan skips that tag on every entry; the tag is read from the `Contract` plan itself. Every test
target whose sources use that tag is listed in the `Contract` plan, since a tagged suite in an unlisted
target would run in no plan. When a
`Showcase` plan exists, it lists only the showcase flow's UI-test target and is the only plan that passes
the showcase launch argument, and its configurations are the showcase canvases'. The same command checks
the plans' tuning (§ *The plans carry the lane's tuning*), the `TestParts.json` rules (§ *UI-test lane*)
and the Tuist manifests (§ *Recording is a mode, never a suite*). What an app must have for the guard and
the test matrix, gathered for an adopter:
[`../reference/app-conventions.md`](../reference/app-conventions.md).

**Why the plans are checked-in files.** A Tuist-**generated** plan has no tag field anywhere in its chain
(`ProjectDescription` → manifest mapper → test-plan graph model → plan descriptor → file): per
`TestableTarget` it expresses only `isEnabled` and `parallelizable`. So it cannot express the Contract
filter, and the plans are `.path` files the membership guard watches. When Tuist's generated plans grow tag
filters, the four structural plans and the Contract plan's target list can come back from the manifest and
the guard can retire; swapping `.path` for `.generated` is then a manifest edit, since the plan files keep
their names and scheme references.

**Two Tuist behaviours that shape the files:**

1. **A plan-list scheme needs no build action — it needs plans that resolve.** `<app>-Tests` declares
   only its `.testPlans` test action; the targets each lane builds come from its plan. Tuist drops a scheme
   only when it has no build target, no test target, no surviving test plan and no file-path executable,
   so a vanished `<app>-Tests` points at behaviour 2 — every plan filtered out — not at the scheme.
2. **A plan entry's `containerPath` is read from two different directories, which is why a plan file**
   **sits beside the manifest that lists it.** Tuist resolves `container:<app>.xcodeproj` relative to
   the MANIFEST directory; a spelling that lands anywhere else matches no graph target, Tuist drops the
   whole plan and the generated scheme carries no `<TestPlans>` element — with no warning at any step.
   Xcode's test-plan editor resolves the same string relative to the PLAN FILE's own folder, and shows
   every target as "(missing)" when nothing is there. No spelling satisfies both when the plan and the
   manifest sit in different folders, so the habit is to keep each plan beside the manifest that declares
   its scheme (`Workspace.swift` or a `Project.swift`): the one place the two readings agree. With
   everything at the root, that is beside `Project.swift` and the generated project. A
   `.glob(pattern: "*.xctestplan")` in that manifest's `additionalFiles` keeps the plans openable from the
   project navigator without joining any target.

   **Where a plan lives is wherever the scheme that names it points**, not a fixed folder. The generated
   scheme records each plan as `<TestPlanReference reference = "container:path/Name.xctestplan">`,
   which Xcode resolves against the folder holding the scheme's container: the `.xcworkspace`'s folder for
   a scheme in `<Workspace>.xcworkspace/xcshareddata/xcschemes/`, the `.xcodeproj`'s folder for one in
   `<Project>.xcodeproj/xcshareddata/xcschemes/`. `generate` stores that resolved, repository-relative
   path in `build/armador.json` (`GatheredScheme.testPlans`), and `check-test-plans` and `test-matrix`
   read each plan there (`TestPlanLocation`); a plan no scheme names is looked for in the Tuist folder.

Coverage and launch arguments live in each plan's `defaultOptions`: Tuist's `TestAction.testPlans(…)`
takes neither `options:` nor `arguments:`, by design — a plan owns them.

**A plan is the only route to a tag filter.** `xcodebuild` has no tag flag; its whole selection surface is
`-testPlan`, `-only-testing`, `-skip-testing` and `-only-test-configuration`. A plan's JSON carries
`selectedTags` / `skippedTags` per target entry, each `{ "tags": [...] }`, the tag symbol with its
**leading dot** (`".integrationContract"`), plan `version` 1. Tuist's `TestAction.targets(_:…)` also takes
a by-name hold-back list; it maps to scheme-level identifiers, the rejected shape, and is not used.

### The plans carry the lane's tuning

**All test tuning lives in the test plans, not in the mise tasks and not in armador's defaults**
([ADR-0006](../decisions/0006-test-tuning-in-options-and-plans.md)). Each plan states its lane's
parallelism, per-test timeouts, diagnostics policy and repetition in its own file, so a lane runs the same
way from Xcode's test navigator and from the command line, and the tuning is read in one place:

| Plan key (where) | Logic | Snapshot | Accessibility | UITests | Contract |
|---|---|---|---|---|---|
| `parallelizable` (every `testTargets` entry) | `true` | `false` | `false` | `false` | `false` |
| `testTimeoutsEnabled` (`defaultOptions`) | `true` | `true` | `true` | `true` | `true` |
| `defaultTestExecutionTimeAllowance` (s) | `120` | `120` | `120` | `120` | `120` |
| `maximumTestExecutionTimeAllowance` (s) | `300` | `300` | `300` | `300` | `300` |
| `diagnosticCollectionPolicy` | `Never` | `Never` | `Never` | `Never` | `Never` |
| `testRepetitionMode` | absent | absent | absent | absent | absent |
| `testInteropMode` | `complete` | `complete` | `complete` | `complete` | `complete` |

- **Serial where the failure mode is contention.** Snapshot, Accessibility, UITests and Contract run
  serially, direct on the device; two app-hosted bundles on one simulator clone can render incompletely,
  and two RealityKit views on one GPU can exhaust its drawables (§ *UI-test lane*). Logic runs parallel.
- **A plan cannot state a worker count** — the plan model has per-target `parallelizable` and no count — so
  a parallel plan's clone count is xcodebuild's own sizing, not armador's memory-aware cap. The lane tasks
  accept no tuning flag; a direct `armador test … --max-workers=N` still puts a cap over a plan.
- **No lane repeats a test.** `testRepetitionMode` is absent from every plan, and no task passes
  `-retry-tests-on-failure` or `-test-iterations`: a failed test is red on its first attempt
  (§ *Retries and flaky tests*).
- **Diagnostics collection is off because the default stalls** (§ *One `xcodebuild test` chokepoint*).
- **The spelling is exact — `Never`, capitalised.** The plan value is the policy's own description,
  compared as a string; `never` or xcodebuild's `on-failure` makes the whole plan fail with *"Tests cannot*
  *be run because the test plan … could not be read"* before any test runs.
- **armador's rule** — with `-testPlan`, an untyped tuning option writes nothing and the plan's setting
  stands; a typed one overrides it (`--no-parallel`, or a `--max-workers` that resolves to one, writes
  `-parallel-testing-enabled NO`); the banner says which. A plan-decided simulator run boots its device
  first unless its plan has a `parallelizable` target: that run tests on clones and boots nothing. A
  plan armador cannot read is booted, as the direct case needs. Details:
  [`build-and-commands.md`](build-and-commands.md) § *`armador test` — options, banner, exit codes*.
- **`armador check-test-plans`** fails on a plan that loses any of the values in the table (the
  `Showcase` and `OnRequest` plans carry the serial column too), so the tuning cannot drift out of a plan
  silently.

### The Contract lane — the live tests

**The live tests are a tag, not a lane of their own.** They are integration tests that happen to reach a
third party, not a further kind of test deserving a target per module and a scheme of its own. What runs
is the **Contract plan** of `<app>-Tests` (§ *The lanes are five test plans on ONE scheme*), and the
suites live beside their modules' other tests.

- **What the tag means.** `.integrationContract` marks a test whose subject is a third-party **wire**
  **contract**: an endpoint, the parameters it accepts, and the shape of the response as parsed. "Integration"
  means integrating with the real external system, not with a recording of it, so a suite that plays back
  a recorded fixture **never carries the tag, whatever its file name says** — running it live would prove
  nothing the playback did not, and would add a way for someone else's outage to fail it. The tag is
  declared once, in a shared test-support module every test bundle links.
- **Membership is the tag in the source file.** The `Contract` plan selects the tag and nothing else; the
  `Logic` plan **skips** it on every entry, which is what keeps the gating lanes offline. There is no list
  of suite names in armador, in the manifest or in a CI file
  ([ADR-0009](../decisions/0009-armador-carries-no-project-knowledge.md)).
- **The gating lanes are offline by the skip, not by a variable.** A contract test has no recorded
  fixture by design — the contract *is* the service's current behaviour — so there is no playback mode to
  switch, and no environment-gated behaviour switch exists anywhere.
- **Scheduled, never a gate.** A scheduled workflow runs `-testPlan Contract`, serially, and keeps the
  `.xcresult` and the raw log on every run, green included: a green bundle is the baseline the next red is
  read against. It has no pull-request trigger and gates no merge.
- **A red is a third-party event** — the service changed, was down, or moved its certificate chain — read
  from the `.xcresult` and recorded in the app's docs; it is **never** re-gated behind a variable.

**No count in CI asserts on the skip number**, and the 0-test tripwire (exit `3`) is unaffected: it fires
only when a run scoped with `-only-testing` executes *zero* tests — what a mistyped selector produces.

### UI-test lane

**ONE run of the `UITests` plan, serial, no retry, on every platform.** The UI lane task opens a test
session, prepares the platform, then runs **one**
`armador test <platform> <app>-Tests --label UITests-<Platform> -testPlan UITests` (`UITests-iOS`,
`UITests-macOS` and so on), plus `--archive-results` / `--slow-threshold` and the build-once
flags when the caller passes them, and nothing else: no `-only-testing` / `-skip-testing` selectors, and no
worker, retry or iteration flags. **Each simulator is prepared the same way**: `armador sim-reset
<platform>`, then `armador sim-prep <platform>` (boot, awaited, bounded —
[`build-and-commands.md`](build-and-commands.md) § *Simulator boot and preparation*). A failed reset or
boot aborts the task before the run, because a run on an unprepared simulator only produces noise. A
watch is prepared by `armador sim-reset watchos` alone: `sim-prep` refuses `watchos`, and the watch run
boots the phone and then the watch itself. The lane grants no permission: a test that triggers a
system prompt answers it itself.

`sim-reset` runs one of two resets and prints one line naming it and why (the platform's default, or a
flag):

- **The light reset, the default on iOS, watchOS and tvOS.** It boots the worktree's device if it is off and never shuts it
  down, then, on the booted device, uninstalls what the scheme installs there: its apps and extensions,
  a watch app its iOS app embeds (on a watch), and the UI-test runners (which takes their data
  containers), resets their privacy grants and resets the device's keychain
  (`SimulatorAppResetPlan`, the reset `test-parts` gives `erase: true`). It leaves what a factory erase
  would clear: other apps' data, system settings, the pasteboard and a changed locale.
- **The full reset, the default on visionOS.** Shutdown and factory erase, what `armador sim-erase` does,
  then a boot. RealityKit needs a factory-clean device: accumulated state degrades its orbit input
  (`../reference/gotchas.md` § *A "dirty" local sim degrades RealityKit orbit input to near-dead*).
- **`--full` and `--light` force either on any platform.** `--full` is there for an app whose tests need a
  factory-clean device on another platform; both together are refused. Any simulator platform armador
  models besides visionOS gets the light reset by default (`SimulatorResetDecision`).

The plan owns the lane's tuning (§ *The plans carry the lane's tuning*):

- **`parallelizable: false` on every UI target** — every test runs serially on the worktree's one device,
  no clone is created, and no two RealityKit views are ever co-resident. A plan with a parallelizable
  target instead lets xcodebuild create `Clone N of <device>` devices, boot them and delete them on every
  run, and each clone's shutdown kills its system services (§ *Simulator identity*; `build-and-commands.md`
  § *Tests*).
- **Test timeouts on, 120 s default / 300 s maximum allowance** — a test that raises its own
  `executionTimeAllowance` is still capped at 300 s, so a hang is bounded and red.
- **`diagnosticCollectionPolicy: Never`** and **no test repetition** — a failed test is red on its first
  attempt, and no 600 s collection stall follows it.
- **`testInteropMode: complete`** — an assertion of the other framework (an `XCTFail` in a Swift Testing
  test, an `#expect` in an XCTest one) that fails, fails its test. Absent, the mode is `limited`, which
  only records a warning on a test that passes, so a helper shared across a suite's move to Swift Testing
  would stop guarding unnoticed.
- **Two configurations, one per capture policy, and armador always selects exactly one.** XCTest's
  automatic screen capture is on by default (video, kept for a failed test). On a simulator it shows
  only the simulator, and that video is wanted for triage; on macOS it records the
  **whole desktop of the Mac running the tests**, which must never happen (`../reference/gotchas.md`
  § *On macOS, XCTest's automatic screen capture records the whole desktop*). `ScreenCapture` keeps the
  default options and
  serves the simulators (iOS, visionOS, watchOS, tvOS); `NoScreenCapture` sets
  `uiTestingScreenshotsLifetime: keepNever` and serves macOS. xcodebuild has no per-run capture flag,
  and a plan runs every test once per configuration, so `armador test` appends
  `-only-test-configuration <name>` to every run of the plan (every build mode, the lane, a scoped loop
  and every `test-parts` child) and prints it as `▶ screen capture:` in the banner
  (`UITestCaptureConfiguration`, a `switch` over the platform with no `default:`). It refuses with exit
  `64`, before anything runs: a caller's own `-only-test-configuration` / `-skip-test-configuration` on
  this plan, since a typed `ScreenCapture` on the Mac would record its desktop; a macOS UI run outside the
  `UITests`, `OnRequest` and `Showcase` plans, which no configuration covers; and a macOS `Showcase` run
  that does not select `Window` alone (the Showcase plan's `Window`, which the Mac's canvas shares with the
  tvOS and visionOS ones, also sets `keepNever`; `Portrait` and `Landscape` run on iOS simulators only and
  keep the capture). `check-test-plans` fails a
  `UITests` plan without both configurations or whose `NoScreenCapture` lacks `keepNever`, and a
  Showcase plan whose `Window` lacks it; `armador test` reads the `UITests` plan where `check-test-plans`
  finds it and stops a run whose plan lacks the configuration it selects, before any device is created
  or booted. The `OnRequest` plan carries the same two configurations, and each of these rules holds for
  it as for `UITests`. The other plans host no UI-test target, so no capture runs in them. An explicit
  `XCTAttachment(screenshot:)` a test writes is not automatic capture and is not affected by this option.

**Why serial — why no two RealityKit views may be co-resident.** A 3D UI test mounts a live
`RealityView`, and parallel simulator clones put several RealityKit render contexts on the host's shared
GPU at once; that co-residency can exhaust the drawable pool and hang a test to its allowance (the same
class that keeps the Snapshot and Accessibility plans serial). Only *serial* removes it — even two workers
overlap two 3D tests — so a cap alone is not enough, and a retry net does not help either (a hang burns
every iteration). Flat UI flows run serially too, which costs little.

**Runs headless.** The lane is `simctl` only: no simulator GUI, no GUI-session requirement. On visionOS a
UI test on a parallel-testing clone dies before its runner finishes bootstrapping, which is one more reason
the plan is serial and direct on the device. **macOS UI tests drive the real app on the real desktop**, so
they need the console session unlocked and the display awake: before a macOS UI run (the `UITests` or
`OnRequest` plan, or any `-only-testing` selector naming a `…UITests` target) `armador test`
reads the console user, the screen lock and the displays, stops at once with exit `75` and one
`❌ preflight:` line when one of them is wrong, and otherwise holds a display-sleep assertion until the run ends
([`build-and-commands.md`](build-and-commands.md) § *Tests*). The same check stops the run, with exit `75`
and a line naming them, when a UI-test runner an earlier run of the checkout left running is still alive:
it keeps the app from the foreground just as a lock does. `armador test` ends nothing; the line says to run
`armador test-cleanup`.

**The iPad and the iPhone Duo run the same plan on demand, one run per device.** `armador test --device
ipad|duo-cover|duo-inner` (iOS only; `iphone` is the default) swaps the simulator model and name for that
run inside armador, exports nothing, and suffixes the label (`UITests-iOS-iPad`, `UITests-iOS-DuoCover`,
`UITests-iOS-DuoInner`) so each device's bundle, log and summary never overwrite the iPhone's. The Duo's
two values are one simulator. armador never folds or turns it: it hands the named display to the test
process (`TEST_RUNNER_ARMADOR_DUO_DISPLAY`), and the app's UI tests set `XCUIDevice.hinge` to it before
each launch and wait until the app's window has that display's shape. The hinge and the orientation both
persist from one test to the next, so a test that folds or turns restores them in its teardown, and every
launch re-poses the hinge. On a physical Duo, opening a closed hinge from a test is not supported (Apple's
`XCUIHinge.h`), so tests that fold are written for the simulator. The reference lanes (Snapshot,
Accessibility) use no iOS device but the canonical iPhone, since an iPad or Duo layout is a snapshot canvas
rendered there; the visionOS, macOS and tvOS references of the Snapshot lane are each recorded on their own
platform. What has run on tvOS, and why the Accessibility plan leaves it out, is in
[`../reference/app-conventions.md`](../reference/app-conventions.md) § 3.2. A scoped loop on a device is the direct form
`armador test ios <app>-Tests --label UITests-iOS --device <device> -testPlan UITests
-only-testing:<Target>/<Class>`, which does not erase the device.

**The UI plan on several devices at once — `armador test-parts`.** The goal is more device coverage in the
same wall time, not a faster iPhone run. `armador test-parts <group> --file <parts file> --test-products
<bundle>` runs one group of the app's parts file (`TestParts.json` at the repository root, by convention):

- A file names the scheme and its **groups**; a group's **parts** run at the same time, each on one of this
  worktree's simulators (§ *Simulator identity — one device per worktree*), and a part's **runs** go one
  after another on its device.
- Each run names a plan, a device, a label, how to clean the device first (`erase`), and optionally a snapshot
  recording mode and `onlyTesting` selectors that narrow the plan to some targets, classes or methods
  (each forwarded as `-only-testing:<selector>` after the plan). Each is a child
  `armador test ios <scheme> --label <label> --device <device> --without-building --test-products <bundle> -testPlan <plan>`,
  so it writes its own result bundle, log, summary and run record in the current test session, and
  every line it prints is prefixed with `[<label>]`. Runs never compile: runs at once would build into
  one DerivedData.
- The devices are prepared one after another first (booted, then cleaned when the first run asks); then the
  parts start together. The exit code is the first red run's, in file order; `0` when every run is green.
- **`erase` resets in place; it does not shut the device down.** `erase: true` uninstalls the scheme's
  app and extensions, resets their privacy grants and resets the keychain, on the booted device: the
  light reset of `sim-reset` (§ *UI-test lane*). It does not reset what a factory erase did: other apps'
  data, system settings, the pasteboard and a changed locale stay, and a "dirty" device's degraded
  RealityKit input (`../reference/gotchas.md`) is not cleared. `erase: "device"` shuts the device down
  and factory-erases it, for a run that truly needs it, with a line saying so.
- **Rules armador checks before running:** a scheme and at least one group; unique group and part names
  and unique run labels; no two parts of a group on one simulator (a worktree has one per model, so the
  Duo's cover and inner runs go in one part, one after the other); a part has a run and all its runs land
  on one simulator; a run names a plan and a known device, its label is a plain file-name word, its
  recording mode is a known one, each `onlyTesting` selector is `<Target>[/<Class>[/<method>]]` without
  whitespace, and a run that compares references stays on the canonical iPhone.
  `test-parts` checks them on the file it is given, whatever its name, before any simulator or build
  starts, with the same check as `check-test-plans`; a file that breaks one stops it with one
  `✗ <file>: <problem>` line per problem and exit 1, without the usage text.
- Which plans run on which devices is the app's, never armador's (ADR-0009). `armador check-test-plans`
  checks only armador's rules above, when the app has a `TestParts.json`; an app that wants its file's
  shape pinned (which group runs which plan on which devices, the Duo's run order, which runs erase) pins it
  with a test of its own.

Running UI tests on several devices at once loads the host: separate simulators each running a whole plan
slow each other down, 3D tests most, and a host short of memory can push a test past its allowance while
XCTest waits for the app to idle. Measure a group on the machine that will run it before wiring it into CI.
A short run narrowed with `onlyTesting` (a few fold tests on the Duo's cover, say) loads a third simulator
far less than a whole plan; give it a part and a label of its own, so its files never take a whole-plan
lane's name.

**The showcase flow is in the UI target but not in this lane.** It photographs the app in its canonical
states for `armador showcase <canvas>`, through the **Showcase** plan, which carries the UITests plan's
tuning and passes one launch argument, `-showcaseCaptures YES`; each showcase test skips in `setUp`
without it, so in the UI lane the class costs only skips. The plan is the switch — nothing is exported —
because XCTest has no tags, a by-name list is the rejected shape, and a separate target would need a new
folder convention. The pictures are artifacts, not assertions.

**A UI lane can end on the app's crashes.** A test that passes can still leave a crash behind, an
extension's or one after the assertion. The lane may close with the shared task
`mise run crashes <platform> -- --since <the run's start> --fail-on-crash` (`armador crashes`, which runs
`manzanero crashes` for the scheme's app and extensions on the device the lane used): it prints the
receipt and exits 2 when a crash of the app falls in the run's window, which fails the CI step. The step
is the app's own, like every workflow step; armador ships the task, not the step. A report can be
written up to about half a minute after the crash
(`../reference/gotchas.md` § *A fresh build's first crash report can arrive late …*), so a crash in the
run's last seconds can be missed.

**The CoreSimulator host reset is not a lane step.** `armador sim-restart-core` is a hand-run command in no
lane, no task and no CI step: the idea behind it (render starvation accumulating in the **host** graphics
stack, out of reach of a device-level erase) was never measured to help. Putting it into a lane needs a
measurement, not a theory. The nets that stay: the serial UI plan and the lane-start
`sim-reset` / `sim-prep`. An agent never runs it; the shared way of working (`Support/wow.md`) leaves
erasing simulators and restarting CoreSimulator to the owner.

**Run UI tests through the lane, not a hand-rolled `xcodebuild` line.** For a scoped debug loop use the
lane's own commands — `armador sim-reset ios` + `armador sim-prep ios`, then `armador test ios
<app>-Tests -testPlan UITests -only-testing:<class>` — so the plan brings its serial shape and
timeouts. Going around them costs the prepared device, the plan's tuning and the canonical result bundle,
and a green from an unprepared simulator may only mean the run inherited state another session left.

### Platform scope comments

The shared way of working (`Support/wow.md` § Tests) lets a test run on fewer platforms only when running
it elsewhere is impossible or meaningless, and every guard that scopes one says why. The saying is
mechanical: the comment block **directly above** the guard (no blank line between) ends with one paragraph
in this shape —

```swift
// Platform scope (R1): the bottom sheet exists only in compact-width portrait, which neither macOS nor
// visionOS has.
#if os(iOS)
```

— `Platform scope (<class>): <why>`, running on through any further `//` lines down to the guard. The class
is **R1** (the platform lacks the feature), **R2** (a framework limitation), **R3** (the idiom is not yet
adapted — an open gap) or **Variant** (the platform's own version of a subject; the why names the
counterpart). Longer history may sit above that paragraph; only the paragraph is read, and it is printed
verbatim as the *Why* of the test matrix's table of tests that don't run on every platform, so it is
written to stand alone — no "above" or "below".

- **The baseline is the app's platforms** (the default scheme's, from the destinations of the
  targets it builds, plus watchOS or tvOS when the tests scheme builds for it). Code outside every
  guard compiles for those, so a platform the app does not ship on needs no scope,
  and `#if os(visionOS)` in an app without visionOS admits no platform.
- **Which guards need one:** a group (`#if` with its `#elseif` / `#else` branches) any branch of which keeps
  a declared test off a platform its parent admits. One comment covers the whole group, so a Variant fork
  states both arms once; a nested guard that narrows again carries its own, and a test takes the class of
  the innermost one. A guard inside a test body or a helper, a guard around imports only, and a `DEBUG` or
  all-platform guard need none — and must not carry one.
- **A target-level scope** — a test kind whose destinations leave one of the app's platforms out —
  carries the comment above the manifest property that declares those destinations. A destination on a
  platform the default scheme leaves out is itself a failure naming the scheme.
- **Enforced:** `armador test-matrix` and its `--check` fail, naming file:line, on a scoping guard without
  a well-formed comment, a malformed one, or one above a guard that scopes nothing, before anything is
  written.

**The test matrix.** `armador test-matrix` measures the tests from the source tree — never from a run —
into the generated sections of the app's test-matrix page (`documentation/reference/test-matrix.md` by
default; `--document`, `--projects` and `--manifests` move the inputs). It reads the module test sources
under the modules folder the gathered facts give (`Projects` by default), the Tuist helpers that declare
the test targets (in the `Tuist/` folder found from the Tuist folder upward), the checked-in plans where
the generated schemes point, else in the Tuist folder (their targets and tag filters), `mise.toml`, the
reference images, and each test target's own destinations from the gathered facts, so a test counts only on
the platforms its target builds for, and a kind whose targets build differently has one row per group of
them in the table of targets by kind. `--check` writes
nothing and fails when the page's generated sections differ from a fresh measurement.

## Recording is a mode, never a suite

**Recording is a MODE of the ordinary suites, never a suite of its own** — for snapshot references and for
recorded HTTP fixtures alike. There is no recorder target, no record-only suite and no list of suites
anywhere, and **scoping a re-record is the plain `-only-testing:` armador forwards verbatim**
([ADR-0009](../decisions/0009-armador-carries-no-project-knowledge.md)).

- **`armador test --record-snapshots never|missing|failed|all`** takes all four of swift-snapshot-testing's
  modes; **`--record-replays none|once|rewrite`** takes Replay's (`once` records only what is missing,
  `rewrite` overwrites every archive the run reaches, so it wants an `-only-testing:` beside it). Each sets
  the library's own variable for the test process, because the library reads it only from there; armador
  sets or clears both on every run, from that invocation's flags only, so an exported value can never
  record while the banner says `recording: off`. Not passing either leaves the run pure verification and
  playback ([`build-and-commands.md`](build-and-commands.md) § *Recording flags*).
- **The verify paths pass `never` explicitly**, because swift-snapshot-testing's default is `missing`,
  which writes a reference for any assertion that has none and stays green — the opposite of a gate. A
  verifying run never records (the shared way of working, `Support/wow.md` § Tests).
- **Prefer delete-then-`missing` over `all` when re-recording a known set:** delete exactly the stale
  references, record with `missing`, then a clean verify pass — as **separate commands**, never
  `record && verify`: a recording assertion counts as a test failure, so the record run exits non-zero by
  design and an `&&` chain silently skips the verify. `all` rewrites **every** reference the run touches
  and can re-record an unrelated reference with sub-threshold noise; `missing` only fills the holes made on
  purpose, and the clean pass catches any reference left undeleted.
- **Every recorded-fixture test records the archive it reads when the file is missing and a record mode is**
  **set, and plays it back in every other run.** One suite, two behaviours, nothing held back on any run — so
  the healthy skip count is 0, and the next skip line means something.
- **Why the rejected shapes are rejected.** Suites that exist only to record, gated in-process on an
  environment variable, are a live network call compiled into every lane, held back only by a variable's
  ABSENCE — anything setting it upstream (a shell, a `mise.local.toml`, an earlier task) turns them into
  live calls — and they report skips on every lane, which trains readers to ignore skips. A list of
  recorder suites inside the test wrapper, or a generated `skippedTests:` list in the manifest, does not
  remove the list.
- **Two tripwires in armador's package pin this, and one command in the app.**
  `WrapperHasNoProjectKnowledgeTests` reads armador's own sources and fails on a built `-skip-testing:`
  string. armador must not DECIDE a `-skip-testing:`; a caller may type one, and armador forwards it.
  `RetiredEnvironmentKnobTests` fails if armador reads a retired tuning variable back (§ *Tuning flags,*
  *not environment variables*). In the app, `armador check-test-plans` fails on a `skippedTests` list or a
  built `-skip-testing:` in `Project.swift`, `Tuist.swift` or `Tuist/ProjectDescriptionHelpers`; a
  comment that names either holds nothing back and is not read.

## Simulator identity — one device per worktree

Parallel sessions each work in their own **git worktree**, but they share one host and one CoreSimulator
service. A simulator shared between sessions is a source of red suites with no code cause: one session's
`armador sim-erase` factory-resets the device another is mid-suite on, installs and parallel-test
**clones** derived from one source device cross sessions, and timings contaminate each other. So each
checkout owns its **own** device, and nothing has to be provisioned by hand:

- **The name is derived**, in `mise.toml` `[env]`: `SIM_DEVICE_IOS` / `SIM_DEVICE_VISIONOS` default to
  `<model> (<WORKTREE_TAG>)`, where `WORKTREE_TAG` is the checkout directory's name
  (`{{ config_root | basename }}`, mise's own template context). No session has to remember or pass
  anything. A CI service whose checkout directory has a fixed generic name pins the tag instead of
  deriving it; a tag of `clone`, for example, collides with CoreSimulator's own clone naming.
- **The destination is the device's UDID, not its name** — `platform=iOS Simulator,id=<udid>`, composed by
  armador from the UDID it has just resolved or created, and logged once per run. Only `DEST_MACOS` lives
  in `mise.toml`, since macOS has no simulator. Why: `simctl create` permits two devices with the same
  name, and a name-based `-destination` then fails with *"multiple devices matched the request"* and runs
  zero tests.
- **The model is separate** — `SIM_DEVICE_TYPE_IOS` / `SIM_DEVICE_TYPE_VISIONOS`, plus
  `SIM_DEVICE_TYPE_IPAD` and `SIM_DEVICE_TYPE_DUO` for the other iOS run devices; the watch's and the
  Apple TV's variables are in [`../reference/environment.md`](../reference/environment.md).
  This is what the device is *created from*, and what snapshot references are pinned to: **device type + runtime**
  **(`SIM_OS_VERSION`), never the device name**, so per-worktree naming is byte-neutral by construction.
- **The device is created on demand.** armador resolves the `[env]` target, lists the available devices,
  and if the name isn't there runs `simctl create <name> <device-type-id> <runtime-id>`, both identifiers
  read off `simctl list` rather than composed (a display name is not an identifier). A miss is re-checked
  unfiltered first, so an unavailable or duplicated same-named device fails loudly instead of gaining a
  twin. Idempotent — one `simctl list` once the device exists. The pinned runtime version can be installed
  more than once (one install built for a single device family refuses other models), so the create tries
  each listed runtime of that version in turn and reports the last refusal.
  `armador sim-ensure <platform>` runs it explicitly; the commands that need a simulator call it
  themselves — `build`, `test`, `sim-erase`, `sim-reset`, and `run` / `shot` / `sim-prep` — so a new task
  cannot forget the preamble, armador being the single build and test chokepoint
  ([ADR-0003](../decisions/0003-mise-swift-tooling-migration.md)).
- **One device per device TYPE per worktree.** iOS has three run devices — the canonical iPhone, the iPad
  and the two-display iPhone Duo — and each worktree owns one simulator of each it has used, named and
  created like the canonical one. `--device` reaches the other two (§ *UI-test lane*); `test-parts` puts
  each part on one of them. A worktree never gets a second simulator of one model.
- **A device is booted before xcodebuild when the run asks for no clones.** xcodebuild shuts down a
  device it booted itself and leaves running one it found booted, so armador boots the destination first
  for every simulator run that does not request clones, and whose test plan, when it decides, has no
  parallelizable target.
- **CI needs no special case.** One checkout per runner means no contention there; the ensure step is the
  same idempotent call, so the device is created once on a persistent runner and on every build of an
  ephemeral VM — which is where a defect in the create path shows.

Cost: one extra simulator per worktree — disk only, removed with `xcrun simctl delete '<model> (<tag>)'`
when the worktree goes. What it buys: each worktree gets its own test clones, a reset is scoped to
the session that ran it, and parallel measurements stop polluting each other. The `simctl` details that
are easy to get wrong are in [`gotchas.md`](../reference/gotchas.md).

## Run profile & performance

**Rendering is the cost of a full run**; logic-only bundles cost almost nothing. Flakes cluster in
rendering and the comparator (capture races, GPU antialiasing drift, worker contention, host
install/launch hangs), not in the unit lane. Development slowness comes from *repeating full local lanes
to chase nondeterminism*, not from lane duration.

**Worker cap — `WorkerCap`, for a run that names no plan.** `WorkerCap` →
`-maximum-parallel-testing-workers` is applied by `armador test` to a run that forwards no `-testPlan` (a
module scheme, the workspace) and to any run with a typed `--max-workers`; a plan run leaves parallelism to
the plan (§ *The plans carry the lane's tuning*). The dynamic default is the **tighter of a CPU bound and
a memory bound**: CPU bound = performance cores clamped to `1…8`; memory bound = `(RAM_GB − 2) / 3`
floored at **2**; result = `min(cpuCap, memCap)`. `--max-workers=N` overrides it; `--max-workers=0` lets
xcodebuild auto-size.

- **The CPU bound.** An uncapped full-workspace run oversubscribes the host many times over and is both
  slow and fragile; renders are GPU-bound, so more than a handful of workers buys little, and the cap is
  sized per machine rather than fixed.
- **The memory bound is not decoration.** A worker costs about **3 GB** at peak (simulator clone, host
  app, GPU-bound renders); on a small-memory VM the CPU bound alone boots enough clones to get the test
  runners **OOM-killed** mid-run ("Lost connection to the test process"). The 2 GB reservation covers the
  host (xcodebuild, CoreSimulator, the OS); the floor of 2 keeps a normal box off serial and makes a failed
  memory read degrade to a safe 2 rather than 0.
- **The resolution and its inputs are printed before every run** — the `▶ machine:` line, e.g.
  `workers=2 (perf cores 4 → cap 4, RAM 8 GB → cap 2, override none)` — and the machine shape is its own
  command, `armador machine` (`--json` for the stable `Codable` form). Both renderings come from one
  `MachineShape`, so they cannot drift. Native macOS runs are in-process with no clones and print
  `workers=n/a`. A CI VM's shape is a per-build fact: read the build's own machine line, never carry one
  build's numbers to another.

**Parallelism headroom.** Snapshot and accessibility are serial for correctness, not cost; the UI plan is
serial so no two RealityKit views are co-resident; a clone boots in seconds on an unloaded host, so clone
boot is not the constraint. Raising any of these trades a correctness property for seconds. The real
headroom is the unit lane on a machine with more cores and memory — a hardware choice, not a flag.

### Tuning flags, not environment variables

**Every bound `armador test` applies is a constant plus a command-line option**, and a lane's own tuning
is its test plan's (§ *The plans carry the lane's tuning*). The rule behind it: environment variables go
with hidden, forgettable problems. These knobs bound a **worker cap** and the **per-test timeouts**, so a
variable a lane silently lacks (or silently carries over from a shell, a `mise.local.toml`, or a sibling
task's export) disarms a safety net without saying so. An option cannot be missing by accident — it is in
`armador test --help` with its default, it is on the invocation line, and the pre-run banner names which
numbers a flag moved. A negative value is refused before the run starts, since a typo must fail the run
rather than disarm a bound. The options, the banner and the exit codes:
[`build-and-commands.md`](build-and-commands.md) § *`armador test` — options, banner, exit codes*. The
decision is [ADR-0006](../decisions/0006-test-tuning-in-options-and-plans.md); the shared way of working
states it as "every test switch is an `armador test` flag" (`Support/wow.md` § Commands).

The retired variables (`TEST_MAX_WORKERS`, `TEST_DEFAULT_ALLOWANCE`, `TEST_MAX_ALLOWANCE`, and the old
watchdog's `TEST_INACTIVITY_*` / `TEST_WALL_TIMEOUT`) are read by nothing, so exporting one has no
effect. `RetiredEnvironmentKnobTests` walks armador's sources and fails if any retired name reappears as a
string literal or any file reads an `environment["TEST_…"]` key. Prose naming a retired variable is
allowed on purpose — it is what makes the rule legible.

### One `xcodebuild test` chokepoint

**Every suite task shims `armador test <platform> [scheme] --label <L>`**
([ADR-0003](../decisions/0003-mise-swift-tooling-migration.md)); **no task writes its own
`xcodebuild test`**. Each task supplies only its scheme, its plan and a result-bundle label; native macOS
runs go through the same chokepoint without the parallel-clone flags. What the chokepoint makes
structural rather than opt-in per task:

- **The worker cap on every run without a plan** (above).
- **A per-test timeout on *every* suite.** Every plan sets `testTimeoutsEnabled` with a 120 s default and
  a 300 s maximum allowance, and armador passes the same values (`--default-allowance`,
  `--max-allowance`) to a run without a plan, so the test runner kills any single test that exceeds its
  allowance and captures a spindump — an infinite hang becomes a fast, diagnosable per-test **failure**.
  `0` on both allowances hands the timeout back to xcodebuild.
- **xcodebuild's own per-failure diagnostics collection is OFF on every suite** — every plan carries
  `"diagnosticCollectionPolicy" : "Never"`, and armador passes `-collect-test-diagnostics never` to a run
  without a plan. The default, `on-failure`, collects device diagnostics after any failed attempt and has
  been seen to wait out its own 600 s without completing, so each failure would cost ten silent minutes.
  Nothing is lost: the `.xcresult` attachments (screenshots, UI hierarchy, activities) come from the test
  runner, not from this switch.
- **No in-lane kill** — armador ends no run on its own: a hung test is ended by the per-test allowance, and
  a run stuck outside any test is reported by the stall alert and bounded by the CI service's own job limit
  (§ *CI time budget*).
- **A cap of ONE worker runs direct on the device — no clone.** One worker on a clone runs the same tests
  in the same order as no clone, but waits for a brand-new device to become ready (unbounded under load) and
  buffers the whole session's log until the end. So `armador test` drops the parallel flags whenever the
  **resolved** worker count is `1` (a typed `--max-workers=1`, or a box whose memory-aware cap comes out at
  one), and `--no-parallel` asks for the same; the serial plans reach the same run through
  `parallelizable: false`. `--max-workers=0` and any cap of 2+ keep their clones. **Raising the**
  **parallelism of a serial lane is never the answer to its cost.**
- **A step KILLED mid-test leaves an UNREADABLE `.xcresult`.** It holds `Data/` and `Staging/` and no
  `Info.plist`, and `xcresulttool` refuses it; a bundle xcodebuild closes itself reads normally. Triage a
  killed step from its raw log, then the host's `DiagnosticReports/*.ips`, and call its cause inferred.
- **Live logs, never blind.** `armador test` tees the raw `xcodebuild` stream to the console and to
  `build/xcodebuild-<label>.log`, because `xcsift` reports only once its input closes; the tee is the live
  heartbeat and leaves a partial log on disk even if a step is killed.
- **The xcsift post-pass** runs over the saved log with `-w -f toon`, plus `--slow-threshold`
  (`--slow-threshold <seconds>`, default `1.0`; `0` omits the listing). The threshold adds a per-test cost
  signal, a `slow_tests` table on every lane; the 1.0 s default is a convention, not a measurement, so the
  table is a per-run cost series to diff across builds, never a fixed list of offenders. It carries **no**
  **`-E`**: a suite's verdict is xcodebuild's own exit code, so no parser change can move a lane's colour.
  **No `-W`** (warnings-as-errors belongs to the build gate), **no `-q`** (a test lane wants its summary on
  every run), **no `-c`** (xcsift's coverage reader is SwiftPM-only; use
  `xcrun xccov view --report --json <bundle>.xcresult`), and **no `--xcbeautify`** (on raw xcodebuild
  output it invents a failure). **The exception is `--build-for-testing`**, which runs no test: its log
  is build output alone, so it carries `-W -E` and a warning fails it. Both passes read the log up to
  xcodebuild's terminal marker and, after it, only the result lines a parallel run prints for its clones
  ([`build-and-commands.md`](build-and-commands.md) § *On `armador test`*).
- **Destination is one override point** — the platform is `armador test`'s first argument and maps to that
  platform's destination (§ *Simulator identity — one device per worktree*), which is how one plan is
  pointed at another platform without duplicating a task
  ([ADR-0001](../decisions/0001-multiplatform-snapshot-testing.md)).

### Retries and flaky tests

**Retry policy across lanes: none.** No plan carries a repetition mode (`check-test-plans` fails one
that does), `armador test` refuses a forwarded `-retry-tests-on-failure`, `-run-tests-until-failure`,
`-test-iterations` or `-test-repetition-relaunch-enabled` with exit 64 before anything is built or
booted (`TestRetryArguments`), and no retry lives in any CI configuration. A snapshot red is a real
mismatch or a host failure, both to be seen.

**Read the run's flaky lines after every UI run, and file what recurs.** With no retry, a flake is a red
test on its first attempt. When a run's bundle still records more than one attempt of a test,
xcodebuild reports it by its *last* attempt, so a retried test reads green when that attempt passes.
armador reconciles xcsift's within-run `flaky_tests` list — parsed from the log text — against the
`.xcresult`, which is the source of truth for attempts:

- `⚠︎ flaky: <test> — failed, then passed (confirmed in the .xcresult)` — the bundle confirms it, or the
  bundle alone records it;
- `▶ not flaky: <test> — …` — xcsift listed it, the bundle records no failed attempt beside a passing one
  (xcsift lists an `XCTExpectFailure` test this way);
- `⚠︎ flaky: <test> (unconfirmed — xcsift only)` — the bundle was unreadable, or did not contain the name.

The run summary and the pull-request comment count the reported flaky tests (confirmed plus unconfirmed).
xcsift's within-run list answers a different question from a server's across-run flakiness tracking, and
neither replaces the other. A press repeated inside one attempt is not a retry, so no flaky line shows it:
a helper that repeats an action logs plain facts instead, and armador parses none of them.

## Results

### Result bundles, logs and summaries

Every `armador test` run writes three files under `build/`, named by its label: the result bundle
`TestResults-<label>.xcresult` (`-resultBundlePath`), the raw log `xcodebuild-<label>.log`, and the
Markdown summary `TestSummary-<label>.md`, plus a run record `TestRun-<label>.json` in the current test
session. An empty label gives `TestResults.xcresult`, `xcodebuild.log` and `TestSummary.md`. Details of
the timing line, the near-allowance warning and the summary:
[`build-and-commands.md`](build-and-commands.md) § *After every run: the timing line, the near-allowance
warning, the run summary*; the session report built from the records: § *Test sessions and the session
report*.

- **Trust the run summary for pass/fail; open the `.xcresult` only for detail.** The summary's counts and
  Failed table come from the bundle, and they cannot be stale: `armador test` deletes
  `build/TestResults-<label>.xcresult` before it starts xcodebuild, so a run that writes no bundle falls
  back to xcsift's figures, marked as read from the log, instead of reading the previous run's. A bundle
  read **by hand** has no such guard: a run that fails before results are written leaves the previous
  run's bundle in place.
- **Quote the summary's counts, not the TOON block's.** The TOON block's `passed_tests` is xcsift's parse
  of an interleaved log and wobbles run to run, and its `failed_tests` can read `0` on a red run. On the
  console the figures to quote are the last ones printed, the `▶ results (result bundle): …` line and the
  failed tests' names under it; a `⚠︎ xcsift counted N failed tests; the result bundle records M` line
  marks a run where the two disagree, and names the test runner's relaunch when the raw log records
  one (xcsift counts the old process's results beside the reruns'). Under the results, `⚠︎` lines name
  the warnings passed tests recorded (an assertion of the other test framework under `limited`
  interoperability), each relaunch of the runner, and each `-only-testing` selector that matched no test
  that ran. A genuinely missing test shows up as a diff of test *names*, not as a count delta.
- **Totals are not comparable across platforms or lanes.** How a parameterized `@Test(arguments:)` is
  counted is not stable across lanes (per argument on some, per function on others), and each platform runs
  a legitimately different set. To ask "did this test run on that platform", diff the executed sets taken
  from the `.xcresult` (`xcrun xcresulttool get test-results tests --path <bundle> --compact`), never from
  scraped console lines: concurrent clones interleave, so a scraped line can be split and vanish.
- **The summary reaches CI.** On GitHub Actions each run appends its summary to `$GITHUB_STEP_SUMMARY`
  (a section that would cross GitHub's per-step limit is cut with a *Truncated* notice), and its record
  feeds the pull-request comment (§ *The PR comment — one per commit, every test job*). xcsift itself
  writes `::error` / `::notice` annotations when `GITHUB_ACTIONS` is set. A service with no comment keeps
  the `build/TestSummary-<label>.md` files as artifacts.
- **Runner-local archive.** `--archive-results` copies the run's bundle, log and summary to
  `~/ci-results/<app name>` on the machine, with a 7-day retention, after the summary is written and red
  runs included. It suits a persistent runner; an ephemeral VM has no disk to archive to
  ([`build-and-commands.md`](build-and-commands.md) § *Runner-local results archive*). A bundle over the
  artifact upload's limit stays there only (§ CI, *Result bundle uploads*).
- **Don't hand-roll a wait on the log.** `xcsift` prints a `status:` / `summary:` block, never xcodebuild's
  `** TEST SUCCEEDED **`, so a `grep` loop for the latter waits forever. Wait on the run itself. Stop the
  **process**, not just the shell wrapping it: a killed shell leaves `xcodebuild` running, and two runs on
  one simulator starve each other into per-test timeouts unrelated to the change.

### Diagnosing a red run

**A failing snapshot's diff images and per-assertion precision live only in the result bundle**, never in
the log (`xcsift` reports a null `message`), so a CI snapshot failure is undiagnosable from CI output
alone. `armador test` writes a deterministic per-suite `build/TestResults-<label>.xcresult`; every CI
service ships it on its own terms. Read it with the `xcresulttool` commands in
[`build-and-commands.md`](build-and-commands.md) § *Snapshots: recording and diagnosing*. **For a hang**
(not a pixel mismatch), the raw `build/xcodebuild-<label>.log` plus the incomplete bundle's
`Staging/1_Test/Diagnostics/<Target>*/StandardOutputAndStandardError.txt` are the tools: the target
missing a "Test run with N tests … passed" line is the one that hung, and its `Session-*.log` shows which
test *started* but never emitted a pass or fail.

**The summary is the index, never the evidence.** Triage starts from the downloaded artifacts — the raw
log, each red `.xcresult` and its failure's exported attachments — before any cause is stated. A red run
is read from its result
bundle, not guessed from the log (`Support/wow.md` § Tests). A hypothesis is tested on a developer Mac,
not by probes on a CI runner; a cause only the runner could confirm stays *inferred*.

## CI

Both CI services run the same lanes through the same mise tasks, so a lane cannot drift between them; the
lanes' tuning is in their plans, and the only flags a CI step adds are the build-once pair
(`--build-for-testing` / `--without-building` with `--test-products`; a build-for-testing run fails on any
build warning but the one armador lets through, which is where CI catches a warning the compiler will not
promote), `--clean` on build steps (an incremental build prints no warning for a file it already
compiled), `--archive-results` on a persistent runner, and `--xcodebuild via-tuist` where Tuist's test insights are wanted
([ADR-0005](../decisions/0005-xcodebuild-route-direct-or-via-tuist.md); the local default stays `direct`).
On the via-tuist route armador launches `tuist xcodebuild test --verbose --skip-quarantine …`
(`--skip-quarantine`, because a quarantined test skipped by Tuist could turn a red run green, and armador
owns the verdict); the log tee, the result bundle, xcsift, the summary and the verdict stay armador's, and
armador redacts presigned-URL values (`X-Amz-Signature` and its siblings) as the line streams
([`build-and-commands.md`](build-and-commands.md) § *The xcodebuild route*). Every test job starts with
`mise run machine` (§ *Pin CI Xcode*). The tests of armador itself run in armador's own repository.

### CI time budget

**No time limit on a job or step of a persistent self-hosted runner.** A step killed by its
`timeout-minutes` or by a cancel is signalled only at its top shell, so `mise` → `armador test` → `tuist`
→ `xcodebuild` never see the signal, and the app and the UI-test runner, launched by the system's test
service, keep going too; on a single runner the next job then starts underneath them. Limits meant to bound
a hang cause the very contention they were meant to prevent. So every workflow's `concurrency` group uses
`cancel-in-progress: false`, and no CI step cleans up. A run that must stop is cancelled by hand, and the
owner then runs `armador test-cleanup` on the runner (`--dry-run` first) — a hand-run tool in no lane.

What bounds what:

- **A single hung test** — Apple's per-test allowance. Every plan sets `testTimeoutsEnabled` with a 120 s
  default and a 300 s maximum (§ *One `xcodebuild test` chokepoint*), so the test runner kills that one
  test, captures a spindump, reports it red and goes on.
- **A run stuck outside any single test** (a boot, an install, a build, xcodebuild between tests) — an
  **alert, not a kill**. While `armador test` runs, in every mode (`--build-for-testing`,
  `--without-building` and each child run of `test-parts` included), it polls its raw log every 30 s; when
  the log has had **no new line for 10 minutes** (`LogStallDetector.threshold`, a fixed constant — no flag,
  no variable), armador prints a `⚠︎ stall:` warning naming the run, the minutes of silence and the log's
  last line, and on GitHub Actions also writes a `::warning` annotation. One silence alerts once; the next
  line prints a `▶ stall: … resumed` line and re-arms it. It kills nothing and never changes the exit code.
  **It posts no PR comment, so no test step needs `GH_TOKEN`**: a token in a test step's environment would
  reach xcodebuild, Tuist and every process they start, and the annotation already shows on the run.
  armador's own bounded waits stay as they are (the simulator boot's deadline, each `gh` call of the PR
  comment).
- **Everything else** — the CI service's own job limit (GitHub's default when `timeout-minutes` is unset),
  the platform's backstop.

**An ephemeral VM keeps its limits.** A hosted VM that no later build shares leaves nothing behind when it
is killed, so a per-build limit there is safe — but a fired limit can kill the VM before artifacts are
published, so the build ships no log or bundle. Size it from the slowest healthy build, and move it only
when a build fails on it.

**Measured durations are observations, not limits.** Record how long a healthy run of each step takes, in
the app's docs; that is what a stalled one is read against.

### The PR comment — one per commit, every test job

**ONE pull-request comment per head commit** summarises every test job that ran for that commit, across
workflows. Each test job ends with a step that runs `armador test-report --post --job-name "<the job's
name in the jobs API>" --job-status "${{ job.status }}"` (`--job-name` defaults to `GITHUB_JOB`;
[`build-and-commands.md`](build-and-commands.md) § *Test sessions and the session report*). For a job of a
called reusable workflow the jobs API's name is `<caller job name> / <job name>`, and armador matches it
exactly. The step runs with `if: ${{ !cancelled() }}` (it reports after a red test step too),
`continue-on-error: true` and `GH_TOKEN: ${{ github.token }}`, before the upload steps.

- **Bounded by armador itself.** The step needs no time limit (§ *CI time budget*), so the poster bounds
  its own worst case: each `gh` call is stopped at **6 s**, a merge is tried at most **three** times (waits
  1 s, 2 s), and a post makes at most 16 calls — the job-URL lookup, the PR lookup (a push), the comment
  list, a merge of up to 3 reads + 1 write, the re-list, a duplicate fold of up to 3 + 1, and up to 4
  duplicate deletes. The worst case, 16 × 6 + 2 × 3 = **102 s**, sits under the poster's **120 s** budget;
  the constants live on `CICommentPoster` (`worstCaseSeconds`, `postBudget`), and a test holds the worst
  case under the budget.
- **Layout.** Title `## CI results — <short sha> · <branch>`; a verdict line (✅ all jobs passed,
  ❌ `N of M jobs failed`, ⚠️ green with a flaky test or no run record), the flaky total and when it was
  last updated (UTC); an overview table, one row per job — verdict, `workflow / job`, attempt, tests
  (passed · failed · skipped · expected failures), flaky, **Test runs** (the wall time of the job's
  `armador test` runs, first run's start to last run's end — not the job's duration, which also holds
  checkout, install and builds), a log link; then one section per job, ordered by workflow then job name:
  a visible heading `### <workflow> / <job>`, a status line, then the job's runs as the session report
  renders them (one `<details>` per run).
- **One comment per commit, edited in place.** The comment is the one by `github-actions[bot]` whose body
  starts with `## CI results — <short sha>`. A job merges its section in: the body is split at the visible
  headings, its own section is replaced (or added), every other section is kept byte for byte, and the
  title, verdict and overview are regenerated from the sections' status lines. **A re-run job replaces its**
  **own section**, showing its new attempt (`GITHUB_RUN_ATTEMPT`); a job's records come from its own session
  (`<run>-<attempt>-<job>`), so a shared `build/` on a persistent runner never mixes jobs or attempts. The
  commit is the PR's HEAD sha — for a `pull_request` event it is read from the event payload, because
  `GITHUB_SHA` is the merge commit there. A push finds its PR by branch; a branch with no open PR gets no
  comment.
- **Concurrent jobs.** Before each write the comment is read again; if its `updated_at` moved, the merge is
  redone against the new body, up to three tries. GitHub has no conditional update for comments, so
  another job's write landing between that read and this write is overwritten — its section is then
  missing until that job is re-run. Two jobs that both create the comment are reconciled after every
  write: the newer comment is merged into the older and deleted (only the bot's own CI comments for that
  commit).
- **Size.** The body stays within 65,536 UTF-16 units: the posting job's section shrinks first through the
  session report's detail levels, then the other sections lose their details, largest first, down to
  heading and status line. No job's row is ever dropped.
- **It never fails a job.** Every problem is a `warning:` line and exit 0, and the step is
  `continue-on-error`. Off GitHub Actions it posts nothing. **A fork's PR gets no comment**: its token is
  read-only whatever the workflow asks.
- **Permissions.** Each calling workflow sets `permissions: {}` at workflow level and grants on its job
  `contents: read` (checkout), `actions: read` (the run attempt's jobs list, for the log link) and
  `pull-requests: write` (find the PR, create / edit / delete the comment), so a job added later starts
  with no rights. A called reusable workflow declares none and runs with its calling job's. A value spliced
  into the step's script goes through an `env:` variable, not a `${{ }}` splice.

### Result bundle uploads

**A job uploads a result bundle as an artifact only up to 200 MB.** A failed run's bundle is usually tens
of megabytes, but a runaway one (a UI run that kept every attempt's screen recording) reaches gigabytes,
and GitHub bills artifact storage by size and time. The limit is one constant,
`ResultBundleUploadPlan.limitBytes` (ArmadorCore), stated in the command's help; no flag or variable moves
it. A larger bundle is withheld and stays in the runner's results archive that
`armador test --archive-results` writes (§ Results, *Runner-local archive*), so on an ephemeral VM, which
archives nothing, a withheld bundle is not kept.

**The sizing step comes before each `.xcresult` upload step.** The shared task `mise run result-uploads`
(`armador result-uploads`, delivered to every app and not to a Swift package) takes the bundles the upload
step may ship, as explicit paths, never a glob: on a persistent runner `build/` holds other jobs' bundles
too. For each one it prints a line: passed to the upload, not produced by this run, or over the limit
with the archive path `~/ci-results/<app name>/<run number>-<attempt>/<bundle>`. Its contract with the
workflow:

- **Output `paths`** (`$GITHUB_OUTPUT`): the passed bundles, one per line, in the listed order; an empty
  value when none passed, which the upload step's `if:` tests to skip itself.
- **Step summary** (`$GITHUB_STEP_SUMMARY`): a *Result bundles* table, one row per listed bundle, written
  only when one is withheld.
- **Exit code**: 0 whatever it found, 2 only when no bundle is listed. It reports and never gates; the
  step still carries `continue-on-error`, so a failed sizing step skips the upload instead of changing the
  job's result.
- It reads the gathered facts for the archive root's app name, as `armador test` does; off GitHub the run
  directory prints as the placeholder `<run number>-<attempt>`.

The workflow steps are the app's own. A failed job's pair looks like this, the sizing step taking the
same `if:` as the upload it feeds:

```yaml
- name: Size test results (.xcresult)
  id: xcresult-sizes
  if: failure()
  continue-on-error: true
  run: |
    mise run result-uploads \
      build/TestResults-Unit.xcresult \
      build/TestResults-UITests.xcresult

- name: Upload test results (.xcresult)
  if: failure() && steps.xcresult-sizes.outputs.paths != ''
  continue-on-error: true
  uses: actions/upload-artifact@v7
  with:
    name: xcresult-unit
    path: ${{ steps.xcresult-sizes.outputs.paths }}
    if-no-files-found: warn
    retention-days: 3
```

A service with no step outputs (Codemagic) keeps uploading its bundles as before; the task serves GitHub
Actions.

### Pin CI Xcode

**Pin CI Xcode to the record machine.** Snapshot references are environment-sensitive, so CI must run the
**same Xcode and simulator runtime** as wherever the references were recorded, and every CI service moves
in lockstep with any local Xcode bump, or recorded references diverge. A macOS snapshot renders through the
host's AppKit, so a runner that verifies macOS references must also be on the record host's **macOS
release**: on another release nearly every macOS assertion mismatches — host skew, not a finding. Keep the
runner host and the record host updated together, and never re-record on a runner.

**THE BRANCH PINS THE XCODE, in `mise.toml` `[env]`; everything derives from that one line.** A host
carries several Xcodes, and `xcode-select` is a single global shared by every workflow and checkout on the
box, so a lane that reads it cannot state which Xcode it got. The version is pinned in the tracked file
(`XCODE_VERSION`, beside `SIM_OS_VERSION`); the path is derived once per machine, at install time, by
`armador xcode-pin` into the untracked `.env.local`, because the same Xcode sits at a different path on
every machine. The hook, the locator, its ambiguity rule and armador's refusal to run without
`DEVELOPER_DIR` are [`build-and-commands.md`](build-and-commands.md) § *The Xcode pin: `xcode-pin` and
`xcode-locate`* ([ADR-0007](../decisions/0007-armador-has-no-xcode-fallback.md)). Per service:

- **GitHub Actions** — **nothing** in the workflow. `mise install` runs first in every lane and writes the
  pin into `.env.local`; every later step is a `mise run …`, and every `mise run` renders `[env]`, so each
  task receives `XCODE_VERSION` and `DEVELOPER_DIR` from the pin. A cache key that hashes `mise.toml`
  carries the pin without a version segment of its own.
- **A service that selects the Xcode itself** (Codemagic's `environment.xcode:`) — that selector cannot be
  derived from mise, so it is a **necessary duplicate** of the pin. The first step discovers the image's
  selection (`/usr/bin/xcodebuild -version`, read before mise's environment applies — never a retyped
  literal) and passes it to `armador machine --service-xcode`.

**The tripwire: `armador machine`**, the first step of every test run and every release (`Support/wow.md`
§ Commands). It puts `XCODE_VERSION` and `SIM_OS_VERSION` against what the host answers — `xcodebuild
-version` under `DEVELOPER_DIR`, the runtime of every simulator platform of the app (iOS, visionOS, watchOS
and tvOS, as the default scheme's and the tests scheme's platforms list them; watchOS against
`SIM_OS_VERSION_WATCHOS` and tvOS against `SIM_OS_VERSION_TVOS`) installed for that Xcode, and a service's
own selector when given — and exits **5** naming both values on any drift; a green lane prints the pinned
Xcode and its path. It also stops a run whose SwiftFormat or SwiftLint is not the version armador names,
or whose generated way-of-working file or shared tasks differ from
what the running armador writes, the pinned one under `mise run`.

**The bump procedure** is one edit, one mirror and one install: change `XCODE_VERSION` (and
`SIM_OS_VERSION`) in `mise.toml`; change any service selector to match; install that Xcode and its
runtimes on every runner and on the record host (all on the same macOS release); run **`mise install`** so
the hook re-pins `DEVELOPER_DIR` in `.env.local` (CI does this itself, first step of every lane);
regenerate through mise (a shell opened before the move still exports the old `DEVELOPER_DIR`); then
re-record the snapshot corpus. Miss a step and the tripwire says which at the first step of the next lane,
rather than the references saying it later by drifting.

**A toolchain move re-records every reference slice** (iOS, macOS, visionOS, tvOS, accessibility): the drift
across one is anti-aliasing and text rasterization, plus any genuine OS behaviour change. A release
candidate and its release can report the same `CFBundleShortVersionString`, which the pin check cannot
tell apart — keep only the release installed. Before a bump, check that every runner offers the version:
on a self-hosted runner, install it first, then move the pin (a pin naming an Xcode the runner lacks fails
loudly at the lane's `mise install`); on a hosted service, set the selector to a documented value.
