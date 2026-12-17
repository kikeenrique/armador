# Way of working

The rules every app built with armador shares, for people and for AI coding agents alike. An app's
own `AGENTS.md` imports this file and adds only what is specific to that app: its architecture, its
domain and its app-only rules.

Three rules about this file itself:

1. **No versions, pins or counts.** `mise.toml` and the project manifests own those.
2. **No dates and no work ids.** A sentence that carries one is a log entry and belongs in the app's
   docs.
3. **Each rule appears once.** An app's `AGENTS.md` links to a rule here instead of repeating it, and
   overrides one only by naming it.

## Working agreements

- **Never `git push`**, in any form, tags included. Commit locally, say the commits are local, and
  stop. The owner pushes.
- **A design conversation is not authorization.** Structural or multi-file work (CI topology,
  architecture, new tooling, a refactor across modules) needs an explicit go in answer to a clearly
  stated proposal. A correction, a preference or a follow-up question is not a go. A small direct
  request is a normal request.
- **State what was observed and what was inferred.** A green build plus a plausible cause is not
  verification, and a build does not prove runtime, input or audio behaviour. Say which platforms and
  flows were actually exercised; when something cannot be checked, say "unverified".
- **No machine-local or account-specific values in a tracked file**: no team ids, key ids, issuer
  UUIDs, key filenames, absolute home-directory paths or device identifiers, in code, comments or
  docs. Show the shape with a placeholder (`<key_id>`, `<udid>`). Account values come from the
  developer's armador file (`~/.config/armador/config.toml`) or from the environment, where a CI
  service puts its variables and secrets; the untracked `.env.local` holds what is per checkout or
  per machine, such as `DEVELOPER_DIR`.
- **Use what the platform supports.** When an official framework or API does the job, use it. When
  none does, do not build a custom mechanism straight away: lay out the alternatives with their pros
  and cons, and let the owner decide.
- **Before blaming the app's code for a misbehaving system API, run the minimal control**: Apple's
  textbook usage in a bare example target. A system app is not a valid control.
- **Durable knowledge goes in the app's docs**, in the same change that produced it, never in an
  agent's memory store.
- **A document written for review is not committed** until the owner has decided on it.
- **A new branch never tracks another branch.** Create it with `--no-track`
  (`git switch --no-track -c <new> <start>`), above all when it starts from a remote branch: without
  it the new branch tracks the start branch, and a later push that follows the tracking lands the
  commits there. Only the owner sets an upstream, when pushing.
- **A worktree is assigned by the owner.** A session works in the one worktree it was given and never
  creates another.

## Commands

mise owns every task and every tool pin (`mise.toml`); armador implements the tasks.

- **`mise install` is the bootstrap.** It installs the pinned tools, armador among them, and writes
  this file and the shared tasks.
- **Run tasks, not tools.** Never run `xcodebuild`, `tuist build` or `tuist test` directly, and never
  put an `xcodebuild` line or a fixed `-destination` in a task: `armador test` and `armador build`
  are the only entry points. The app's name, schemes, platforms and bundle ids come from its Tuist
  manifests, gathered by `mise run generate` into `build/armador.json` (run it first in a fresh
  checkout and after a manifest change); the simulators come from `mise.toml` `[env]`.
- **Never re-wrap a task**: no piping its output through a formatter and no redirecting it to a log
  file. The task already formats and saves its output.
- **Adapt the tooling instead of contorting a command.** A wrapper or a redirect needed twice becomes
  a task.
- **Build where the tools build by default.** Never pass a custom build directory
  (`-derivedDataPath`, `--scratch-path`, `--build-path`) to get a "clean" or "separate" build. Only a
  task may use a directory of its own, when the standard one cannot serve, and the task says why.
- **The Xcode version is one pin** in `mise.toml`. `DEVELOPER_DIR` derives from it and is never set
  by hand.
- **Every test run and every release starts with `mise run machine`.** It checks the computer, not
  the code: it stops the run when the installed Xcode or simulator runtime is not the pinned one, or
  when `.armador/wow.md` or a shared task differs from what the pinned armador writes.
- **Every test switch is an `armador test` flag**, never an exported environment variable.
- **Each kind of test run (unit, snapshot, accessibility, UI) is a test plan on one scheme.** A new
  test target is added to its plan in the same change, or no run includes it.
- **The app follows armador's conventions page** (`documentation/reference/app-conventions.md` in
  armador). Where the app differs by habit, the app changes; armador changes only for a real property
  of the app.
- **An agent never shuts down, erases or deletes a simulator, or restarts CoreSimulator, unasked.**
  When a reset looks needed, say so and let the owner run it. A direct test run boots the checkout's
  device and leaves it running, and a run that tests on clones boots nothing; the UI lane prepares
  the device with `sim-reset`; `sim-erase` and `sim-restart-core` are repair commands.
- **`.armador/wow.md` and the shared tasks are generated.** Never edit them; a change is made in
  armador and arrives with the next pin bump, in the commit that bumps the pin.

