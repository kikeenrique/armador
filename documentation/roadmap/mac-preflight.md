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

- [ ] `ready` **FIX-0014.1 — The preflight says ok when the Mac's only display has a single-resolution scale.**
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
  built-in display the same plans pass, by its report. Done when a Mac in that
  state gets a line that says so before a snapshot run, or the owner decides it gets none, with a test of
  the decision either way.
- [ ] `ready` **FIX-0014.2 — Whether a Mac UI run of another checkout should stop this one is not decided.**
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
  once fail each other. Done when a run of two checkouts' Mac UI tests at once shows
  whether they do, and the preflight then stops, warns or keeps sparing, with a test.
