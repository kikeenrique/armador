---
feature: the test matrix counts a kind's tests on a platform one of its targets does not build for
branch: main
---
# The test matrix counts tests on a platform their target does not build for

The work's id is `FIX-0015`: one past the highest number spent, `FIX-0014`, found by reading this folder,
its archive, the decision records and the branches of the one worktree.

Reported by the second app's session.

## Open

- [ ] `blocked` **FIX-0015.1, in the app — The second app's page does not hold the watch's own count yet.**
  Waits on that app's pin of a version that carries the change, which is committed and not released. Done
  when `armador test-matrix` there writes the page and `test-matrix --check` passes on it. At that pin the
  check fails until the page is written again, and the sentence the app added by hand about the count
  being too high no longer holds.
- [ ] `ready` **FIX-0015.2 — The table of test targets by kind still shows one destination list per kind.**
  For a kind with two sets of targets it prints the destinations, the lowest system and the tested-on
  values that the manifests' text gives the kind, not each target's. Done when the table shows what each
  target builds for, or the owner decides the kind's list is enough there.
- [ ] `ready` **FIX-0015.3 — `test-matrix --document` says an absolute path does not exist.**
  Given the absolute path of a page that is there, the command answered that it does not exist; the same
  page by a path relative to the app was read and written. Not known: whether the option is meant to take
  only a path inside the app. Done when an absolute path is read, or refused in a line that says a path
  inside the app is wanted, with a test.

## Done

- [x] **FIX-0015.1 — A test counts only on the platforms its own target builds for.**
  The matrix gave every test of a kind the one destination list the manifests' text holds for that kind,
  so a unit target for iOS and the Mac was counted on the watch beside the watch's own target. Each
  target's platforms now come from the gathered facts, which already held them; a target the facts do not
  hold keeps its kind's. In the table of what runs where a dash means that no target of the row builds
  for the platform, and the table of scoped tests has a row for each target that leaves a platform out,
  with "the target's own destinations" as its reason, since no scope comment explains a single target.
  Seen: logic tests with two targets of a kind on different platforms, for watchOS, tvOS and visionOS,
  which failed before the change with every cell full; and this checkout's build run in the second app,
  where `test-matrix --check` refuses the page it has, and the page written to a copy outside the app
  gives the unit row 17 of 143 on the watch where the app's page has 135 of 143. Not seen: the page
  written in the app itself.
