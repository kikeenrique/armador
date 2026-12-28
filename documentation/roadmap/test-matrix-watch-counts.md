---
feature: the test matrix counts a kind's tests on a platform one of its targets does not build for
branch: main
---
# The test matrix counts tests on a platform their target does not build for

The work's id is `FIX-0015`: one past the highest number spent, `FIX-0014`, found by reading this folder,
its archive, the decision records and the branches of the one worktree.

Reported by the second app's session; armador has not seen the page or reproduced the count.

## Open

- [ ] `ready` **FIX-0015.1 — A shared unit target with no watch destination is counted as run on watchOS.**
  By the second app's session's report: its `Logic` plan holds two unit targets, one for iOS and macOS and
  one for watchOS. The page `armador test-matrix` writes, under `2026.12.100` and `2026.12.101`, gave the
  unit row 125 of 131 on watchOS in the table of what runs where, when a watch run of the plan passes 17
  tests and skips the first target as not supporting the platform. `test-matrix --check` passes on that
  page, and no run or check fails; only the page's numbers are wrong. That session's reading, from the
  result and not from the code: the matrix takes a test kind's platforms for the whole kind instead of
  per target. Not known: where the matrix takes a kind's destinations from, and whether the same holds
  for tvOS in an app with a tvOS-only target. Done when a logic test with two targets of one kind on
  different platforms counts each target's tests only on its own platforms, and the second app's page
  shows the watch's own count at a pin that carries the change.
