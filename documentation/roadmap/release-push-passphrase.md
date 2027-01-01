---
feature: the one-command release's tag push cannot ask for the SSH key's passphrase
branch: main
---
# The one-command release's tag push cannot ask for the key's passphrase

The work's id is `FIX-0016`: one past the highest number spent, `FIX-0015`, found by reading this folder,
its archive, the decision records and the branches of the one worktree.

Reported by the fourth app's session, from the first run of `mise run release` in an app, at the pin
`2026.12.101`; armador has not reproduced it.

## Open

Nothing is open.

## Done

- [x] **FIX-0016.1 — The tag push fails with "Permission denied (publickey)" where a bare push asks.**
  By that session's report: the owner ran `mise run release` in a terminal; it tagged `HEAD`, and its
  `git push origin refs/tags/<tag>` exited 128 with the server's refusal of the key and no passphrase
  prompt; nothing was built. The key has a passphrase and the agent held no key; a bare `git push` in the
  same terminal asks for the passphrase; the agent's socket is the same inside and outside mise, and no
  askpass variable is set. With a key already unlocked in the agent the fault would not show. The code's
  promise is in the comment on `ReleaseGit.push(tag:)`: git asks for what it needs on the owner's
  terminal. What armador read itself: the push is a child started by `Shell.run`, which sets no session
  or process group of its own; and this repository's own release, a shell task under mise that calls git
  directly, did print the passphrase prompt on the day of `v2026.12.101`, by the output the owner pasted,
  so mise alone does not take the terminal from a task. A probe since, by the agent that ran it: under a
  pseudo-terminal, a stand-in for git started by this checkout's build through `Shell.run`, with its
  output piped as the push's is, opened the terminal, was in its foreground process group, showed a
  prompt there and read a typed line; the same held through `mise exec` and through a mise task shaped
  like the release task. The subprocess library sets no session and no process group unless asked, and
  nothing in the release's code differs from the version the app pins. So the terminal is not lost in
  armador, in the library or in mise as tried, and the cause is not known. Not tried, by rule: real git
  starting ssh with a real key. That app's session then read its checkout, by its report, plainly and
  after `mise exec --` with the same answers: no `GIT_` or `SSH_` variable that changes ssh, the agent's
  socket apart; the system's `git` and `ssh` alone on the path; no `core.sshCommand` and no URL rewriting;
  an ssh origin; nothing of the kind in its mise configuration. So the checkout's configuration shows no
  cause either. It adds that the agent's socket belongs to the terminal program in use, that the
  program's process started after the last push that worked from that checkout, with no link proven,
  and that whether a prompt showed on screen and was not copied is not known. The owner's paste of the
  failed run, relayed by that session, has the push's line and git's refusal one second apart, so ssh
  did not wait for anybody; the release's own lines carry no task prefix, so mise was not rewriting the
  output. A verbose ssh reading that session took afterwards in batch mode, which forbids a prompt and
  so proves nothing about one, shows the server accepting the public key and the login failing with no
  key in the agent: the private key's passphrase is the step that was missing. Then armador tried the
  real thing itself, with a throwaway key that has a passphrase, an empty agent and an ssh server on the
  same Mac: real git pushing a tag, started by this checkout's build through `Shell.run`, printed "Enter
  passphrase for key" on a pseudo-terminal and pushed once the passphrase was typed, both directly and
  inside a mise task; the same push with no controlling terminal failed at once with the very lines of
  the owner's paste and no prompt, ssh's verbose output saying it could not open the terminal; from a
  background job it was suspended instead. So in the failed run ssh had no controlling terminal, and
  armador and mise as tried here do not take it away. Not known: what left that run without one, the
  terminal program being the part not tried. A failed push now
  reads whether the run has a controlling terminal and, when it has none, says so with the way on: unlock
  the key first or push the tag by hand. That line at the owner's next failed push would confirm the
  finding in the place it happened. It did: at that app's next release, by the output the owner pasted,
  the push was refused within a second again and the release printed "This run has no terminal, so ssh
  could not ask for a key's passphrase", with the two ways on. So that run had no controlling terminal,
  read in the place it happened. **The cause, found then:** the app's `mise.toml` loads its env files
  with `redact = true`, and mise, to replace those values in a task's output, starts the task in a session
  of its own with none of the terminal. This repository redacts nothing, so its release keeps the
  terminal. The failed run's log has mise's `[redacted]` in a line the release printed, and the
  terminal's own record of that run shows `mise run release` typed at a prompt, with no question. Measured
  under a pseudo-terminal with a throwaway project, mise started by a shell: without redaction the task
  has the terminal; with it, none; with it and `raw=true` or `interactive=true` in the task's header, the
  terminal is back and nothing is redacted. And in that app's own chain, typed in a terminal with the
  output sent elsewhere, the children of the pinned armador had no terminal. [The gotchas
  page](../reference/gotchas.md) holds it. The fix, and the push
  the item waited for: by that app's session's report, its owner took `redact = true` off the two env
  files, which hold a team id and the path of Xcode and no secret, and the next `mise run release` there
  showed "Enter passphrase for key" and pushed the tag. That session measured the same in its checkout:
  under a pseudo-terminal a task started by a shell could not open `/dev/tty` with redaction and could
  without it, and with mise started by the pseudo-terminal itself the task kept the terminal even with
  redaction, so a test with no shell misses the fault. Not seen by this repository's session: that run.

- [x] **FIX-0016.3 — A release with no terminal says so, and why, before it tags.** Asked for by the
  owner, so that the cause is in the log at once. The release reads whether it has a controlling
  terminal before anything else; with none it warns that ssh cannot ask for a key's passphrase at the
  push and to unlock the key first, and names mise's redaction as the cause when the checkout's
  `mise.toml` sets `redact = true` on a line that is not a comment. It does not stop: a key the agent
  holds needs no question. A failed push repeats the cause. Seen: the logic tests of the lines and of the
  reading of `mise.toml`, which did not compile before the change. Not seen: the warning in an app's run.

- [x] **FIX-0016.2 — A failed push says that pushing the tag by hand lets the release go on.**
  The command already reused a tag at `HEAD` that GitHub has. Its failed-push lines now name the push by
  hand, `git push origin <tag>`, and that `mise run release` then finds the tag on GitHub and goes on.
  Seen: the logic test of the lines, red before the change.
