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

- [ ] `owner` **TASK-0017.3 — The form that writes is not designed, and waits on the owner's go.**
  The comparing form exists (TASK-0017.2). Known for the writing form: enabling Game Center for the app
  is the first write where the app has no record; the second version of Apple's interface puts an
  entry's localizations under a version of the entry and a picture under a localization, and the
  library's call that creates an entry wants a version with it. Not known: the role the key needs to
  write, whether one picture file is taken for several locales, the rate a first run of some hundreds of
  writes meets, and how an entry made from Xcode shows in the comparison, since none has been seen. To
  decide with it: whether archived achievements count towards the 1000 points. Decided by the owner
  since, and built with a test that was red first: a localization without a picture stops the command
  at the check, as a problem of the file.

## Done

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