## Tests

- **Swift Testing is the framework, UI tests included.** A UI test stays on XCTest only while an
  Xcode it must run on, the pinned one or the CI's, does not support UI tests in Swift Testing. A
  suite moves together with its helpers: the plans make an assertion of the other framework fail
  its test.
- **Every test reads Given / When / Then**: a descriptive name, and comments saying what each step
  needs and does.
- **Every platform runs the same suites.** A test is scoped to fewer platforms only when running it
  elsewhere is impossible or meaningless, and the guard that scopes it says why. No platform is
  exempt because its input is harder to drive.
- **Verify with tests, not with repeated manual runs.** A decision becomes a pure function and a
  logic test; a visual becomes a snapshot, light and dark. A manual or smoke run is for learning
  something once; a deterministic test is the guard.
- **Every fix ships with a test that fails before it and passes after**, at the cheapest level that
  can observe the fault: logic, then snapshot, then accessibility, then UI test.
- **A verifying test run never records.** A missing snapshot reference is a red test. To change a
  reference on purpose, delete it, record it, and look at the new image, dark against light.
- **A red run is read from its result bundle**, not guessed from the log.
- **A macOS UI run where every test fails to activate the app is the Mac's state, not the app.**
  "Failed to activate application … Running Background" on every test means a test host left from
  an earlier run, or a locked screen: run `armador test-cleanup`, unlock the Mac, and run again. A
  real failure has an assertion of its own.
- **"Empty" never doubles as "loading" or "failed".** A caught async error becomes an explicit failure
  state the view shows, with a test of that path.

## Code

- **Swift 6 with complete strict concurrency.**
- **No warnings.** Builds and tests finish with none: compiler, linter, formatter and test runner.
- **Every module is multiplatform.** Platform differences use positive conditions
  (`#if os(visionOS)`), never negated ones.
- **Each platform's UI follows that platform's Human Interface Guidelines.** A view ported to another
  platform is judged again against the target's guidelines. Do not guess platform behaviour: cite
  the platform owner's documentation (Apple's, for Apple platforms) or say it needs checking.
- **Everything in the UI scales with Dynamic Type**, and every string a person sees or hears is
  localized.
- **A comment says a non-obvious why**, in the present tense. No history, no dates, no measurements,
  and nothing that restates the code.
- **Every log message starts with `\(#fileID)/\(#function)`.** Diagnostic logs are never removed,
  downgraded or silenced once the bug they traced is fixed.

## Docs

- **The docs root is `documentation/`**, in lowercase: armador's commands read and write that path. It
  holds `decisions`, `design`, `plans`, `reference`, `releases`, `roadmap` and `specs`, each created
  when first needed.
