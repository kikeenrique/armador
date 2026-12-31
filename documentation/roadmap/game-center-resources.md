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

- [ ] `blocked` **TASK-0017.8, in a run — No real request has timed out since the repeats exist.**
  Held by tests through a fake store only. Not known: what App Store Connect answers to a second
  "uploaded" change of a picture whose first copy arrived; a refusal would stop the run as before.
  Waits on a run of `--apply` or of the comparison that meets a timeout.
- [ ] `blocked` **TASK-0017.9, in a run — No leaderboard localization has been written without a picture.**
  The check lets one through on the help page's word; the plan then sends no picture for it. Held by
  tests only. Waits on an app whose leaderboard has a language without a picture.

## Done

- [x] **TASK-0017.9 — A picture is a PNG or a JPEG of 1024 by 1024 pixels, and a leaderboard's is optional.**
  Decided by the owner, on an agent's reading of the App Store Connect help pages of achievements and
  of leaderboards: a picture "must be a .jpeg, .jpg, or .png file that's 1024 x 1024 pixels", and a
  leaderboard's picture is optional. armador took a TIFF and only noted another size, after Apple's
  design guidelines, and stopped on any localization without a picture. Now a TIFF and a picture of
  another size are problems of the file, one line per file, and only an achievement's localization
  needs its picture. Seen: tests, red first; the fourth app's bundle, whose pictures are PNG of that
  size, passes, and that is the only kind App Store Connect has been seen to take.

- [x] **TASK-0017.5 — Two rules of the writing form rest on a choice, not on a fact: closed as built.**
  Only a version in preparation counts as one that can be written; a rejected one is skipped as a
  live one is. Archived achievements count towards the 1000 points. Decided by the owner: both stay as
  built, the strict side, since a rule too strict stops before anything is written and one too loose
  fails after writing has begun. The first real run showed neither, having only new entries, none
  rejected and none archived; decided by the owner then: closed without evidence. An app that meets a
  rejected entry or archived achievements near the limit opens it again as a defect. Decided by the
  owner in between, and built with tests that were red first: a picture is never replaced. Apple's page
  on uploading says one already sent is deleted before another is made, and armador deletes nothing,
  so a picture whose size differs from the file's is named with both sizes and skipped, and the run
  ends non-zero.

- [x] **TASK-0017.8 — A request that times out is sent again where that makes nothing twice.**
  The owner's second real run stopped at a picture on a request that timed out. Now a read, a change
  and a picture's bytes that time out or lose their connection are sent again up to three times, after
  5, 15 and 30 seconds, each with a line, with `--apply` and without. A creation is never sent again,
  since it may have happened: the run stops and says so, and that the next run compares first and
  creates only what is missing. That holds for the four kinds of creation, by tests in which the fake
  store makes the thing and loses the answer: the Game Center record, an entry whose version was never
  received, a localization, a picture. It assumes App Store Connect lists the new thing by the next
  run. No connection at all, a host not found and a refused connection stop at once. Seen: tests, red
  first by the implementing agent's report; the comparison in the fourth app still answers.

- [x] **TASK-0017.7 — The check holds the rules Apple's pages state, and says which it found none for.**
  Read by an agent in the offline copy of Apple's pages and on its public help and interface pages; each
  rule is cited in the spec. Now a problem: an identifier over 100 single-byte characters; more than 100
  achievements, more than 500 leaderboards; a score range with one end only or two equal ends; a
  recurring leaderboard without its start date, duration and rule together. A note: 101 to 500
  leaderboards, which Apple allows only with leaderboard sets; a range whose start is over its end; a
  locale outside Apple's table of fifty, a note and not a problem because only the first interface
  version's description points at that table. Needs none: the suffix, which the help page calls
  optional. Found on no page, so not checked: the length of a name, a description, a reference name or
  a suffix, and which spaces are refused besides the one seen. Stated and not checked: a recurrence of
  5 minutes to 30 days with a restart no shorter than the duration, the form of the rule being on no
  page. Seen: tests red first by the agent's report, the locale one changed since by armador's session;
  the fourth app's bundle passes with no problem and no note. No limit was tried against App Store
  Connect. What the pages say of pictures is TASK-0017.9.

- [x] **TASK-0017.4 — The first real `game-center --apply` ended with App Store Connect holding the file.**
  Run by the owner in a terminal, in the fourth app, with this checkout's build; by that app's session's
  report of the output. Three runs: the first stopped at write 159 of 484 on a name with a narrow
  no-break space, which App Store Connect refuses; the second at a picture, on a request that timed out;
  the third sent the 98 pictures still missing, resumed the waiting one and ended with everything held.
  A comparison that session made afterwards, and one armador's session made in 27 requests, have 21
  achievements, 2 leaderboards, 230 localizations and 230 pictures unchanged. Settled by it: the key's
  role may write; a new entry's first version is in preparation and takes words and pictures; one
  picture file may be sent for ten localizations; a stopped run goes on when run again. Done with it,
  with tests: the check refuses that space before anything is asked and tells any other unusual one as
  a note, and the comparison says of a picture left waiting that the next `--apply` sends its bytes,
  which that session had to read the code to learn. Not seen there: a refusal for rate, a live entry,
  an entry made from Xcode.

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
