# ADR-0012: The developer's values live in armador's own file

**Status:** Accepted
**Date:** 2026-12-12

## Context

A few values belong to the developer, not to the app: the signing team, the copyright owner and notice
of the Swift file headers, and, for armador's own release only, the Developer ID signing identity and
the notary profile. They are per person and account-specific, so they may never be a literal in a
tracked file, and one developer may sign two apps with different teams or owners. With the app's
structure gathered from its manifests ([ADR-0010](0010-armador-declares-no-configuration.md)), these
values needed a home of their own.

## Decision

**The developer's values live in one file of armador's, outside every repository:
`~/.config/armador/config.toml` (`$XDG_CONFIG_HOME/armador/config.toml`).**

- `[general]` holds `team`, `copyright_owner` and `copyright_notice` for every app.
- `[app.<name>]` overrides those three for the app whose default scheme is `<name>`.
- `[armador]` holds `sign_identity` and `notary_profile`, for armador's own release only.
- Precedence: the environment variable, then the app's section, then (for the copyright owner only) the
  app's Tuist `organizationName`, then `[general]`. CI, which has no such file, sets the variables.
- `armador config` shows each value and its source, `config --init` writes a commented template, and
  `config get <key>` prints one value for a task of the app's own or of this repository.
- The App Store Connect key is not in the file: it comes from the environment, then the JSON key file
  in Apple's standard folder, `~/.appstoreconnect/private_keys/`.

## Alternatives weighed

- **The app's `mise.toml` or its untracked `.env.local`.** A value there is copied into every checkout
  and worktree of the app and must be set again in each; `mise.toml` is tracked, so it can hold no
  account value at all.
- **The developer's global mise configuration.** Tried and reversed: the values reached every task, but
  they are armador's values, read by armador alone, and belong in armador's file, where `armador config`
  can report them and a per-app section can override them.
- **The App Store Connect key in the file.** Apple's standard key folder already serves: altool and
  other tools find the key there, and a second copy of its location would only drift.

## Consequences

- One file per developer serves every app and every checkout; nothing per developer enters a
  repository.
- Tuist evaluates manifests in a process of its own that sees only `TUIST_`-prefixed variables and
  cannot read the file, so armador hands the team to Tuist: it sets `TUIST_DEVELOPMENT_TEAM` for every
  `tuist` it starts, unless the variable is already set, and an app's manifests read that variable
  instead of deriving the team themselves. A `tuist generate` run by hand outside armador gets no team.
- An app's own task that needs a developer value reads it with `armador config get <key>`.
- A file that does not parse stops every command that reads it, naming the line.

## References

- [`../reference/environment.md`](../reference/environment.md) § The developer's armador file
- [`../specs/testflight-delivery.md`](../specs/testflight-delivery.md) § Signing team
- [`../contributing/releasing.md`](../contributing/releasing.md) § One-time setup
- [ADR-0010](0010-armador-declares-no-configuration.md)
