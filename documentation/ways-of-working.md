# Documentation ways of working

This is armador's own manual for the documentation convention its commands expect in an app's repository.
The rules themselves are in `.armador/wow.md`, which every app receives and which wins where the two
differ; this page holds only what `wow.md` leaves to it: what each folder holds, the board's item states
and rotation as `armador roadmap` and `armador roadmap rotate` implement them, how a work number is picked,
and the decision record's skeleton. This repository follows the same convention for its own documents (one
board, `roadmap/standalone-tool.md`, with no `.log.md` beside it; its plans live in `plans/`).

The guiding split is by **lifecycle**, not by date: durable knowledge is keyed by topic, decisions are
keyed by number, and the chronological record lives in `git log` — not in a document that only grows.

## Layout

The folders are the ones `.armador/wow.md` § Docs names. What each holds, and when it changes:

| Folder / file | Holds | Keyed by | Lifecycle |
|---|---|---|---|
| `roadmap/` | Live status, **two files per feature**: `<feature>.md` (light task board) + `<feature>.log.md` (detailed changelog); `archive/<feature>/` holds what each close-out rotated out ([Rotating a board at close-out](#rotating-a-board-at-close-out)). `armador roadmap` prints the boards with per-state counts and dependency order; `--open` lists every open item by state tag. No shared index, so branches never collide. | feature | continuously edited |
| `decisions/` | **Decision records** — one architecturally significant decision each ([Working with decision records](#working-with-decision-records)) | number | immutable; *superseded*, never edited |
| `specs/` | How a subsystem works **today** | topic | edited to track current truth |
| `reference/` | External facts, how-to pages (releasing, capturing, recovering a device's logs), a reference page's evidence in a folder beside it with an index, the command index (`commands.md`) and the gotchas (`gotchas.md`) | topic | stable; a how-to page is edited in place |
| `plans/` | Forward-looking implementation plans for work in flight | feature | removed when shipped (created as needed) |
| `design/` | Design hand-offs, and the showcase's pictures, which `armador showcase` writes to `design/current/` | topic | replaced by the next capture (created as needed) |
| `releases/` | The tracked record of every retained release, which `armador retain` writes | release | one per release, never edited (created as needed) |

An app may add folders of its own (a glossary, for one); the ones above are the ones armador's commands
and this convention rely on.

## Where does a new doc go?

`.armador/wow.md` § Docs places most documents. Three cases it leaves to this page:

- **Looking up an external fact** (an endpoint, a file format) → `reference/`.
- **A command — a new or changed task, a flag that matters** → `reference/commands.md`, the command index:
  the form, the flags, one line of purpose and a pointer. How it behaves goes in the spec that owns it;
  the *rule* about running it (mandatory, forbidden, always/never) stays in the repository's agent
  instructions. No history in either — that is `git log` and the roadmap logs.
- **A working agreement on *how an agent should work*** (verification discipline, logging, delegation,
  commit ritual) → the shared rules are in `.armador/wow.md`; an app's `AGENTS.md` adds only what is
  specific to that app. The *why*, the mechanism and the examples go in the spec that owns them.

## Roadmap item states

`.armador/wow.md` § Docs gives the form of an open item and the set of states. The tag applies to every
**open** item on an active board (`- [ ]`, at any indentation, nested sub-items included), immediately
after the checkbox:

    - [ ] `ready` **FEAT-0001.3 — …**

- The set is fixed, and the order `.armador/wow.md` lists it in is the display order.
- A tag left on a done item (`- [x]`) is ignored.
- **Changing an item's state means changing its tag** — the tag is the state; prose beside it is not.
- An `owner` item has one of the two forms `.armador/wow.md` § Docs gives, a decision or an action owed, and
  a `blocked` item the one form given there. What another document says about the item is linked from its
  prose; its lines are short enough to be read in the listing, which cuts each at 130 columns.
- `armador roadmap` names the board, the line and the item in its warning for a missing or unknown tag,
  and for each thing an `owner` or a `blocked` item lacks.
  Each board row shows its open items' per-state counts, and `armador roadmap --open` lists every open
  item grouped by state, an `owner` or a `blocked` item with its lines.
- Archived boards are history and are not checked.

`armador roadmap` orders the boards by their `depends_on` edges and warns about a name that matches no
board.

## Rotating a board at close-out

`.armador/wow.md` § Docs says the log is rotated and history is frozen. A live board holds what is open;
history rotates out on every merge and is frozen, never deleted.

```
documentation/roadmap/
  <board>.md            live: frontmatter, title, a link to the archive index, open items
  <board>.log.md        narrative since the last rotation only
  archive/<board>/
    README.md           index: one line per chunk (link, date, items moved)
    <id>.md             frozen: the done items and the narrative that closed with the work <id>
```

- **When:** the close-out of a piece of work, not of each task inside it. On a branch, that is its last
  commit before the PR, so the rotation merges with the work and touches only the feature's own files.
  `armador roadmap rotate <board> <id>` (`--dry-run` first to see what moves), with the work's id,
  moves every `- [x]` item and the whole log body into `archive/<board>/<id>.md`, adds the index line,
  and leaves the open items where they were. A board can have nothing open before that, while its work
  has tasks on another board: `armador roadmap` then prints a note that names the rotation, and passes.
- **A finished feature** — no open item left — rotates the same way; the live board and log are then
  removed, and the whole history sits under `archive/<board>/`. A `depends_on` naming it still resolves,
  and so do links: every relative link to the removed board or log, in the documentation tree or the
  agent instructions, is re-pointed to the chunk (the log's to its `## Log` heading), and `--dry-run`
  lists each one.
- **A reopened board** closing under the same id continues its chunk: the new done items and log
  go under `## Continued — <date>` after the chunk's text, which is never edited, and the README's line
  for the id is updated rather than repeated. A rotation under any other existing chunk refuses.
- **Boards archived before rotation existed** stay as flat `archive/<board>.md` + `.log.md` files; they
  are history and are not reshaped.

## Branch names and task ids

`.armador/wow.md` § Docs defines the work id, its kinds, the shared sequence, the task counter and the
branch names. One id names a piece of work, and every task inside it derives from that id. The branch, the
board, the commits' scope (`docs(<ID>): …`), the archive's chunk and the PR all quote the same string, so
nothing needs reconciling.

### Branch names

    <kind>/<ID>-<3-6 word kebab description>

A number is used exactly once across every kind, so the number alone identifies the work and
`FEAT-0007`/`FIX-0007` can never both exist.

armador's sequence starts at `0001`: the decision records `0001` to `0012` and the branch `TASK-0013` are
its first entries, so the next free number is `0014`. The next work item of **any** kind — decision,
feature, fix or task — takes the number one past the highest any kind has spent.

**Picking the next `NNNN`.** With parallel worktrees, "available" means one past the highest number spent
anywhere: every local and remote branch's tree (`git grep` over each ref), each worktree's working tree
including uncommitted files (`git worktree list`, then its `documentation/decisions/` and
`documentation/roadmap/`), and the branch names themselves.

**Scope of that rule: `NNNN`, and nothing else.** It governs the moment a *new* piece of work is
christened — a new branch, a new task on an app that works on one branch, a new decision record. It says nothing about the dotted counters inside a
board (below). Adding a task to a board that already exists spends no number from the global sequence, so
there is nothing to allocate and nobody to ask.

Issue-tracker numbers are **not** used for this.

### Task ids on a board

A later batch of tasks picks up after the highest existing counter; it does **not** start a second family.
Several numbering schemes in one file are unreadable.

**Continuing a board's sequence needs no allocation.** The branch id was assigned once, when the branch
was cut; every task under it derives from that id, so filing a new one is bookkeeping done without asking —
find the highest counter, take the next. Work discovered mid-branch that belongs to the branch is filed on
the branch, not deferred for a number.

Consequences worth accepting up front:

- **Forward-only.** Live branches are not renamed — renaming breaks worktrees, and archived boards are
  historical record.
- **A prefix outlives its etymology, and that is fine.** Continuity beats etymology — say so in the board
  rather than coining a new prefix.
- **Sub-items of a task are not board tasks.** A list of findings under one task keeps its own bare
  numbering.

## Evidence in a document

`.armador/wow.md` § Docs says where evidence sits and how a picture is embedded. The detail:

- **One folder per work item and topic**, such as `reference/FEAT-0001-<topic>/` beside
  `reference/<topic>.md`, which a later run adds to or replaces pictures in.
- **The document embeds each picture** (`![caption](FEAT-0001-<topic>/NN-….jpg)`), so the pictures show
  when it is opened; a bare link is not enough. Sandboxed readers such as Quick Look are given the
  document's folder only, and draw an empty box for a picture outside it.
- **A copied picture's folder has an index** pointing back to the original's.
- **Downscaled means 900 px on the long edge, JPEG**, as `sips -Z 900 -s format jpeg -s formatOptions 70`
  makes them. Accessibility dumps are working files too, their frames quoted in the index. A capture that
  is not committed is not evidence anyone else can read.

## What does *not* go in a doc

The build-by-build history — "phase 8 shipped on date X via commit Y, suite 573/0" — lives in `git log`
and commit messages, not in a document. Specs and decision records capture the durable *result* and
*rationale*; the journey is recoverable from git. This keeps documents cheap to read and free of stale
play-by-play.

## Working with decision records

A **decision record** (an Architecture Decision Record, ADR) captures **one** architecturally significant
decision. *How* a system works today lives in `specs/`; *why* it works that way lives in a decision
record. `.armador/wow.md` § Docs says when one is earned, that it is immutable, its file name and its
sections. The detail:

- **The number is the next in the global work sequence** ([Branch names and task ids](#branch-names-and-task-ids)),
  *not* the next unused decision number. Gaps in `decisions/` are expected: they are numbers spent on other
  kinds of work.
- **A diagram sits beside its record, not in a subfolder**, linked as `![…](NNNN-diagram-<name>.svg)`, so
  the files sort with their record. The rendered image is what a reader sees: Xcode's Markdown preview,
  for one, draws images but not Mermaid.
- **A web address breaks offline reads and DocC symbol graphs**, which is why a record is referenced by
  relative path or plain text.

### Decision record skeleton

```markdown
# ADR-NNNN: <Title>

**Status:** Proposed | Accepted | Superseded by ADR-NNNN
**Date:** YYYY-MM-DD

## Context
<the forces: what problem, what constraints, what pressure to decide>

## Decision
<the choice, stated in the active voice>

## Alternatives
<what else was considered and why it lost>

## Consequences
<what becomes easier, what becomes harder, what is now owed>

## References
<relative paths to specs, related decision records, roadmap entries>
```
