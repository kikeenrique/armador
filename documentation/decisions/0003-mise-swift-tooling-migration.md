# ADR-0003: `mise` shell tooling → Swift CLI migration

> Imported from the app repository armador was extracted from; "ExampleApp" stands for that app.
> Later changes are recorded in this repository's own documents.

**Status:** Accepted
**Date:** 2026-07-19

## Context

All project automation runs through `mise` tasks — the "no inline `xcodebuild`, one source of truth"
rule. Today that surface is split between two implementations:

- **Shell** — the original tooling: ~37 task scripts under `mise/tasks/` plus the shared libraries
  `mise/lib/xcode-common.sh`, `mise/lib/test-common.sh`, `mise/lib/sim-version.sh` (~270 lines, sourced
  by 16 tasks). Build/test/simulator/screenshot logic lives here: destination resolution, result-bundle
  parsing, retry handling, simulator boot.
- **Swift** — the TestFlight delivery pipeline (ADR-0002 facet e): a `swift-argument-parser`
  executable + `ReleaseCore` library under `Projects/tools/Release/`, invoked by thin `mise` shims.
  It was explicitly built as the **pilot** for migrating the rest of the shell tooling; ADR-0002
  deferred that broader migration to its own ADR — this one.

The pilot's results are in: typed versioning, `Codable` manifests, checksums, injectable dependencies,
and >90% line coverage with Swift Testing — none of which the shell libraries can offer (they are
untested and effectively untestable). The delivery work also left a **deliberate, temporary naming
divergence**: delivery tasks are argument-style (`archive <platform>`, `testflight <platform>`) while
the legacy tasks are suffix-style with iOS as a hidden default (`build`/`build-macos`/`build-visionos`,
`test`/`test-macos`) — see the delivery decision log (2026-07-18, task naming). Resolving it was
chartered to happen with this migration.

## Decision

Migrate the `mise` shell tooling to Swift, extending the ADR-0002 pilot rather than starting a new
pattern:

- **Where the logic lives.** Testable logic goes into a library target (the `ReleaseCore` split
  showed the shape: executables stay thin, libraries carry the logic under Swift Testing coverage)
  in a Swift package under `Projects/tools/`, decoupled from the Tuist app graph. `mise` tasks
  remain the invocation surface, reduced to thin shims over CLI subcommands.
- **Migration order.** Incremental, by task family, starting with the highest-value shared logic:
  the build/test families that source `xcode-common.sh` / `test-common.sh`. A shell task only
  disappears when its Swift replacement is verified doing the same job; no big-bang cutover.
- **Task naming unifies to argument-style.** `build <platform>` / `test <platform>` etc., matching
  the delivery family — no privileged unsuffixed iOS default, one uniform task surface. The
  suffix-style tasks are deleted as each family migrates. iOS snapshots are re-recorded only if a
  device/runtime default moves, not for the rename.

## Alternatives weighed

- **Keep the shell libraries and only add new tooling in Swift.** Rejected — leaves the largest and
  most failure-prone logic (destination resolution, result parsing, retries) permanently untested,
  and freezes the two-convention task surface the delivery work was chartered to resolve.
- **Rewrite in another scripting layer (e.g. Python, or `mise`'s TOML-native tasks).** Rejected —
  adds a third toolchain to an all-Swift repo; the pilot already proved Swift covers this niche with
  test coverage and types, and the team's review skills apply.
- **Big-bang port of all tasks at once.** Rejected — high regression surface across build, test,
  simulator, and screenshot flows for no schedule gain; incremental per-family migration keeps every
  intermediate state shippable.

## Consequences

- Shared automation logic becomes typed, injectable, and regression-guarded by Swift Testing —
  the same guarantees the Release package already has.
- The whole task surface converges on argument-style naming; muscle memory and CI invocations that
  use `build`, `build-macos`, `test-macos` must move to `build <platform>` / `test <platform>`.
- `Projects/tools/` grows from a delivery pilot into the home of project tooling; its build time and
  dependency set become something to watch.
- During the migration window both conventions coexist per family; the roadmap tracks which families
  have moved.

## References

- [ADR-0002](0002-testflight-delivery-architecture.md) — facet (e), the Swift CLI pilot that this
  ADR generalizes.
- The app's delivery decision log — 2026-07-18, task naming (the divergence this migration resolves).
- The app's Swift tooling migration roadmap — live status of the migration.
- `mise/lib/xcode-common.sh`, `mise/lib/test-common.sh`, `mise/lib/sim-version.sh` — the shell
  libraries being replaced.

## Superseded in part

The tooling no longer lives in the app under `Projects/tools/`: armador is now a standalone repository,
and an app installs it as a pinned prebuilt release. The move is described in the plan
[`../plans/2026-12-05-extraction-and-shared-wow.md`](../plans/2026-12-05-extraction-and-shared-wow.md).
