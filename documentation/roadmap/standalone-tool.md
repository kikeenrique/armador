---
feature: armador as a standalone tool with a shared way of working
branch: main
---
# armador as a standalone tool

Archive: [`archive/standalone-tool/`](archive/standalone-tool/README.md) — the done items and log of every
merged branch.

The design, the decisions and each step's result are in
[the plan](../plans/extraction-and-shared-wow.md). This board holds the open work, in the
order it is to be done, and on whom each item waits; what is done is in the archive, and the items done
since the last rotation stand at the end until the next close-out rotates them. Item states are those of
[`ways-of-working.md`](../ways-of-working.md) § Roadmap item states.

## Open, in the order to do them

### 1. Ready in armador

Read in the code by laia-LLM; no app has reported one.

- [ ] `ready` **`sim-logs` and `crashes` on tvOS.** Each refuses `tvos` and says what it lacks: `sim-logs`
  the process name a tvOS app logs under, and `crashes` whether the crash reader finds a tvOS simulator's
  reports. No app has asked for either. Done when each does its work for a tvOS app.

### 2. CI

- [ ] `ci` **TASK-0013.77, in a run — the shared group has not met a tag push.** The change is under
  *Committed and not released*, with TASK-0013.78, the release task's wait for its turn; no tag push has
  met either. Done when a tag push shows the release workflow's first job running while CI's
  `build-test` is pending, or the reverse, and both get a runner; and when one where CI's job goes first
  shows `mise run release` name that job, wait past three minutes if the job lasts longer, and follow the
  release run without cancelling it. If the jobs starve again, the fallback is to skip CI's macOS job on
  the version's commit, whose tests the release workflow runs too.

### 3. The owner's decisions

Each with laia-LLM's recommendation.

- [ ] `owner` **This board is rotated under `TASK-0013`** when its work has no task pending and is
  ready to merge, as the shared rules set. Recommended: rotate then, continuing the existing chunk,
  after its facts have reached the specs.
- [ ] `owner` **TASK-0013.95 — The trait-set warning with no catalog path still fails a test build.**
  The build is a build for testing. Reported by the session of an app with tvOS and visionOS, at the first release in the
  calendar shape and at 0.1.9; not seen by armador. Its tvOS and its visionOS build for testing exit 1 under
  `** TEST BUILD SUCCEEDED **`, with usable products: under `/* com.apple.actool.notices */` Xcode prints
  `warning: Could not get trait set for device <model> with version <version>` with no path before it,
  for a TV and for a headset model, and `AssetCatalogTraitSetWarning.matches` lets through only the form
  that starts with an absolute `.xcassets` path. The actool call compiles two catalogs of the app for the
  phone simulator, with the TV as the thinning device; the line is absent when the catalog is already
  compiled. Not known: whether the two catalogs are why the path is missing. So the exemption is no
  longer a watch's alone, which the [gotchas](../reference/gotchas.md) entry and the type's comment say
  it is. A test holds today that the form without a path is not the warning, so letting it through
  reverses a choice. Recommended: let the whole line without a path through too, since the model and
  version are still xcodebuild's arguments and any other actool warning keeps failing the build; the
  cost is that the line no longer has to name a catalog. Done when both forms pass a build for testing
  in a test, the pages say so, and the app's tvOS build for testing exits 0 on a cold catalog.

### 4. In the apps

Proofs the apps owe, one item per change. What *Committed and not released* holds reaches an app with the
next release; its steps are in [the conventions](../reference/app-conventions.md) § Upgrading from 0.1.9.
What an app's session reports was not seen by armador.

- [ ] `blocked` **TASK-0013.82, in the apps — Each app's pin bump passes the stricter check.** Waits on
  each app's pin bump: `swiftlint-config-check` refuses more. The second app and a third app pass it today, by
  a trial of this checkout's build. The fourth app has not been tried: by its session's report it sets
  one rule's option, which the check refuses, and names one file out of a rule and four custom rules,
  which it allows; whether its `included:` list reaches all of its sources is not known. Done when
  `code-style-check` passes in each app at the new pin.
- [ ] `blocked` **TASK-0013.84, in the apps — Each app's two style scripts become the shared tasks.** Waits
  on each app's pin bump, where `mise install` replaces both files. By a trial of this
  checkout's build, a third app then passes, and the second app first regenerates its test-matrix page,
  which its own script does not check and which the released `0.1.9` calls stale too. The fourth app has
  not been tried. Done when `code-style-check` passes in each app at the new pin, and each step an app's
  former script had beyond the shared one runs in a task of its own.
- [ ] `blocked` **TASK-0013.85, in the apps — Each app pins the two style tools at the named versions.**
  Waits on each app's pin bump. By reading their
  `mise.toml`, the second app and a third app pin both already; the fourth app's pins are not known. Done
  when `mise run machine` passes in each app at the new pin.
- [ ] `blocked` **TASK-0013.81, in the fourth app — Its on-request plan becomes `OnRequest`.** By its
  session's report the app has such a plan under a name of its own, which `check-test-plans` now
  refuses. Waits on the app's pin bump. Done when `check-test-plans` and `test-matrix --check` pass there, and a run of the
  plan prints the `▶ screen capture:` line, which no run has shown yet.
- [ ] `blocked` **TASK-0013.86, in a run — No tvOS release step has run in an app.** Waits on the fourth
  app, at a pin that carries the change. Done when `mise run release-all --trial --platforms tvos` passes
  there, first with `--skip-validate` and then with validation, and then a real upload by the owner. Only a
  run settles: whether the archive for `generic/platform=tvOS` works through `tuist xcodebuild`; whether
  automatic provisioning needs a registered Apple TV; whether altool takes a tvOS `.ipa` with no platform
  flag; which export types a tvOS archive accepts; whether a Top Shelf extension exports under automatic
  signing; and whether that app's tvOS target sits on its default scheme.
- [ ] `blocked` **TASK-0013.90, in a run — No tvOS snapshot has been recorded or checked in an app.** Waits
  on the fourth app, at a pin that carries the change. Done when one module is recorded there with
  `snapshot-record <Module> --tvos` and verified, and the app's `test-matrix` page is regenerated. Only a
  run settles: whether that app's snapshot library builds and renders for tvOS; how its canvas helper names
  references, and whether the `tvos` slug is free; whether a render without a host app is the same each
  time on a tvOS simulator; whether the record mode reaches a tvOS test process; and whether its
  accessibility snapshot library supports tvOS.
- [ ] `blocked` **TASK-0013.91, in a run — No tvOS app has been run or captured through armador.** Waits on
  the fourth app, at a pin that carries the change. Done when `armador run tvos` launches its app and
  `armador shot tvos` writes a picture there. Only a run settles: whether `simctl install`, `launch` and
  `terminate` work by UDID on an Apple TV simulator; whether `simctl io screenshot` writes the composited
  screen; whether the product is found for an app whose target and product names differ; whether the
  gathered bundle id is the tvOS app's; and whether the light reset works on tvOS, since by that app's
  session's report its tvOS UI runs had no reset before them.
- [ ] `blocked` **TASK-0013.93, in a run — No tvOS or visionOS canvas of `showcase` has run in an app.** Waits
  on the fourth app for tvOS and on an app with visionOS, each at a pin that carries the change and with a
  Showcase flow that builds for the platform. Not seen either: the code that runs `showcase` changed for the
  iOS and the Mac canvases too, and none of them has run since. Done when `armador showcase tvos` and
  `armador showcase visionos` each write a run folder there and its pictures are looked at, and when one iOS
  canvas and the `macos` canvas run in an app at a pin that carries the change, with pictures as before.
  Only a run in a tvOS app settles: whether a tvOS simulator takes `simctl ui <udid> appearance`, since one
  that refuses it fails the canvas before its flow; the size and the scale of an XCUITest capture there,
  which a 1x picture and a shape check need; and whether the native pictures are too large to commit.
  Only a run in a visionOS app settles: whether the app's own screenshot, a render without the glass and
  the room, is worth keeping as a showcase picture, where `armador shot visionos` shows the composite but
  reaches no state past the first screen by itself; and its size and scale. On both: whether the
  simulator accepts the status bar override, which is not sent there today.
- [ ] `blocked` **A third app's migration**, after the second app's: it pins a published
  armador, runs `support-write`, adds the four test kinds, its test plans and `@.armador/wow.md` in its
  `AGENTS.md`. The app armador came from is out of this item by the owner's decision, recorded
  under *Done since the last rotation*. The third app has pinned `0.1.8`, and its session reports from
  its own runs, which armador has not seen, that `code-style-check`, `docs --check` and the three
  commands that close this item pass there, with four test plans on iOS. Left there, by the same report:
  the Mac's capture, its Logic, Snapshot and Accessibility tests. It has since released for iOS and the
  Mac (a done item below); which of the Mac's stages remain is not known here. It has pinned
  `0.1.9` in a commit of its own, and by its session's report its three `identifier_name` exemptions
  for `x` and `y` are deleted with `code-style-check` passing, `generate`, `machine` and
  `test-preflight` pass, and its Logic plan passes on iOS and on the Mac; its other plans were not run
  again. Its remarks on the Mac, from its agents' reports: a failed UI test attaches the app's
  accessibility tree, the Apple menu's recent items included, which the configuration that stops screen
  capture does not prevent; and a window's screenshot shows what lies behind its rounded corners. Neither
  is judged by armador. Done when
  its `machine`, `check-test-plans` and `test-matrix --check` pass with its Mac stages done.
- [ ] `blocked` **The warm and the link check of `generate` are not seen in a run.** `v0.1.7` brings them,
  and the second app and a third app are at a later pin, as their sessions report. Waits on a run in an app:
  `mise run generate --install --warm --generate` in a checkout whose package
  cache was really emptied should stop on the links first and, after the hand step, end with the
  workspace linking the binaries the warm stored. An app whose `Tuist/` folder is not at the root also
  settles that its checkouts sit in that folder's `.build/checkouts`; if they sit elsewhere, the check
  finds nothing and passes in silence. A third app's session reports it has not met such a run.
- [ ] `blocked` **A parallel run that really fails is not seen through `armador test`** since
  TASK-0013.58, which `v0.1.7` brings. Waits on such a run in an app at that pin or later. Done when its
  closing xcsift block counts the failure and armador prints no line saying that xcsift and the result
  bundle disagree. A third app's session reports failing Mac UI runs by its agents whose logs it did
  not read and whose result bundles are gone, so they settle nothing.
- [ ] `blocked` **Two things of the watch slice no run has shown.** A cold boot of the pair by armador
  (both devices were already running in every run seen), and `sim-reset watchos` on a phone an iOS UI
  run left with a synced configuration. Waits on a run of the second app that meets them. Met there
  instead, as that app's session reports: `sim-reset watchos` refused a watch paired with another
  phone, naming both phones and saying armador never unpairs; pairing again by hand cleared it. Done when
  a run shows both.
- [ ] `blocked` **TASK-0013.10 — What remains of UI tests written with Swift Testing.** Never
  seen in a run: a Swift Testing UI test failing under `complete`, `strict`, the runner-relaunch lines,
  the stop on a UI-test runner an earlier run left, and the `-only-testing` line for a selector that
  matched no test. Waits on the apps' UI runs that reach each case. Seen in a run, in an app:
  `testInteropMode: complete` made an `XCTFail` and an `XCTAssertEqual` inside a Swift
  Testing test fail it (exit 65, with file and line), while an XCTest class in the same plan passed as
  before; without the setting the run passed and armador listed the warnings, two of one test under a
  `Runtime Warning` node named "Multiple Runtime Warnings". The second app's session reports that its UI
  tests are Swift Testing suites, and that a macOS UI run under `NoScreenCapture` passed with no screen
  recording in its result bundle. A third app's session reports, from an agent's account alone, one Mac
  run with a wrong selector where no test ran, in four seconds; what armador printed and its exit status
  were not reported. Upstream, to report to xcsift's maintainer: after a runner relaunch it counts the old
  process's failures beside the reruns'; it loses an automation failure's message, file and line;
  its summary says "warnings: 0" on a run whose bundle records a runtime warning. Done when each case is
  seen and the three are reported.
- [ ] `blocked` **TASK-0013.69, the warning's clause — It rests on one console's entry names.** The clause of
  the disagreement warning that says how many failures are runners reads the entry names one app's console
  showed, no result bundle having been read. Waits on a run in an app whose test runners fail, with its
  result bundle kept; done when the names in that bundle match.
- [ ] `blocked` **TASK-0013.59 — `armador test` did not end after xcodebuild refused the destination.**
  Reported by the second app's session from a CI run of its watch UI tests, not seen by armador:
  armador `0.1.6` on the hosted image with Xcode 27.3 booted a watchOS 27.0 simulator and its phone;
  `xcodebuild test` answered "Unable to find a device matching the provided destination specifier" for
  that watch, no line followed, and the step stayed alive until the run was cancelled after about an hour
  and twenty minutes. The run's log is no longer on the service. Not known: which of two states it was
  in. Either xcodebuild had exited and a process it left behind held the log pipe, which no longer keeps
  the command alive (the fix is under *Released in `v0.1.7`*), or xcodebuild had not exited, and
  armador waits on it without limit. Not matching either: the silent-run warning came after twenty
  minutes, where the code warns after about ten of an unchanged log. Why xcodebuild did not see the watch
  is not known, and nothing shows it is armador's doing: that session reports that the developer folder's
  permissions were already right and that xcodebuild offered simulators of that runtime, so neither cause
  it had tried holds. It also reports a later watch UI run on the same armador and Xcode, with a newer
  watch runtime, where xcodebuild accepted the watch, the build failed for a reason of the app, and
  armador ended with xcodebuild's exit code after about a minute: the wait did not come back. Decided by
  the owner: armador does not end a run on xcodebuild's destination error, and the silent-run warning
  stays as it is. Waits on a future run of this kind. Done when the list of live processes during the
  silence says which state it is; that list has to be taken while the test step still runs, since a later
  step finds its processes already ended.

### 5. Waiting on something outside

- [ ] `blocked` **The Accessibility lane on tvOS.** The plan leaves tvOS out, since whether an accessibility
  snapshot library supports it is not known. Waits on the fourth app, whose snapshot run settles it for its
  library (TASK-0013.90, in a run). Done when an accessibility reference is recorded and verified on tvOS, or
  when the conventions say the lane stays without it.
- [ ] `external` **TASK-0013.79, the version list — `mise ls-remote` ended one release behind.**
  Reported by a third app's session from its own runs, not seen by armador: after the release of `0.1.9`
  the list for armador still ended at `0.1.8`, also after `mise cache clear`, while `mise install` with
  the pin fetched `0.1.9`. Why is not known, and nothing shows it is armador's. Done when its cause is
  known, or when the list is seen to end at the version last released.
- [ ] `external` **CI's Linux tests on aarch64**, on an aarch64 Linux build of the pinned xcsift: until
  one is published, mise cannot install it on `ubuntu-26.04-arm`, so `build-test-linux` runs on x86_64
  only. xcsift 1.7.6 publishes none. Done when that job runs on both.
- [ ] `blocked` **Two apps of one repository releasing separately** (a tag prefix). Waits on a repository
  that needs it; none does. Done when one releases that way.

## Done since the last rotation

### Committed and not released

- [x] **TASK-0013.94 — `mise run release` computes its version when none is typed.**
  Decided by the owner: with no version the task computes it, and a typed one still wins. The year and the
  month are UTC's, as in an app's version; the counter is one past the month's highest tag, or 100; and a
  release that stopped after its version's commit or its tag keeps its version when run again. The answer
  comes from a new option, `armador version --next`, so `armador version` now runs in a Swift package and
  without the gathered facts. A month that ends between a stopped run and its rerun starts another release;
  what that does is in [releasing](../reference/releasing.md) § The flow. Seen: logic tests for the rule, tests
  that run the built `armador` in a Swift package with tags, and the task's syntax checked. Not seen: no
  release has run with a computed version.
