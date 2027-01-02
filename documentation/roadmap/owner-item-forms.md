---
feature: an owner or a blocked item on the roadmap can be understood from the listing
branch: main
---
# An `owner` or a `blocked` item can be understood from the listing

The work's id is `FEAT-0023`: one past the highest number spent, `FIX-0022`, found by reading this folder,
its archive, the decision records and the branches of the one worktree.

An `owner` item was a finding in prose, and `armador roadmap --open` printed its headline alone, so the
owner could not answer it from there; a `blocked` item did not say there what it waits on. Decided by the
owner: an item in either state has a fixed shape, which the command checks and prints. The shape is in
[`.armador/wow.md`](../../.armador/wow.md) § Docs, and what the command does with it in
[the specs](../specs/build-and-commands.md) § Style, docs, housekeeping.

## Open

- [ ] `blocked` **FEAT-0023.2, in the apps — Each app's open `owner` and `blocked` items have their form.**
  The items are rewritten there as [the upgrade steps](../reference/app-conventions.md) say.
  - *Waits on:* each app's pin bump to a release that carries the change.
  - *Done when:* `code-style-check` passes there at that pin, with the items rewritten.

## Done

- [x] **FEAT-0023.1 — `armador roadmap` checks an `owner` item's form and prints its lines.** A headline that
  ends with `?` is a decision and carries what a yes changes, the cost and the recommendation; any other is
  an action and carries what is owed. Seen: the logic tests of both forms, of each warning and of the
  listing; and the built command on this repository's boards, whose one `owner` item was rewritten, and on
  a board with malformed items, where it exits 1 and names each missing line.
- [x] **FEAT-0023.3 — `armador roadmap` checks a `blocked` item's form and prints its lines.** Such an item
  says what it waits on and what is seen when it closes, through the same code as an `owner` item. Seen:
  the logic tests of the lines, of each warning and of the listing; and the built command on this
  repository's boards, whose open `blocked` items were rewritten, where it exits 0, and on a board with
  malformed ones, where it exits 1 and names each missing line.
