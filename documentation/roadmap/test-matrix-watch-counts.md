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
  target builds for, or the owner decides the kind's list is enough there. Read since, by an agent, with
  no change: the table is `TestMatrixDocument.targetsTable`, fed by the manifests' text for the kind and
  by the simulator pins; the gathered facts hold each target's destinations, platforms and lowest
  systems, and tested-on follows from the platform, so nothing more needs gathering. A shape that fits:
  the same columns, one row per group of a kind's targets that share destinations and lowest system,
  the largest group keeping the `<Module>…` pattern and the others naming their targets; a kind whose
  targets agree keeps its one row. An app with mixed targets writes its page again once.
- [ ] `ready` **FIX-0015.4 — Other options take a path only from the repository root.**
  By an agent's reading of the code, not tried: `measures --doc`, `commands-graph --document`,
  `--output`, `--tasks` and `--sources`, and `test-matrix --projects` and `--manifests` put the root in
  front of an absolute path as `--document` did. The last two also use the typed text as the prefix of
  source paths that may reach the page, so they need more than the resolver. Done when each takes an
  absolute path or says in its help that it takes none, with tests.

## Done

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
