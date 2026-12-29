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

- [ ] `ci` **TASK-0013.77, in a run — the shared group has not met a tag push.** The change is
  released, with TASK-0013.78, the release task's wait for its turn; no tag push has met either as its
  item asks. At the tag push of the first version in the calendar shape, by the output the owner pasted,
  the release workflow's run stayed queued for three minutes with no runner, and the release task
  cancelled it and ran `release:ci` on the Mac. The tag push of `v2026.12.101` went the same way, by the
  output the owner pasted. CI's own macOS job met the same on the pushes of that version's commit and of
  the next one to `main`: GitHub cancelled it after a quarter of an hour with no step run and the
  annotation "The job was not acquired by Runner of type hosted even after multiple attempts", while the
  Linux job passed; run again, the second one got a runner within seconds and passed. So a job with
  the label can go unserved with no other job of this repository holding the runner. Not known: why, which the
  account's runner settings would show. Done when a tag push shows the release workflow's first job running while CI's
  `build-test` is pending, or the reverse, and both get a runner; and when one where CI's job goes first
  shows `mise run release` name that job, wait past three minutes if the job lasts longer, and follow the
  release run without cancelling it. If the jobs starve again, the fallback is to skip CI's macOS job on
  the version's commit, whose tests the release workflow runs too.

### 3. The owner's decisions

Each with laia-LLM's recommendation.

- [ ] `owner` **This board is rotated under `TASK-0013`** when its work has no task pending and is
  ready to merge, as the shared rules set. Recommended: rotate then, continuing the existing chunk,
  after its facts have reached the specs.

### 4. In the apps

Proofs the apps owe, one item per change. What a release holds reaches an app with its pin bump, and what
is committed and not released with the next release; the steps are in
[the conventions](../reference/app-conventions.md), in the section on upgrading from the version before.
What an app's session reports was not seen by armador.

- [ ] `blocked` **TASK-0013.82, in the apps — Each app's pin bump passes the stricter check.** Waits on
  each app's pin bump: `swiftlint-config-check` refuses more. The second app and a third app pass it today, by
  a trial of this checkout's build. The fourth app has not been tried: by its session's report it sets
  one rule's option, which the check refuses, and names one file out of a rule and four custom rules,
  which it allows; whether its `included:` list reaches all of its sources is not known. The second app
  and a third app have since pinned the first version in the calendar shape, and by each one's session's
  report, not seen by armador, `code-style-check` passes there with its `.swiftlint.yml` unchanged. Left:
  the fourth app, which pins that version too and has not reported this check. Done when
  `code-style-check` passes in each app at the new pin.
- [ ] `blocked` **TASK-0013.84, in the apps — Each app's two style scripts become the shared tasks.** Waits
  on each app's pin bump, where `mise install` replaces both files. By a trial of this
  checkout's build, a third app then passes, and the second app first regenerates its test-matrix page,
  which its own script does not check and which the released `0.1.9` calls stale too. The fourth app has
  not been tried. At their pin bumps, by each one's session's report, the second app's and a third
  app's two tasks were replaced without loss, and in both `code-style-check` failed once on the stale
  test-matrix page and passed after `armador test-matrix`, as the upgrade steps say. Done when
  `code-style-check` passes in each app at the new pin, and each step an app's former script had beyond
  the shared one runs in a task of its own.
- [ ] `blocked` **TASK-0013.85, in the apps — Each app pins the two style tools at the named versions.**
  Waits on each app's pin bump. By reading their
  `mise.toml`, the second app and a third app pin both already; the fourth app's pins are not known. By each
  one's session's report, `mise run machine` passes in the second app and in a third app at the new pin.
  Done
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
- [ ] `blocked` **TASK-0013.97, in a run — No app has released with the one command.** Waits on an app's
  release at a pin that carries the change, run by the owner. Done when one `mise run release` there tags,
  pushes the tag and ends with the upload.
- [ ] `blocked` **TASK-0013.96, in a run — No tvOS crash has been read, and `sim-logs tvos` has not run.**
  Waits on the fourth app, at a pin that carries the change. Done when `armador sim-logs tvos` writes that
  app's entries there, and when `armador crashes tvos` reports a crash of a tvOS app that did crash.
- [ ] `blocked` **TASK-0013.95, in a run — No app has built with the trait-set line without a path let through.**
  Waits on the app that reported it, at a pin that carries the change. Done when its tvOS and its visionOS
  build for testing exit 0 on a catalog not yet compiled and print the line as let through. Not known
  either: what `armador build` does with the line there. By that app's session's report, one
  `armador build tvos` whose catalog compiled again exited 0 and the line never came, while its UI test
  build for the TV printed it the same day.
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
  only. xcsift 1.7.7, the version pinned now, publishes none either, by its release's list of files. Done
  when that job runs on both.
- [ ] `blocked` **Two apps of one repository releasing separately** (a tag prefix). Waits on a repository
  that needs it; none does. Done when one releases that way.

## Done since the last rotation

### Committed and not released

- [x] **TASK-0013.99 — Scripts are written in Swift where Swift can do the job.**
  Decided by the owner. The shared way of working says it beside the rule on where an app's tools live:
  Python or shell is for what Swift cannot do, and such a script says why in its first comment. It reaches
  an app with `mise install` at the next version's pin. No command checks it. Not looked at: which scripts
  of the apps, or of this repository, the rule makes non-conforming.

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

- [x] **TASK-0013.97 — An app releases with one command.**
  Decided by the owner, who alone runs it. `mise run release` in an app (`armador release`, a new shared
  task) tags `HEAD` or reuses the release tag there, pushes that tag and no branch, and runs what
  `release-all <tag>` runs, with the options of both; it has no `--trial`. It refuses an agent session before
  anything is written, and checks the platforms, the Xcode and the signing team before it tags. Run again
  after a stop, it goes on with the same tag. `release-tag` and `release-all` stay as single steps. Seen:
  logic tests of the refusal, of the steps for a `HEAD` with no tag, with a tag not on GitHub and with one on
  GitHub, and of the lines of a failed push; the built command's help, which lists the options of both steps
  and no `--trial`; and the task among the files an app receives and not among a package's. Seen since: the
  built command, run with the variable an agent session sets in a repository with no remote, prints the
  refusal alone and exits 1, before the check of the gathered facts. Not seen: the command past that
  refusal in any repository, so no tag was made or pushed by it.
- [x] **TASK-0013.96 — `sim-logs` and `crashes` take tvOS.**
  Decided by the owner. Each refused `tvos` for a fact it lacked, and laia-LLM read both on an Apple TV
  simulator that holds a tvOS app: the app's entries are in the simulator's log under its executable's
  name, as on iOS, so the predicate `sim-logs` writes finds them; and the crash reader says in its help
  that it reads a tvOS simulator's reports, and `armador crashes tvos`, run from this checkout's build in
  that app, passed it the simulator and the app's bundle identifiers and got an answer for the platform
  with no crash in it. So no run command refuses tvOS now, and the two refusal lines are gone. Seen: logic
  tests of the platforms each command takes, and those two reads. Not seen: a tvOS crash, since none was
  there to find, and `sim-logs tvos` itself in an app.
