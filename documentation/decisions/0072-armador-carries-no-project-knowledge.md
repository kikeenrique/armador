# ADR-0072: armador carries no project knowledge

> Imported from the app repository armador was extracted from; "ExampleApp" stands for that app.
> Later changes are recorded in this repository's own documents.

**Status:** Accepted
**Date:** 2026-10-24

## Context

[ADR-0022](0022-mise-swift-tooling-migration.md) moved the build and test tooling into the `armador`
Swift CLI. It decided where the logic lives and how tasks are named. It did not decide what armador may
**know** about this repository.

There is steady pressure for it to know more. A recording run wants to skip the live-network suites; a
re-record wants to name the suite it touches; a flaky lane wants a skip list. Each is easiest to write
inside armador, and each would turn a wrapper into a second place where test selection lives, out of
sight of the test plans that own it ([ADR-0028](0028-xcode-primitives-carry-the-test-strategy.md)).

## Decision

**armador is a pure wrapper over xcodebuild and the simulator tools. It names no suite, no test, no
service and no skip list.**

- Which tests run is decided by the test plan, its tags, and the `-only-testing:` /
  `-skip-testing:` a caller types. armador forwards those verbatim. Building an `-only-testing:` from a
  target and suite the caller typed (`SnapshotRecordPlan`) is forwarding too.
- **armador never decides a `-skip-testing:`.** A caller may need one; armador never adds one of its
  own.
- Recording flags (`--record-snapshots`, `--record-replays`) are modes, never selections: they set what a
  run does to the fixtures it reaches, not which tests it reaches.
- Tooling that needs project knowledge (Sample endpoints, the sample index) is a separate tool,
  not an armador subcommand.

Two tests guard this: `WrapperHasNoProjectKnowledgeTests` (no armador source names one of this
repository's live-network or recorder suites, and none builds a `-skip-testing:` string) and
`RetiredEnvironmentKnobTests` (no armador source reads a mode from the ambient environment).

## Alternatives weighed

- **Let armador hold the lane definitions** (a suite list per lane). Rejected: the test plans already
  are the lanes (ADR-0028); a second list would drift from them, and a test would run or not depending
  on a file nobody reads when adding one.
- **Allow a skip list for known-bad suites.** Rejected: a skipped suite disappears from every lane
  quietly. A test that should not run is excluded in its plan or tagged, where the plan's membership
  test sees it.

## Consequences

- armador's code stays reusable and its tests stay about wrapping, not about this repository's suites.
- A one-off scoped run is typed by the caller, sometimes with a long `-only-testing:` list. That is the
  price.
- A new need for project knowledge becomes a separate tool, built with `swift build` alone, as the
  sample index tool is.

## References

- [`../specs/build-and-commands.md`](../specs/build-and-commands.md) § Recording flags
- [`../specs/testing-strategy.md`](../specs/testing-strategy.md) § *Replay fixtures record themselves*
- [ADR-0022](0022-mise-swift-tooling-migration.md),
  [ADR-0028](0028-xcode-primitives-carry-the-test-strategy.md)