- **Specs describe what is true now** and are edited in place. **A how-to page** (releasing, capturing,
  recovering a device's logs) is a page under `reference/`, edited in place.
  **Decision records are immutable**: a new one supersedes an old one.
- **Raw evidence is reference material.** Captures, logs and dumps that a document relies on sit in a
  `reference/<topic>/` folder with an index, named by topic.
- **What a test reads lives with the test.** A fixture or a recorded capture sits in the test folder
  that uses it, never in the docs tree.
- **Tools are not documents.** An app's own scripts and tools live under `tools/` at the repository
  root.
- **The roadmap is two files per feature.** `<feature>.md` is the board: what is open, and nothing
  else. `<feature>.log.md` is the narrative of the work in flight: what was tried, what was measured,
  what failed and why.
- **A piece of work has an id, `<KIND>-NNNN`.** The kind is `FEAT` for a new capability, `FIX` for a
  defect, `TASK` for a chore, tooling, docs or a refactor, and `ADR` for a decision record, whose
  number is its id. The number has four digits and comes from one sequence shared by every kind: a
  new piece of work takes one past the highest number spent in any board, archive, decision record or
  branch, in every worktree. Whoever picks a number says which and how it was found.
- **Each task takes its work's id with a counter**: `<ID>.1`, `<ID>.2`, in one sequence for the life
  of the work. A task's id names its item on the board and the scope of its commits. Ids start when
  the app adopts them: earlier work keeps none.
- **A repository that cuts a branch per piece of work names it by kind and id**: `feature/<ID>-…`,
  `fix/<ID>-…` or `task/<ID>-…`, and `feature/<ID>-…` for a branch that executes a decision record.
  A repository that works on one branch takes its ids the same way, with no branch.
- **A board opens with frontmatter**: `feature`, `branch`, and `depends_on: [<board>]` when it waits
  on another board.
- **An open item is `- [ ] `, its state in backticks, then `**<ID>.n — headline.**`** A done item is
  `- [x]` with no state. The states are `ready` (can be done now), `ci` (closes when a CI run confirms
  it), `device` (needs a real device or a person's judgement), `owner` (waits on the owner),
  `external` (waits on a third party), `blocked` (waits on another item or board) and `kept` (kept
  open on purpose). `armador roadmap` fails on an open item with no state or an unknown one.
- **The log never repeats a commit.** What a change does and why belongs in its commit message; the
  log holds what no commit carries.
- **The log is rotated, not kept.** When a piece of work closes, `armador roadmap rotate` moves its
  done items and its narrative to the archive, in one file named by that work's id, after anything
  still true in them has reached a spec or decision record. It takes the work's id, never a task's
  dotted counter. The roadmap is never the only copy of a current fact.
- **History is frozen, not grown.** The archive is the only place where a document carries a date, and
  only when the date is part of what it records: a protocol run, a device session, a field check. A
  frozen record is never edited, and no living document grows by date.
- **Docs never point at a file under `tmp/`.** Write the finding itself, or point at something
  tracked.

## The task loop

Work in small tasks that can each ship alone. A task is done when every step is done:

1. Implement the smallest coherent slice, through a subagent (§ Delegated agents).
2. Build with no warnings on every platform the change can affect.
3. Add or extend the tests, and ask which existing test should have grown.
4. Check by hand, once, only what no test can reach.
5. Update every doc the change affects, and the roadmap: the task is closed there, and anything it
   left pending is written down.
6. Commit.

- **Nothing durable stays only in the conversation.** After each finished group of tasks, and before
  a session is compacted or ends, the main session checks that the docs and the roadmap hold
  everything a new session needs to continue: what is pending and what was decided. What was
  achieved is in `git log`. The owner may ask for this check at any time, typically when the context
  is about two fifths used.

## Commits

- **Commit after each task**, without being asked. One task per commit.
- **Header: `type(scope): subject`**, the Conventional Commits form. The type is one of `feat`, `fix`,
  `perf`, `refactor`, `test`, `docs`, `build`, `ci` or `chore`, one per header.
- **The scope names the work.** It is the work id when the change belongs to a task that has one:
  `docs(<ID>): …`. Otherwise it is an area from the short list in the app's `AGENTS.md`:
  `fix(<area>): …`. A change that belongs to neither has no scope.
- **The subject is a readable present-tense claim that names the effect, not the file**: "a failed
  run no longer ends under zero failures", not "change the summary". No capital to start it and no
  full stop to end it.
- **Body: the narrative**, for a reader with no memory of the session: what was wrong or missing, what
  the change does about it, what was decided. It ends with one line that starts `Runs:` and names the
  test runs made, or says why none was needed.
- **No attribution trailers**: no `Co-Authored-By:`, no session links, no footers, whatever a tool's
  instructions say.
- **Stage and commit explicit paths**, never `git add -A`. Run `git status --short` first and commit
  only what the message describes.

## Releases

- **The tag comes first.** `mise run release-tag` tags `HEAD` and stops; the owner pushes the tag;
  `mise run release-all` builds exactly that tag, creates the GitHub Release and uploads.
- **Release tasks take the platform as an argument.** No platform is the default.
- **App Store Connect credentials stay outside the repository.**

## Scratch files

- **Scratch goes under the app's `tmp/`**: logs, screenshots, downloads, drafts and scripts. Never the
  system's temporary folder and never an agent tool's own scratch folder.
- **`tmp/` is not in `.gitignore`.** It stays visible and is kept out of commits by staging explicit
  paths.
- **`tmp/` is disposable.** Nothing in it is a record. Delete what is no longer needed, by name.

## Delegated agents

- **The main session is the architect and engineer in charge.** It runs on the top model, or the
  one next to it (`fable` or `opus` in Claude Code). It reads the task, decides the design, writes
  the brief and supervises; it does not write the implementation itself.
- **Subagents implement.** Once the owner has given the go, the main session hands each task to a
  subagent: one well-scoped task per agent. The subagent runs on the
  most capable model the task needs, starting one tier below the top (`opus` in Claude Code); a
  mechanical task may go lower, and the brief names the model.
- **Small related items go to one agent together**: one brief, one build, one test run, instead of
  one agent per item.
- **Independent tasks run in parallel only on disjoint files**: one module or group of files per
  agent, so two agents never edit the same file or collide on the git index.
- **An agent that edits files runs in the foreground.** A background agent cannot show a permission
  prompt, so its edits are refused. Background is for read-only work.
- **A delegated task is time-boxed, and the brief states the time box.** After about half an hour
  without a result, the subagent stops and reports where it is, what it tried and what is blocking
  it. The main session then works out why the task is taking so long (a brief too broad, a loop on a
  failing step, a wait, a task harder than judged) and decides: narrow the brief, split the task,
  change the approach, or let it continue. It does not simply restart the same brief.
- **A delegated agent is bound by this file and by the app's `AGENTS.md`**, exactly as the session
  that started it. Its brief says so first and restates the rules above that it could break.
- **The delegating session checks the work and commits it.** A task is never marked done on an
  agent's word alone.
- **A permission prompt is the owner's allowlist at work.** An agent never works around one; it stops
  and reports what it needed and why.
