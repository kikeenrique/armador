---
feature: armador game-center compares and sends Game Center activities and their links to leaderboards
branch: main
---
# `armador game-center` compares and sends activities

The work's id is `TASK-0019`: one past the highest number spent, `FIX-0018`, found by reading this folder,
its archive, the decision records and the branches of the one worktree.

Asked for by the fourth app's session, and decided by the owner. The Play button on a leaderboard starts
a game only when the leaderboard is linked to an activity, by that session's account. Its bundle file
holds one activity, made in Xcode's editor, under five keys the released command does not read:
`gameActivities`, `gameActivityLocalizations`, `gameActivityDefaultImages` (one picture per activity, at
the bundle's root), `gameActivityAssociatedResources` (a list that alternates a kind's word and an object
of activity identifier to entry identifiers; only `Leaderboard` has been seen) and a leaderboard's
`activityProperties`. The released `armador game-center --offline` refuses that file, by the same
account.

Read in the sources of the App Store Connect library armador uses, with no request sent: activities are
created, read, updated and deleted; a version has localizations and one default image; an image belongs
to a version or to a localization; an activity's links to leaderboards and achievements are made with a
POST and removed with a DELETE on the relationship; a leaderboard's update request takes
`activityProperties`.

Not known when the work began, and settled in part by the run below: in which state an activity or its
version may be changed; what picture App Store Connect takes for an activity; whether a new activity
arrives with a first version, as an achievement does.

## Open

Nothing is open.

## Done

- [x] **TASK-0019.3 — The line of what a bundle holds names one as one.** The fourth app's session read
  "1 activities" in it, and the released line said "1 leaderboards" the same way. A count of one is now
  "1 achievement", "1 leaderboard", "1 activity" or "1 localization", decided by the owner. Seen: the two
  built-command tests that pin the line, red against the old wording.

- [x] **TASK-0019.2, in a run — An activity has been written to App Store Connect.** By the fourth app's
  session's report, not seen by this repository's session: its owner ran `--apply` there with a build of
  `main` that carries TASK-0019.1, and all 15 writes went through at the first try. The run's own
  comparison and a separate one afterwards found everything unchanged: 21 achievements, 2 leaderboards,
  1 activity, 240 localizations, 231 pictures, 2 links. A picture of 3840 × 2160 was taken; the activity
  arrived with its version, with no request to create one; one POST carried both links. Before it, the
  same build's `--offline` and comparison passed there with only the expected differences. What it
  showed and what stays unknown is in [the spec](../specs/testflight-delivery.md).

- [x] **TASK-0019.1 — The command reads, checks, compares and writes activities.** Activities are a third
  kind: the offline check reads the five keys, the comparison reads activities with their newest version,
  localizations, default picture and links by GET alone, and `--apply` creates and changes what differs
  and adds the missing links last. Nothing is deleted, no link is taken away, and the request guard
  admits one relationship, an activity's leaderboards, by POST. A leaderboard that App Store Connect
  links to another activity is skipped with a line, since the interface gives a leaderboard one activity.
  A file without an activity asks nothing about activities, so an activity App Store Connect alone holds
  is not told for it: decided by the owner. Seen: the build, the tests and the style check on the
  finished tree; by the implementing agent's report, most new tests red before or against
  the code, and the Linux build. Not seen: any request sent to App Store Connect. What only a run can
  show is in [the spec](../specs/testflight-delivery.md).
