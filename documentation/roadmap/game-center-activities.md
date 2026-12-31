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

Not known, and only a request to App Store Connect settles it: in which state an activity or its version
may be changed; what picture App Store Connect takes for an activity (the app's is 3840 × 2160); whether
a new activity arrives with a first version, as an achievement does.

## Open

- [ ] `blocked` **TASK-0019.2, in a run — No activity has been written to App Store Connect.** Waits on
  the fourth app's pin carrying TASK-0019.1 and on the owner, who alone runs `--apply`. Done when a run
  there has sent the activity, its localizations, its picture and its two links, and a comparison after it is
  unchanged; what the run shows of the three things not known goes into the spec.

## Done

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
