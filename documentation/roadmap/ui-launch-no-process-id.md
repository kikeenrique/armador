---
feature: an iOS UI run whose every test fails at launch with no process id, and passes when run again
branch: main
---
# An iOS UI run fails at launch with no process id, then passes unchanged

The work's id is `FIX-0018`: one past the highest number spent, `TASK-0017`, found by reading this folder,
its archive, the decision records and the branches of the one worktree.

Reported by a third app's session, at its pin of `2026.12.102`. Everything here is that session's report;
this repository's session has seen none of it. The iOS UITests plan failed 2 of 2 on its first run, each
test at `app.launch()` with "Application '<bundle id>' does not have a process ID", and passed 2 of 2
eleven minutes later with nothing changed. The simulator's log shows the app installed and launched
within two seconds of the call. The same failure was seen twice under earlier pins, so nothing points at
one version. The pass was a second run, not a retry inside one run, so no `flaky` line was printed.

Not known: whether the cause is in what armador does before the run (the device's reset and boot), in the
simulator, or in the app.

## Open

- [ ] `blocked` **FIX-0018.1 — The cause of the launch without a process id is found, from a failing run.**
  With the bundle and the log are needed the lines `armador test` printed before the build about the device
  (reset, boot, already running). What they say ends in a change here with a test, an entry on the
  gotchas page, or a close as the app's own.
  - *Waits on:* the third app: the result bundle and the raw log of a run that fails this way.
  - *Done when:* those, with the lines printed before the build, say where the fault is.
