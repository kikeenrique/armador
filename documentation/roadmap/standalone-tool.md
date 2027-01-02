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

Nothing is ready: every open item waits on a run, on the owner or on something outside.

### 2. CI

Nothing waits on a CI run.

### 3. The owner's decisions

Each in one of the two forms of an `owner` item, which [`.armador/wow.md`](../../.armador/wow.md) § Docs gives.

- [ ] `owner` **This board is rotated under `TASK-0013`.** The shared rules set when: its work has no task
  pending and is ready to merge. The rotation continues the existing chunk, after the board's facts have
  reached the specs.
  - *Owed:* the go to rotate at that point, which archives the done items and the log.

### 4. In the apps

Proofs the apps owe, one item per change. What a release holds reaches an app with its pin bump, and what
is committed and not released with the next release; the steps are in
[the conventions](../reference/app-conventions.md), in the section on upgrading from the version before.
What an app's session reports was not seen by armador.

- [ ] `blocked` **TASK-0013.84, in the apps — Each app's two style scripts become the shared tasks.**
  By a trial of this checkout's build, a third app then passes, and the second app first regenerates its
  test-matrix page, which its own script does not check and which the released `0.1.9` calls stale too. At
  their pin bumps, by each one's session's report, the second app's and a third app's two tasks were replaced without loss, and in both `code-style-check` failed once on the stale
  test-matrix page and passed after `armador test-matrix`, as the upgrade steps say. In the fourth app,
  at its pin of `2026.12.102`, `mise run code-style-check` passes, seen by this repository's session. Not
  known: whether that app's former script had a step beyond the shared one. Each step an app's former
  script had beyond the shared one has to run in a task of its own.
  - *Waits on:* the fourth app's session.
  - *Done when:* `code-style-check` passes in each app at the new pin, and no former step is lost.
- [ ] `blocked` **TASK-0013.90, in a run — No tvOS snapshot has been recorded or checked in an app.**
  The fourth app's snapshot and accessibility targets are for iOS only, by its own instructions, and its
  snapshot library is upstream's, not the fork the conventions recommend. Only a
  run settles: whether that app's snapshot library builds and renders for tvOS; how its canvas helper names
  references, and whether the `tvos` slug is free; whether a render without a host app is the same each
  time on a tvOS simulator; whether the record mode reaches a tvOS test process; and whether its
  accessibility snapshot library supports tvOS. Once a module is recorded, the app's `test-matrix` page is
  regenerated, which the close needs too.
  - *Waits on:* the fourth app.
  - *Done when:* one module is recorded there with `snapshot-record <Module> --tvos` and verified.
- [ ] `blocked` **TASK-0013.93, in a run — No tvOS or visionOS canvas of `showcase` has run in an app.**
  Each app needs a Showcase flow that builds for the platform. Not seen either: the code that runs
  `showcase` changed for the iOS and the Mac canvases too, and none of them has run since. To close it,
  `armador showcase tvos` and `armador showcase visionos` each write a run folder there and its pictures are
  looked at, and one iOS canvas and the `macos` canvas run in an app at a pin that carries the change, with
  pictures as before.
  Only a run in a tvOS app settles: whether a tvOS simulator takes `simctl ui <udid> appearance`, since one
  that refuses it fails the canvas before its flow; the size and the scale of an XCUITest capture there,
  which a 1x picture and a shape check need; and whether the native pictures are too large to commit.
  Only a run in a visionOS app settles: whether the app's own screenshot, a render without the glass and
  the room, is worth keeping as a showcase picture, where `armador shot visionos` shows the composite but
  reaches no state past the first screen by itself; and its size and scale. On both: whether the
  simulator accepts the status bar override, which is not sent there today.
  - *Waits on:* the fourth app for tvOS and an app with visionOS, each at a pin that carries the change.
  - *Done when:* the tvOS, visionOS, `macos` and one iOS canvas have run, their pictures looked at.
- [ ] `blocked` **TASK-0013.96, in a run — No tvOS crash has been read.**
  Seen in the fourth app at its pin of `2026.12.102`, by this repository's session:
  `armador sim-logs tvos --udid <udid>` wrote 767 entries of the last five minutes, 90 of them naming the app's bundle id; and
  `armador crashes tvos` read the checkout's Apple TV simulator and found no crash, there being none.
  Without `--udid`, `sim-logs tvos` refused: twelve simulators were booted, and it takes the one booted
  simulator whatever the platform typed, where `run`, `shot` and `crashes` take the checkout's device.
  The owner decided that `sim-logs` takes the checkout's device too; the fix is `FIX-0022`
  ([its board](sim-logs-checkout-device.md)).
  - *Waits on:* a tvOS app that did crash.
  - *Done when:* `armador crashes tvos` reports that crash.
