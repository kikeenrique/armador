---
feature: the test matrix counts a kind's tests on a platform one of its targets does not build for
branch: main
---
# The test matrix counts tests on a platform their target does not build for

The work's id is `FIX-0015`: one past the highest number spent, `FIX-0014`, found by reading this folder,
its archive, the decision records and the branches of the one worktree.

Reported by the second app's session.

## Open

Nothing is open.

## Done

- [x] **FIX-0015.6 — The upgrade notes say that the commands graph is drawn again for the new command.**
  Reported by the second app's session after its pin of `2026.12.102`: `commands-graph --check` failed
  there, with `armador game-center` drawn under Other, until the app's commands page listed the command
  and the diagrams were drawn again. The notes named the command only for an app with Game Center
  resources; the step now stands in *Upgrading from 2026.12.101* for every app that keeps the graph.
  Not seen by this repository's session: the failing check itself.
- [x] **FIX-0015.1, in the app — The second app's page holds the watch's own count.**
  By that app's session's report, at its pin of `2026.12.102`: `test-matrix` counts 17 of 144 unit tests
  on watchOS, where the version before counted 136 of 144, and the watch's Logic run on the simulator
  passed 17 tests with none failed; iOS at 124 of 144 and the Mac at 122 of 144 match their runs too. The
  table of targets by kind has two rows for the unit kind and three for the UI kind, and
  `test-matrix --check` passes inside the app's style gate. Not seen by this repository's session.

- [x] **FIX-0015.5 — `markdown-check` reads an absolute path inside the repository like a relative one.**
  Seen before the change: the command given this repository's README by its absolute path called 15
  of its links dead, since a file's links are resolved against the paths git lists. Now a typed path
  is taken from the repository root whichever way it is written, and one outside the repository is
  refused as a usage error, since only tracked files can be linked. Seen: a test on the parsed command,
  red first; the same README by its absolute path passes, a folder by its absolute path passes, and a
  path outside is refused.

- [x] **FIX-0015.2 — The table of test targets by kind gives a row to each group of targets.**
  Decided by the owner. A kind's targets that share destinations and lowest systems make a group, read
  from the gathered facts; the largest keeps the `<Module>…` pattern and the others name their targets;
  destinations come in a fixed order. A kind whose targets agree keeps its one row, byte for byte, from
  the manifests' text as before, so such a row can still differ from the facts. Seen: logic tests, red
  against the old table by the implementing agent's report; and this checkout's build in the second app,
  whose page written to a copy outside the app gives the unit kind a row for the watch's target and the
  UI kind three rows, for the Mac, the iPhone and the watch. Not seen: the page written in the app.
- [x] **FIX-0015.4 — The options that name a file or folder of the repository take an absolute path.**
  `measures --doc` and the four `commands-graph` paths take one inside or outside the repository;
  `test-matrix --projects` and `--manifests` and `generate --workspace-dir` take one inside and refuse
  one outside, since what they are given is written into a page or into the facts from the root; no
  machine path reaches a generated page. `commands-graph` now refuses an `--output` outside the page's
  folder before it writes anything. Seen: tests on the parsed commands, red against the old resolution
  by the implementing agent's report. Not seen: any of these commands run with an absolute path.

- [x] **FIX-0015.3 — `test-matrix --document` reads a page by its absolute path.**
  The command put the repository's root in front of whatever was typed, so an absolute path named a file
  that is not there. A typed path now resolves in one place (`RepositoryPath`): relative from the root,
  absolute as it is. Seen: the logic tests, red before the change by the implementing agent's report; and
  this checkout's build in the second app, where `test-matrix --check --document` with the page's
  absolute path reads the page and judges it.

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
