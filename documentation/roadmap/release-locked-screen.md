---
feature: the one-command release starts on a Mac whose screen is locked and fails at the export
branch: main
---
# The release starts with the screen locked and fails at the export

The work's id is `FIX-0021`: one past the highest number spent, `FIX-0020`, found by reading this folder,
its archive, the decision records and the branches of the one worktree.

Reported by the fourth app's session from its owner's release: after the tag was pushed, the export
failed with "User interaction is not allowed" and "No Accounts". The terminal was in use from another
device and the Mac's screen was locked; that Mac's system log shows the lock at that second, and the same
command worked once the screen was unlocked. All of it is that session's report.

## Open

- [ ] `blocked` **FIX-0021.2, in a run — The stop has not met a locked screen.** Waits on an app's release
  at a pin that carries the change, started with the Mac's screen locked. Done when that run stops before
  the tag with the line, and the same command goes through once the screen is unlocked.

## Done

- [x] **FIX-0021.1 — A locked screen stops the release before anything is tagged.** Decided by the owner.
  The release reads the session's lock flag, as the macOS UI preflight does, and with the screen locked
  it stops with why, what to do and that nothing was tagged or pushed. A flag that cannot be read stops
  nothing, so a run with no window-server session goes on. Only the start is checked. Seen: the logic
  test of the refusal, which did not compile before the change.
