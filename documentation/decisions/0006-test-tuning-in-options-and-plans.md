# ADR-0006: Test tuning lives in options, never in the environment; the plan owns its lane's tuning

> Imported from the app repository armador was extracted from; "ExampleApp" stands for that app.
> Later changes are recorded in this repository's own documents.

**Status:** Accepted
**Date:** 2026-10-24

## Context

`armador test` applies bounds that are safety nets: a **worker cap** (each worker boots a whole simulator
clone, and a small-RAM box is killed long before it runs out of cores), **per-test time allowances** (an
infinite hang becomes a fast per-test failure with a spindump), diagnostics collection, and the slow-test
threshold. It also decides whether a run **writes into the repository**: swift-snapshot-testing and Replay
each re-record from an environment variable, and swift-snapshot-testing's unset default is `missing`, which
writes a reference and stays green.

These bounds were once `TEST_*` environment variables (`TEST_MAX_WORKERS`, `TEST_DEFAULT_ALLOWANCE`,
`TEST_MAX_ALLOWANCE`, the watchdog's `TEST_INACTIVITY_*` / `TEST_WALL_TIMEOUT`). A variable a lane silently
lacks — or silently carries over from a shell, a `mise.local.toml` or a sibling task's export — disarms a
bound without saying so. The owner's rule: *env vars go always tied to hidden forgettable problems*.

A lane is an Xcode test plan ([ADR-0004](0004-xcode-primitives-carry-the-test-strategy.md)), and a plan
can carry its own parallelism, timeouts, diagnostics policy and repetition — which Xcode's test navigator
reads and a command-line flag would not.

## Decision

**Every bound and mode `armador test` applies is a constant plus a command-line option, never an
environment variable; a lane's own tuning is written in its test plan.**

- **Options.** `--max-workers`, `--no-parallel`, `--default-allowance`, `--max-allowance`,
  `--slow-threshold`, `--record-snapshots never|missing|failed|all` and `--record-replays none|once|rewrite`.
  Each is listed by `armador test --help` with its default and stated on the pre-run banner; a negative
  value is refused (`NumericOptionValidation`). The defaults live once each on `TestInvocation`.
- **The `TEST_*` variables are retired** and read by nothing.
- **armador sets and clears the recording variables itself.** `TestProcessVariables` exports
  `TEST_RUNNER_SNAPSHOT_TESTING_RECORD` / `TEST_RUNNER_REPLAY_RECORD_MODE` only from the flags, and on every
  run decides a value for both — an unpassed flag clears them, and the unprefixed spellings a library reads
  are cleared too — so no ambient value decides whether a run writes.
- **The plan owns its lane's tuning.** With `-testPlan`, armador writes a tuning flag only when the caller
  typed one (`TestInvocation.planOwnsTuning`, `explicitOptions`); otherwise the plan's setting stands. The
  lane tasks accept none of the four tuning options. Without a plan, `WorkerCap` sizes the run and armador
  passes the default allowances and `-collect-test-diagnostics never`.

ADR-0004 decides that lanes are plans and selection is a tag; this ADR decides where tuning and recording
are set. It does not change either of ADR-0004's rules.

## Alternatives weighed

- **Environment variables** (the retired `TEST_*` set). Rejected: a missing or inherited variable silently
  disarms a bound, and nothing on the invocation line shows it.
- **Leaving the recording variables to the caller's shell.** Rejected: an exported value in a shell or a CI
  `environment:` block would decide whether a run writes references or fixtures, and `snapshot-record`'s
  verify pass could inherit its record pass's mode.
- **Tuning in the mise tasks or in armador's flags for every lane.** Rejected by the owner: the lane would
  run one way from the command line and another from Xcode's test navigator, and the tuning would be read
  in two places.

## Consequences

- A lane runs the same from Xcode and from the command line. A plan cannot state a worker count — Xcode
  27's plan model has per-target `parallelizable` only — so a parallel plan is sized by xcodebuild, not by
  `WorkerCap`; a direct `armador test … --max-workers=N` still overrides a plan.
- No task or document asks a person to export a variable; recording is a mode of the ordinary tests.
- Guards: `RetiredEnvironmentKnobTests` (no retired name as a literal, no `environment["TEST_…"]` read),
  `TestProcessVariablesTests` (an ordinary run clears both names in both spellings), `TestPlanTuningTests`
  (every plan keeps its tuning values) and `TestInvocationPlanTests`.

## References

- [`../specs/build-and-commands.md`](../specs/build-and-commands.md) § *`armador test` — options, banner,*
  *exit codes* and § Recording flags.
- [`../specs/testing-strategy.md`](../specs/testing-strategy.md) § Tuning flags, not environment variables,
  and § The plans carry the lane's tuning.
- [ADR-0004](0004-xcode-primitives-carry-the-test-strategy.md) — plans are the lanes, tags the selection.
- `Projects/tools/Armador/Sources/ArmadorCore/TestProcessVariables.swift`, `TestInvocation.swift`,
  `WorkerCap.swift`; `Projects/tools/Armador/Sources/armador/TestCommand.swift`.

## Superseded in part

The guard the record names, `TestPlanTuningTests`, is now the command `armador check-test-plans`, which an
app runs in its own checks ([`../specs/testing-strategy.md`](../specs/testing-strategy.md)).
