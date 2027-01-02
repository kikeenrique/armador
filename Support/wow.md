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
  this file, the shared lint rules, the shared formatter settings and the shared tasks.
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
  the code: it stops the run when the installed Xcode or simulator runtime is not the pinned one, when
  the installed Tuist is older than the lowest one armador supports, when SwiftFormat or SwiftLint is not
  the version armador names, or when a generated file under `.armador/` or a shared task differs from
  what the pinned armador writes. `mise run generate` stops
  on the same Tuist check, so the Tuist pin is never set below armador's lowest.
- **The style gate is one shared task, `mise run code-style-check`**, and `mise run code-style-fix` writes
  what it can of the same files. The check changes nothing, runs every part and ends with one line per
  failed part. Both read the gathered facts. An app's further check goes in a task of its own, since a
  shared task is generated.
- **Every test switch is an `armador test` flag**, never an exported environment variable.
- **Each kind of test run (unit, snapshot, accessibility, UI) is a test plan on one scheme.** A new
  test target is added to its plan in the same change, or no run includes it. No plan repeats a test
  or retries a failed one, and no run passes a retry flag: `armador check-test-plans` fails on a plan
  that sets a repetition mode, and `armador test` adds no retry of its own.
- **The app follows armador's conventions page** (`documentation/reference/app-conventions.md` in
  armador). Where the app differs by habit, the app changes; armador changes only for a real property
  of the app.
- **An agent never shuts down, erases or deletes a simulator, or restarts CoreSimulator, unasked.**
  When a reset looks needed, say so and let the owner run it. A direct test run boots the checkout's
  device and leaves it running, and a run that tests on clones boots nothing; the UI lane prepares
  the device with `sim-reset`; `sim-erase` and `sim-restart-core` are repair commands. Every device
  boots headless: no task and no step opens the Simulator app.
- **`.armador/wow.md`, `.armador/swiftlint.yml`, `.armador/swift-format` and the shared tasks are generated.**
  Never edit them; a change is made in armador and arrives with the next pin bump, in the commit that
  bumps the pin.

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
- **A test against a live third-party service carries one tag and runs in the Contract plan.** The
  Contract plan selects that one tag on every target it lists, and the Logic plan skips it on every
  target, so the push gate never needs the network; `armador check-test-plans` fails when either
  plan breaks this.
- **Verify with tests, not with repeated manual runs.** A decision becomes a pure function and a
  logic test; a visual becomes a snapshot, light and dark. A manual or smoke run is for learning
  something once; a deterministic test is the guard.
- **Every fix ships with a test that fails before it and passes after**, at the cheapest level that
  can observe the fault: logic, then snapshot, then accessibility, then UI test.
- **A verifying test run never records.** A missing snapshot reference is a red test. To change a
  reference on purpose, delete it, record it, and look at the new image, dark against light.
- **A test finds the files it reads from `#filePath`**, its own source file's path, never from a
  bundle or the working directory. A bundle path points into the build folder, so a recording lands
  there and the fixture in the source tree is orphaned. Only a test of what a bundle ships reads it.
- **A red run is read from its result bundle**, not guessed from the log.
- **A test that passed only on a retry is a finding**, on a green run as on a red one. `armador test`
  prints a `flaky` line for each test its result bundle shows failing and then passing; the line does
  not change the run's exit status, so a green run is read for it too.
- **A macOS UI run where every test fails to activate the app is the Mac's state, not the app.**
  "Failed to activate application … Running Background" on every test means a test host left from
  an earlier run, or a locked screen: run `armador test-cleanup`, unlock the Mac, and run again. A
  real failure has an assertion of its own.
- **A macOS UI run `armador test` refuses before building is the Mac's state, not the code.** It exits
  75 and its line ends "nothing was built or run": a locked screen, a sleeping display, nobody on the
  console, or UI-test runners left by an earlier run. It is not retried. Whoever met it reports it at
  once: an agent stops the work that needs the run and says so first in its report; the main
  session's next reply, not the end of the task, tells the owner that the Mac needs unlocking, or
  `armador test-cleanup` for left-over runners. Work that needs no Mac UI run goes on. Mac code or
  tests written without the run are committed only marked "unverified on the Mac", and their roadmap
  items stay open. Before planning or delegating work that needs a macOS UI run, the session asks with
  `armador test-preflight`, which builds and runs nothing; a brief for such work names this rule.
- **"Empty" never doubles as "loading" or "failed".** A caught async error becomes an explicit failure
  state the view shows, with a test of that path.

## Code

- **Swift 6 is the minimum, with complete strict concurrency**, for every target of every Apple
  project: an app, a package, a tool. A package manifest declares a Swift 6 tools version, and no
  target sets an earlier language mode.