- [x] **The apps' UI-test tasks call `sim-reset`, or neither command.** Closed by the owner's decision, on a
  search by laia-LLM of the tracked files, pages left out, of the three apps that pin a published armador:
  no task or workflow calls `sim-erase`. One app calls `armador sim-reset` in its iOS UI-test task and in
  its UI-test workflow for the watch; the other two call neither command, and their UI tests run through
  `armador test`. The app armador came from is out of this, as for the migration. Not seen: a UI run after
  the light reset in each app; a test that turns flaky there needed the full reset and gets `--full`.
- [x] **TASK-0013.87, the export's message — After two lone archives it names the archive that exists.**
  Each lone `archive` rewrites the one version record, so after archives of two platforms the `export` of
  the first looked for its archive under the second's build and stopped with "No archive at" alone. Decided by
  the owner: the one record stays, and `export` gains no option. The error now names the platform's archive
  found under another build, the one with the highest build when there are several, and
  `mise run archive <platform> --build <the record's build>`, and says that this archives again from the code
  as it is now; with no other archive the message is what it was. How it works is in
  [`testflight-delivery.md`](../specs/testflight-delivery.md) § The single steps. Read in the code by
  laia-LLM: `archive --build` files the archive under that build and records it, so the `export` after it
  finds it; the marketing version is computed anew unless `--marketing` gives it. Seen: logic tests for an
  archive found under another build, several, none, a trial's own folder, the Organizer's dated folders and
  the text. Not seen: the message from an `export` run in an app, nor the command it names run after it.
- [x] **TASK-0013.93 — `showcase` has a tvOS and a visionOS canvas.**
  Decided by the owner: `showcase` photographs tvOS and visionOS apps too. The canvases `tvos` and `visionos`
  have no device orientation, so they select the plan's `Window` configuration, and each runs on the simulator
  every other command of its platform uses. The code took "no orientation" for "the Mac" when it chose the
  scale, the appearance, the status bar and the boot; the two are separate now. The status bar is overridden
  on iOS only, and the appearance is pinned on iOS and tvOS; visionOS has no Dark Mode. The scale of a capture
  there is not known, so both canvases keep native pictures and check no shape. `showcase all` runs them in
  an app whose default scheme builds for their platforms. An app's plan does not change. A limit read in
  [the gotchas](../reference/gotchas.md): on visionOS no XCUITest capture shows the spatial composite, so the
  canvas shows the app without the glass and the room, and armador does not refuse the single pixel a flow
  that photographs the screen gets there. How it works is in
  [`build-and-commands.md`](../specs/build-and-commands.md) § Run, screenshot, inspect. Seen: logic tests for
  the device, the test line, the selection with each platform declared or not, the status bar, the
  appearance, the scale, the folder and title, and the README. Not seen: either canvas run in an app. What is
  left is in section 4.
- [x] **TASK-0013.92, the rotation — `roadmap rotate --directory` takes an absolute path.**
  Read in the code by laia-LLM: `roadmap rotate` joined an absolute folder to the repository root, so it found
  no board there, stopped and wrote nothing. It finds the folder as `roadmap show` does now, fails on one that
  does not exist with the same line and exit 1, and re-points the links to a finished board by the folder's
  path from the root. The heading of `roadmap show` said `documentation/roadmap/` whatever folder it read; it
  names the folder typed. Seen: tests that run the built `armador` on a finished board with the folder typed
  both ways, as a dry run, and for the heading and the missing folder. Not seen: a rotation written with an
  absolute folder.
- [x] **TASK-0013.90, the reference table — It names the slugs it does not know and the app's platforms only.**
  Read in the code by laia-LLM: a reference whose slug was not known was counted as an iOS device canvas in
  silence, so a misspelled slug, or `-tvos` in an app without tvOS, hid there; and the macOS and visionOS
  columns were printed for an app without those platforms. Each platform but iOS has its column and count only
  in an app that tests on it now. A reference that ends in what reads as a platform's slug and has no column is
  still counted as a device canvas, so the columns add up, and a line under the table names the slug, its
  module and the count. Chosen by laia-LLM, open to the owner's revision: a line on the page and no failure,
  since a name with no slug is legitimate and a case may end in such a word; and a slug two letters or more
  from every platform's name is not found. An app without macOS or visionOS regenerates its page
  ([the conventions](../reference/app-conventions.md) § Upgrading from 0.1.9). Seen: logic tests for the table
  on five sets of platforms, the line, and the words that are no slug. Not seen: the page of an app.
- [x] **TASK-0013.87, the validation's arguments — The `altool` form stays, by the owner's decision.**
  `ValidateCommand.swift` passes `--validate-app --file <path>`, while `altool --help` gives
  `--validate-app <file>`. Decided by the owner: the form in use is kept, since it has validated the releases
  made. No code changes.
- [x] **TASK-0013.91, the crash reader's bundle ids — `crashes` passes its platform's only.**
  Read in the code by laia-LLM: the command asked for what the scheme installs without naming the platform, so
  for a scheme with an app target per platform it gave manzanero the bundle ids of every platform's app, where
  `sim-reset` gives its own platform's only. It names the platform now, and a scheme that installs nothing on it
  stops with a line that says so. Seen: a logic test over a scheme with an iOS app, its widget and a Mac app.
  Not seen: the command run in an app, nor what the extra ids changed in a receipt.
