# ADR-0011: armador works on schemes, not on "the app"

**Status:** Accepted
**Date:** 2026-12-12

## Context

With the app's facts gathered from its Tuist manifests
([ADR-0010](0010-armador-declares-no-configuration.md)), armador needed a rule for what a command builds, tests, runs and releases. The first rule looked for
"the app": the target of product `app`, named like the workspace. It failed on the first two apps
tried. One app has 76 targets of which 14 build an app (the app, examples, test hosts), and its app
target is not named after the project. The other has four targets of product `app` and a second project
the workspace lists. A real app has many targets that build an app (examples, test hosts, a watch app),
and no rule picks one of them reliably.

The next step inferred each scheme's contents from the dump, taking the test targets that depend on a
scheme's target as what that scheme tests. The first real run in an app proved this wrong: with no
scheme declared, Tuist groups test targets into schemes by name, not by dependency. `<X>Tests` and
`<X>UITests` land in a scheme named `<X>` that no target is named after, while the app target's own
scheme tests nothing, and `xcodebuild` refused the scheme armador had inferred.

## Decision

**armador works on schemes. Every fact that differs between the things an app builds is a fact of a
scheme, and the schemes are read from the `.xcscheme` files Tuist generated.**

- The default scheme is named after the workspace, else the project; a command given no scheme uses it.
- A scheme's targets built, its archived app, its tested targets and its test plans are what its
  generated file says, for the workspace and for each project. Nothing is inferred from target
  dependencies, and the dump's scheme data is not used.
- The platforms, the bundle id and the tests are per scheme: the platforms are the destinations of the
  targets the scheme builds, the bundle id that of the app it builds.
- A command refuses a platform its scheme does not build for, before any other work, naming the scheme
  and its platforms.
- The Tuist folder is the repository root when it holds a manifest, else the single folder one level
  down that does.

## Alternatives weighed

- **A rule that finds "the app"** among the targets: by product type, by name, by the workspace's name.
  Each version failed on one of the first two apps; a second app in one repository, an example app or a
  watch app breaks any such rule.
- **Inferring a scheme's tests from target dependencies.** Tuist does not group tests that way, so the
  inference named schemes that do not test what armador believed; only the generated files say what
  `xcodebuild` will run.
- **The schemes as the manifests declare them** (`tuist dump`). An app that declares no scheme, the
  common case, gets Tuist's generated ones, which the dump does not hold.

## Consequences

- A second app in one repository is another scheme, not a second configuration.
- `generate` must run `tuist generate` before gathering, since the scheme files are its output; the
  scheme files are untracked and not part of the stamp.
- Statements about "the app's platforms" mean the default scheme's, everywhere armador uses them (the
  test matrix's baseline, the simulator runtimes `machine` requires, the default of `--platforms`).
- Two apps of one repository releasing separately is not covered yet: a release archives the default
  scheme.

## References

- [`../reference/app-conventions.md`](../reference/app-conventions.md) § 3. Target and scheme names
- [`../reference/gotchas.md`](../reference/gotchas.md)
  § *Tuist's generated schemes group tests by NAME, not by dependency*
- [`../reference/commands.md`](../reference/commands.md), the platform refusal above its first section
- [ADR-0010](0010-armador-declares-no-configuration.md)

## Superseded in part

The test matrix's baseline and the runtimes `machine` requires now also count watchOS and tvOS when only the
tests scheme builds for them. `run`, `shot` and `showcase` take the bundle id of the app the scheme builds
for their platform, since a scheme can build one app per platform
([`../specs/build-and-commands.md`](../specs/build-and-commands.md) § Run, screenshot, inspect).
