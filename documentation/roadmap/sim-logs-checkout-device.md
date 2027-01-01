---
feature: sim-logs ignores the platform typed when it chooses the simulator
branch: main
---
# `sim-logs` ignores the platform when it chooses the simulator

The work's id is `FIX-0022`: one past the highest number spent, `FIX-0021`, found by reading this folder,
its archive, the decision records and the branches of the one worktree.

Reported by this repository's own session, in the fourth app's checkout at its pin of `2026.12.102`: with
twelve simulators booted, `armador sim-logs tvos --since 5m` exited 64 asking for `--udid`, while `run`,
`shot` and `crashes` for `tvos` each took the checkout's own Apple TV simulator there.

## Open

Nothing is open. Not seen in a run: a checkout whose simulator for the platform does not exist yet, which
the logic test covers, and `sim-logs ios` with the new choice.

## Done

- [x] **FIX-0022.2, in a run — A checkout's simulator that is not booted stops the command.** Seen by this
  repository's session with the built command in the fourth app's checkout, whose Vision Pro simulator was
  shut down: `armador sim-logs visionos --since 1m` exited 1 with a line that names that simulator and
  says the app must still be running there, and the simulator was still shut down afterwards.
- [x] **FIX-0022.1 — `sim-logs` reads the checkout's simulator for the platform typed.** Decided by the
  owner. With no `--udid` it finds the device as `crashes` does, and never creates or boots it: one that is
  missing or not booted stops the command with its name. `--udid` still wins as typed, and where the
  environment names no simulator for the platform the single booted one is read, as before. Seen: the logic
  test of the choice, which fails under the earlier rule; and the built command in the fourth app's
  checkout, with twelve simulators booted: `armador sim-logs tvos --since 10m`, with no `--udid`, named the
  checkout's Apple TV simulator, wrote 5 entries and exited 0.
