# ADR-0005: Every xcodebuild-wrapping armador command supports both routes, `--xcodebuild direct|via-tuist`

> Imported from the app repository armador was extracted from; "ExampleApp" stands for that app.
> Later changes are recorded in this repository's own documents.

**Status:** Accepted
**Date:** 2026-10-24

## Context

armador is the one chokepoint for `xcodebuild` ([ADR-0003](0003-mise-swift-tooling-migration.md)). The
same xcodebuild line can be launched two ways: by armador itself, or as `tuist xcodebuild <action> …`,
which runs that line and reports the run to the Tuist server — the build record and, for tests, the result
bundle behind Tuist's test insights. Reporting needs credentials that may create runs (a `tuist auth login`
session, or a token with `project:runs:write` and `project:tests:write`), which a fresh checkout does not
have.

The Tuist route changes what armador reads. Without `--verbose`, Tuist pipes every xcodebuild line through
its embedded xcbeautify: the formatter drops actool's warning line, so an asset catalog naming a missing PNG
built green through Tuist and red directly, and under `GITHUB_ACTIONS` it switches to a renderer whose
`::warning` lines xcsift's `--xcbeautify` does not parse. With `--verbose` each xcodebuild line is printed
verbatim, but Tuist's own debug lines follow xcodebuild's terminal marker on the same stream — hundreds of
them, the HTTP bodies, presigned URLs and the HEAD commit message verbatim. A commit-message line shaped
like `path/File.swift:12:3: warning: …` would be read as a diagnostic, and `-W` would fail a green build.

## Decision

**Every armador command that wraps xcodebuild in Tuist accepts `--xcodebuild direct|via-tuist`, and each
has its own default.** One enum carries it, `XcodebuildRoute` (ArmadorCore, raw values `direct` and
`via-tuist`); an unknown value is refused by ArgumentParser before anything runs.

| Command | Default |
|---|---|
| `armador test`, `armador snapshot-record` (both passes) | `direct` |
| `armador build`, and the build inside `run` and `shot` | `via-tuist` |
| `armador archive`, `armador release-all` (every archive) | `via-tuist` |

- **via-tuist runs with `--verbose` wherever xcsift reads the output** — `tuist xcodebuild build --verbose`
  for builds, `tuist xcodebuild test --verbose --skip-quarantine` for tests (`TestInvocation.tuistOptions`;
  `build-for-testing` gets `--verbose` alone). `xcodebuildArguments` stays the single source of every
  xcodebuild flag on both routes. The archive has no xcsift step, so its route only picks the program.
- **xcsift reads only up to xcodebuild's terminal marker.** `XcodebuildOutputBoundary` admits every line
  up to and including the first `** <ACTION> SUCCEEDED|FAILED|INTERRUPTED **` and none after; with no marker
  (a killed run) it admits everything. The build pipe and both of `armador test`'s xcsift passes read
  through it. The saved test log is not truncated; on via-tuist it is redacted as it streams
  (`PresignedURLRedactingFilter`).
- **Every CI test step runs via-tuist; the local test default is `direct`.** Every `mise run test-*` step
  on both services passes `--xcodebuild via-tuist`, so CI runs report to Tuist's test insights; a developer
  types the flag to upload a run.

## Alternatives weighed

- **One route per command — Tuist for some, xcodebuild for others.** Not taken: the owner's rule is that
  every command that wraps xcodebuild in Tuist can also run it directly. The direct route needs no Tuist
  credentials and no server, and it is the one the local test default uses.
- **via-tuist without `--verbose`, read through xcsift's `--xcbeautify`.** Rejected: the formatter drops
  actool's warning line, so an asset-catalog error left the build green on that route alone, and on
  `GITHUB_ACTIONS` its `::warning` lines are not parsed by xcsift's `--xcbeautify`.
- **A `-derivedDataPath` per route.** Rejected: both routes pass `-workspace` and share the workspace's one
  DerivedData folder, so switching routes is an incremental build; a separate path would split it from
  Xcode's own and from `AppLocator`'s lookup.

## Consequences

- A via-tuist test run exits with Tuist's code — `1` where xcodebuild exits `65` — and is still red with
  its failures in the summary.
- A failed upload is a logged Tuist line, not a red run; each service's token scopes are the owner's to keep
  in step.
- A Tuist line printed before xcodebuild starts is not bounded — one line, `Running xcodebuild command: …`.
- No other armador command launches `tuist` with `xcodebuild`; the commands graph's launch scan lists
  `tuist` only at the three route-driven sites. A new xcodebuild-wrapping command owes the option.
- Pinned by `XcodebuildRouteTestTests`, `XcodebuildRouteBuildTests`, `XcodebuildRouteArchiveTests`,
  `XcodebuildRouteTestLineTests` and `XcsiftActoolWarningTests`. The archive through `direct` is unit-tested
  only, not verified with a real signed archive.

## References

- [`../specs/build-and-commands.md`](../specs/build-and-commands.md) § The xcodebuild route:
  `--xcodebuild direct|via-tuist`.
- [`../specs/testing-strategy.md`](../specs/testing-strategy.md) § CI, *Every CI test step runs through*
  *Tuist*.
- [ADR-0003](0003-mise-swift-tooling-migration.md) — armador as the single `xcodebuild` chokepoint.
- `Projects/tools/Armador/Sources/ArmadorCore/XcodebuildRoute.swift` and its `+Test`, `+TestLine`,
  `+Build`, `+Archive` facets; `XcodebuildOutputBoundary.swift`; `TestInvocation+Tuist.swift`.

## Superseded in part

In a test run xcsift now also reads, after xcodebuild's terminal marker, the result lines a parallel run
prints for its clones; a build's boundary is as decided
([`../specs/build-and-commands.md`](../specs/build-and-commands.md) § *On `armador test`*).