- [x] **TASK-0013.92 — The commands' help and `roadmap show` say what is true.**
  Seen by laia-LLM while comparing each command's help with its page. `armador roadmap show --directory`
  printed an empty report and exited 0 for a folder that does not exist, and for an absolute path to the real
  one; it now fails and names the folder, and the absolute path shows the board. `armador sim-logs --help`
  printed an error about a missing `build/armador.json` above the help, and so did every command that takes a
  platform, once the platform was typed, and `snapshot-record`; the help prints alone now. Every command's help
  listed all five platforms; each lists its own, from one definition that a test holds
  [the table](../reference/commands.md#the-platforms-each-command-takes) to. Read in that comparison: the
  platform check let `shot macos` and `sim-prep macos` through, the first as far as its build, though the page
  calls both refused; both refuse at once now. How
  it works is in [`build-and-commands.md`](../specs/build-and-commands.md) § Hard rules and § Style,
  docs, housekeeping. Seen: tests that run the built `armador` for the help of each of these commands and for the
  missing folder, and logic tests for the rest. Not seen: the shell completions.
- [x] **TASK-0013.91 — `run` and `shot` take tvOS.**
  Asked for by a fourth app's session: the app has four platforms and no task that launches its tvOS app on
  a simulator; it wants `run` first and screenshots after. The owner gave the go. Read by laia-LLM: one rule
  refused tvOS in `run`, `shot`, `crashes` and `sim-logs` together, while every step of `run` and `shot`
  after it already works by the simulator's UDID and the build's own settings. Each command has its own
  answer now, so `run` and `shot` take `tvos`, and `crashes` and `sim-logs` refuse it, each saying what it
  would need. watchOS is refused where it was. Two defects read in the same path are fixed for every
  platform. The built app was looked for as `<scheme>.app`; it is found now by the product's name and folder
  in its target's build settings, and the scheme's name is only the fallback. And the bundle id was that of
  the scheme's first app target whatever the platform; it is now that of the app the scheme builds for the
  platform. Chosen by laia-LLM, open to the owner's revision: on a simulator, a scheme that builds no app
  for the platform, or several, stops before the build and asks for `--bundle-id`, where the first app was
  taken in silence. `showcase` follows the same lookup when it ends a running instance. How it works is in
  [`build-and-commands.md`](../specs/build-and-commands.md) § Run, screenshot, inspect. Seen: logic tests
  for the rule on every platform and command, the refusals' texts, the product's name and its fallback, the
  bundle id of a scheme with an iOS and a tvOS app target, the build line on tvOS, and an app named as its
  scheme with one app target, whose path and bundle id are what they were on iOS, macOS and visionOS. Reported
  by the second app's session from its own run with a debug build of this change, not seen by armador:
  `run ios` and `shot ios` both ended with exit 0, resolved the iOS app's own product and bundle id in a
  scheme that also builds a watch app, asked for no `--bundle-id`, launched the app and wrote a picture
  of its first screen. That app's product is named as its scheme, so the run does not reach the case the
  name fix is for, nor a scheme with two apps for one platform. Not seen: a tvOS app run or captured, a
  product named unlike its scheme, and the stop that asks for `--bundle-id`. No test covers the `simctl`
  lines. What is left is in sections 1 and 4.
- [x] **TASK-0013.90 — The snapshot lane takes tvOS.**
  Asked for by a fourth app's session: the app has four platforms, and its Snapshot plan leaves tvOS out by
  its own helper's choice. The owner gave the go. Read by laia-LLM: `armador test tvos` already ran a
  Snapshot plan, and only `snapshot-record` had a closed list of platforms. It takes `--tvos` now, beside
  `--visionos` and `--macos`, one at most, and the choice is a type of its own with tests. A reference whose
  name ends in the `tvos` slug, after a hyphen or a dot, is counted as tvOS and no longer as an iOS device
  canvas. The matrix's reference table gains a tvOS column and count only in an app that tests on tvOS; the
  table of an app without it is the same to the byte. Three defects read in the same files are fixed.
  `snapshot-record` checked the platform against the default scheme while both passes run the tests scheme,
  so a platform on the tests scheme only was refused. A command line that `armador test` refuses was
  swallowed in the record pass, which then said that no reference had changed; it now stops the command. And
  the spec and a comment called `snapshot-record` the only path that records off iOS, which `test-record`
  does too. What an app provides is in [the conventions](../reference/app-conventions.md) § 3.2. The
  Accessibility plan is no part of it: whether an accessibility snapshot library supports tvOS is not known.
  Seen: logic tests for the flags, the labels, the refusal of two flags, the slug, a platform on the tests
  scheme only, and the table with and without tvOS. Not seen: any tvOS snapshot recorded or checked, and the
  command itself in an app, whose use of the right scheme and whose stop on a refused command line no test
  covers. What is left is in sections 1, 4 and 5.
- [x] **TASK-0013.67 — One run of armador's own tests failed once; closed without a cause.**
  Seen by laia-LLM: one `mise run test` ended with "Some test targets reported failures:
  ReleaseCoreTests (Swift Testing)" while the other test target's run passed. The failing test's name
  was not read from that run, and the next six runs passed with no change to the code; another session
  was building on the same Mac. laia-LLM later ran that target 30 times in a row, each beside a run of
  the other test target as load, and all 30 passed. Closed by the owner. Not known: which test failed.
  If it happens again, the failing test is read from that run's output first.
- [x] **TASK-0013.89 — `testflight` sends only a release's build, as `upload-all` does.**
  TASK-0013.75 left `testflight` sending any staged build, and the refusals and the pages named it as the way
  to send one made by hand. Decided by the owner: `testflight` is uniform with the others, and no armador
  command uploads or publishes a build made by lone steps. It now makes `upload-all`'s check for its one
  platform, with the same messages, which name `mise run release-all` and no other way. laia-LLM read every
  command that sends or files a build and found two more ways past the tag, both closed.
  `testflight --artifact <path>` sent any file, whose build nothing records: the option is gone.
  `publish-release` after a lone `archive` created the missing release tag itself, also with
  `--skip-github`, and `upload-all` then took that build for a release's: it now creates no tag and makes
  the same check before it writes anything. Chosen by laia-LLM, open to the owner's revision: the option
  removed and not kept for some files. Unchanged: the lone `archive` and `export`, for looking at a build or
  installing it, and `validate`, which uploads nothing. The messages of `export` and `validate` that said to
  run `release archive` or `release export`, which are no commands, now name the mise tasks (from
  TASK-0013.87); the upload's own is gone, since the check answers first. What is in it is in
  [`testflight-delivery.md`](../specs/testflight-delivery.md) § Staged artifacts and their builds. Seen:
  logic tests for each refusal and its text, and for a release sent later, one that stopped midway and is
  run again, and a step redone at the tag's commit. Not seen: either command in an app, nor the read of the
  tags from git, which no test covers.
- [x] **TASK-0013.88 — A target a plan disables fails `check-test-plans`.**
  Read in the code by laia-LLM: the membership rule counted an entry whatever its `enabled` said, so a target
  unticked in Xcode's plan editor ran in no lane while every lane stayed green. No app has reported one.
  Decided by the owner: a disabled target fails the check. It does in each of the seven plans, with one line
  that names the plan and the target and says what to do: enable it, or remove the entry if the target is
  gone; a test held back for a reason is skipped in its source ([the conventions](../reference/app-conventions.md)
  § 4.2). A run without building still leaves such a target out, for whoever runs before checking. Seen:
  logic tests for a disabled target in each plan, and for an absent key and `true`, which pass. Not seen: the
  check in an app, nor a plan file Xcode wrote, since this repository has none.
- [x] **TASK-0013.85 — armador names the style tools' versions, and `machine` holds an app to them.**
  Read by laia-LLM in the `mise.toml` files: armador pinned SwiftFormat `0.64.3` under a comment that
  said "at the versions the apps pin", while the second and a third app pinned `0.64.8`. By the report of
  the agent that built TASK-0013.84, the shared settings run with `0.64.3` over those two apps asked to
  reformat 121 and 51 files, and with `0.64.8` none, so the shared format file meant different things
  under different versions. armador's own pin moved to `0.64.8` first, by the owner's word. Decided by the
  owner: armador names the SwiftFormat and SwiftLint versions an app pins, and `machine` fails when the
  app runs another. Both are stated once in the code, and tests hold armador's own `mise.toml` and the
  conventions page to them. `machine` asks the tools on `PATH`, in a Swift package too, and exits 5 with
  one line per tool: what was found and where, what is wanted, and the line to write. Chosen by laia-LLM,
  open to the owner's revision: the match is exact for both tools, a later version refused too, where the
  rules said "or later ones"; `code-style-fix` refuses to run under another SwiftFormat, before it changes
  a file; `code-style-check` fails a first part of its own and still runs the rest. The rule is in
  [the conventions](../reference/app-conventions.md) § 1. Seen: logic tests for the match, each mismatch,
  a missing tool and the version's parsing; the three commands in armador's own tree, passing at the
  named versions and failing with older copies of the tools, and `machine` with neither tool on `PATH`;
  this checkout's `machine` in the second app and a third app, where the new check passes. The generated
  files differ there, as they must before the pin moves. Not seen: the fourth app, and the check in a CI
  run. The part left is in section 4.
- [x] **TASK-0013.86 — tvOS joins the release set.**
  Asked for by a fourth app's session: the app has four platforms, and nothing released its tvOS app. The
  owner gave the go. The default chosen: tvOS is released whenever the default scheme builds it, as
  visionOS is, with no flag to opt in, and `--platforms` narrows a run. `archive`, `export`, `validate`,
  `testflight`, `upload-all`, `publish-release`, `status` and `release-all`, its trial included, now take
  `tvos`, with iOS's steps and export types and tvOS's destination and names. One rule used to decide the
  release and the run commands together. They are two now; what the run and snapshot commands take on tvOS
  is TASK-0013.90 and TASK-0013.91, above, and watchOS is refused where it was. An app with tvOS on its tests scheme only
  does not release it and keeps its test-matrix column, and a checkout with no facts is still asked for no
  tvOS runtime. What an app provides is in [the conventions](../reference/app-conventions.md) § 3.2. Seen:
  logic tests for the platform list, the destination, the export types, the default, the paths, the staged
  artifacts, the steps of a release and of a trial on four platforms, and the refusals. `altool --help`
  names `appletvos` among its platforms, and the App Store Connect library has a tvOS case, which `status`
  now filters by. Not seen: any tvOS release step in an app (section 4).
- [x] **TASK-0013.84 — armador runs the style check itself, and no app writes those lines.**
  TASK-0013.82 left open that each app's `code-style-check` is a script of its own, so nothing held it to
  the shared format file or to the folders its fixer formats. Decided by the owner: armador runs both
  linters. `armador code-style-check` runs the generated-files check, the lint and format settings, the
  headers, the Markdown, the board, the test matrix, SwiftFormat and SwiftLint, every one even after one
  fails, and ends with a line per failed part. The paths, the settings and the exclusions are those of
  `code-style-fix`. It and the fixer are now shared tasks, for a Swift package too, so
  `swiftlint-config-check` no longer reads the app's task for its `--only-rule` list. Chosen by laia-LLM,
  open to the owner's revision: `tools` and a target's source folder outside the modules folder join the
  default paths; every custom rule, the app's own among them, runs over the manifests, and a rule leaves
  them out by its own `excluded:`; the Markdown part leaves out the frozen archive; paths typed narrow the
  run to the Swift parts; `commands-graph --check` and `manifest-check` stay with the app. What is in it
  is in [`build-and-commands.md`](../specs/build-and-commands.md) § Style, docs, housekeeping. Seen: logic
  tests for the paths, the argv, the rule selection and the outcome; armador's own gate through the
  command, which on the way failed in two parts at once and named both; the second app and a third app
  read with this checkout's build, where SwiftFormat and SwiftLint agree with each app's own script. The
  generated files differ there, as they must before the pin moves. Not seen: the tasks written into an
  app, the fourth app, an app with a `.swift-format` of its own, and CI's new `generate` step. The part
  left is in section 4.
- [x] **TASK-0013.81 — UI tests run on request have a plan armador checks: `OnRequest`.**
  Reported by a fourth app's session from its own runs at pin `0.1.9`: a seventh plan under a name of the
  app's own passed `check-test-plans` unread, and `test-matrix` counted it in the UI row. Confirmed in
  the code by laia-LLM, which also read there that `armador test` chose no capture configuration for such
  a plan, so each test would run twice, and a whole macOS run of it would record the desktop. Decided by
  the owner: the conventions name an optional plan for them, checked like the others. Chosen by laia-LLM,
  open to the owner's revision: the name; that the app names the launch argument, which has to be one the
  `UITests` plan does not pass; that `armador test` treats a run of it as a `UITests` run; that
  `test-matrix` gives it a note and no row; and that a plan under any other name fails, since none could
  be told from a misspelt one ([the conventions](../reference/app-conventions.md) § 4). The same report
  held three more points. `test-matrix` on a page that does not exist now says that the app writes it by
  hand first, where, and under which headings. It finds a `target(name:` call that a formatter broke over
  lines. The "No App Category is set" warning that stops a Mac build is a requirement on the app, now in
  [the gotchas](../reference/gotchas.md). Seen: logic tests for each rule and message. Not seen: any of
  it in an app.
- [x] **TASK-0013.80 — An older armador than the facts' names the shell, not the facts.**
  Reported by the second app's session, not seen by armador: after its bump to `0.1.9`, a shell opened
  earlier still ran `0.1.8`, whose stop advised `mise run generate`. When the running armador is the
  older of the two, the stop now says so and gives the remedy that worked there: a new shell, or
  `mise x -- armador …`; generating again comes last, for a checkout that does pin the older one. The
  same number with another suffix, or a version that cannot be compared, keeps the former advice. Seen:
  logic tests for each case. Not seen: the stop in a stale shell. A shell that still runs `0.1.9` or
  earlier prints the former text.
- [x] **TASK-0013.79 — The docs hint and `armador roadmap` hold in every app.**
  Reported by a third app's session from its own runs. The docs build ended with "Run: mise run
  docs-serve", a task only some apps define; it now names armador's own command, `armador docs-serve`.
  `armador roadmap` exited 1 on a board with nothing open that was not rotated, while the same work had
  tasks on another board. Read by laia-LLM: the shared rules rotate a board when its work is ready to
  merge, and the files do not say whether that work is open elsewhere, so the command cannot call it a
  fault. It is now a note that names the rotation, and the exit status is 0; an unknown `depends_on`, a
  cycle and a bad state tag still fail. Chosen by laia-LLM, open to the owner's revision. Seen: logic
  tests for the line, the note and the warnings. Not seen: either in an app. The version list of the
  same report is in section 5.
- [x] **TASK-0013.69, two loose ends — A disabled target is left out, and an empty run blames no filter.**
  Read in the code by laia-LLM. A run without building selected a target its plan disables; it is now
  left out, and the `▶ test targets:` line marks it as disabled in the plan. A run that armador itself
  narrowed and in which no test ran asked "filter identifier wrong?"; it now names the targets armador
  selected and what can empty them. Seen: logic tests for both. Not seen: either in a run. The third
  point is TASK-0013.88.
- [x] **TASK-0013.75 — A lone release step does not pass a hand-made build as a release's.**
  Read in the code by the agent that built TASK-0013.73, and confirmed by logic tests that failed against
  the former rules: after a lone `archive` and `export`, `upload-all` for one platform sent that build,
  and `publish-release <tag>` with the tag typed filed it under that tag. `upload-all` now sends only a
  build that a local release tag names, for one platform as for several, and refuses one that the version
  record says was archived from another commit than the tag's; the message names `mise run release-all`.
  `publish-release` refuses a typed tag
  that is not the recorded build's and names `mise run release-all <tag>`. Chosen by laia-LLM, open to the
  owner's revision: the tag decides and not a mark of which command made the archive, so no flag is
  needed. `testflight` came under the same check with TASK-0013.89, above. Still allowed: an `upload-all`
  after `--no-upload`, one platform per run or together, also when `HEAD` or the version record has moved
  on; and a step redone by hand with the tag's own version at its commit, whose uncommitted changes no
  check sees. `release-all` and its trial keep their steps and their tests. Seen in logic tests: each
  refusal and each of those uploads (`StagedRelease.check`, `ReleaseTag.toPublish`). Not seen: either refusal in an app, nor the
  read of the tags from git, which no test covers.
- [x] **TASK-0013.83 — CI judges the two pages a test reads.** `PinExampleTests` reads `README.md` and
  the conventions page, and a push that changed only those started no run. Both `paths:` lists of
  `ci.yml` now let the two through; `license`, `.gitignore`, `ThirdParty/` and the rest of
  `documentation/` stay skipped ([`releasing.md`](../reference/releasing.md) § The workflows). Seen: the
  file parses as YAML. Not seen: a run that such a push starts.
- [x] **TASK-0013.82 — An app follows the shared lint and format set, with four exceptions.**
  Reported by a fourth app's session, whose owner asked why no check failed: the app's paths, a rule's
  options, a default rule switched off, an option repeated in `.swift-format` and any `--disable` there
  all passed. Decided by the owner: an app's own files differ from the shared set in four ways only,
  each one visible, and anything else fails. The four are where the code is, custom rules of its own,
  stricter settings, and a named file out of one rule. `armador swiftlint-config-check` now prints each
  allowed difference and fails on any other with the shared value. It compares the options SwiftLint
  itself resolves, so a shorthand or an option a block drops counts, and it holds the paths to the
  source folders of the gathered facts, which it therefore needs. The app's `.swift-format` is judged by
  the same command, so no app's task changes. Chosen by laia-LLM, for the owner to confirm: a severity
  raised to `error` counts as stricter; a block that only repeats SwiftLint's default is refused; the
  app's format file may enable a further rule and exclude code that is not its own. The rules are in
  [the conventions](../reference/app-conventions.md) § 1. With it, a `markdown-check` run that fails
  ends on a line that says so. Seen: logic tests for the allowed and the refused cases; armador's own
  tree passes, with its two custom rules and its paths listed; a scratch lint file with allowed and
  refused settings had each listed or refused as meant; the second app and a third app pass, each with
  its paths as the only line. Not seen: an app with a `.swift-format` of its own, and the fourth app's files. The
  app's task file is TASK-0013.84, above; the part left is in section 4.
- [x] **TASK-0013.78 — The release waits its turn for the macOS image.**
  Read by laia-LLM in `mise/tasks/release/_default`: the task gave the tag's run three minutes to have a
  job `in_progress` or `completed`, and a job that waits behind the group of TASK-0013.77 is neither. With
  CI's `build-test` first in the group, and it has taken between two and a half and fifteen minutes, the
  task would have cancelled a healthy run, said that no runner had taken it, and built on the Mac. Decided
  by the owner: the release waits its turn. While another run has a job in progress on the `xcode-27`
  image, the task names that job once and its time does not count toward the three minutes; that wait ends
  at 30 minutes, with a line that names the job, and the Mac then builds as before. The three minutes add
  up over the polls that nothing explains. A `gh` call that fails in this wait no longer ends the release:
  the poll counts toward the 30 minutes. GitHub's REST page on workflow jobs lists `queued`,
  `in_progress`, `completed`, `waiting`, `requested` and `pending` as a job's statuses, defines none and
  does not mention concurrency; its page on concurrency calls the waiting job `pending`. Whether the API
  reports that is not known, and the task does not depend on it. Seen, with step 3 cut from the script and
  run under macOS's bash 3.2 against a scripted `gh` and `sleep`: a job that starts on the second poll is
  followed; three minutes with nothing on the image end in today's line and the Mac's build; 40 polls
  behind CI's job print the waiting line once and then follow the run; an image held past 30 minutes ends
  in its own line and the Mac's build; failed calls in four polls do not stop the release. `bash -n`
  passes on the script. Not seen: the step itself against GitHub, since no tag push has met it (section 2).
- [x] **TASK-0013.77 — The three macOS-image jobs take turns for a runner.**
  Read by laia-LLM in the runs' job lists: a release pushes `main` and the tag together, so CI's
  `build-test` and the release workflow's first job, both on the `xcode-27` image, are created within a
  second of each other. At `v0.1.0`, `v0.1.1`, `v0.1.2` and `v0.1.5` both got a runner. At `v0.1.3`,
  `v0.1.6`, `v0.1.7`, `v0.1.8` and `v0.1.9` neither did before it was cancelled. At `v0.1.4` neither
  did while both waited, and CI's got one under two minutes after the release's was cancelled. Sent alone
  afterwards, CI's job of `v0.1.6` and the release's of `v0.1.9` got a runner within seconds. A job
  alone is not always served: CI's rerun for `v0.1.3`, and one push of `main` with no tag, waited
  fifteen minutes for nothing. Why is not known, so the pair is a pattern and not a proven cause.
  Decided by the owner: the jobs never ask at the same time. `build-test`, `linux-musl` and `release`
  now carry one job-level concurrency group, `xcode-27-runner`, with `cancel-in-progress: false` and
  `queue: max`; the groups at the top of both workflows are unchanged. GitHub's page on concurrency says
  that a job waits as pending while the group is taken, that up to a hundred can wait with
  `queue: max`, first in, first out, and that `queue: max` is not allowed with
  `cancel-in-progress: true`, which the job's own block does not set. It does not say whether a pending
  job has already asked for a runner; the change rests on its not having done so. What a turn costs is
  in [`releasing.md`](../reference/releasing.md) § The group the macOS jobs share. Seen: both files
  parse as YAML. Not seen: a tag push with the group, so not whether the first job starts while CI's
  waits (section 2).

### Released in `v0.1.9`

- [x] **`v0.1.9` is released.** `main` and the tag were pushed together by `mise run release v0.1.9` on
  2026-12-25. On the first attempt of the tag's workflow run no runner took its first job, nor CI's macOS
  job of the same push; the owner cancelled the CI run after about two minutes and reran the release run,
  whose second attempt got a runner within four seconds and passed whole, and the task followed it.
  `release:notarize` then signed the macOS archive with the Developer ID, notarized it, smoke-tested it
  through `bin/armador` and published. The first `codesign` failed with "timestamps differ by 223
  seconds", and the task's own retry passed; why the times differed is not known. That much is from the
  owner's console and the runs' job lists. Seen by armador on GitHub: the release is published with the
  three archives and `SHA256SUMS`. The CI run of the version's commit stayed cancelled, so that commit has
  no green CI run on `main`; the release workflow's macOS job ran both test suites on it, and neither the
  style gate nor the documentation check. Reported by the Homebrew tap's session, not seen by armador:
  the formula is at `0.1.9`, the three archives match `SHA256SUMS` with their layout unchanged, and
  `brew test armador` passes on the owner's Mac; the Linux archives were not executed there. The items
  below shipped in it.
- [x] **tvOS, first slice, in a run.** Reported by a fourth app's session from its own runs at pin
  `0.1.9`, not seen by armador: `armador build` passes for `macos`, `ios`, `visionos` and `tvos`; the
  Logic plan passes through `armador test` on each of the four, on tvOS with 410 tests and 1 skipped;
  and a UI class of 4 tests passes on tvOS through a plan. Its app target's name differs from its
  product name and gave no trouble. The code is TASK-0013.71.
- [x] **TASK-0013.69, in a run — the narrowed UI run passes on an iPhone.** Reported by the second
  app's session from its own run at pin `0.1.9`, not seen by armador: a run of `armador test ios`
  on the iPhone with `--without-building`, `--test-products` and `-testPlan UITests`, no filter typed,
  printed the `▶ test targets:` line naming the iOS target and leaving out the two others as "not for
  ios", passed `-only-testing:` for that target alone, and ended with 20 passed, 0 failed and exit 0,
  with no runner error and no disagreement warning. Not run there at that pin: the iPad, the watch and
  the Mac.
- [x] **The full docs build runs in an app whose workspace scheme has no twin.** Reported by a third
  app's session from its own run at pin `0.1.9`, not seen by armador: `armador docs` built for the iOS
  Simulator, merged one module into `documentation/docc/merged.doccarchive` and ended "Completed in 132
  seconds", and `armador docs --check` passes. At `0.1.8` the same build failed on the scheme name, and
  then on the missing `documentation/docc/` folder; TASK-0013.64 and TASK-0013.66 answer the two.
- [x] **The release workflow's two macOS jobs run on Xcode 27.3.** Read by laia-LLM in the second attempt
  of the run for `v0.1.9`: "Build Linux musl" passed in about 14 minutes, the two Linux binaries then ran
  on their x86_64 and aarch64 runners, and "Build macOS and create the draft" passed in about 13. Both
  macOS jobs select Xcode 27.3 in the workflow (TASK-0013.52). The first attempt starved with no step run,
  as the runs for `v0.1.6`, `v0.1.7` and `v0.1.8` had; TASK-0013.77, above, is about that.
- [x] **TASK-0013.76 — The release sets the pin examples to the version it releases.**
  Read by laia-LLM in the tagged trees: `v0.1.7` and `v0.1.8` both told an app to pin `0.1.6`, because no
  step owned the examples and each was corrected by hand in a later commit. The owner decided that the
  release task sets them, in the commit that sets the version. `mise run release` now writes the version
  into the `README.md` pin line and the tag in the sentence above it, into the conventions page's pin
  line, and into the *Upgrading from* section of the version that page pinned, where "the next release"
  stood. It stops before the commit when a place does not name the version afterwards, and names the page
  and the place. A tag with a suffix leaves both pages alone: laia-LLM's choice, open to the owner's
  revision. Seen: the script's edit functions run on copies of the two pages for `0.1.9`, where those
  four lines changed and no other; a second run on the same copies, which changed nothing; the stop, with
  the README's pin line removed and with the upgrading line removed; the script's syntax check; and the
  guard, `PinExampleTests`, which fails when it expects another version. The lines ran for the first time
  in the release of `v0.1.9`: the version's commit carries both pages beside the version file, and in the
  tagged tree the README names the `v0.1.9` tag and pins `0.1.9`, the conventions' opening pins `0.1.9`,
  and the upgrading section reads "Moving the pin from `0.1.8` to `0.1.9` takes these steps". Not seen: a
  tag with a suffix, and the stop in a release. That a change to those two pages alone started no CI run
  is TASK-0013.83, above.

- [x] **TASK-0013.73 — `release-all` builds the tag at HEAD, whatever a lone `archive` recorded.**
  Read in the code by the agent that built the trial release (TASK-0013.72), never met in an app: a lone
  `archive` between `release-tag` and `release-all` replaces the version record, from which `release-all`
  took its tag. Nothing wrong was built in that state: the gate stopped the release, as its logic test
  shows, with one problem, "No tag v…: create it first with `mise run release-tag`", about a tag nobody
  had made and with advice that would have made a second one. The owner gave the go. With no tag typed,
  `release-all` now takes the release tag that points at `HEAD`, and prints one line when the record
  holds another version; several release tags there are refused by name; with none there, the record's
  tag is used as before. A typed tag still wins, the trial is untouched, and a lone `archive` writes what
  it wrote. Seen in logic tests: each of those choices (`ReleaseTag.resolve`), the lone-archive case
  failing against the former choice. Not seen: any release run, nor the read of the tags at `HEAD`, which
  no test covers.

- [x] **TASK-0013.74 — Two fixes of the app armador came from are ported.**
  Read by laia-LLM in that app's recent commits, not run by armador; the owner approved both. Under
  `test-parts` every line of a run got the run's label in front, and GitHub reads a workflow command
  only at the start of a line, so the stall alert's `::warning` and xcsift's `::error` and `::notice`
  made no annotation; a line that starts with `::` now passes unchanged. A showcase canvas whose flow
  the macOS UI preflight refused exported the bundle an earlier run had left, printed a green tick and
  rewrote the canvas's folder; it now exports only when the canvas's run record changed across the
  flow and the bundle exists, and otherwise prints one warning, leaves the folder alone and fails with
  the flow's own error. A red flow that did start still exports what it reached. That app's commits
  report its tests green, and as not verified an annotation on a real GitHub run and the locked-Mac
  case live. Seen here in logic tests: the lines that pass, which failed before the fix; the decision
  and its two warnings, which failed against a decision that always exports; and the read of one
  label's record. Not seen: a GitHub run with an annotation, and a showcase refused by the preflight;
  no test covers the call in the showcase run.

- [x] **TASK-0013.69 — A UI run without building tests only the plan's targets of its platform.**
  Reported by the second app's session from its test gate on `0.1.8` and from its files, not seen by
  armador: a products bundle holds every platform's UI-test runner, and a run without building made
  xcodebuild try to install them all on the one device; the other platforms' runners failed to
  install under three different wordings, every real test passed and the run exited 65, three times,
  with xcsift counting 0 failed tests and the result bundle 2. `-only-testing:` with the platform's
  target made the same bundles pass. A run that builds showed no install error on iPhone, iPad and
  Mac; why the two differ is not known, nor what the watch does. Decided by the owner: armador fixes
  it. A run without building that names a plan and has no typed `-only-testing:` now gains one for
  each of the plan's targets that the gathered facts mark for its platform, and prints which it
  selected and which it left out (`PlanTargetSelection.decide`). It adds nothing when the caller
  typed a selector, when the run builds, when every target is for the platform or when the plan
  or the facts cannot be read; it warns and adds nothing when the facts lack a plan target; and it
  stops with exit 64 before any device work when no target of the plan is for the platform.
  The added selectors count as typed for everything that reads them afterwards, the Mac UI
  preflight included. The disagreement warning says when the uncounted failures are test runners
  that could not be installed or launched. Seen in logic tests: every case, with the three-target
  plan on iOS, watchOS and macOS; the tests failed against a decision that changed nothing. Reported
  by the second app's session from its own run, with the owner's go there, not seen by armador: a debug
  build of armador that held the change, at that app's unchanged pin, ran the watch UI tests on the same
  bundle that had gone red three times on `0.1.8`, with no `-only-testing` typed. It printed the
  `▶ test targets:` line selecting the watch UI target and leaving out the other two, passed
  `-only-testing:` for that target to xcodebuild, and ended with 4 passed, 0 failed and 0 skipped, exit
  0, in about 51 seconds, with no runner error, no install error and no disagreement warning. That app
  then gathered its facts again with the pinned armador and its `machine` passed. The same on
  an iPhone is the item above, in a run.

- [x] **TASK-0013.72 — A trial of the whole release, under one version, tags and uploads nothing.**
  Decided by the owner, after both apps made a trial by parts before their first release and the
  third app's gave each platform its own build number. `release-all --trial` computes one version and
  build number, then archives, runs the app's audit task, exports and validates each platform, and
  stops: no tag is needed, the tree's state is not checked and the opening line says so with the
  commit built, and nothing is tagged, published or uploaded. Everything it writes sits in
  `build/trial/`, which no release step reads and the next trial empties; its archives stay out of
  Xcode's Organizer. A tag, `--no-upload` and `--skip-upload-check` are refused with it. One pure
  function decides the steps of a real run and of a trial (`ReleasePlan.steps`), and `release-all`
  runs that list for both. Seen in logic tests: the step lists, the wordings, the refusals and the
  trial's separate paths. Not seen: any run. The real `release-all` now goes through the same list,
  in the same order as before by a reading of the change, so an app's next release is its first run;
  the refusals at the command line and App Store Connect's answer to a trial's validation are unseen
  too.

- [x] **TASK-0013.70 — The release tasks say four things they left unsaid.** Asked by the two apps'
  sessions after their releases on `0.1.8`. `status` with no build adds that a build uploaded moments
  ago can take a few minutes to be listed. Each place an app's own task can run prints one line: it
  ran and passed, the app defines no such task so nothing was checked, or it was skipped and by which
  flag; before, an app without the task got no line. `archive` prints the version and build number it
  stamps and where they come from, the manifests' version settings never being the source; the
  conventions now carry the rule that the app's Info.plist references those settings, which the
  specification and the gotchas page already had. The releasing page and the commands page say that
  only `release-tag` and `release-all` refuse uncommitted changes to tracked files, that untracked
  files are not counted, and that the other release tasks do not look at the tree. Seen in logic
  tests: every wording. Not seen: any of the lines in a run of an app. What the work found besides is
  TASK-0013.73.

- [x] **TASK-0013.71 — A tvOS test run can go through `armador test`.** The owner gave the go because a
  fourth app, which builds for tvOS, is about to migrate. `armador test tvos`, `armador build tvos` and
  `sim-ensure`, `sim-prep`, `sim-reset` and `sim-erase` take a named tvOS simulator of the checkout, as
  for visionOS. The app declares `SIM_DEVICE_TVOS`, `SIM_DEVICE_TYPE_TVOS` and `SIM_OS_VERSION_TVOS`, a
  pin with no fallback; an app without tvOS declares nothing and sees no new requirement. A run is
  serial, on the one device. Every release, run and capture command refuses `tvos`, as it does
  `watchos`. The choices are laia-LLM's under the owner's go, open to the owner's revision
  ([the plan](../plans/extraction-and-shared-wow.md), step 11). Seen: the logic tests, and on this Mac
  the names `simctl list` gives the tvOS runtime and models and the `tvOS Simulator` destination in
  `man xcodebuild`. Not seen: any tvOS build or test run; no app with tvOS uses armador yet.

- [x] **A third app's first release went through armador's tasks, for iOS and the Mac in one run.**
  Reported by that app's session from the records the releasing session left, not seen by armador: on
  `0.1.8` and Xcode 27.3, `machine`, `release-tag`, the owner's push of the tag, then
  `release-all --platforms ios,macos` ended with exit status 0 the first time, with one version and one
  build number for both platforms, the GitHub Release with the `.ipa`, the `.pkg`, the dSYMs and the
  manifest, and both uploads answering "UPLOAD SUCCEEDED with no errors". `status` listed both builds
  as valid, the Mac's about a minute and a half after its upload. The owner installed both builds from
  TestFlight, as the owner said in that session. Nothing of the release was done outside armador's
  tasks. Before it: a trial by parts for each platform, all six steps passing; one
  `armador build macos --allow-provisioning-updates` with the owner's go, so that automatic signing
  made a profile with the iCloud capability; a private git remote added. That app's `postinstall` hook
  runs `support-write` without `xcode-pin`, because that command writes to its hand-written
  `.env.local`. The manifest armador wrote holds no team id, key id or secret, as that session read it
  now; what the console showed is not recorded. What the report asks of armador is in TASK-0013.70 and
  TASK-0013.72, above.

- [x] **The second app released again through armador's tasks, on `0.1.8`.** Reported by its session
  from its own run and logs, not seen by armador: iOS with the watch app inside and macOS, `machine`,
  `release-tag`, the owner's push of the tag and one `release-all` of 13 minutes 25 seconds, every step
  passing the first time: archive, the app's audit task, export and validate per platform, the GitHub
  Release, the app's upload check and both uploads. `status` showed both builds valid about two
  minutes after the last upload, after one "No builds found". The `.ipa` holds the watch app and its
  widget. In the console log the key id, the issuer id and the team are masked and no private key text
  shows; home-directory paths are printed in full in the summary. The closing summary was true.
  Nothing was done by hand outside armador's tasks. Its test gate before the tag is TASK-0013.69.

- [x] **The app armador came from is off this board until the owner says its work starts.**
  Decided by the owner: its migration and its upgrade steps are closed here, and armador's session
  sends it nothing until then. What stood when it closed: it runs its own copy of armador inside its
  repository; it was told what `v0.1.4` and `v0.1.5` ask (armador's session sent it, and that app's
  session answered), the commit and docs rules among them, and nothing later; armador's session saw
  its pending merge still open; its layout has no `Workspace.swift`, untried with the scheme files.
  When it starts: a pin of a published armador, deleting its copy, the steps of every release since
  `v0.1.3` (the conventions' upgrading sections), then a real run.

- [x] **The second app adapted to the commit and docs rules**, as its session reports and armador has
  not seen: its docs root is the lowercase `documentation/`, and its boards carry ids. A third app's
  session reports the same of its boards.

- [x] **The second app took the steps `v0.1.4` to `v0.1.8` ask of it**, in the commits that bump
  the pin (conventions § Upgrading from 0.1.3 to § Upgrading from 0.1.7). It has taken those
  up to `v0.1.6` and the lint steps of `v0.1.8`, as its session reports and armador has not seen. For
  `v0.1.8`: its `only_rules` list is deleted and its `code-style-check` passes (*Released in `v0.1.8`*,
  below). For `v0.1.7`: its local runs on that pin passed, and its steps are not reported one by one. For
  `v0.1.6`: `docs --check` passed there with the released binary on its seven modules, its own
  package docs task is gone, and its `privacy: .public` marks are removed with no `.private` needed. For
  the two before: its upgrade steps pass, `test-matrix --check` included; every public symbol carries
  `///`, no `switch` over its own enums has a `default:`, its fixtures are read from `#filePath`, every
  source has its header, and its package modules and its two app modules have DocC catalogs. Seen by
  armador's session in that app's checkout: its own project targets compile in Swift 6 mode and its
  package manifests declare a Swift 6 tools version. Reported by the second app's session after its
  move to `v0.1.4`: `sim-reset watchos` uninstalled the watch app, its widget and its UI-test
  runner, and the iOS side on the paired phone; a device already booted got no boot
  call; the shared formatter settings reformatted most of its sources in a commit of its own, after
  which its style check and its unit, snapshot, accessibility and iPhone UI suites pass. The refusal
  of a watch paired with another phone was met later, in `sim-reset watchos` (section 4). Not reported
  from a run there: the grouped runtime warnings in a watch run and the retry-flag refusal. The item
  waited only on the app armador came from, which the owner has taken off this board (above).

- [x] **TASK-0013.68 — The Mac's readiness for a UI run can be asked alone.**
  Reported by an app's session, not seen by armador: a delegated agent met the macOS UI preflight's
  refusal, understood it, and still tried four times in about 13 minutes; the session that had delegated
  the work learned of it from the agent's final report, the owner later still, and that session then
  started a fifth real run only to learn whether the Mac was unlocked. Mac code and Mac UI tests were
  committed there as unverified on the Mac. The agent's brief said nothing of a locked Mac, and every
  run there was piped, so nobody read armador's exit code. Decided by the owner: a command that gives the
  verdict alone, and a shared rule. `armador test-preflight` runs the check `armador test` runs before a
  macOS UI run, through the same code, prints its lines, and exits 0 when a run would start and 75 when
  it would be refused; it builds and runs nothing. The shared rules (`Support/wow.md` § Tests) now say
  that a refused run is the Mac's state and is not retried, that it is reported at once, what goes on
  without it, and that the session asks with this command before it plans or delegates such work. Seen in
  logic tests: the exit status for no verdict, an ok, a warning, one stop and two, and the warning's
  wording for each command. Seen on armador's own Mac: in this repository the command stops with exit 1,
  since a Swift package has no app; in a throwaway app root with hand-written facts it printed
  `▶ preflight: ok — <user> on the console, screen unlocked, 1 of 1 display awake` and exited 0. Not
  seen: the command on a locked Mac, the command in a real app, and an agent following the rule in an app.

- [x] **TASK-0013.66 — The docs build creates the folder its merged archive goes in.**
  Reported by another app's session, from a run of armador's code with TASK-0013.64 in it, not seen by
  armador: `armador docs` got past `xcodebuild docbuild`, then `docc merge` stopped with "Missing
  intermediate directory" and exit 64, because that app has no `documentation/docc/` and `docc merge`
  does not create the parent of its output path. Before the merge, armador now deletes the old merged
  archive and creates its folder when it is missing (`DocsLayout.prepareMergedArchive(root:fileManager:)`),
  for the full build and for `--articles-only` alike. Seen in logic tests: a root with no
  `documentation/docc` gets the folder, and an old archive with a file in it is deleted while its folder
  stays. Reported by that session afterwards, not seen by armador: a full docs build with a debug build
  of this code ended with a merged archive and exit code 0. Not seen: the same with a released armador.

- [x] **TASK-0013.65 — The summary no longer says a build for testing fails on any warning.**
  Read by laia-LLM in the build specification: one warning is let through, the asset catalog tool's
  trait-set line, and a line outside xcsift's diagnostic shape does not count, so "any" was untrue. The
  note under the summary's *Build errors* heading, the specification's sentence about it and a gotchas
  entry on `armador build` now say "fails on a warning". The same words about `armador roadmap` stay:
  that command does exit 1 on any warning. Not seen: a summary of a real build-for-testing run with the
  new note.

- [x] **TASK-0013.64 — The full docs build names the workspace scheme as the app has it.**
  Reported by a third app's session at `0.1.8`, from a delegated agent's run, not seen by armador: the
  full build failed there because it asked for `<app>-Workspace (<app> Workspace)`, while that app's
  scheme is listed without the suffix; `armador docs --check` passed in the same checkout. Read by
  laia-LLM in the three checkouts' scheme files: the app armador came from, where the suffixed name
  works, has a scheme of that name in its project and another in its workspace; the third app, at the
  root with no `Workspace.swift` and automatic schemes off, has it in the workspace alone; so does the
  second app. Decided by the owner: the full build adds the suffix only when the gathered facts hold a
  project scheme of the same name, and passes `<app>-Workspace` otherwise
  (`DocsBuildInvocation.workspaceScheme(in:)`). Reported by the third app's session afterwards, not seen
  by armador: its full build passed `-scheme <app>-Workspace` and the docbuild step finished. Not
  proven: the suffixed name was not run with the change in the app that has both schemes, and the rule
  for when Xcode adds the suffix rests on that comparison of files. Not known:
  whether the second app's full build failed too.

- [x] **TASK-0013.63 — The shared lint file allows `x` and `y` as identifier names.**
  Decided by the owner: `identifier_name` in `.armador/swiftlint.yml` exempts the two coordinate names,
  and its shortest name stays two characters. A third app's three one-line exemptions, as that app's
  session reported, and those in the app armador came from, as laia-LLM read them there, were all for
  these names; neither is a run by armador. Seen with the pinned SwiftLint, in a child config whose
  parent is the shared file: `var x`, `let y` and `case x, y` pass, while `var z`, `case z` and `let a`
  still fail; an entry matches the whole name, so a too long name that holds an `x` still fails; a
  `disable:next` left above an `x` fails a strict lint as `superfluous_disable_command`; and an app's own
  `identifier_name` block replaces the shared one, the exemption included. The step for an app is in the
  conventions, § Upgrading from 0.1.8. Not seen: a run in an app.

### Released in `v0.1.8`

- [x] **`v0.1.8` is released.** `main` and the tag were pushed together by `mise run release v0.1.8` on
  2026-12-23. No runner took the release workflow's run within three minutes, so the task cancelled it
  and built the archives on the releasing Mac; the macOS archive is Developer ID signed and notarized.
  The release workflow's two macOS jobs did not run; they first ran on Xcode 27.3 for `v0.1.9`, above.
- [x] **The second app lints with the shared rule set.** Reported by that app's session, not seen by
  armador: at `0.1.8` it deleted its `only_rules` list, counted 3545 findings in 256 files, fixed them
  by hand as the owner decided, and its `code-style-check` passes with no shared rule switched off. It
  keeps about eighty one-line exemptions, the most for `discouraged_optional_collection` and
  `no_work_ids_in_comments`. Its remarks: `redundant_discardable_let`'s SwiftUI option does not cover a
  widget bundle's or a control's body; SwiftLint's own corrections for `trailing_closure` and
  `empty_count` changed the meaning of some lines and were undone by hand; an exemption between a doc
  comment and its declaration raises `orphaned_doc_comment`. It also reported 707 findings of
  `armador markdown-check` in its documents, three quarters of them in archived pages. As the owner
  decided, it fixed those of its living pages and its style check now runs the command on the pages git
  lists outside the archive, because a directory argument reads its subfolders and the command has no
  exclude option. Its agent instructions file passes too.
- [x] **TASK-0013.62 — armador shares the whole lint rule set.**
  Read by laia-LLM in the second app's lint file, not run by armador: that app passed
  `armador swiftlint-config-check` while it linted for four rules only, because the shared file held just
  four custom rules and the check accepted an `only_rules` list that named them. Now, as the owner
  decided, `.armador/swiftlint.yml` also carries the opt-in rules and the thresholds, moved out of
  armador's own root lint file. They are the rule set of the app armador came from, as laia-LLM
  compared the two lists; two custom rules of that app, on banned words and on `minimumScaleFactor`, stay
  its own. The check now fails on any `only_rules` list and on a shared opt-in rule under `disabled_rules`,
  naming the fix, and it reads the shared ids from the file it ships. It does not refuse a default rule
  under `disabled_rules`, nor a threshold set again
  ([the specification](../specs/build-and-commands.md) § *Style, docs, housekeeping*). Seen with the pinned
  SwiftLint: a child config gets the parent's opt-in rules and thresholds, its `only_rules` drops them
  without a word, and armador's own config enables the same 169 rules as before. What the full
  set raised in the second app is in the item above.
- [x] **The owner keeps every shared lint rule after an app's first run of the full set.** A third app
  pinned `0.1.8` and reported 777 findings on sources the shared formatter had already formatted, most
  from `type_contents_order`, `multiline_arguments`, `switch_case_on_newline` and `attributes` (that
  app's session's report, not run by armador). The formatter preserves those layouts and the lint
  rules ask for them, as in the app armador came from, so they are fixed by hand in each app; a rule
  that fires on correct code is reported to armador as a false positive. That app then reported its
  `code-style-check` clean, with three one-line exemptions, all of `identifier_name` on the coordinate
  names `x` and `y`, and one gap between the two shared files: the formatter leaves a trailing comma in
  an array inside `@Test(arguments:)`, which `trailing_comma` then reports. The names are now
  allowed (TASK-0013.63); the comma is not acted on.

### Released in `v0.1.7`

- [x] **`v0.1.7` is released.** `main` and the tag were pushed together by `mise run release v0.1.7` on
  2026-12-23. The tag's workflow run stayed queued for three minutes with no runner taking it, so the
  flow cancelled it and ran `release:ci` on the releasing Mac: both test suites passed, the three
  archives were built, and the macOS one was signed with the Developer ID, notarized and smoke-tested
  through `bin/armador`; the two Linux archives were checked by contents and file type and not executed.
  Seen by armador on GitHub: the release is published with the three archives and `SHA256SUMS`. The
  release workflow's two macOS jobs did not run; they first ran on Xcode 27.3 for `v0.1.9`, above.
- [x] **The trait-set exemption is seen in a run of the second app.** Reported by the second app's
  session from local runs on `0.1.7`, not seen by armador: a watch build for testing of its UI test plan
  exits 0 with no error and no warning counted, prints the line as let through, and no longer says "No
  action log available"; on `0.1.6` the same command had exited 1 once. Its unit, watch UI and iOS UI
  runs on the phone and the tablet and a Mac build passed with no flaky test; its Mac UI suite was not
  run, and nothing has run on its CI with `0.1.7`. Neither the return after xcodebuild exits nor a
  reader that goes away came up in those runs.
- [x] **The documentation check passes on CI, and the pipe tests pass on Linux.** Seen by armador in
  the CI run of `main` that holds TASK-0013.57 to TASK-0013.61. The macOS job, on Xcode 27.3, passed
  `mise run docs --check` on the four modules; the step took about eleven minutes on a cold build
  folder, against about three on a warm one locally. The Linux job ran both test suites whole, the suite
  of a reader that goes away among them, so the code of TASK-0013.59 and TASK-0013.60 is tested there
  and not only compiled. The macOS job needed a second attempt: on the first, no hosted runner took it
  and the service cancelled it after fifteen minutes, with no step run.
- [x] **TASK-0013.61 — A build for testing passes over the asset catalog tool's trait-set warning.**
  Reported by the second app's session from one local run: `armador test watchos` on a UI test plan with
  `--build-for-testing` exited 1 with `errors: 1` although xcodebuild printed
  `** TEST BUILD SUCCEEDED **`, and the output also said "No action log available"; a plain `armador test`
  of the same plan exited 0. Read in that run's raw log and with the pinned xcsift: the log holds one
  warning, from Apple's asset catalog tool, "Could not get trait set for device <model> with version
  <version>", printed while it compiles the phone app's catalog with the watch as thinning device, and
  xcsift with armador's build flags (`-W -E`) counts it as an error. Now, as the owner decided, armador
  keeps that exact line away from xcsift in both passes of a build for testing and in `armador build`,
  `run` and `shot`, which carry the same flags; the flags stay, every other warning still fails, and the
  raw log is whole. The run prints the line as let through, and the run record and summary of
  `armador test` list it ([the specification](../specs/build-and-commands.md) § *Build once, test*
  *elsewhere*). The other message was a defect of armador: it asked every result bundle for its test log,
  and one that ran no test has none; a run that executes no test no longer asks. Tested with the pinned
  xcsift: the line alone passes, where it exited 1 with `errors: 1` before the change; beside a missing
  image's warning or a compiler's, the run still fails with that one error; and a run that tests still
  counts the line as a warning. Not seen: a run in an app. Not proven: that an app cannot remove the
  warning ([gotchas](../reference/gotchas.md) § *A watch build prints "Could not get trait set for*
  *device"*).
- [x] **TASK-0013.60 — A broken pipe is an error armador reports, not its silent end.**
  Seen in a probe: a second program that closes its input and stays alive, while the first prints a lot,
  ended armador with SIGPIPE and no message. Now armador ignores the signal in its own process, and its
  children still get it: swift-subprocess resets every child's signals, read in its sources for macOS and
  Linux. The first program is ended as a shell pipe ends it, or read to its end when there is a line filter;
  the second is waited for; and when both exit 0 with output left unread, the error names the second program
  and says that it closed its input before the end. That last case could pass as a success before. armador's
  own output piped into a program that stops reading is dropped, and the command goes on to its real exit
  code ([the specification](../specs/build-and-commands.md) § *armador's `Shell`* and § *armador output*).
  Tested with shell scripts: the probe, which ended the test process with signal 13 before the change; each
  outcome above; a second program that cannot be launched, which now ends an endless first one; a command
  fed filtered lines it does not read; a child that sends itself SIGPIPE; and a write to a pipe with no
  reader. By hand on a Mac: `armador --help` into `head -1` ends at once with status 0, and
  `armador measures --json` and `armador generate 2>&1`, piped into a program that exits at once, run to
  their end with status 0. The tests have since passed on Linux, in CI (above). Not seen: a real run
  where `tee` or xcsift dies midway.
- [x] **`armador test` returns when xcodebuild exits, even if a process it left holds the log pipe.**
  Part of TASK-0013.59. Read in the code: without a line filter, `Shell.pipe` joined its two programs with
  one OS pipe and waited for the second, which ends only when every holder of the pipe has closed it, so
  a process the first left behind kept the command alive with the exit code already read. With a filter,
  armador reads the first program itself, and swift-subprocess ends that read when the program exits. Now
  both forms do that, on every call without a filter: the direct route's test line and its build. What a
  leftover process prints after the exit is lost, as the owner accepted
  ([the specification](../specs/build-and-commands.md) § *armador's `Shell`*). Tested with shell scripts:
  a program that leaves a `sleep` holding its output and exits 70 is reported at once, where before it
  waited for the `sleep`; fifty thousand lines, a very long line, bytes that are not text and an
  unterminated last line arrive unchanged; and a second program that exits early still ends the first.
  A second program that closes its input while armador writes to it is TASK-0013.60, above. Not seen: a run
  where xcodebuild itself leaves a process behind.
- [x] **TASK-0013.58 — xcsift counts the results of a parallel run's clones.**
  Reported by the second app's session: xcsift 1.7.6 closed a parallel run that failed one test with
  `failed_tests: 0`, while armador's line from the result bundle counted and named it. xcodebuild prints
  the clones' results after `** TEST FAILED **`, and armador gave xcsift the log only up to that marker,
  because under via-tuist Tuist's debug lines follow it and one shaped like a diagnostic would fail a
  green build. Tried by laia-LLM with xcsift 1.7.6 on a saved log of a passing parallel run of that app,
  whose 92 clone result lines all follow the marker: the whole log counted 85 passed tests, and cut at
  the marker it gave no passed count; with one clone line changed by hand to a failure, the whole log
  counted 1 failed and the cut log 0. Now a test run's boundary also passes, after the marker, a line
  that is wholly one of xcodebuild's three result-block lines, and nothing else; a build's still passes
  nothing ([the specification](../specs/build-and-commands.md) § *On `armador test`*). The same three
  shapes, picked out of that saved log by hand, give the whole log's 85. Tested: both forms line by
  line, and the pinned xcsift on a written log whose clone block is followed by a Tuist line shaped like
  an error: the test-run form counts the failure and no error, the build form counts 0. Not seen: a
  parallel run that really fails, through `armador test`, in an app (section 4).
- [x] **TASK-0013.57 — armador's repository pins its Xcode and checks its own documentation.**
  The shared rules ask for `armador docs --check` before a documentation change is finished, and this
  repository could not run it as an app does: no `XCODE_VERSION`, nothing that loads `.env.local`, no
  task and no CI step. Now `mise.toml` pins the Xcode the workflows select and loads `.env.local`, which
  `armador xcode-pin` writes once per checkout, by hand, since no `postinstall` hook can run an `armador`
  not built yet; `mise run docs --check` is a task of this repository, under the name an app gives it,
  because armador ships no shared one; and CI's macOS job runs it last, with `DEVELOPER_DIR` read back
  from the Xcode it selected. The first runs found four symbol links that do not resolve, each now a code
  literal: two in ArmadorCore to its own internal functions and, seen only once ArmadorCore passed, two
  in the executable to ArmadorCore's types. The check then passes on the four modules. No task of this
  repository that ran before reads the pin: only armador's own commands do, and `machine` skips it in a
  Swift package. The CI step has since passed (above).
- [x] **TASK-0013.56 — `generate` runs the install, warm and generate phases by name.**
  Ported from the app armador came from: the check that stops on a package checkout linking to nothing,
  deleting nothing, and `--install`, `--warm`, `--generate` and `--cache-profile`. Not ported: its closed
  list of two profiles, since the name goes to Tuist as typed, and its test that reads the CI files. The
  owner decided three things: a plain run stays without the cache warm, armador ships no check of CI
  files, and a warm stops when the pinned Xcode (`DEVELOPER_DIR`) is not set. The facts are gathered only
  after a generate, and a generate in a warm's run gets the warm's profile
  ([the specification](../specs/build-and-commands.md) § *`armador generate`*). Tested: the steps of each
  set of flags in order, a plain run's commands exactly, each refused combination, the profile, the
  closing line of a warm, a Swift package's refusal, and the link check on real links in a temporary
  folder. Read in the help of Tuist 4.217.0, the lowest supported, and 4.220.0: `tuist cache` is
  `tuist cache warm`, which takes `--path` and `--cache-profile`. Not seen: armador has run no Tuist with
  it, so neither a warm storing binaries that a generate then links nor the check against a really
  emptied package cache (section 4). The steps for an app are in the conventions, § Upgrading from 0.1.6.
- [x] **TASK-0013.55 — The showcase's status bar shows a fixed day.** Ported from the app armador came
  from. The iPad's status bar shows the day beside the clock and `armador showcase` overrode only the
  clock, so two runs' pictures differed by the date alone. The override is now 09:41 on Tuesday
  9 January 2007, with the Mac's own zone offset, in a `simctl` call of its own after battery and signal:
  in that app, set with them or before them, the iPad showed the wrong weekday, and why is not known
  ([the gotchas](../reference/gotchas.md) § *`simctl status_bar --time` takes a date in one shape only*).
  The run's README names the fixed day on its status bar line, and its title keeps the run's real day.
  Tested: the date-time in four time zones, the weekday, the two calls and their order, and the README's
  line. Not seen: armador has run no showcase with it. In that app two canvases were run with it, an iPad
  landscape one showing the fixed day and an iPhone portrait one with its bar unchanged; the other
  canvases, and a Mac in another time zone, were not. The step for an app is in the conventions,
  § Upgrading from 0.1.6.
- [x] **TASK-0013.54 — A boot that runs out of time names the step that was stopped and its bound.**
  Reported by the second app's session, not seen by armador: `sim-reset watchos` failed on the companion
  phone with "did not finish booting within 300 s — state: Booted", at once as that session read it,
  after the line saying the phone was already booted and with no waiting line; it repeated until a
  CoreSimulator restart, on a heavily loaded Mac. Read in the code: `simctl boot` was skipped, so the
  error came from the `bootstatus` check or from the deadline; that check printed no line; the message
  gave the whole budget whatever was stopped; the deadline was a wall-clock date, which a clock change
  could end early. Now the error names the command that was stopped and the bound it had, or the command
  the spent budget left no time to start, and on a device listed `Booted` it says `bootstatus` did not
  confirm the boot finished; the check of a device already running prints its own line with the seconds
  left; the deadline is on the continuous clock, the one the commands' own bounds use, so a date change
  does not move it, while a Mac's sleep still counts; and `simctl boot` gets what is left of the budget,
  not all of it. The texts, the choice of line and the time left are tested; `bootAndWait` itself is
  not. Not known: whether the 300 s passed in that run, and, if they did, what made the check hang. Not
  seen in a run.
- [x] **TASK-0013.53 — The log prefix lint rule judges a logger named `…Logger`.** The shared rule's
  pattern started with a lowercase `logger`, so `probeLogger.info("…")` was never judged; the second
  app's session reported it, with such logs passing without the prefix. The pattern now takes a
  receiver whose name ends in `logger` or `Logger`, and the rule's message no longer offers the public
  mark, which the pattern still accepts. Not judged, as before: a logger under a name without
  `logger`, and a message passed as a variable. The step for an app is in the conventions,
  § Upgrading from 0.1.6.
- [x] **`check-test-plans` passes in the second app.** Reported by that app's session from a run with
  the released `0.1.6`, not seen by armador: four plans and five manifests checked, with no parts
  file. Its test targets are now `<Module><Kind>`: none carries a platform between the two, and the
  watch app's and the Mac UI-test host's UI tests are named after their own modules. The app changed,
  as the owner decided; armador did not
  ([the conventions](../reference/app-conventions.md#2-the-tuist-manifests)). It also reports the
  prefix added to its logs on a logger named `…Logger`, ahead of TASK-0013.53.
- [x] **The first tag-first release of an app went through the merged flow.** Reported by the second
  app's session from its own run with the released `0.1.6`, not seen by armador: `release-tag`, the
  owner's push of the tag, then `release-all` for iOS and macOS. Every step passed on both platforms:
  archive, the app's archive audit, export, validate, the GitHub Release attached to the existing tag,
  the app's upload check and the upload.
- [x] **The signing team is not in a release's console output.** Reported by the second app's session
  from that release, not seen by armador: the team's value appears nowhere in the console output of
  `release-all` and nowhere in the release manifest. Not checked there: a raw archive log, since none
  was found in the build folder, so xcodebuild's own lines were read only as the console shows them.

### Released in `v0.1.6`

- [x] **`v0.1.6` is released.** `main` and the tag were pushed together by `mise run release v0.1.6` on
  2026-12-22 (local date; 21 December UTC). The tag's workflow run stayed queued for three minutes with
  no runner taking it, so the flow cancelled it and ran `release:ci` on the releasing Mac: the tests
  passed there (1217 tests in 200 suites and 146 in 27), the macOS archive and both Linux musl archives
  were built and the smoke test passed; the Linux archives were not executed. `release:notarize` then
  signed the macOS archive with the Developer ID, notarized it and smoke-tested it again, and published:
  the release has four assets, the three archives and `SHA256SUMS`, read back with `gh release view`.
  The items below shipped in it.
- [x] **TASK-0013.52 — CI and the release workflow select Xcode 27.3.** The `xcode-27` image lists it,
  build 27C47, the build of the Xcode used here, installed under a release-candidate name with
  `/Applications/Xcode_27.3.app` pointing at it (seen in the image's own page). The three jobs that
  selected 27.2 now select 27.3. Seen in the CI run on `main` for the release commit: on its first
  attempt no hosted runner took the macOS job ("The job was not acquired by Runner of type hosted even
  after multiple attempts", the job's annotation), which was cancelled after fifteen minutes with no
  step run; on the second attempt, started by the human owner, the job passed in under seven minutes,
  its toolchain record reading Xcode 27.3, build 27C47, Swift 6.4.4, with build, code style check and
  tests green. The second app's session reports, not seen by armador, that its package workflow ran on
  Xcode 27.3 on the hosted image too. A UI suite that must run on CI can now move to Swift Testing,
  which needs 27.3. The release workflow's macOS jobs first ran on it for `v0.1.9`, above.
- [x] **TASK-0013.51 — `armador roadmap` no longer flags a board's length or its done items.** The
  notice asked for a rotation as soon as a live board passed a line count or held a done item, while
  the shared rules set no size for a board and rotate it only when its work is ready to merge. It was
  the report's only notice, so the notices block is gone with it; warnings are unchanged.
- [x] **The shared rules changed on the human owner's review**, with no task id: no committed log
  carries `privacy: .public` and a log added for one bug leaves with it; a board's history rotates when
  its work is ready to merge; the task loop updates the plan of the work in flight with the other docs.
  The manual keeps only what the shared rules do not state. Decided and not built: no command checks
  the Swift 6 rule.
- [x] **An iPad UI run in the second app no longer loses a test that types.** Reported by that app's
  session, not seen by armador: four of five iPad runs of its `UITests` plan had lost one of the tests
  that type into a secure field to "App animations complete notification not received"; its iOS test
  helpers now tap the on-screen keys, and three iPad runs in a row then passed every test, with its
  iPhone and Mac runs passing too. The gotchas page has the report, under
  *Typing on the iPad simulator can stall a UI test 60 s at a time*. armador has no iPad run of its own.
- [x] **TASK-0013.29 — `docs --check` judges the catalogs of a package nested in an app.** After the
  app's own modules, it reads each Swift package at the repository's first level with
  `swift package dump-package` (`NestedPackages`, `DocsNestedPackage`) and judges each target with a
  catalog through the package itself, into its own folder under `build/docc-check`; the app's generated
  workspace has no scheme for such a package. A package with no catalog is not judged, and a module
  named on the command line that belongs to a nested package goes through its package. The pass line
  names the judged modules, or says that nothing was judged. How the package is built is TASK-0013.50.
- [x] **TASK-0013.50 — A nested package is doc-built through `swift package`, not `xcodebuild`.** The
  first real run of TASK-0013.29, by armador's session in the second app's checkout, failed four of five
  package modules: an app generated with Tuist has a generated, git-ignored Xcode project beside the
  manifest of a local package it depends on, and `xcodebuild` started in that folder with no project
  named builds that project, so the package's dependencies do not resolve and its package-wide scheme
  does not exist. The check now builds the package once for the Mac with
  `swift package dump-symbol-graph` and converts each catalog with `xcrun docc convert`, warnings as
  errors, from that module's own symbol graphs (`DocsNestedDocc`); a package that does not build fails
  its modules with the build's output shown once. A root package's check keeps `xcodebuild` and has the
  same exposure when a project sits beside its manifest; not seen. Seen by armador's session: two runs
  in a row in the second app's checkout pass, the app's two modules and the package's five. Not seen in
  a real run: a failing catalog, a package that does not build, and the search for the graphs' folder
  when the build does not name it; tests cover them.
- [x] **TASK-0013.46 — `test-matrix` reads a string's punctuation as text.** A parenthesis, bracket or
  comma inside a plain double-quoted string literal, backslash escapes included, no longer closes or
  splits a call's arguments or a parameter's default (`TestKindManifest+Arguments.swift`), so a default
  such as `.multiplatform(iOS: "17.0, later", …)` is read whole. Not seen in an app yet.
- [x] **TASK-0013.48 — The identifier scan says what its number of terms counts.** The terms are read
  from the Mac at each run (its paired devices, simulators, signing identities, account name and home
  path), never from the commits scanned, so the number moves with the Mac: a simulator created or
  deleted, a paired device that does not answer within the timeout. The variation is by design; the
  task's last line now says what the number counts. Not seen in an app yet.
- [x] **TASK-0013.49 — A task script's edit no longer makes builds warn.** The gathered facts keep only
  the task names and the files that define them, and a script's task is named by its path (the listing
  includes hidden tasks), so the stamp's mise side hashes a script by its path alone and a TOML file
  whole; a removed script or an edited `mise.toml` or task TOML file still gives the note. Not seen in
  an app yet.

### Released in `v0.1.5`

- [x] **`v0.1.5` is released.** `main` and the tag were pushed together by `mise run release v0.1.5`.
  The tag's workflow run started on GitHub and the task followed it; `release:notarize` then signed the
  macOS archive with the Developer ID on the Mac, notarized it and passed the smoke test, and published:
  the release has four assets, the macOS arm64 archive, the two Linux musl archives and `SHA256SUMS`.
  The items below shipped in it. The Linux archives were not executed, as before.
- [x] **TASK-0013.28 — The upgrade step for the shared lint rules stands out.** Conventions § Upgrading
  from 0.1.3 has the app's own `code-style-check` naming the four shared rules, each with `--only-rule`,
  as a step of its own, with the reason: `--only-rule custom_rules` selects nothing, silently, so a
  rule the task does not name does not run on the Tuist manifests, and `swiftlint-config-check` fails
  until each is named; § 1, *The lint settings*, says the same.
- [x] **TASK-0013.33 — The upgrade section says the formatter renames tests.** Conventions § Upgrading
  from 0.1.3, in the step on the shared formatter settings: `swiftTestingTestCaseNames` drops the `test`
  prefix from test functions, a snapshot test's reference image is named after the function, so the
  image is renamed or recorded again with it; the second app's session reports its verifying run failed
  until it renamed them.
- [x] **TASK-0013.36 — Three findings are on the gotchas page.** Beside the entry on typing on
  the iPad simulator: an erased simulator's first keyboard shows the slide-to-type introduction, which swallows a
  UI test's first typing; a wait on `isHittable` can fail while the element is being replaced; XCTest's
  typing makes iPadOS report a physical keyboard, so the software keyboard is no signal to wait on. All
  three were seen in the app armador came from, not by armador. The first two entries now carry the
  remedy that app used, as its session reported it.
- [x] **TASK-0013.39 — The gotchas page has an entry on libtool warnings from dependencies.**
  A cold build of package dependencies' libtool "has no symbols" warnings fail `armador build`; the entry
  gives the `OTHER_LIBTOOLFLAGS = $(inherited) -no_warning_for_no_symbols` setting on the package
  targets. Reported by the second app's session, not seen by armador.
- [x] **TASK-0013.26 — The log prefix may be public.** `logger_message_prefix` accepts
  `privacy: .public` on either half of `\(#fileID)/\(#function)`, with or without a space after the
  comma, so an app can keep the prefix readable in a log read off a device; a `.private` half and a
  message with no prefix still match, and `wow.md` § Code said then that either half may carry it; it has
  since been changed to say that no committed log carries `privacy: .public`, and the lint rule still
  accepts both forms.
- [x] **TASK-0013.27 — `no_work_ids_in_comments` accepts standard names with a number.** Its
  allow-list now names `MD`, `CRC`, `AES`, `RSA`, `ECDSA`, `GMT` and `UTC` beside `SHA`, `UTF`, `ISO`
  and `RFC`, so `AES-256`, `CRC-32` or `GMT-03` in a comment no longer reads as an informal id, and
  the rule's message says so; a board label of the same shape still matches. `TEST-NET-1` still
  matches, on its `NET-1`: allowing it would take a rule about the text before the name, not an
  allow-list entry, so a comment says "the documentation address block" or exempts the line. Not seen
  in an app yet.
- [x] **TASK-0013.32 — The formatter skips Tuist's generated sources at any depth.** `code-style-fix`
  and armador's own `code-style-check` pass `**/Derived` in SwiftFormat's `--exclude` where they passed
  `Derived`, which SwiftFormat matched only at the top level; the glob also matches a top-level
  `Derived/` (seen with SwiftFormat 0.64.3), and SwiftFormat's README documents `**` as matching any
  path. The header step already skipped a `Derived` folder at any depth. The conventions page gives the
  app's `code-style-check` the same list. Not seen in an app yet.
- [x] **TASK-0013.34 — An app pins SwiftLint and SwiftFormat at armador's versions or later.** `wow.md`
  § Code and the conventions page (§ 1, *The lint and formatter pins*) now ask the app to pin both
  tools in its `mise.toml`, at the versions armador's own `mise.toml` pins or later ones; armador's
  pins are a floor and do not follow each release of those tools. No armador command checks the pins.
- [x] **TASK-0013.35 — `check-test-plans` fails on a contract-tagged target outside the plan.** When a
  Contract plan exists, every test target whose Swift files use the plan's one tag (its
  name with the dot, followed by no identifier character, on a line that is not only a comment) must
  be in that plan, since the Logic plan skips the tag everywhere; the problem names the target and a
  file that uses the tag. A tag after code on a line counts, so the check can only err towards asking
  for a plan entry. Not seen in an app yet.
- [x] **TASK-0013.37 — SwiftFormat moved to a newer patch release in the app armador came from.**
  Closed without a change, by the human owner's decision: armador's pins are a minimum and do not
  follow those tools' releases, so a newer release in an app asks nothing of armador.
- [x] **TASK-0013.38 — `armador build` takes a device slice, signing, a configuration and settings.**
  Five options of `build` alone, so an app's last direct `xcodebuild` lines (the iOS and watchOS
  device-slice checks, and a macOS target built in two variants and then run) can move to it:
  `--generic-device` builds for `generic/platform=<OS>` with no simulator, refused for macOS;
  `--allow-provisioning-updates` adds the signing arguments `archive` adds, now one composition for
  both; `--configuration <name>`; `KEY=VALUE` build settings after `--`, where a flag, a bare word or a
  setting that moves the build folder is refused; and `--print-products-dir`, which prints the products
  folder read with the build's own destination, configuration and settings. `archive` passes no App
  Store Connect key arguments, only the team, so neither does `build`. A named build directory was
  left out on purpose (`wow.md` § Commands, *Build where the tools build by default*): two
  configurations coexist in Xcode's own layout. Reported by the second app's session on `0.1.5`, not
  seen by armador, in real builds there: `--generic-device` worked for iOS and for watchOS with no
  simulator booted, and the built apps verified as signed; `--configuration` worked; build settings
  after `--` worked, and a setting that moves the build folder was refused with exit 64;
  `--print-products-dir` worked, also with `--generic-device`. `--allow-provisioning-updates` was not
  run there: its builds signed without it, so it stays unseen in an app. The same session reports that
  no task of the app calls `xcodebuild` any more: its device-slice checks go through `armador build`,
  and its Mac command-line target is built per environment through it, as one bundle signed for the
  environment asked last, and then run.
- [x] **TASK-0013.40 — `armador test-matrix` reads a default up to the end of its parameter.** It took
  a default in `func target(name:…)` to the end of the line, so a signature the shared formatter settings
  close with `deploymentTargets: DeploymentTargets = testDeploymentTargets) -> Target {` was read as the
  property `testDeploymentTargets) -> Target {`, and it found a parameter only when it started its line.
  `TestKindManifest` now splits the parameter list at its top-level commas, as it splits a call's
  arguments, so a default ends at its comma or at the parenthesis closing the list, nested parentheses
  and brackets included, and a parameter that shares its line with others is read too. The second app's
  session reported it after its sources were reformatted with the shared settings; the same session
  reports `test-matrix --check` passing there on `0.1.5`, not seen by armador.
- [x] **TASK-0013.41 — Swift 6 is the minimum for every Apple project.** `wow.md` § Code now says every
  target of an app, a package or a tool is Swift 6 with complete strict concurrency: a package manifest
  declares a Swift 6 tools version, and no target sets an earlier language mode; the conventions page's
  upgrade section says the same. No armador command checks it. Seen by armador's session in the
  second app's checkout: its own project targets compile in Swift 6 mode and its package manifests
  declare a Swift 6 tools version.
- [x] **TASK-0013.31 — The header step cannot be skipped.** Closed without a change, by the human
  owner's decision: the app that asked has adopted the headers, so no case asks for skipping the step.
  The conventions page (§ 1, *The header and the licence file*) still says the step always runs and
  which owner and notice settings exist.
- [x] **TASK-0013.42 — The header step leaves out a default path the checkout does not have.**
  `code-style-headers` and `code-style-fix` drop each default path that does not exist before either
  step runs (`CodeStyleHeaders.presentDefaultPaths`), so a repository without `scripts` no longer stops
  with "Path does not exist: scripts", armador's own message, nor SwiftFormat with "File not found"; a
  path named on the command line still stops the run when missing. Not seen in an app yet.
- [x] **TASK-0013.43 — A nested package's files name their target in the header.** In an app, each
  folder at the repository's first level that holds a `Package.swift`, apart from the `Tuist/` folder
  and the build and scratch folders, joins the default surface of the header step and the formatter,
  which skipped it before; a file under its `Sources/<Target>/` or `Tests/<Target>/` takes `<Target>`
  as its module, read from the path since the gathered facts hold nothing of a nested package. The
  conventions page's upgrade section asks such an app for one `code-style-fix`. Not seen in an app yet.

### Released in `v0.1.4`

- [x] **`v0.1.4` is released.** `main` and the tag were pushed together by `mise run release v0.1.4`.
  The tag's workflow run stayed queued for three minutes with no runner taking it, so the task cancelled
  that run and ran `release:ci` on the Mac: the tests passed (146 + 1174), the three archives were
  packaged and the smoke test passed. `release:notarize` signed with the Developer ID (the first
  `codesign` attempt failed on a timestamp difference and the task's own retry succeeded), notarized and
  published: the release is not a draft and has four assets, the macOS arm64 archive, the two Linux musl
  archives and `SHA256SUMS`. This was the first release to use the bounded wait and the cancel of a
  queued run, and both worked. The Linux archives were not executed, as before.
- [x] **TASK-0013.12 — Four things the second app's run on `v0.1.3` read or did wrong are fixed.**
  None is seen in a run by armador; that app's session has since reported from its own runs the reset,
  a booted device getting no boot call and the refusal, and not the grouped runtime warnings.
  `sim-reset watchos` listed the iOS app, the iOS widget and the watch widget but not the watch app,
  which the iOS app embeds as an app of its own on another platform: the reset now
  lists what the scheme installs on the device's platform, the watch app, its extensions and the
  UI-test runner (`<UI-test bundle id>.xctrunner`) on a watch, the iOS app, its extensions and runner on
  the phone, from the facts already gathered. A "Multiple Runtime Warnings" node has no children in
  Xcode's bundles: its texts are now read from the test's activities that match the bundle summary's
  runtime warnings, and a group no read lists says so and makes the count "at least". A device already
  booted read as booted by the run: the state in `simctl list devices` before the boot now decides,
  and a device listed `Booted` gets no boot call. `sim-ensure watchos` created the dedicated phone
  before refusing a watch paired with another project's phone: the refusal now comes from the listings
  before anything is created.
- [x] **TASK-0013.14 — `mise run release` builds on the Mac when the workflow run stays queued.** Its
  new bound was seen at the release of `v0.1.4`. The three minutes now bound a job of the tag's run starting,
  not the run being listed: a run whose jobs wait for a hosted macOS runner was followed until GitHub
  cancelled it and the task then stopped as failed, and a rerun found the same cancelled run. A run
  still queued at three minutes is now named in one line and `release:ci` runs here, after the queued
  run is cancelled, so no second draft can appear while the Mac builds. The closing line
  says the tap picks the release up from GitHub and needs a word only when the archives' layout
  changes.
- [x] **TASK-0013.15 — The id and board rules armador's commands enforce reach `wow.md`.** An app
  receives only `wow.md`, while the id format, a board's frontmatter, the item line and the state tags
  were stated only in this repository's `ways-of-working.md`, although `armador roadmap` exits 1 on an
  open item with no state and `roadmap rotate` accepts only `<KIND>-NNNN`. § Docs now states them,
  checked against the code, and the conventions page gives an app moving from `0.1.3` the step.
- [x] **TASK-0013.16 — A Swift Testing UI test can start inside the previous test's teardown.**
  Reported by the second app on iOS and macOS, not observed by armador: about 30 s into a test every
  wait returns at once. The gotchas page has the entry, with the stack-sampling suite trait that app
  uses, and the conventions page points at it.
- [x] **TASK-0013.17 — `wow.md` gains the DocC, document-writing and test rules the owner approved.**
  § Code now has the DocC rules, § Docs the decision-record format, evidence beside its document,
  pictures, plain names and the gotchas page, and § Commands and § Tests the Tuist floor, no retries,
  headless devices, the Contract tag and the flaky line; the conventions page says which a command checks.
- [x] **TASK-0013.19 — armador's own documents meet the document rules.** The plan named by date is
  `plans/extraction-and-shared-wow.md`, and every link to it follows, two decision records' links
  included. The decision record said to lack a date line has one (ADR-0002, as a list item); no
  record or plan lacks one, so none changed.
- [x] **TASK-0013.20 — `armador test` refuses a forwarded retry flag.** `-retry-tests-on-failure`,
  `-run-tests-until-failure`, `-test-iterations` and `-test-repetition-relaunch-enabled` (names from
  `xcodebuild -help`) stop the run with one `✗` line and exit 64, before anything is built or booted;
  `test-parts` forwards none, and each of its children makes the same check. A retried attempt still
  only prints its `flaky` line, as decided. Not tried in an app.
- [x] **TASK-0013.21 — Five code rules of the app armador came from are in `wow.md`.** § Code: a
  `switch` over a set that grows has no `default:`; a log that floods on every tick moves to `.debug`
  only when the owner asks; an id that names no person is logged as public; a control shown on several
  hosts keeps one accessibility identifier; a comment carries no informal id. § Tests: a test finds
  its files from `#filePath`. armador complies: eight switches over its own enums list their cases
  instead of a `default:`. The logging and identifier rules do not apply to armador, a command-line
  tool with no UI that logs through swift-log. "One type per file" stays out of `wow.md`, by the
  owner's decision.
- [x] **TASK-0013.23 — Two of the owner's old questions are closed as recommended.** The build
  specification no longer recommends `test-record --only-new`, a flag never built; the plan records
  the watchOS half of the platform decisions as closed and the tvOS half as open. `BUILD_ENV` is
  removed, by the owner's decision, as it had no known user: no `tuist` or `xcodebuild` launch gets
  its pairs any more, and `machine` no longer refuses a malformed value, since nothing reads it. An
  app that set it stops relying on it (conventions § Upgrading from 0.1.3).
- [x] **TASK-0013.18 — armador meets the DocC rule it publishes.** `docs --check` serves a Swift
  package ([`docc-documentation.md`](../specs/docc-documentation.md) § A Swift package), each of
  armador's four targets has a catalog, and the check passes on all four: the 83 diagnostics are gone,
  each symbol link to another module's or an internal symbol now a code literal or the right link, and
  each undescribed parameter described. Unmeasured: no command reports a public declaration with no
  doc comment at all, since DocC reports one only through its parameters; a count needs another tool.
  Also left: the check passes an app with no catalog, as the shared rules say. armador had no
  `docs` task then; TASK-0013.57 since added one, with the Xcode pin it needs.
- [x] **TASK-0013.24 — Four findings the apps reported are on the gotchas page.** Each is marked as
  reported by an app, not observed by armador: typing on the iPad simulator stalling a UI test 60 s at a
  time, a test cut off by its time allowance skipping its teardown, an ad hoc signed macOS UI-test host
  denied the fixtures in the runner's container, and a test scheme that mixes platforms building them
  all. The conventions page points at the first three from § 4.6 and § 4.7, and § 4.7 says the macOS
  route needs a team-signed host. The second app's report that a module needs `Sources/` is the
  documented rule (conventions § 1), so nothing was added for it.
- [x] **TASK-0013.22 — armador delivers the shared lint rules and checks that an app keeps them.**
  `support-write` writes `.armador/swiftlint.yml` beside `wow.md`, with the four custom rules behind
  `wow.md` (positive platform conditions, the log prefix, no machine-local paths, no ids in comments),
  made generic, so `support-check` and `machine` fail on a stale or hand-edited copy. The app's root
  `.swiftlint.yml` names it as its `parent_config`, and `swiftlint-config-check` fails, one line per
  problem, on a missing parent, a shared rule or `custom_rules` under `disabled_rules`, a shared rule
  redefined, and an `only_rules` list without a shared rule (since TASK-0013.62, any such list); its
  `--only-rule` agreement counts the shared rules. Seen with the pinned SwiftLint: `custom_rules` in a
  child's `only_rules` does not enable a parent's rules, and in `disabled_rules` it switches them all off.
  armador complies; the log prefix rule found three swift-log calls in the log handler's own test, whose
  messages are test input, and those lines are exempted one by one. The platform rule no longer names one
  framework's `canImport`. The second app has adopted it, as its session reports and armador has not seen;
  the formatter's settings are TASK-0013.25.
- [x] **TASK-0013.25 — armador delivers the shared formatter settings.** `support-write` writes
  `.armador/swift-format`, the SwiftFormat options armador's own root file held, beside the lint rules,
  so `support-check` and `machine` fail on a stale or hand-edited copy. `code-style-fix` passes
  `--config .armador/swift-format`, followed by `,.swift-format` only when the app has that root file;
  with the pinned SwiftFormat the later file wins on an option both set, so an app's file adds options
  and an override is not refused. armador's root `.swift-format` is gone, as it added nothing, and its
  `code-style-check` passes the same value. The second app has adopted it, as its session reports and
  armador has not seen.

### Released in `v0.1.3`

- [x] **TASK-0013.2 — watchOS, first slice: a watch UI-test run through `armador test`.** watchOS is
  a test-and-build platform (`build`, `test`, `sim-ensure`, `sim-reset`, `sim-erase`; release, run and
  capture commands refuse it), with its own runtime pin `SIM_OS_VERSION_WATCHOS`, the app's choice of
  companion phone, a once-only `simctl pair`, a phone-then-watch boot, and the watch UI target in the
  `UITests` plan with a watchOS test-matrix column (app-conventions § 3.1). Seen in the second app: on
  a local build, the watch created and paired with the checkout's own iPhone, the pair active with no
  activation step, and a `UITests` plan holding an iOS and a watch UI target running only the watch
  target's tests on the watch destination, while xcodebuild still built the whole tests scheme's
  build action; on the released `v0.1.3`, the watch suite passing with a dedicated companion phone,
  first on a newly created pair and then on that checkout's own watch once its owner had unpaired it
  from another project's phone, and the iOS UI run with no watch test. The second app's own watch
  tasks are gone: its iPhone, iPad and watch UI tests run only through `armador sim-reset` and
  `armador test … -testPlan UITests`.
- [x] **`v0.1.3` is released.** Signed with the Developer ID, notarized, and published with its four
  assets: the three archives and `SHA256SUMS`. No hosted macOS runner took the tag's workflow within
  three minutes, so `mise run release` built every archive on the Mac; GitHub later cancelled the
  queued run, which needs no rerun ([releasing](../reference/releasing.md) § The flow).
- [x] **`v0.1.2` and `v0.1.3` are handed on.** The second app pins `v0.1.3`, and its unit, snapshot,
  accessibility, iOS UI and watch UI plans passed on it, the watch suite on a dedicated companion phone
  in a newly created pair; it reports that its UI tests are now Swift Testing suites. What the run found
  wrong is TASK-0013.12. The tap's formula is at `0.1.3`: the three checksums match
  the release's `SHA256SUMS`, and the install from it and `brew test armador` pass. The tap found each
  release on GitHub without a message from armador, which holds while the archives' layout stays the
  same; a release that changes the layout is announced to the tap, as the releasing page says.
- [x] **No archive carries a `lib/` folder.** The tap checked the three archives of `v0.1.3`: the top
  level is flat. A formula that installs only the entries it lists would leave `lib/` out the day an
  archive carries one, and that day is a layout change, announced to the tap.
- [x] **TASK-0013.1 — The shared rules' commit and docs sections are rewritten.** A commit header was
  `type — subject` with em dashes, an id in the middle where an app tracked work by one, six types,
  and a closing line naming the test runs; the docs root was a list of folders. A header is now the
  Conventional Commits `type(scope): subject`, with `perf`, `build` and `ci` among the types, the task's
  id or an area from the app's `AGENTS.md` as the scope (none when neither applies), a present-tense
  claim as the subject, and a closing line that starts `Runs:`. The docs rules now spell the root
  `documentation/`, put a how-to page and raw evidence under `reference/`, a test's data with the test
  and an app's tools under `tools/`, track work as tasks with ids, rotate a closed piece of work
  into one archive file named by its id, and allow a date only in a frozen archive record. The
  documentation convention follows, and armador's own how-to moved to `reference/releasing.md`.
  armador has no area list: its own commits carry the task's id when there is a task and no scope
  otherwise, from the commit that carries this change, forward only; its release task's commit is
  `chore: the version is <version>`.
- [x] **TASK-0013.3 — A UI test copies its own fixture; `--fixture-copies` is gone**, decided by the
  owner before any release carried the flag. A probe in the second app showed a UI test can copy its
  tracked fixture at each launch into its own temporary folder, on the iOS simulator and inside the
  macOS runner's sandbox, so no count of copies has to be kept in step; the conventions page (§ 4.7)
  says so. The second app's suites then copied for themselves, the watch runner's included.
- [x] **TASK-0013.4 — Simulator targets build for `arm64` only in an app with a watch app**
  (conventions § 3.1, for an iPhone app that embeds one), decided by the owner. In the second app
  an iOS run stopped at link time after a watch build
  (`tapi error: missing required architecture x86_64`): the iOS build builds the embedded watch
  app's libraries for both simulator architectures, a watch run writes its link stubs for one, and
  an iOS build that finds such a library up to date reuses them. It is not a cost of
  the shared tests scheme, since every iOS build of such an app builds the watch app. With the
  setting in that app's projects and package dependencies, an iOS run after a watch build compiled
  no `x86_64` slice and its suites passed; the failing sequence itself was not reproduced again.
- [x] **TASK-0013.5 — An iOS UI run on an iPhone with a paired watch also runs the watch tests.**
  The watch UI tests drive the watch app alone, and the pair exists only because a watch simulator
  installs and launches through a phone; xcodebuild still ran the plan's watch target on the paired
  watch and counted it in the iOS result. On an iPhone with no pair it said it could not test that
  target there and ran the iPhone tests alone, one run of each in the second app. Nothing changes in
  armador: a dedicated companion phone keeps the iOS run to the iOS tests, and the conventions page
  (§ 3.1) says what each choice of phone does.
- [x] **TASK-0013.6 — A macOS UI run captures nothing of the Mac's screen**, ported from the app
  armador came from. XCTest's default automatic screen capture records the whole desktop of the Mac
  running a macOS UI test. An app's `UITests` plan now carries a `ScreenCapture` and a `NoScreenCapture`
  configuration (`uiTestingScreenshotsLifetime: keepNever`; `systemAttachmentLifetime` is silently
  ignored in a plan), and `armador test` appends `-only-test-configuration` by platform to every run of
  the plan: `NoScreenCapture` on macOS, `ScreenCapture` on the three simulators. It refuses a typed
  configuration flag on that plan, a macOS UI run outside the `UITests` and `Showcase` plans, and a
  macOS `Showcase` run not selecting `Window` alone. `check-test-plans` fails a `UITests` plan without
  both configurations, or a `NoScreenCapture` or Showcase `Window` without `keepNever`; the conventions
  page (§ 4.3, § 4.4, *Upgrading from 0.1.2*) says what an app adds. No UI run was made in armador.
- [x] **TASK-0013.7 — The test matrix page says one true thing per suite**, seen in the second app.
  "Tests that don't run on every platform" listed a suite twice when its target's destinations and
  its own `#if` both scoped it: the target's row counted it, and the suite's row ticked the platforms
  its guard admits, unaware of the target's. A test now has a row of its own only when its guard
  narrows it below its target's platforms, and that row ticks the target's platforms its guard keeps;
  the target's row counts only the tests no guard narrows further. The banner names
  `armador test-matrix`, which every app has, instead of `mise run test-matrix`, and the note under
  *What runs where* says the CI jobs are the app's CI configuration's to say instead of citing a § 3
  the page lacks. An app regenerates its page at the pin bump (*Upgrading from 0.1.2*).
- [x] **TASK-0013.8 — A macOS UI run failing to activate the app is the Mac's state**, a rule of the
  shared rules (§ Tests). "Failed to activate application … Running Background" on every test came,
  in an app, from a test host left over from an earlier run and from a locked screen; the rule says
  to run `armador test-cleanup`, unlock the Mac and run again, and the gotchas page has the finding
  with what armador does about each cause.
- [x] **TASK-0013.9 — `armador test macos` stops on a UI-test runner an earlier run left**, before
  it builds, in the same runs the macOS UI preflight checks. It takes `test-cleanup`'s selection and
  keeps only the `<Target>-Runner.app` processes, names at most three by name and pid, says to run
  `armador test-cleanup`, and exits `75`; it ends nothing. A live `xcodebuild` of another platform,
  the app opened from the build products and a debug build's extensions do not stop it. No UI run
  was made and no process was ended in armador.
- [x] **TASK-0013.10 — UI tests written with Swift Testing are the rule, and `armador test` says what**
  **they showed.** A probe in the second app, on the iPhone and watch simulators, found them counted
  right beside XCTest ones, an `-only-testing` function named with its `()`, an `XCTFail` in a Swift
  Testing test only a warning on a passing test, and an automation failure relaunching the runner. The
  shared rule now makes Swift Testing the framework for UI tests too, while every Xcode a test must run
  on supports it. Every plan sets `testInteropMode: complete` (the key and its values `none`,
  `limited`, `complete`, `strict` read from Xcode's own plan model; absent is `limited`), and
  `check-test-plans` checks it. `armador test` names each `-only-testing` selector that matched no test
  that ran, with the `()` spelling; lists the warnings passed tests recorded; names a runner relaunch
  from the raw log, in its own line and in the xcsift mismatch line; says "no test ran" instead of a
  near-allowance pass; says whether it booted the device or found it running; and stops a `UITests` run
  whose plan lacks the configuration it selects before any device is created or booted. The test
  matrix names the UI kind `UI`. The gotchas page has the findings. No UI run was made in armador.
- [x] **TASK-0013.11 — A test run whose plan tests in parallel does not boot the checkout's device.**
  In the second app a run whose plan decided parallelism, of a plan that tests in parallel, was booted
  first and left the device shut down (that xcodebuild shuts it down to clone it is inferred), so the
  boot wait bought nothing. Decided by the owner: a `-testPlan` run with no typed parallelism now reads
  its plan before the boot, in the one reading the `UITests` capture-configuration check uses. A plan
  with a parallelizable target boots nothing and says so on its `▶ device:` line; a plan whose every
  target is explicitly serial is a direct run, booted and left running; a plan armador cannot locate
  or read, or one that leaves a target's setting out, is booted with the plan-decides line as before.
  A watch run stays direct, and a typed `--no-parallel` or `--max-workers` still decides. Not yet
  seen in a run.

### Found by the second app's move to `v0.1.2`, released in `v0.1.3`

- [x] **The modules folder is found when a target compiles a Swift package's sources.** The second
  app keeps its modules in `Apps/`, beside its manifests, and one command-line target compiles
  `Package/Sources/<target>`; that folder, taken as a module of `Package`, left the module folders no
  common parent, so armador fell back to `Projects` and `check-test-plans` and `test-matrix` found no
  module. A module folder is now the one holding a target's `Sources/` or test folder below some
  folder, so the package's folder names none, and a UI-test folder's platform subfolder
  (`UITests/iOS`) names its module. Not tried in an app.
- [x] **A facts file written by another armador version is refused as that version's**, even when its
  shape no longer decodes: it read "not a document this armador writes", while the upgrade page said
  "gathered by another armador version". The message now names both versions; a file with no readable
  version is still "not a document this armador writes". Not tried in an app.
- [x] **`machine` no longer prints `defaults`'s error line** for the unset crash-dialog key, the normal
  case, before its `✓ crash dialogs: unset`. The read's error stream is captured; a read that fails
  for another reason prints a warning with its exit and message. armador's own `machine`, on a Mac
  with the key unset, now prints the `✓` line alone; not tried in an app.

### Released in `v0.1.2`

- [x] **`v0.1.2` is released.** Its three archives match their checksums, the macOS binary is signed
  with the Developer ID and notarized, and the smoke test of the published macOS archive passed: the
  version, and `support-write` writing the fifteen generated files that `support-check` reports
  current.
- [x] **The pin on Linux.** `pin-check.yml`, started by hand, installs a released version through mise
  in a folder holding only the pin and runs it. Its first run, with `0.1.1`, passed on the three
  runners: on the glibc Linux runners mise picks the musl archives
  (`armador-x86_64-unknown-linux-musl.tar.gz` on x86_64, `armador-aarch64-unknown-linux-musl.tar.gz`
  on aarch64), and on Apple silicon `armador-aarch64-apple-darwin.tar.gz`. Its run with `0.1.2`
  passed on the three as well: the version, the fifteen generated files written and reported current.

- [x] **A failed run no longer ends under "0 failed".** The second app's CI run failed three tests,
  with the right exit code, under xcsift's closing block reading `failed_tests: 0`: xcsift misses a
  result line that does not start its line. A test run now ends with the result bundle's counts and
  the failed tests' names, and warns when xcsift's failed count differs. xcsift is pinned at 1.7.6,
  which counts a line wrapped in an escape sequence; a leading space or text glued before the line is
  still missed. Which shape that run had is unknown: its files were overwritten. Not seen in an app.
- [x] **A failed run's files are overwritten by the next run of the same label**, decided: it stays
  so. A run that must be kept gets its own label.
- [x] **The two public signatures the lint clean-up left** take their rule back: what Tuist gave
  travels in one value into `GatheredFacts.gather`, and `TuistManifestPaths.init(projectDirectories:)`
  takes a list, empty by default.
- [x] **The bundled `lib/` path has run once.** `package` creates `lib/` and adds `@loader_path/lib`
  only when the build needs a back-deployed Swift runtime, which none has. With
  `ARMADOR_PACKAGE_FORCE_LIB=1` the task built an archive with `lib/`, one runtime library with a
  valid signature and the rpath; the binary ran from it, and the smoke test passed, reporting the
  library and the rpath. Not tried: the Developer ID signing and notarization of such an archive, and
  the library being loaded, since the forced copy is not linked.
- [x] **Two small things the documents' read-through found in the code.** The help of `test-parts`
  read as if the device suffix came twice; it now names the bundle
  `build/TestResults-<label>[-<device suffix>].xcresult` and says the child adds the suffix once, none
  for the iPhone. `SigningTeam.resolve` read the team from the environment alone and nothing called
  it; it is gone, and `SigningTeam` keeps only the variable's name, which `DeveloperSetting` and
  `SigningTeamError` share, while `DeveloperConfig` resolves the team.
- [x] **The iPhone Duo's inner showcase pictures were a point short.** `XCUIScreen` returns that
  display one pixel short on each side, and the showcase truncated the division by the screen scale,
  so the @1x pictures came out 668×950 instead of 669×951 and a `--native` run warned on each. A
  capture now divides to the nearest whole point (`ShowcasePictureSize.downscaled(by:)`), both for the
  written picture and for the size check. Ported from the app armador came from. Not tried in an app
  from the standalone armador.
- [x] **A failed CI job could upload a result bundle of several gigabytes** as an artifact. The new
  shared task `result-uploads` (`armador result-uploads`), delivered to every app and not to a Swift
  package, passes the upload step only the listed bundles of at most 200 MB, as the step output
  `paths`; a larger one gets a log line and a step-summary row naming its place in the runner's results
  archive. The workflow steps stay each app's own; the testing specification shows an example. Ported
  from the app armador came from. It has not run on a CI job from the standalone armador.
- [x] **An app's crashes through manzanero**, decided and done: armador resolves the identifiers and
  runs manzanero; the reading stays manzanero's, as the crash-report decision of `v0.1.1` holds. The
  shared task `crashes` (`armador crashes <platform> [scheme]`), delivered to every app and not to a
  Swift package, runs `manzanero crashes` with `--mac` for macOS or `--simulator <udid>` for the
  worktree's simulator, which it neither creates nor boots, and one `--bundle` per identifier of the
  scheme's app and extensions; `--since`, `--limit`, `--symbols` and `--fail-on-crash` pass through,
  the receipt goes to stdout and manzanero's exit code is armador's. A manzanero older than `0.5.0`, or
  none, stops it with one line. manzanero `0.5.0` accepts the macOS form of the arguments, run by
  hand. Not tried in an app: the command itself has run against no manzanero.

### Released in `v0.1.1`

- [x] **`v0.1.1` is released.** Its three archives match their checksums, and the macOS binary is
  signed with the Developer ID, notarized, and accepted by Gatekeeper.
- [x] **One header for every app**, decided and done: the file, `<App> · <Module>`, the copyright line
  with the year and the owner, and a licence line read from the repository's own licence file (the
  SPDX identifier when recognised, "All rights reserved." only without a licence file).
  `copyright_notice` overrides that line. An old header is rewritten once, keeping its year, so an
  app's first run after upgrading changes every file. It replaces an app's own header template, which
  no app set. Not tried in an app.
- [x] **Nothing assumes manifests at the repository root.** The header and category rules recognise a
  manifest from the located Tuist folder and the projects' folders; `manifest-check` locates the Tuist
  folder without the facts and checks each `Project.swift` one level below it; and a test plan is read
  where the scheme that names it points, its container checked against the gathered projects.
  `measures` still classifies by the root layout, and a project deeper than one level is not
  type-checked. Not tried in an app.
- [x] **The release hooks get what armador knows.** The audit hook had to guess its archive. armador
  sets `ARMADOR_ARCHIVE_PATH`, `ARMADOR_PLATFORM`, `ARMADOR_SCHEME`, `ARMADOR_MARKETING_VERSION` and
  `ARMADOR_BUILD_NUMBER` for it, and what applies of them for the upload check; the platform stays the
  one argument. An audit run by hand gets none of them. Not tried in an app.
- [x] **A lone `archive` says the audit is still to run.** Only `release-all` runs the
  `release-archive-audit` hook; `archive` run on its own ends with a line naming the task to run when
  the app defines it. Not tried in an app.
- [x] **A light reset before UI tests, the full one for visionOS**, decided:
  `armador sim-reset <platform>` boots the device if it is off and resets the scheme's app in place
  (uninstall, privacy grants, keychain) on iOS, and does the shutdown, factory erase and boot on
  visionOS, where a used device degrades RealityKit input; `--full` and `--light` force either.
  `erase: true` in a `test-parts` part is the same light reset, and `erase: "device"` the full one.
  `sim-erase` stays as the explicit full reset, and the shared rules keep an agent from erasing a
  device unasked. No simulator was touched: neither reset has run on a device.
- [x] **The crash dialogs on the owner's desktop** came from the crash reporter's developer mode, which
  shows one for every crashed background process; with the setting removed they stopped. `machine`
  reports the setting. An erase is not their cause, by the owner's word; what makes the services crash
  is not established.
- [x] **armador ships no crash-report command**, decided: reading and grouping an app's crash reports
  is manzanero's knowledge, and the command armador had gained is removed before any release carried
  it. It was handed over to manzanero's maintainer.
- [x] **armador uses itself**, the owner's rule: its repository runs what it gives an app. armador
  works in a repository that is a Swift package (`generate` gathers from `Package.swift`; a command
  that needs an app stops with one line), and a package receives only the tasks it can run. The
  repository pins SwiftLint and SwiftFormat, carries the header armador writes on every file, is
  formatted and lint-clean, has `code-style-check`, `code-style-fix`, `.armador/` and `AGENTS.md`, and
  runs the check in CI's macOS job.
- [x] **The style check passes on CI**, and the Linux job installs the two new tools. A fresh
  checkout lacked two things the owner's Mac had: the gathered facts, which the task now gathers
  first, and the copyright owner, which CI sets as `COPYRIGHT_OWNER` from the repository's variable,
  as the decision on the developer's file says. A pull request from a fork gets no repository
  variable and would stop at the header step.
- [x] **CI skips a documentation-only change.** `ci.yml` filters both triggers by path: a change to
  only `documentation/`, `README.md`, `license`, `.gitignore` or `ThirdParty/` starts no run, while
  `documentation/reference/environment.md` (read by a test) and `Support/` still run it.
- [x] **A rehearsal's kept state is no longer taken for a release's.** The kept state records its
  source (local archive or draft) and a run in the other mode discards it. The release of `v0.1.1` ran
  the task in its draft mode; the discard after a rehearsal is read through and not run, and the owner
  closes it so, with no further rehearsal.
- [x] **The last values an app sets**, decided: `DOCC_SKIP_TARGETS` and the simulator models
  (`SIM_DEVICE_TYPE_IOS` and the like) are the app's choices and stay in its `mise.toml`.
- [x] **The four test kinds in an app that lacks some**, decided: every app has the four kinds, each
  with at least one simple test; armador keeps requiring them and accepts no fewer.

### Found by the first real use of `v0.1.0`, released in `v0.1.1`

The second app pinned `0.1.0` and ran it: `mise install`, the generated files, `generate` with the team
reaching Tuist, `machine`, and `test` on a test plan beside `Workspace.swift` all work.

- [x] **`archive` no longer echoes the signing team in clear.** The echoed command and an error show
  the team and altool's key and issuer ids as `[REDACTED]` and the home folder as `~`; the program
  receives its arguments unchanged.
- [x] **`archive`, `export` and `release-all` check the Xcode version.** With `XCODE_VERSION` set,
  they ask the Xcode at `DEVELOPER_DIR` for its version and stop with `machine`'s line on another one.
- [x] **The generated tasks' descriptions list every option their commands accept**, the
  `archive` task's `--micro` included; eight tasks changed.
- [x] **`machine` prints a line for the generated-files check when it passes.**
- [x] **A change in `mise.toml` or a task file prints one note and the command goes on.** A change
  in a Tuist manifest still stops. A facts file written by `0.1.0` is refused once and regenerated.
- [x] **An app's own step before generating**, decided: no hook. An app keeps its own task that runs
  its step and then `armador generate`.
- [x] **A failed run's `build/TestSummary.md` can grow very large.** A table cell is cut at 400
  characters and the Failed tests table at 30 rows, each with a line counting what is left out. Warnings
  cannot reach the summary in a run that executes tests (they go to the console and the raw log), so the
  reported 90 KB was most likely another output; the app's file no longer exists to check.
- [x] **`xcode-pin` is optional in the documented `postinstall` hook.** The pages show the same
  hook and say so.
- [x] **A log message names a flag that does not exist.** It now names `--skip-github`;
  `--skip-git-hub` is still accepted.
- [x] **The scope of `showcase all`.** `all` means the platforms of the scheme; the canvases left
  out are named in one line; a canvas named alone for a missing platform is still refused.
- [x] **The shared rules say release tasks have no default platform**, decided: the rule stands as
  written; `release-all` and `upload-all` taking every platform of the scheme is what "all" says, not a
  default platform. Nothing changes.

### The first release, `v0.1.0`, and its adoption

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
  folder, which `support-check` reports current.
- [x] **The Homebrew formula in the tap.** The owner pushed the tap; `brew install armador` installs
  `0.1.0` from it and `brew test armador` passes: the version, `support-write` and `support-check`
  through the `bin/` link. A machine that also has armador through mise runs the mise one by name, since
  mise's shims come first in the path.
- [x] **The second app's session is told the pin**, with what `v0.1.0` holds and what does not fit that
  app's layout yet.
- [x] **A second real run in an app, with the local binary**, closed by the owner: the second app's
  switch did more, with the published binary (`generate`, `machine`, a test run, a release dry run).
- [x] **The second app's switch.** It pins `0.1.0`, takes the shared tasks from `support-write`, tests
  through a test scheme and plan, and has removed its bundled copy of armador. Its release dry run
  passed on both of its platforms with no tag, upload or publication: `machine`, `archive`, the audit
  hook, `export` and `validate`. It has since added the four test kinds, and its session reports
  `check-test-plans` passing on `0.1.6` (*Released in `v0.1.7`*, above).
