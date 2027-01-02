---
feature: the Mac UI-test preflight says ok on a Mac whose runs then fail
branch: main
---
# The Mac preflight says ok on a Mac whose runs then fail

The work's id is `FIX-0014`: one past the highest number spent, `TASK-0013`, found by reading this folder,
its archive, the decision records (the last is `ADR-0012`) and the branches of the one worktree, which has
only `main`.

`armador test-preflight` and the guard before a macOS UI run ask whether the Mac can run UI tests: someone
on the console, the screen unlocked, a display awake, no UI-test runner left by an earlier run of this
checkout. Two apps' sessions reported Mac runs that failed after that answer was ok. Both reports are
theirs, made under `2026.12.100`; armador has seen neither. What the preflight checks is in
[the specs](../specs/build-and-commands.md), and its tests are the three `MacUITestPreflight…Tests.swift`
files in `Tests/ArmadorCoreTests/`.

## Open

- [x] **FIX-0014.3 — The stop at a scale of 1 is a warning until a CI Mac's scale is known.**
  Decided by the owner. At a scale of 1 a macOS snapshot run goes on with a `⚠︎ preflight:` line that
  says pictures may come out blurred against 2x references, what to do, and not to keep a reference
  recorded there unless it was checked; no run is stopped for the scale, so `snapshot-record` is as it
  was. Seen: the logic tests, red against the stop by the implementing agent's report. Not seen: the line
  on a display of scale 1. A run with no plan and no selector gets no line, and the app rules need no
  word of it, since nothing is refused. What it rested on, kept for the day it may be a stop again:
  The stop of FIX-0014.1 was committed and never released. It rested on one app's report from one virtual
  display. Against it: both apps read draw their Mac pictures into a bitmap of twice the view's points
  whatever the display, so the blur that app saw is in how the view is drawn, not in the picture's size,
  and an app whose helper draws at 2x on any display would be stopped for nothing; and the gotchas page
  holds Mac snapshots that ran on a CI runner and differed from the record host by a few hundred pixels
  only, on a display whose scale nobody recorded. Not known: the main display's scale on the CI Macs the
  apps use, and whether Mac snapshots pass there today. Done when one CI run of a Mac Snapshot plan at a
  pin that carries the change shows its `preflight:` line, and the owner then keeps the stop or turns it
  into a warning.

- [x] **FIX-0014.1, the stop — A macOS snapshot run is stopped on a main display of scale 1.**
  Decided by the owner. Before anything is built, `armador test` reads the main display's scale for a
  macOS run of the Snapshot plan or of a snapshot target, a recording run included, and at 1 exits 75 with
  a line that says what was found and what to do; a scale it cannot read is a warning, and a UI run is not
  stopped. `snapshot-record` now ends on that refusal where it went on to verify, and `test-preflight`
  adds a line about snapshots without changing its exit status. Seen: logic tests of the decision, which
  failed against a stub that guards nothing, by the implementing agent's report; and `test-preflight` from
  this checkout's build in the second app on a display of scale 2, which adds no line. Not seen: the stop
  on a real display of scale 1, and the wiring in a run. A run with no plan and no selector is not
  guarded, as for UI runs. The facts behind it are in the item below.
- [ ] `blocked` **FIX-0014.1, in a run — The warning has not met a display of scale 1.**
  By a third app's session's report: with a virtual display of 2016 x 1024 at single resolution as the
  Mac's only display, `armador test-preflight` printed "ok — on the console, screen unlocked, 1 of 1
  display awake", and the macOS Snapshot plan then failed 7 and then 9 of 10 tests, its pictures at half
  the references' detail. The preflight guards UI plans, not the Snapshot plan, and reads no display
  scale. The scale can be read where the preflight reads the displays: the reader lists the online
  displays (`MacUITestConditionsReader`), and for each of those a display mode gives its size in points
  and in pixels, which on this Mac's built-in display read 2056 x 1329 and 4112 x 2658, a scale of 2.
  Not seen: what those calls answer for a virtual display. Not known: whether a snapshot run should be
  stopped, warned or left alone on a Mac whose main display has a scale of 1, which is the owner's to
  decide. That app's session, asked, kept no failure message and no bundle: it saw the test's picture
  blurred against the reference with the same content, its references are in 2x pixels, and the system
  report gave the virtual display one resolution, 2016 x 1024, for both its pixels and its look. On the
  built-in display the same plans pass, by its report. Once the line is seen, the owner keeps the warning
  or makes it a stop.
  - *Waits on:* an app at a pin that carries the warning, on a Mac in that state or on a CI Mac.
  - *Done when:* a macOS Snapshot run there prints its `preflight:` line, and the owner has decided.
- [x] **FIX-0014.2 — A Mac UI run stops while another checkout's is under way.**
  The preflight spares another checkout's runner on purpose: its tests hold that "another checkout's
  runner is not this run's concern". By a third app's session's report, the preflight said ok two minutes
  before a Mac UI run that overlapped the second app's. By the second app's session's report, a macOS UI
  run failed 3 of 9 tests on a busy Mac with other apps' windows over the test's, and passed 9 of 9
  later; that session says the cause is not proven. Asked again, it gave what its transcript kept, the
  run's log and bundle being overwritten: the tests ran for about two and a half minutes; two failures
  were a field that did not appear within 5 s and one a picture that did not start within 20 s; the test
  log named windows of the fourth app and of a third app as present during the run, the first from the
  first failing test on, and none at the three failing steps themselves; half a minute after the run
  neither Mac app nor a test runner was in the process list, and the load average was in the hundreds.
  Not observed there: whether those windows were test runs or apps opened by hand. A third app's
  session, asked, says its Mac UI run started within the three minutes before the second app's run
  ended and was stopped by hand nine seconds after it, unfinished, so with no result of its own; the two
  reports are therefore one event, by the two sessions' times. The fourth app's window is not explained.
  Not known: whether the overlap or the load failed the tests, and whether two checkouts' Mac UI runs at
  once fail each other. **They do**, seen by this repository's session on a Mac with a load average
  under 20, each run with a plan and a label of its own. Alone, the second app's plan passed 9 of 9 in
  three minutes, and a third app's passed 28 of 29 in twenty-five, its one failure a layout expectation.
  Then a third app's plan ran again and the second app's ran three times during it. A third app's run
  failed 8 of 29, seven more than alone: elements that were not hittable, a title that did not appear in
  10 s, a test past its 120 s limit. The second app's runs: one failed 4 of 9, with fields and views
  that did not appear in time; one passed 9 of 9, though the other run was still going; and one ended
  after 1.6 s with exit 9, xcodebuild stopping right after its first line, cause not known. The
  preflight said ok before each. **Decided by the owner: it stops.** `armador test` and
  `test-preflight` refuse a macOS UI run, with exit 75, while a macOS UI-test runner that is not this
  checkout's own is alive, and name it; a simulator's runner is not counted. Seen: the logic tests,
  which did not compile before the change; and in a run, `test-preflight` from a third app's checkout
  refused with the second app's runner named while that app's plan ran, then said ok once it ended, the
  plan passing 9 of 9.
