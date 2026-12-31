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

- [ ] `owner` **TASK-0017.1 — The design is not decided.**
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