- [ ] `blocked` **TASK-0013.95, in a run — No app has built with the trait-set line without a path let through.**
  Both builds that close it have to start from a catalog not yet compiled. Not known
  either: what `armador build` does with the line there. By that app's session's report, one
  `armador build tvos` whose catalog compiled again exited 0 and the line never came, while its UI test
  build for the TV printed it the same day.
  - *Waits on:* the app that reported it, at a pin that carries the change.
  - *Done when:* its tvOS and its visionOS build for testing exit 0 and print the line as let through.
- [ ] `blocked` **A third app's migration**, after the second app's: it pins a published
  armador, runs `support-write`, adds the four test kinds, its test plans and `@.armador/wow.md` in its
  `AGENTS.md`. The app armador came from is out of this item by the owner's decision, recorded
  in the archive. The third app has pinned `0.1.8`, and its session reports from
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
  is judged by armador.
  - *Waits on:* the third app's Mac stages.
  - *Done when:* its `machine`, `check-test-plans` and `test-matrix --check` pass with its Mac stages done.
- [ ] `blocked` **The warm and the link check of `generate` are not seen in a run.** `v0.1.7` brings them,
  and the second app and a third app are at a later pin, as their sessions report. In a checkout whose
  package cache was really emptied, `mise run generate --install --warm --generate` should stop on the
  links first and, after the hand step, end with the workspace linking the binaries the warm stored. An app
  whose `Tuist/` folder is not at the root also settles that its checkouts sit in that folder's
  `.build/checkouts`; if they sit elsewhere, the check finds nothing and passes in silence. A third app's
  session reports it has not met such a run.
  - *Waits on:* a run in an app, in a checkout whose package cache was really emptied.
  - *Done when:* it stops on the links first, then ends with the workspace linking the warmed binaries.
- [ ] `blocked` **A parallel run that really fails is not seen through `armador test`** since
  TASK-0013.58, which `v0.1.7` brings. A third app's session reports failing Mac UI runs by its agents
  whose logs it did not read and whose result bundles are gone, so they settle nothing. The line that must
  not come is the one saying that xcsift and the result bundle disagree.
  - *Waits on:* a parallel run that really fails, in an app at `v0.1.7` or later.
  - *Done when:* its closing xcsift block counts the failure and armador prints no disagreement line.
- [ ] `blocked` **Two things of the watch slice no run has shown.** A cold boot of the pair by armador
  (both devices were already running in every run seen), and `sim-reset watchos` on a phone an iOS UI
  run left with a synced configuration. Met in the second app
  instead, as that app's session reports: `sim-reset watchos` refused a watch paired with another
  phone, naming both phones and saying armador never unpairs; pairing again by hand cleared it.
  - *Waits on:* a run of the second app that meets them.
  - *Done when:* a run shows both.
- [ ] `blocked` **TASK-0013.10 — What remains of UI tests written with Swift Testing.** Never
  seen in a run: a Swift Testing UI test failing under `complete`, `strict`, the runner-relaunch lines,
  and the stop on a UI-test runner an earlier run left.
  Seen in a run by this repository's session, in the fourth app's iOS run of its `OnRequest` plan, whose
  suites are Swift Testing's: the `-only-testing` line for a selector that matched no test, a warning
  that names the selector, on a run that passed with exit 0. Seen in a run, in an app:
  `testInteropMode: complete` made an `XCTFail` and an `XCTAssertEqual` inside a Swift
  Testing test fail it (exit 65, with file and line), while an XCTest class in the same plan passed as
  before; without the setting the run passed and armador listed the warnings, two of one test under a
  `Runtime Warning` node named "Multiple Runtime Warnings". The second app's session reports that its UI
  tests are Swift Testing suites, and that a macOS UI run under `NoScreenCapture` passed with no screen
  recording in its result bundle. A third app's session reports, from an agent's account alone, one Mac
  run with a wrong selector where no test ran, in four seconds; what armador printed and its exit status
  were not reported. Upstream, to report to xcsift's maintainer: after a runner relaunch it counts the old
  process's failures beside the reruns'; it loses an automation failure's message, file and line;
  its summary says "warnings: 0" on a run whose bundle records a runtime warning.
  - *Waits on:* the apps' UI runs that reach each case.
  - *Done when:* each case is seen and the three upstream faults are reported.