- **No warnings.** Builds and tests finish with none: compiler, linter, formatter and test runner.
- **The app's lint file keeps the shared lint rules.** Its root `.swiftlint.yml` names
  `.armador/swiftlint.yml` as its `parent_config`. That file carries the whole rule set: SwiftLint's
  defaults, the opt-in rules, the thresholds and the custom rules. The app's file differs from it in
  four ways only: the folders it reads and leaves out, never the app's own code; custom rules of its
  own; a stricter setting or a further opt-in rule; a named file out of one rule. A single line is
  exempted in the code, with `// swiftlint:disable:next <rule>` and the reason. The formatter runs
  with the shared settings in `.armador/swift-format`, and an app's own root `.swift-format` only
  adds what they do not decide. `armador swiftlint-config-check` prints each allowed difference of the
  two files and fails on any other. The app pins SwiftLint and SwiftFormat in its `mise.toml`, at
  exactly the versions armador names, no later ones: `mise run machine` fails on another version and
  gives the line to write, and `mise run code-style-fix` refuses to run under another SwiftFormat.
- **Every module is multiplatform.** Platform differences use positive conditions
  (`#if os(visionOS)`), never negated ones.
- **A `switch` over a set that grows has no `default:`.** Adding a case then breaks the build at
  every place that must handle it, instead of leaving every test green while coverage drops. A
  `default:` stays only for a set the app does not own: strings, numbers, a system type.
- **Each platform's UI follows that platform's Human Interface Guidelines.** A view ported to another
  platform is judged again against the target's guidelines. Do not guess platform behaviour: cite
  the platform owner's documentation (Apple's, for Apple platforms) or say it needs checking.
- **Everything in the UI scales with Dynamic Type**, and every string a person sees or hears is
  localized.
- **A control shown on several hosts carries the same accessibility identifier on each**: every
  screen, platform or container that presents it. Where a host differs, fork the test helper, never
  the identifier.
- **A comment says a non-obvious why**, in the present tense. No history, no dates, no measurements,
  no informal ids (board labels, checklist codes), and nothing that restates the code. A formal work
  id is fine as a pointer, and a date that is a fact about the code, such as an expiry, is no history.
- **Every public symbol carries `///` documentation.** No armador command checks it; review does.
- **Every module keeps a DocC catalog**, `<Module>.docc` in its folder (the place: armador's
  conventions page), and a new module adds its catalog in the same change. `armador docs --check`
  judges only the modules that have a catalog: a module without one is never checked, and an app
  with none passes.
- **`armador docs --check` passes before a rename or a documentation change is finished.** It
  doc-builds each module that has a catalog with warnings as errors, and fails on a DocC diagnostic
  in that module's own folder or on a failed build.
- **Only a third-party target is exempt from warnings as errors.** `DOCC_SKIP_TARGETS` in
  `mise.toml` `[env]` names the dependencies whose own DocC is not warnings-clean; the app's own
  targets never go there. No command checks the list.
