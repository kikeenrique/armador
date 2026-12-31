---
feature: send an app's Game Center achievements and leaderboards to App Store Connect from its bundle file
branch: main
---
# Send an app's Game Center resources to App Store Connect

The work's id is `TASK-0017`: one past the highest number spent, `FIX-0016`, found by reading this folder,
its archive, the decision records and the branches of the one worktree.

Asked for by the fourth app's session on the owner's word, for every app and not for that one. Nothing
is designed or built: the owner sees a design first.

## Open

- [ ] `owner` **TASK-0017.4 — `game-center --apply` has never met App Store Connect.**
  Only the owner runs it, so the first real run is the owner's: for the fourth app it would enable Game
  Center for the app and then send some 950 writes and 230 pictures, which armador cannot undo. What
  that run tests, the most fragile first, each an assumption today: that the version made with a new
  entry is accepted as written and starts in preparation, or a second run would skip its own entries;
  that the key's role may write; that a picture left waiting still gives its upload instructions; that
  a refusal for rate says how long to wait; that what is read back equals what was sent; that the lists
  show a write soon after it. Done when a run has ended with App Store Connect holding everything the
  file does, and what it taught is on the gotchas page.
- [ ] `ready` **TASK-0017.7 — The check does not hold rules that no page read so far states.**
  Left unchecked, each for want of a stated rule: the length of a name, a description, a reference name
  and an identifier; a leaderboard's suffix, which the library's request makes optional; a locale Apple
  does not have, which passes when its picture key matches, Apple's table of locales being absent from
  the offline copy of its pages; more than 100 achievements, a maximum one of Apple's GameKit pages
  states. By an agent's reading of the texts inside the pinned Xcode's Game Center editor, not taken
  apart: the editor checks more, among it names "40 or fewer" characters for a resource it does not
  name, both score ranges given and the lowest under the highest, and duration, interval and start date
  together for a recurring leaderboard. Done when Apple's pages on the web, or what the first real run
  is refused for, have turned each into a check or into a line saying it needs none.
- [ ] `blocked` **TASK-0017.5 — Two rules of the writing form rest on a choice, not on a fact.**
  Only a version in preparation counts as one that can be written; a rejected one is skipped as a
  live one is. Archived achievements count towards the 1000 points. Decided by the owner: both stay as
  built, the strict side, since a rule too strict stops before anything is written and one too loose
  fails after writing has begun. Waits on evidence: an entry of any app that is rejected and then
  changed, an app with archived achievements near the limit, or a page of Apple's that states either
  rule. Done when each is confirmed or changed by what that shows. Decided by the owner since, and built with tests that were
  red first: a picture is never replaced. Apple's page on uploading says one already sent is deleted
  before another is made, and armador deletes nothing, so a picture whose size differs from the file's
  is named with both sizes and skipped, and the run ends non-zero.

## Done

- [x] **TASK-0017.6 — The check refuses a picture that is none and a value the interface does not know.**
  The fourth app's session reviewed this checkout's build on copies of its bundle damaged in one way each:
  the check passed a text file named as a picture, a picture of 100 by 100 pixels, a formatter that is no
  formatter, a name of 300 letters and a leaderboard localization without its suffix. Now a file whose
  first bytes are no PNG, JPEG or TIFF is a problem, one line for the file with the count of
  localizations that use it, as for a file that is missing; a pixel size that Apple's guidelines do not
  give for the kind is a note, since they are guidance for artwork and no page says what App Store
  Connect refuses; a formatter, sort, submission type or visibility outside the library's values,
  points that are no whole number and a start date that is no date are problems at the check, where
  only `--apply` refused them. `--verbose` shows the values a new entry, localization and picture would
  be written with, and the question of `--apply` says so. Seen: logic tests, most red first by the
  implementing agent's report; that agent's runs on damaged copies of the app's bundle; and this
  checkout's build in the app, whose bundle passes with no note and whose `--verbose` comparison lists
  each value and each picture at 1024 by 1024. The name and the suffix still pass: TASK-0017.7.

- [x] **TASK-0017.3 — `armador game-center --apply` writes what the comparison says is new or changed.**
  Decided by the owner, from a design shown first. It is refused in an agent session before anything
  else; it compares, prints the plan with the app's id, asks on the terminal unless `--yes`, and writes
  in order: Game Center for the app when it has no record, new entries with their first version,
  changed attributes, localizations, pictures; then it reads back, waits for the pictures and compares
  again, ending 0 only when App Store Connect holds everything the file does. Every request goes
  through a log that lets through reads and a fixed list of creates and changes of Game Center
  resources, so a deletion, a submission and a release cannot be sent. An entry whose newest version is
  not in preparation is listed as needing a new version and skipped; what only App Store Connect has is
  left; a failed picture is skipped with the word to delete it there. A run that stopped is run again,
  with no state kept: a picture left waiting is sent again as the same picture. A refusal for rate
  waits and repeats that request. Seen: logic tests over a fake store and canned answers, some shown
  red by breaking four rules on purpose, by the implementing agent's report; the comparing form run
  again in the fourth app with the same answer as before; the Linux compile, by that agent's run. Not
  seen: any write, the question on a terminal, and the refusal in a real agent session.

- [x] **TASK-0017.2 — `armador game-center` compares the file with App Store Connect and writes nothing.**
  Decided by the owner: the comparing form first. The command finds the app's one `.gamekit` bundle or
  takes `--bundle`, checks it before asking anything (interface version, unsupported kinds, pictures on
  disk, points, required fields, orphans; every problem together), reads the app's Game Center record,
  entries, localizations and pictures with GET requests only, behind a log that refuses any other
  method, and tells what is new, changed, unchanged or only in App Store Connect, then how many requests
  it sent. `--offline` stops after the check. It reads the second version of Apple's interface and, as
  a guard, the vendor identifiers the first one lists. The App Store Connect service and the app lookup
  moved out of `status` to be shared. Seen: logic tests with invented fixtures and canned answers; and
  this checkout's build in the fourth app, where the check passes on its 21 achievements, 2 leaderboards
  and 230 localizations, and the comparison, in 2 requests, says Game Center is not enabled for the app
  and everything is new, and where `status` still lists the app's builds after the move. The Linux compile on
  this Mac (`mise run linux`) passes with it, no error and no warning. Not seen: an answer that holds
  entries, a page beyond the first, and a picture's state.
- [x] **TASK-0017.1 — The design of the comparing form.**
  The request: a command that reads the app's `.gamekit` bundle, the file Xcode's editor writes
  (`gameCenterResources.json` with achievements, leaderboards, their localizations and their pictures,
  entries keyed by vendor identifier, pictures by identifier and locale with a path inside the bundle,
  one picture file allowed for several locales), compares it with what App Store Connect holds and
  prints what would be created, changed or left alone; writes only with an explicit flag; can be run
  again after a stop without duplicates; never deletes, archives, submits or releases; reports an entry
  that only App Store Connect has; stops on a kind it does not support (activities, challenges,
  leaderboard sets) and on a bundle that breaks a limit or lacks a picture or a localization, before
  anything is written; and after writing reads back and fails on a picture that was not processed. What
  armador read itself: the library it already uses for App Store Connect ships a Game Center product
  with the create and update calls for achievements, leaderboards, their localizations and pictures, in
  the first and the second version of Apple's interface, and armador builds only its App Store product
  today; that app's bundle has the shape described. Not known: which of the two versions to write with,
  the role the key needs, whether one picture is taken for several locales, and whether that app's
  record has Game Center enabled. Done when the owner has decided the command's name, where the bundle
  is found, the interface version, and who may run the writing form.
