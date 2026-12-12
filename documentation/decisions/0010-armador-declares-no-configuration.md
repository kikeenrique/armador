# ADR-0010: armador declares no configuration — `generate` gathers the app's facts into one file

**Status:** Accepted
**Date:** 2026-12-12

## Context

Once armador left the app it was built in, every name it had hard-coded became a setting. The first
design read them from the `[env]` table of the app's `mise.toml`: about twenty-five variables at its
height, from `APP_NAME`, `APP_BUNDLE_ID` and `APP_PLATFORMS` to `WORKSPACE_DIR`, `MODULES_DIR`,
`TEST_SCHEME_MACOS`, `RELEASE_SCHEME` and the two release-hook variables. Nearly every one repeated
something the app's Tuist manifests already state: the workspace and project names, the targets with
their bundle ids and destinations, the source folders. An app had to keep the two in step by hand, and a
drift showed only when a command built the wrong thing.

Trying the mechanism on two apps, reading only, showed what the manifests give for free: `tuist dump`
of a project, a workspace or a config needs no installed dependencies, takes about half a second and
changes nothing in the checkout, and returns the names, the organisation name, the workspace's project
paths and every target with its product type, bundle id, destinations and deployment targets.
`mise tasks ls --json` gives every task.

## Decision

**armador declares no configuration for an app. `armador generate` (`mise run generate`) gathers the
facts it needs into one generated, untracked file, `build/armador.json`, and every other command reads
that file.**

- `generate` checks the Tuist version, takes the app's name from an early `tuist dump`, runs
  `tuist install` when the app has Tuist dependencies and `tuist generate --no-open`, then gathers the
  dumps of the workspace, the config and each project, the `.xcscheme` files Tuist generated, and the
  mise task list.
- The file is stamped with a hash of its inputs (the manifests, the `Tuist/` folder Tuist uses,
  `mise.toml` and the task files). A command that needs the facts stops on a missing, stale or
  other-version file and says to run `mise run generate`; about twenty commands need no facts.
- What the manifests do not say stays in `[env]`: `XCODE_VERSION`, the `SIM_*` values, `WORKTREE_TAG`,
  `BUILD_ENV`, `DOCC_SKIP_TARGETS`, and `DEST_MACOS`, which has a default.
- An optional release step is a mise task of a fixed name (`release-archive-audit`,
  `release-upload-check`), run when the gathered task list holds it.
- The file holds no secret, team, key or path outside the repository.

## Alternatives weighed

- **The environment variables an app declared** (the design this replaces). They repeated the Tuist
  manifests, so every app carried a second, hand-kept copy of its own structure, and armador could not
  tell when the copy was wrong.
- **A `[config]` section in mise.** The same duplication in another table, with a parser of armador's
  own over mise's file.
- **A Tuist plugin.** It would read the graph inside Tuist, but adds a plugin to install, version and
  keep compatible beside armador itself: more moving parts than one command.
- **`tuist graph`.** It fails until the dependencies are installed, so it cannot serve a fresh checkout;
  `tuist dump` does not need them.

## Consequences

- An app describes itself once, in its Tuist manifests; its `[env]` keeps only the toolchain, the
  simulators and the build environment.
- `mise run generate` comes first, after a checkout and after every manifest or task change; a command
  run on a stale file stops instead of acting on old facts.
- armador depends on the shape of `tuist dump` and of Tuist's generated scheme files; a Tuist release
  that changes either is caught by `generate` failing to decode, and the lowest supported Tuist is
  stated and checked.
- The removed variables are read by nothing: `APP_NAME`, `APP_BUNDLE_ID`, `BUNDLE_ID_<scheme>`,
  `APP_MODULE`, `APP_PLATFORMS`, `WORKSPACE_DIR`, `MODULES_DIR`, `TEST_SCHEME_MACOS`, `RELEASE_SCHEME`,
  `RELEASE_ARCHIVE_AUDIT_TASK`, `RELEASE_UPLOAD_CHECK_TASK`.

## References

- [`../specs/build-and-commands.md`](../specs/build-and-commands.md) § Hard rules
- [`../reference/commands.md`](../reference/commands.md) § Setup & support files (`generate`)
- [`../reference/environment.md`](../reference/environment.md)
- [ADR-0011](0011-armador-works-on-schemes.md), [ADR-0012](0012-developer-values-in-armadors-own-file.md)
- [`../plans/2026-12-05-extraction-and-shared-wow.md`](../plans/2026-12-05-extraction-and-shared-wow.md),
  whose configuration design this replaces