- **A symbol link names only the module's own public symbols.** Another module's symbol, an internal
  or private one, and one compiled only for a platform the check does not build (it builds an app's
  modules for the iOS Simulator and a Swift package's for the Mac) are written as a code literal or
  in prose.
- **Every log message starts with `\(#fileID)/\(#function)`.** A log added to trace one bug is removed
  when the bug is fixed; a log that stays is one the code needs in normal use.
- **A log marks a value's privacy only to hide it.** A value that is personal or secret and that the
  system would print in clear carries `privacy: .private`. No committed log carries
  `privacy: .public`: that mark is for a debugging session, and it leaves with it.

## Docs

- **The docs root is `documentation/`**, in lowercase: armador's commands read and write that path. It
  holds `decisions`, `design`, `plans`, `reference`, `releases`, `roadmap` and `specs`, each created
  when first needed.
- **Specs describe what is true now** and are edited in place. **A how-to page** (releasing, capturing,
  recovering a device's logs) is a page under `reference/`, edited in place.
- **Decision records are immutable.** A decision that changes gets a new record that links back, and
  the old record's status becomes `Superseded by ADR-NNNN`; nothing else in it is edited.
- **A decision record is earned.** Only a decision that is significant, costly to reverse and likely
  to be re-questioned gets one. A reversible scoping call is a roadmap item; a process convention is
  a spec or a line in the agent instructions.
- **A decision record is `decisions/NNNN-kebab-title.md`**, its number from the shared work sequence,
  with the sections Status (`Proposed`, `Accepted` or `Superseded by ADR-NNNN`), Date, Context,
  Decision, Alternatives, Consequences and References. A diagram it embeds sits beside it as its
  source (`NNNN-diagram-<name>.mmd`) and the rendered image the page shows (`.svg`).
- **Documents link each other by relative path.** Specs, decision records and the roadmap cross-link
  and name real code paths and types. A document of the repository is referenced by relative path or
  in plain text, never by a web address. `armador markdown-check` fails on a relative link to a path
  git does not track.
- **A label is never quoted bare.** A control, probe or option label (`C3`, `Q4`) carries its
  document and section wherever it is quoted outside the document that defines it, and a question's
  number is restated as the question.
- **A UI decision put to the owner shows a picture** of today's state and of each option, wherever
  one can be made; an option that cannot be pictured yet says why. Text alone does not decide a
  layout.
- **Plain names, not codenames.** Say what a mechanism is ("the example app", "a debug launch
  argument"), in docs, commits, comments and replies.
- **A hard-won fact goes on the gotchas page**, `reference/gotchas.md`, and that page is read before
  theorising about anything surprising.
- **A plan lives in `plans/<feature>.md`** while the work is in flight. When the work ships, its
  durable parts go into the specs, and into a decision record when one was decided, and the plan is
  removed.
- **Evidence sits beside the document that cites it.** Captures, logs, dumps and pictures a document
  relies on are committed in a folder beside that document, named `<ID>-<topic>` after the work they
  serve, or by topic alone for work with no id, never by date, with a `README.md` index that says
  when each set was taken. A reference page's evidence is therefore a folder under `reference/`.
- **A picture is embedded next to the claim it supports**, by a path that never climbs out of the
  document's folder with `../`: a sandboxed reader shows only that folder. A picture a second document
  needs is copied beside that one, under the same name. Only the pictures a claim needs are
  committed, downscaled, as JPEG; full-size originals are working files.
- **What a test reads lives with the test.** A fixture or a recorded capture sits in the test folder
  that uses it, never in the docs tree.
- **Tools are not documents.** An app's own scripts and tools live under `tools/` at the repository
  root.
- **A script is written in Swift when Swift can do the job.** Python or shell is for what Swift cannot
  do, and such a script says why in its first comment.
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
- **An `owner` item is a decision or an action the owner owes**, and `armador roadmap` fails on one that
  is neither. A decision's headline is a question that yes or no answers and ends with `?`; its
  recommendation starts with yes or no. Any other headline is an action. Prose may stand between the
  headline and the lines, which keep this order:

  ```markdown
  - [ ] `owner` **<ID>.n — Does the app move to the fork?**
    - *If yes:* <what changes>
    - *Cost:* <what it takes, and from whom>
    - *Recommended:* yes, <one reason>
  - [ ] `owner` **<ID>.n — The report goes to Apple.**
    - *Owed:* <the action, and what it unblocks>
  ```
- **A `blocked` item says what it waits on and what is seen when it closes**, in two lines that stand
  after its prose in this order, and `armador roadmap` fails on one that lacks either:

  ```markdown
  - [ ] `blocked` **<ID>.n — No tvOS snapshot has been recorded.**
    - *Waits on:* <the item, board, app, run or person it waits on>
    - *Done when:* <what is seen when it closes>
  ```
- **The log never repeats a commit.** What a change does and why belongs in its commit message; the
  log holds what no commit carries.
- **The log is rotated, not kept.** When a piece of work is ready to merge, with no task pending,
  `armador roadmap rotate` moves its done items and its narrative to the archive, in one file named by
  that work's id, in the last commit before the merge and after anything still true in them has
  reached a spec or decision record. It takes the work's id, never a task's
  dotted counter. The roadmap is never the only copy of a current fact.
- **History is frozen, not grown.** A decision record's Date line and the archive are the only places
  where a document carries a date, and the archive only when the date is part of what it records: a
  protocol run, a device session, a field check. A frozen record is never edited, and no living
  document grows by date.
- **Docs never point at a file under `tmp/`.** Write the finding itself, or point at something
  tracked.

## The task loop

Work in small tasks that can each ship alone. A task is done when every step is done:

1. Implement the smallest coherent slice, through a subagent (§ Delegated agents).
2. Build with no warnings on every platform the change can affect.
3. Add or extend the tests, and ask which existing test should have grown.
4. Check by hand, once, only what no test can reach.
5. Update every doc the change affects, any plan of the work in flight among them, wherever it is
   kept, and the roadmap: the task is closed there, and anything it left pending is written down.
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
- **`mise run release` does those three steps in one command, and only the owner runs it.** It pushes the
  tag, so it refuses an agent session.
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