- [ ] `blocked` **TASK-0013.69, the warning's clause — It rests on one console's entry names.** The clause of
  the disagreement warning that says how many failures are runners reads the entry names one app's console
  showed, no result bundle having been read.
  - *Waits on:* a run in an app whose test runners fail, with its result bundle kept.
  - *Done when:* the names in that bundle match.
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
  stays as it is. The list of live processes has to be taken while the test step still runs, since a later
  step finds its processes already ended.
  - *Waits on:* a future run of this kind, whose destination xcodebuild refuses.
  - *Done when:* the list of live processes during the silence says which state it is.

### 5. Waiting on something outside

- [ ] `blocked` **The Accessibility lane on tvOS.** The plan leaves tvOS out, since whether an accessibility
  snapshot library supports it is not known. The fourth app's snapshot run settles it for its library.
  - *Waits on:* the fourth app's snapshot run (TASK-0013.90, in a run).
  - *Done when:* a reference is recorded and verified on tvOS, or the conventions leave the lane without it.
- [ ] `blocked` **Two apps of one repository releasing separately** (a tag prefix).
  - *Waits on:* a repository that needs it; none does.
  - *Done when:* one releases that way.

## Done since the last rotation

### Committed and not released

- [x] **TASK-0013.81, in the fourth app — Its on-request plan is `OnRequest`.** At its pin of
  `2026.12.102` the plan is `OnRequest.xctestplan`, and `check-test-plans` and `test-matrix --check` pass
  there. A run of the plan on the iPhone simulator, through the app's own task, printed
  `▶ screen capture: OnRequest configuration ScreenCapture — automatic screen capture kept for failed tests`
  before it built, and passed its 3 tests. All seen by this repository's session. Not seen: the line on
  the Mac, where the plan's other configuration is the one selected.
- [x] **TASK-0013.86, in a run — Closed by the owner on the fourth app's release records.** The app has
  released for tvOS: each of its three committed release records lists a tvOS App Store `.ipa`, read by
  this repository's session, and by its session's report (TASK-0013.97) the build is valid in App Store
  Connect for its four platforms. The trial runs the item asked for were not seen, so what only they
  would show stays unread here: which export types a tvOS archive accepts beyond the App Store's, and
  whether automatic provisioning needs a registered Apple TV.
- [x] **TASK-0013.82, in the apps — Each app's pin bump passes the stricter check.** The fourth app was
  the one left. At its pin of `2026.12.102`, seen by this repository's session,
  `mise run code-style-check` passes its ten parts, and `swiftlint-config-check` prints its differences as allowed:
  the folders it reads, four custom rules, one file out of `file_name`, a tighter `file_name` and a
  formatter rule of its own. The second app's and a third app's passes are their sessions' reports.
- [x] **TASK-0013.85, in the apps — Each app pins the two style tools at the named versions.** The fourth
  app was the one left: `mise run machine` passes there at its pin of `2026.12.102`, its style tools and
  its twenty generated files included, seen by this repository's session. The second app's and a third
  app's passes are their sessions' reports.
- [x] **TASK-0013.91, in a run — A tvOS app has been run and captured through armador.** In the fourth
  app at its pin of `2026.12.102`, seen by this repository's session: `armador run tvos` built the
  default scheme, installed the app by UDID on the checkout's Apple TV simulator, which was already
  booted, and launched it; `armador shot tvos --no-build` launched it again and wrote a picture of 3840
  by 2160 pixels, which shows a system sheet over the app, so the composited screen. The product was
  found for an app whose target and product names differ. `simctl terminate` answers "found nothing to
  terminate" as an error when the app is not running, and armador goes on. Not settled: whether the
  gathered bundle id is the tvOS app's where the platforms' ids differ, since this app has one id; and
  the light reset on tvOS, which no run here made.

### Released in `v2026.12.101`

The rotation moved every earlier done item to the archive. One of those is released in this version too,
the change of TASK-0013.95, whose proof is open under *In the apps*. The version also carries
TASK-0013.98, the xcsift pin.

The second app and a third app pin this version, by each one's session's report, not seen by armador. In
both the upgrade steps went as written: `mise install` wrote the `release` task and the way of working,
and `generate`, `machine` and `code-style-check` pass. A third app's tests pass on iOS; the second app's
on iOS, macOS and watchOS, without UI tests, with `check-test-plans` and `docs --check`. Neither ran a
release command, `sim-logs` or `crashes`, or looked for the trait-set line, so no proof under *In the
apps* closes on these reports. The fourth app has not reported. What the two sessions saw of the Mac
preflight is on [its own board](mac-preflight.md).
