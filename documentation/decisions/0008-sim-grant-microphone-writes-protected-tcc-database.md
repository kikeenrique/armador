# ADR-0008: `sim-grant-microphone` writes the host's protected per-user TCC database on Codemagic

> Imported from the app repository armador was extracted from; "ExampleApp" stands for that app.
> Later changes are recorded in this repository's own documents.

**Status:** Accepted
**Date:** 2026-10-24

## Context

Booting a visionOS simulator on a Mac where the microphone permission for
`com.apple.CoreSimulator.SimulatorTrampoline` is undecided raises the host prompt *"Allow
SimulatorTrampoline.xpc to access your microphone?"*. Until it is answered, the simulator's backboardd
aborts in a loop (`Initialize: RPC timeout. Apparently deadlocked. Aborting now.`), SurfBoard cannot launch
the test host, and xcodebuild fails above the test level with a wall of per-test timeouts. Codemagic's
macOS 27 image leaves the permission undecided. Observed on a Codemagic VM over VNC: 6 aborts in 70 s with
the prompt unanswered, 0 once it was answered with Allow.

The permission is the **host Mac's**, not the simulator's: it is one row in the host user's privacy
database (`TCC.db`). On macOS 27 that database moved from `~/Library/Application Support/com.apple.TCC/`
into a `tccd`-owned container, `/private/var/containers/Data/ProtectedSystem/<UUID>/Data/Library/Application
Support/com.apple.TCC/TCC.db`, which a terminal cannot even list. Apple's position (DTS, developer forums
thread 834560): TCC's on-disk settings are an undocumented implementation detail; the supported routes are
System Settings and MDM, and for VMs, answering the prompt once in the image before it is snapshotted. MDM
privacy profiles can only deny the microphone. GitHub's macOS 27 runner image writes this row as root while
it is provisioned (`configure-tccdb-macos-27.sh`); Codemagic's does not.

## Decision

**`armador sim-grant-microphone --apply` writes that one row into the host's per-user TCC database, and on
macOS 27 it does so as root through `sudo -n`. It runs only from `codemagic.yaml`.**

- **The row.** Service `kTCCServiceMicrophone`, client `com.apple.CoreSimulator.SimulatorTrampoline`,
  `client_type` 0 (bundle id), `auth_value` 2 (allowed) — GitHub's row, written `INSERT OR REPLACE` with
  the time of the write (`TCCAccessStatements`). Nothing else in the database is touched.
- **Where.** Up to macOS 26, the legacy `~/Library/…/TCC.db`, through `sqlite3` without sudo
  (`MicrophoneGrantPlan`); a file macOS refuses to open fails with the reason. When that file is missing
  (macOS 27), `ProtectedTCCDatabasePlan`: `sudo -n find` six levels under the container; several matches →
  keep the one `sudo -n lsof -c tccd` shows open; anything but exactly one is an error. Then
  `sudo -n sqlite3` writes the row, reads it back, and `sudo -n killall tccd` lets launchd relaunch it.
- **Dry run by default.** Without `--apply` it reads the current row and prints every command it would run.
  An allowed row is left alone. Without password-free sudo it fails at once, nothing changed.
- **Where it runs.** The "Pre-allow the simulator's microphone" step of Codemagic's `build-and-unit-tests`
  and `test-visionos` workflows, before the first simulator boot; the step never fails the build and logs
  `grant: applied|refused`. No GitHub workflow calls it.

## Alternatives weighed

- **Answer the prompt in the VM image.** Apple's supported remedy, and the proper one — but the image is
  Codemagic's. It was asked of Codemagic, which took it to its build-image team.
- **An MDM privacy profile.** Not possible: such a profile can only deny microphone access.
- **A clicker pressing Allow through the Accessibility API.** Tried on Codemagic: it pressed nothing, while
  the grant alone removed the prompt.
- **Write without root.** Not possible on macOS 27: the user cannot even list the container
  ("Operation not permitted").
- **Prompt for a sudo password.** Rejected: a CI step would wait for input, so every command is `sudo -n`
  and a password requirement is a fast, named failure.

## Consequences

- **Risk: it weakens a macOS consent control** on the machine it runs on, by writing TCC's undocumented
  state as root and restarting every `tccd`. Codemagic's VMs are ephemeral, so the change dies with the VM.
  Nothing in the command detects a CI host; the limits are `--apply`, password-free sudo, and the rule that
  it is never run with `--apply` on a personal Mac.
- **Limits.** The layout may change in any macOS release; the read-back, not the write, says it worked.
  It grants the microphone to the simulator trampoline only — no other service or client.
- **Observed** on Codemagic (macOS 27.0.1, Xcode 27.0): one database found, the row written and read back,
  the host's TCC log showing no `AUTHREQ_PROMPTING`, 0 backboardd aborts, and `test-visionos` running its
  Snapshot and UI suites with no crash loop.
- The step is dropped once a Codemagic image boots the simulator without the prompt.
- Pure parts pinned by `MicrophoneGrantPlanTests`, `ProtectedTCCDatabasePlanTests` and
  `TCCAccessStatementsTests`; the sudo path itself is exercised only on Codemagic.

## References

- [`../specs/build-and-commands.md`](../specs/build-and-commands.md) § Run, screenshot, inspect
  (`sim-grant-microphone`).
- [`../specs/testing-strategy.md`](../specs/testing-strategy.md) § CI, the Codemagic visionOS paragraph.
- [`../reference/gotchas.md`](../reference/gotchas.md) § *The visionOS simulator's backboardd aborts in a*
  *loop until the Mac's microphone prompt for SimulatorTrampoline is answered*.
- `Projects/tools/Armador/Sources/armador/SimGrantMicrophoneCommand.swift` and
  `SimGrantMicrophoneCommand+ProtectedDatabase.swift`; `ArmadorCore/ProtectedTCCDatabasePlan.swift`,
  `MicrophoneGrantPlan.swift`, `TCCAccessStatements.swift`; `codemagic.yaml`.
