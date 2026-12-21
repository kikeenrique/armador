# Documentation ways of working

This is the documentation convention armador's commands expect in an app's repository: how the
`documentation/` folder is organized, where a new document goes, how roadmap boards and their item states
work, how branches and tasks are named, and how decision records are kept. armador's `roadmap show` and
`roadmap rotate` commands implement parts of it, and this repository follows the same convention for its
own documents (one board, `roadmap/standalone-tool.md`, with no `.log.md` beside it; its plans live in
`plans/`).

The root is `documentation/`, spelled in lowercase: armador's commands read and write that path.

The guiding split is by **lifecycle**, not by date: durable knowledge is keyed by topic, decisions are
keyed by number, and the chronological record lives in `git log` — not in a document that only grows.

## Layout

| Folder / file | Holds | Keyed by | Lifecycle |
|---|---|---|---|
| `roadmap/` | Live status, **two files per feature**: `<feature>.md` (light task board) + `<feature>.log.md` (detailed changelog); `archive/<feature>/` holds what each close-out rotated out ([Rotating a board at close-out](#rotating-a-board-at-close-out)). `armador roadmap` prints the boards with per-state counts and dependency order; `--open` lists every open item by state tag. No shared index, so branches never collide. | feature | continuously edited |
| `decisions/` | **Decision records** — one architecturally significant decision each ([rules below](#working-with-decision-records)) | number | immutable; *superseded*, never edited |
| `specs/` | How a subsystem works **today** | topic | edited to track current truth |
| `reference/` | External facts, how-to pages (releasing, capturing, recovering a device's logs), a reference page's evidence in a folder beside it with an index, the command index (`commands.md`) and the gotchas (`gotchas.md`) | topic | stable; a how-to page is edited in place |
| `plans/` | Forward-looking implementation plans for work in flight | feature | archived or removed when shipped (created as needed) |
| `design/` | Design hand-offs, and the showcase's pictures, which `armador showcase` writes to `design/current/` | topic | replaced by the next capture (created as needed) |
| `releases/` | The tracked record of every retained release, which `armador retain` writes | release | one per release, never edited (created as needed) |

An app may add folders of its own (a glossary, for one); the ones above are the ones armador's commands
and this convention rely on. Two things stay out of the tree: what a test
reads (a fixture, a recorded capture) lives in the test folder that uses it, and an app's own scripts
and tools live under `tools/` at the repository root.

## Where does a new doc go?

- **Recording *why* a hard-to-reverse architectural choice was made** → a new `decisions/NNNN-*.md`
  ([Working with decision records](#working-with-decision-records)). Only for decisions that are
  significant, costly to reverse, and likely to be re-questioned. A reversible scoping call is a roadmap
  task (a line in the owning `roadmap/<feature>.md`), not a decision record.
- **Describing how something works now** → add to or create a `specs/*.md`. Present tense; link the
  decision records for the *why*; don't paste history.
- **Planning work about to be done** → `plans/<feature>.md`. When it ships, fold the durable parts into
  `specs/` (and a decision record if a decision was made), then remove the plan (git keeps it).
- **Status / roadmap changes** → edit the owning `roadmap/<feature>.md` (move a task from open to done; at
  each branch's close-out the done items and the log rotate into `roadmap/archive/<board>/` —
  [Rotating a board at close-out](#rotating-a-board-at-close-out)). New feature → a new file. View with
  `armador roadmap`; every open item's state tag: [Roadmap item states](#roadmap-item-states).
- **Looking up an external fact** (an endpoint, a file format) → `reference/`.
- **Saying how to do something** (releasing, capturing, recovering a device's logs) → a how-to page
  under `reference/`, edited in place; no folder of its own.
- **Raw evidence a document relies on** (captures, logs, dumps, pictures) → a folder beside that
  document, named `<ID>-<topic>` after the work it serves, or by topic alone for work with no id, never
  by date, with a `README.md` index ([Evidence in a document](#evidence-in-a-document)).
- **What a test reads** (a fixture, a recorded capture) → the test folder that uses it, never the
  documentation tree.
- **A script or tool of the app's own** → `tools/` at the repository root; tools are not documents.
- **A command — a new or changed task, a flag that matters** → `reference/commands.md`, the command index:
  the form, the flags, one line of purpose and a pointer. How it behaves goes in the spec that owns it;
  the *rule* about running it (mandatory, forbidden, always/never) stays in the repository's agent
  instructions. No history in either — that is `git log` and the roadmap logs.
- **A non-obvious, hard-won fact** (a Tuist quirk, a platform gotcha, a "do not re-chase this") →
  `reference/gotchas.md`.
- **A working agreement on *how an agent should work*** (verification discipline, logging, delegation,
  commit ritual) → the repository's agent instructions file at its root — the single home for agent
  rules, one line each with a pointer; the *why*, the mechanism and the examples go in the spec that owns
  them. That is a separate concern from the documentation practices on this page.

## Roadmap item states

Every **open** item on an active board (`- [ ]`, at any indentation, nested sub-items included) carries
exactly one state tag in backticks, immediately after the checkbox:

    - [ ] `ready` **FEAT-0001.3 — …**

| Tag | Means the item |
|---|---|
| `ready` | can be done now |
| `ci` | is done locally, and closes when a CI run confirms it |
| `device` | needs a real device or a person's judgement |
| `owner` | waits on the owner's decision, go, or action |
| `external` | waits on Apple, Tuist, xcsift or another third party |
| `blocked` | waits on another item or board |
| `kept` | is kept open on purpose by the owner |

- The set is fixed, and the table's order is the display order.
- A done item (`- [x]`) needs no tag; a tag left on one is ignored.
- **Changing an item's state means changing its tag** — the tag is the state; prose beside it is not.
- `armador roadmap` enforces it: an open item with no tag, or a tag outside the set, is a warning that
  names the board, the line and the item, and the command exits 1. Each board row shows its open items'
  per-state counts, and `armador roadmap --open` lists every open item grouped by state.
- Archived boards are history and are not checked.

A board's frontmatter may name the boards it waits on (`depends_on: [other-feature]`); `armador roadmap`
orders the boards by those edges and warns about a name that matches no board.

## Rotating a board at close-out

A live board holds what is open; history rotates out on every merge and is frozen, never deleted.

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
  `armador roadmap rotate <board> <id>` (`--dry-run` first to see what moves), with the work's id
  (`TASK-NNNN`, never a task's dotted counter), moves every `- [x]` item and the whole log
  body into `archive/<board>/<id>.md`, adds the index line, and leaves the open items where they were.
- **The archive may hold dated records.** Beside a decision record's Date line, it is the only place where
  a document carries a date, and only when the date is part of what the record says: a protocol run, a
  device session, a field check.
  A frozen record is never edited, and no living document grows by date.
- **Distill first.** Before rotating, anything still true in the outgoing items or log reaches its spec,
  gotchas entry or decision record. The archive is history, never the only copy of a current fact.
- **A finished feature** — no open item left — rotates the same way; the live board and log are then
  removed, and the whole history sits under `archive/<board>/`. A `depends_on` naming it still resolves,
  and so do links: every relative link to the removed board or log, in the documentation tree or the
  agent instructions, is re-pointed to the chunk (the log's to its `## Log` heading), and `--dry-run`
  lists each one.
- **A reopened board** closing under the same id continues its chunk: the new done items and log
  go under `## Continued — <date>` after the chunk's text, which is never edited, and the README's line
  for the id is updated rather than repeated. A rotation under any other existing chunk refuses.
- **Budget:** `armador roadmap` prints a notice, without failing, for a live board over 150 lines or
  holding done items; the cure is the next close-out's rotation.
- **Boards archived before rotation existed** stay as flat `archive/<board>.md` + `.log.md` files; they
  are history and are not reshaped.

## Branch names and task ids

One id names a piece of work, and every task inside it derives from that id. The branch, the board, the
commits' scope (`docs(<ID>): …`), the archive's chunk and the PR all quote the same string, so nothing needs
reconciling. Work is tracked as tasks with ids in every app.

**An app that works on one branch** takes its ids the same way without cutting a branch: a piece of
work gets `TASK-NNNN` (or `FEAT`, `FIX`) from the same global sequence below, and the board, the
commits and the rotation quote it as they would a branch's.

### Branch names

    <kind>/<ID>-<3-6 word kebab description>

| Kind | Prefix | For |
|---|---|---|
| `feature/` | `FEAT-NNNN` | new capability |
| `fix/` | `FIX-NNNN` | defect work |
| `task/` | `TASK-NNNN` | chores, tooling, docs, refactors |
| `feature/` | `ADR-NNNN` | a branch that **executes an already-accepted decision record** — its own number is the id; do not mint a second one |

`NNNN` is four digits, zero-padded, drawn from **one global sequence covering `ADR`, `FEAT`, `FIX` and
`TASK` alike** — a number is used exactly once across every kind, so the number alone identifies the work
and `FEAT-0007`/`FIX-0007` can never both exist. `armador roadmap rotate` accepts only an id of this form,
`<KIND>-NNNN`; a dotted task counter (below) is not one.

armador's sequence starts at `0001`: the decision records `0001` to `0012` and the branch `TASK-0013` are
its first entries, so the next free number is `0014`. The next work item of **any** kind — decision,
feature, fix or task — takes the number one past the highest any kind has spent.

**Picking the next `NNNN`.** With parallel worktrees, "available" means one past the highest number spent
anywhere: every local and remote branch's tree (`git grep` over each ref), each worktree's working tree
including uncommitted files (`git worktree list`, then its `documentation/decisions/` and
`documentation/roadmap/`), and the branch names themselves. An agent that picks a number says which one and
how it was found, so a collision with work in flight elsewhere can be caught.

**Scope of that rule: `NNNN`, and nothing else.** It governs the moment a *new* piece of work is
christened — a new branch, a new task on an app that works on one branch, a new decision record. It says nothing about the dotted counters inside a
board (below). Adding a task to a board that already exists spends no number from the global sequence, so
there is nothing to allocate and nobody to ask.

Issue-tracker numbers are **not** used for this.

### Task ids on a board

A board's tasks are **the branch id plus a dotted counter** — `FEAT-0046.1`, `FEAT-0046.2`, … Tasks
continue **one** sequence for the life of the feature: a later batch picks up after the highest existing
number; it does **not** start a second family. Several numbering schemes in one file are unreadable.

**Continuing a board's sequence needs no allocation.** The branch id was assigned once, when the branch
was cut; every task under it derives from that id, so filing a new one is bookkeeping done without asking —
find the highest counter, take the next. Work discovered mid-branch that belongs to the branch is filed on
the branch, not deferred for a number.

Consequences worth accepting up front:

- **Forward-only.** Boards that predate the scheme keep the prefixes they have, and live branches are not
  renamed — renaming breaks worktrees, and archived boards are historical record. The scheme applies to
  work started after it is adopted.
- **A prefix outlives its etymology, and that is fine.** Continuity beats etymology — say so in the board
  rather than coining a new prefix.
- **Sub-items of a task are not board tasks.** A list of findings under one task keeps its own bare
  numbering.

## Evidence in a document

- **A label is never quoted bare.** A control, probe or variant label (`C3`, `P2`, `Q4`) means nothing
  outside the document that defines it, so every mention outside that document carries its location:
  `reference/<topic>.md` § The controls, C3. The same goes for a question's number in a reply: restate
  the question, not just its digit.
- **A UI decision put to the owner shows each option.** Every pending choice about what a person sees
  comes with a screenshot of today's state and of each alternative wherever one can be made (the app on a
  simulator, a throwaway control in an example app, Apple's own app for comparison); when an option cannot
  be pictured yet, say so and why. Text alone is not enough to decide on a layout.
- **A UI question is argued with pictures, not only text.** The captures behind a control, a device check
  or a comparison are committed in a folder **beside the document that cites them**, named by the work id
  the evidence serves and its topic, never by date (`reference/FEAT-0001-<topic>/` beside
  `reference/<topic>.md`): one folder per work item and topic, which a later run adds to or replaces
  pictures in, with a `README.md` index that says when each set was taken. The document **embeds** each
  picture (`![caption](FEAT-0001-<topic>/NN-….jpg)`) next to the claim it supports, so the pictures show
  when it is opened; a bare link is not enough. The path never climbs out of the document's folder with
  `../`: sandboxed readers such as Quick Look are given the document's folder only, and draw an empty box
  for a picture outside it. A picture a second document needs is copied into a folder beside that
  document, under the same file name, with an index pointing back to the original's. Commit only the
  pictures a claim needs, downscaled (900 px on the long edge, JPEG, as
  `sips -Z 900 -s format jpeg -s formatOptions 70` makes them); full-size originals and accessibility
  dumps are working files, their frames quoted in the index. A capture that is not committed is not
  evidence anyone else can read.

## What does *not* go in a doc

The build-by-build history — "phase 8 shipped on date X via commit Y, suite 573/0" — lives in `git log`
and commit messages, not in a document. Specs and decision records capture the durable *result* and
*rationale*; the journey is recoverable from git. This keeps documents cheap to read and free of stale
play-by-play.

## Working with decision records

A **decision record** (an Architecture Decision Record, ADR) captures **one** architecturally significant
decision: the context, the choice, the alternatives weighed, and the consequences. *How* a system works
today lives in `specs/`; *why* it works that way lives in a decision record.

**What earns one.** A decision that is **(a)** architecturally significant, **(b)** costly to reverse,
and **(c)** likely to be re-questioned later. If it fails any of the three it is *not* a decision record:
a reversible scoping call is a roadmap task; a pure tooling or process convention is a spec note or a line
in the agent instructions.

**Decision records are immutable.** A decision that changes isn't edited — it's *superseded* by a new
record that links back, and the old one's status flips to `Superseded by ADR-NNNN`. The record is the
history of what was believed and when, not a mutable current-state document.

**Two tiers — pick by scope.**
- A **cross-cutting** product / process / app-shell decision → `decisions/NNNN-*.md`.
- A decision **tied to one module's types** → that module's **DocC** catalog
  (`<Module>/Sources/<Module>.docc/<Name>ADR.md`), so it symbol-links and renders with the API. Boundary:
  lives inside one module and references its types → DocC; everything else → `decisions/`.

**Authoring a new decision record.**
1. Filename `decisions/NNNN-kebab-title.md`, where `NNNN` is the next number in the **global work**
   **sequence** shared with `FEAT`/`FIX`/`TASK` (§ Branch names and task ids) — *not* the next unused
   decision number. Gaps in `decisions/` are expected: they are numbers spent on other kinds of work.
2. MADR-lite structure: **Status / Date / Context / Decision / Alternatives / Consequences /**
   **References** (skeleton below). Statuses: `Proposed` · `Accepted` · `Superseded by ADR-NNNN`.
3. A diagram the record embeds sits **beside it, not in a subfolder**, as
   `decisions/NNNN-diagram-<name>.mmd` plus the rendered `.svg` the page links
   (`![…](NNNN-diagram-<name>.svg)`), so the files sort with their record. The rendered image is what a
   reader sees: Xcode's Markdown preview, for one, draws images but not Mermaid.
4. Link the record from the relevant `specs/` documents and roadmap entries.

**Linking.** Reference decision records by **relative path** (`decisions/NNNN-*.md`) or plain text —
**never** a `github.com` URL (DocC symbol graphs and offline reads break on those). In DocC, use symbol
links (\`\`Type/case(\_:)\`\`); never link a `private` symbol.

### Decision record skeleton

```markdown
# ADR-NNNN: <Title>

**Status:** Proposed | Accepted | Superseded by ADR-NNNN
**Date:** YYYY-MM-DD

## Context
<the forces: what problem, what constraints, what pressure to decide>

## Decision
<the choice, stated in the active voice>

## Alternatives weighed
<what else was considered and why it lost>

## Consequences
<what becomes easier, what becomes harder, what is now owed>

## References
<relative paths to specs, related decision records, roadmap entries>
```

## Conventions

- Cross-link freely: specs ↔ decision records ↔ roadmap. Reference real code paths and type names.
- Scratch and working files go in the repository's own untracked `tmp/` folder — never the system
  `/tmp`, never committed.
