# Releasing armador

A release is a GitHub release of `kikeenrique/armador` tagged `v<version>`, carrying four assets:

| Asset | Built by | Signed |
|---|---|---|
| `armador-aarch64-apple-darwin.tar.gz` | `mise run package` | Developer ID, hardened runtime, notarized |
| `armador-aarch64-unknown-linux-musl.tar.gz` | `mise run package-linux-musl` | no (uploaded as built) |
| `armador-x86_64-unknown-linux-musl.tar.gz` | `mise run package-linux-musl` | no (uploaded as built) |
| `SHA256SUMS` | the packaging tasks, rewritten by `release:notarize` | — |

What each archive holds and how it is packed is in
[build and commands](../specs/build-and-commands.md) § *The version and the release archives*.
`Sources/ArmadorCore/ArmadorVersion.swift` is the single version source, and the tag must equal
`v<armadorVersion>`. A published release's assets are never replaced: a release that needs a change gets
a new version.

armador is pushed, tagged and published by the owner only, from the owner's own terminal. The tasks
refuse to push or publish from an agent session.

## The flow

```sh
mise run release              # the version is computed
mise run release v<version>   # a typed version wins: a prerelease with a suffix, a correction
```

The version is `YYYY.MM.MICRO`, as an app's marketing version: the year, the month with two digits, and
a counter of that month's releases that starts at 100 (`v2026.07.100`, then `v2026.07.101`). Its shape is
in [build and commands](../specs/build-and-commands.md) § *The version and the release archives*.

With no version typed, the task asks `armador version --next` and prints the version it releases before
the scans:

- The year and the month are today's in UTC, so near midnight at a month's end they may not be the Mac's.
- Only this checkout's tags of exactly `v<YYYY>.<MM>.<N>` for that month count: no suffix, no other month.
- The version `ArmadorVersion.swift` declares is kept when it is of that month and has no tag yet, or its
  tag is at HEAD.
- Otherwise the counter is one past the month's highest, or 100 when the month has no tag.

The third line is what makes a rerun safe: a run that stopped after committing the version, or after the
tag, goes on with the same version when `mise run release` is run again. Commits made after the tag end
that: the next run is a new release.

**A month that ends between a stopped run and its rerun changes the version.** The declared version is then
of another month, so `mise run release` starts a new release, the new month's, and leaves the stopped one
as it was: its commit, its tag and its draft, if they were made, stay. If the stopped run had committed its
version, the new release also stops before its commit, because the newest *Upgrading from* section of
[the conventions page](app-conventions.md) already names the stopped version. To finish the stopped
release instead, type its version: `mise run release v<version>`.

From `main` with a clean tree (`tmp/` aside). Before anything is scanned or written it requires the two
signing values ([One-time setup](#one-time-setup)) and a signed-in GitHub CLI. It runs these steps in
order, stops at the first failure, and continues from where it stopped when run again:

1. `check:secrets` and `check:identifiers` over every commit since the previous release tag (the first
   commit for the first release); a finding stops the release before anything is written. The number of
   terms `check:identifiers` prints is of what the Mac holds at that moment (its paired devices,
   simulators, signing identities, account name and home path), so it changes between runs with the
   Mac, not with the commits scanned.
2. Sets `armadorVersion` to the version and commits it ("chore: the version is <version>") unless it is
   set already; creates the tag, or reuses it when it points at HEAD (a tag is never moved); pushes `main`
   and the tag in one atomic push. The same commit sets the pin examples to the version, in `README.md`
   and in [the conventions page](app-conventions.md), whose newest *Upgrading from* section then names
   the release instead of "the next release"; a place that cannot be set stops the task before the
   commit, with the page and the place named. A tag with a suffix (`v2027.01.100-rc.1`) leaves both pages alone:
   laia-LLM's choice, open to the owner's revision.
3. Waits for a job of the tag's release workflow run to start (`in_progress` or `completed` in
   `gh run view <run> --json jobs`), asking every ten seconds. When a job starts, it follows the run to
   its end and then requires its draft release; a run that fails stops the task with the commands to
   rerun it or to build on the Mac. The wait has two bounds:
   - **Three minutes with no explanation**: no run is listed, or the run is queued and no other run has a
     job in progress on the `xcode-27` image. These minutes add up; they need not be consecutive.
   - **30 minutes of waiting for a turn**: another run has a job in progress on that image
     ([the shared group](#the-group-the-macos-jobs-share)). The task names that job once, and this time
     does not count toward the three minutes. A poll that GitHub does not answer counts here too.

   At either bound it says which in one line and runs `mise run release:ci <tag>` on the Mac instead,
   which builds all three archives there and creates the draft; that costs about ten minutes more than a
   CI build. A queued run is cancelled first
   (`gh run cancel`), so it cannot start later and create a second draft for the tag while the Mac
   builds; a cancel that fails because the run started or ended meanwhile is reported in one line and
   does not stop the release. A run cancelled and rerun by hand during the wait keeps its
   number, and the task follows the new attempt, as the owner's console showed once. A release that
   exists already is not waited for.
4. `mise run release:notarize <tag>`: signs, notarizes and publishes ([below](#the-tasks)).

**A workflow run that GitHub cancels later needs nothing.** When no hosted macOS runner takes the tag's
workflow (seen with the preview `xcode-27` image; why is not known), the Mac builds the release as in step 3 and
cancels the queued run when it takes over, so it cannot start later and create a second draft; a run
whose cancel failed may instead be cancelled by GitHub afterwards with "The job was not acquired by
Runner of type hosted even after multiple attempts". The release is already published by then. That
run is not rerun: its
`release:ci` would find the release and stop, and a run on the tag adds nothing.

Nothing in the flow touches the Homebrew tap; the published release is what the tap pulls from
([below](#homebrew-formula)).

Optionally, before tagging, the whole pipeline can run in CI without creating a release:

```sh
gh workflow run release.yml --ref main
```

Outside a checkout, `gh` needs the repository named:
`gh workflow run release.yml --ref main --repo kikeenrique/armador`. The archives then come back as the
workflow artifact `release-dist`. The dispatched
run covers every job of [the workflows](#the-workflows): both Linux binaries run natively on the x86_64
and aarch64 runners, and the macOS job tests, packages and smoke-tests. It does not sign or notarize;
[rehearsing the signature](#rehearsing-the-signature-and-notarization) covers that part on the Mac.

## The tasks

### `release:ci <tag> [--no-release] [--linux-prebuilt]`

What CI runs for a pushed tag, and what `release` runs on the Mac when no workflow run comes.

- Checks the tag's shape and that it equals `v<armadorVersion>`; unless `--no-release`, that the tag
  exists and points at HEAD, and that no release of that tag exists (one that exists is left as it is,
  and the task ends successfully).
- Empties `tmp/dist/<version>/` of earlier archives, `SHA256SUMS` and the `notarize/` state: a new build
  makes them stale. With `--linux-prebuilt` the two Linux archives stay, and a missing one stops the task.
- `mise tasks validate`, `mise run test`, `mise run package`, then `mise run package-linux-musl` unless
  `--linux-prebuilt`, then `mise run smoke-test` over every archive.
- Checks `SHA256SUMS` and that it lists exactly the three archives.
- Unless `--no-release`, creates the draft with `gh release create --verify-tag --draft --generate-notes`,
  as a prerelease when the tag has a suffix (`v2027.01.100-rc.1`).

`--linux-prebuilt` is how the workflow avoids a second copy of the Linux build: its Linux job runs
`package-linux-musl`, and the macOS job puts those two archives into `tmp/dist/<version>/` and passes the
flag, so `release:ci` takes them as they are. `package` lists every archive present in `SHA256SUMS`, so
they get their lines there. On the Mac, without the flag, the same task builds them itself.

### `release:notarize <tag> [--local] [--no-publish] [--restart]`

On the owner's Mac only; no signing or notary credential ever goes to CI.

1. Downloads the draft's three archives and `SHA256SUMS` and checks them. A release that is not a draft
   is refused, so a published asset is never replaced. `--local` signs the archive `mise run package`
   left in `tmp/dist/<version>/` instead, and requires `--no-publish`.
2. Unpacks the macOS archive and signs, with the Developer ID and a secure timestamp, any Swift runtime
   in `lib/` and then the executable, the executable with the hardened runtime (notarization requires
   both). The support bundle holds only text, no code, and is not signed. Just before the first
   signature a sound plays: the keychain may ask for the password, and answered minutes late,
   `codesign` fails with "timestamps differ by N seconds" and is tried again
   ([the gotchas](gotchas.md) § *`codesign` fails once with "timestamps differ by N seconds"*).
3. Submits a zip of the same files to the notary service, keeps the submission id, waits without a time
   limit, requires `Accepted`, and keeps the service's log as `tmp/dist/<version>/notarization-log.json`.
4. Waits, at most 60 minutes, until Gatekeeper (`spctl --assess --type install`) reports the executable
   "Notarized Developer ID". A bare executable cannot hold a stapled ticket, so nothing is stapled;
   Gatekeeper fetches the ticket online the first time a downloaded copy runs, and
   `syspolicy_check distribution`, which demands a stapled ticket, always fails such a binary.
5. Packs the archive again exactly as `package` does (no macOS metadata, owner `root`, `gzip -n`),
   rewrites `SHA256SUMS` for all three archives, and runs `smoke-test` on the signed archive: under the
   hardened runtime the binary must report the version and find its support bundle through a `bin/` link.
   A failure leaves the draft unpublished.
6. Uploads the signed archive and `SHA256SUMS` to the draft, replacing CI's, and publishes it: as a
   release, or as a prerelease when the tag has a suffix. `--no-publish` stops before this step.
7. Downloads every asset of the published release and checks it against its `SHA256SUMS`, which must be
   the one made in step 5.

### Resuming

Every call to Apple or GitHub is tried three times with a growing pause. What each step achieved is kept
in `tmp/dist/<version>/notarize/`: the signed files (reused while their Developer ID signature, hardened
runtime and timestamp verify; never signed again), the submission id (written before the wait, so a rerun
asks the service about that submission and never uploads a second one), and markers for the accepted
notarization and for Gatekeeper's assessment. A run that stops says so; **running the same command again
continues**. Packing, checking and uploading are repeated, which is harmless; a release already published
counts as done only if it carries the same `SHA256SUMS`. A notarization that ends `Invalid` or `Rejected`
stops with its log; after fixing the cause, `--restart` discards the kept state and starts from signing.

### Rehearsing the signature and notarization

Before a release, the signing and notarization run on a locally built archive without touching GitHub:

```sh
mise run package
mise run release:notarize v<version> --local --no-publish
```

It signs the archive `package` left in `tmp/dist/<version>/` with the Developer ID, submits it, waits for
`Accepted` and for Gatekeeper's "Notarized Developer ID", repacks it and runs `smoke-test` on it, and
changes no release, tag or remote. For 0.1.0 the rehearsal passed: the notary service accepted the
submission and Gatekeeper reported "Notarized Developer ID".

**A rehearsal's state is discarded by the next run in the other mode.** The kept state in
`tmp/dist/<version>/notarize/` records which archive it was made from, in `notarize/source` (`local` or
`draft`). A real `release:notarize` for the same version (also the one `mise run release` calls) that
finds a rehearsal's state, or state with no record, discards it as `--restart` does and says so in one
line; it then downloads the draft, which first deletes the locally built archives and `SHA256SUMS`. A
`--local` run discards a draft's state the same way. Deleting `tmp/dist/<version>/` after a rehearsal is
not needed. A `--local` run signs whatever macOS archive is in `tmp/dist/<version>/`, so
`mise run package` comes first, as above.

## One-time setup

On the owner's Mac:

1. An Apple Developer Program membership and a *Developer ID Application* certificate with its private
   key in the login keychain; `security find-identity -v -p codesigning` lists it.
2. Notary credentials stored in the keychain, typed in the owner's own terminal so that no secret passes
   through an agent session. Either an app-specific password:

   ```sh
   xcrun notarytool store-credentials <profile> --apple-id <apple-id> --team-id <team-id>
   ```

   or an App Store Connect API key (the `.p8` stays out of every repository):
   `xcrun notarytool store-credentials <profile> --key <path.p8> --key-id <key-id> --issuer <issuer>`.
   `xcrun notarytool history --keychain-profile <profile>` checks it.
3. The two values are set in the owner's armador file, `~/.config/armador/config.toml`, table
   `[armador]` (`armador config --init` writes the file when it is missing):

   ```toml
   [armador]
   sign_identity = "<identity>"
   notary_profile = "<profile>"
   ```

   They are per-developer values, set once, and never in a repository. The release tasks read them with
   `armador config get sign_identity` and `armador config get notary_profile` (through `swift run`);
   `ARMADOR_SIGN_IDENTITY` and `ARMADOR_NOTARY_PROFILE` in the environment override the file.

   `<identity>` is the certificate's 40-digit SHA-1 hash as `security find-identity` prints it, or its
   full name `Developer ID Application: <name> (<team-id>)`. Use the hash when the keychain holds two
   certificates of one name (a renewal beside the old one): `codesign` refuses an ambiguous name, and the
   task lists the hashes to choose from. The certificate must belong to the notary profile's team.
4. GitHub CLI signed in (`gh auth login`), and `origin` pointing at `kikeenrique/armador`.
5. For `release:ci` on the Mac: the swift.org toolchain and Static Linux SDK of `mise run linux`'s
   one-time setup, which `package-linux-musl` uses.

## The workflows

Every `xcode-27` job of `release.yml` and `ci.yml` first selects Xcode 27.3
(`/Applications/Xcode_27.3.app`), since the image's default is another version.

`.github/workflows/release.yml` runs on a pushed `v*` tag and on manual dispatch:

- **`linux-musl`** (`xcode-27`, macOS): installs the swift.org toolchain and the Static Linux SDK pinned
  in the workflow, runs `package-linux-musl` and `smoke-test` (contents and file type), and uploads the
  two archives with their `<version>/` folder, which the artifact keeps.
- **`linux-run`** (`ubuntu-26.04` and `ubuntu-26.04-arm`): runs each Linux binary natively through a
  `bin/` link: `--version`, `support-write`, `support-check`.
- **`release`** (`xcode-27`, macOS), after both: extracts the artifact into `tmp/dist`, so the Linux
  archives are in `tmp/dist/<version>/`, runs
  `release:ci <tag> --linux-prebuilt` (on dispatch, `--no-release`) and uploads `tmp/dist/` as
  `release-dist`.

The Linux archives are cross-compiled on a Mac runner rather than in a Linux container because
`package-linux-musl` is written for a Mac (the toolchain under `~/Library/Developer/Toolchains`, BSD
`tar`'s owner options), and so CI's archives are made the way the owner's Mac makes them. The toolchain
package, the SDK URL and its checksum, and `ARMADOR_LINUX_TOOLCHAIN` move together, and so does
`ThirdParty/static-linux-sdk/`: when the pinned Static Linux SDK changes, its licence texts are fetched
again by hand for the versions the new SDK's `sbom.spdx.json` names (`mise run third-party` does not touch
that folder; its `README.md` lists the sources).

Only the `release` job has `contents: write`. Release runs for one ref are serialized, never cancelled.

### The group the macOS jobs share

`build-test` in `ci.yml` and `linux-musl` and `release` in `release.yml` carry one job-level concurrency
group, `xcode-27-runner`, so only one of them runs at a time in the repository. A release pushes `main`
and the tag together, which starts both workflows in the same second, and two jobs asking for the
`xcode-27` image at once can both be left without a runner. A job that finds the group taken waits as
`pending`. `queue: max` keeps up to a hundred of them, first in, first out by when each began to wait;
the default keeps one and cancels an older one. The groups at the top of each workflow are apart from
this one: they decide between runs of the same ref.

**What it rests on.** GitHub's page on concurrency does not say whether a pending job has already asked
for a runner. The group helps only if it has not, and no tag push has shown it. It also cannot help a
job that gets no runner while it is alone, which has been seen too.

**What it costs.** Which workflow enters the group first on a release's push is not fixed.

- CI first: the release's first job waits for the whole of `build-test`, and `mise run release` waits
  with it, up to the longer bound of step 3 of [the flow](#the-flow). The task looks for the job that has
  the image, not at the status of the one that waits: GitHub's REST pages list `pending` among a job's
  statuses and do not say that a job behind a group reports it.
- The release first: `build-test` waits for `linux-musl` and, having waited longer, goes before the
  `release` job, so the release run lasts longer by one `build-test`.

The Apple silicon job of `pin-check.yml` uses the same image outside the group: it is started by hand,
after a release. While it runs, step 3 takes it for the job ahead, although no turn depends on it.

### The pin check and CI

`.github/workflows/pin-check.yml` runs only when started by hand, after a release is published:

```sh
gh workflow run pin-check.yml --repo kikeenrique/armador -f version=<version>
```

It proves the pin an app uses, `"github:kikeenrique/armador" = "<version>"` in `[tools]` (no `v`), on
`ubuntu-26.04` (x86_64), `ubuntu-26.04-arm` (aarch64) and `xcode-27` (Apple silicon macOS). Each job
installs mise without checking out the repository, writes a `mise.toml` holding only the pin into an
empty folder, runs `mise install`, and requires `mise exec -- armador --version` to print
`armador <version>`, `mise exec -- armador support-write` to write `.armador/wow.md` and the shared tasks
(the folder is of no known kind, so it is served as an app), and `mise exec -- armador support-check` to
pass. It reads the public release only; `version` defaults to the latest release when the workflow was
last edited, so passing it explicitly is the rule. A change to the workflow file starts a CI run, as any
path under `.github/` does.

`.github/workflows/ci.yml` runs for pushes to `main` and pull requests; a newer run for the same ref
cancels an older one. Both of its jobs run `mise tasks validate`, `mise run build` and `mise run test`:

- **`build-test`** (`xcode-27`, macOS). Between the build and the tests it runs
  `mise run generate`, which gathers the facts the gate reads, and
  `mise run code-style-check`, the style gate, with the `armador` just built and `COPYRIGHT_OWNER` taken
  from the repository variable of that name (CI has no developer's armador file, and the repository
  states the owner nowhere else); the Linux job does not
  repeat it, though `mise install` installs SwiftLint and SwiftFormat there too (both publish x86_64
  Linux builds). After the tests it puts `DEVELOPER_DIR` in the job's environment, read back with
  `xcode-select -p` from the Xcode the first step selected, and runs `mise run docs --check`: armador's
  modules doc-built with warnings as errors. When the workflows select another Xcode, `XCODE_VERSION` in
  `mise.toml` moves in the same change: no step compares the two. A bump of SwiftFormat or SwiftLint moves
  `StyleTool.version`, `mise.toml` and the conventions page in one change, which `mise run test` holds to
  each other, and the apps follow at their next pin bump
  ([conventions](app-conventions.md) § 1, *The lint and formatter pins*).
- **`build-test-linux`** (`ubuntu-26.04`, x86_64), in the official `swift:6.4.0-resolute` container: the
  native Linux build and tests, which the release workflow does not run. The image's Swift is
  `ARMADOR_LINUX_TOOLCHAIN`, and the two move together. There is no aarch64 job: the xcsift pinned in
  `mise.toml` publishes no aarch64 Linux build, so mise cannot install it there. The aarch64 Linux binary
  is still run by the release workflow's `linux-run`.

**A CI run can be marked failed with no step of its macOS job run.** No hosted runner took the job, and
nothing of the code was judged. Unlike a release run, a CI run has no fallback on the Mac: the remedy is
to run it again (`gh run rerun <run>`). The signature is in
[the gotchas](gotchas.md) § *A job cancelled after about 15 minutes with no runner*.

A push or pull request that changes only `documentation/`, `license`, `.gitignore` or `ThirdParty/` starts
no CI run. Two pages under `documentation/` still run it, because a test reads them:
`documentation/reference/environment.md`, which `EnvironmentReferenceTests` checks against the sources,
and `documentation/reference/app-conventions.md`, whose pin examples `PinExampleTests` holds to the
declared version, as it does those of `README.md`. Every path outside that list runs it too, `README.md`
and `Support/wow.md`, which ships in the support bundle, among them, so a new folder is never skipped. A
skipped run leaves the commit with no check (the branch has no required check), and a change to the other
pages alone gets no Markdown check on GitHub: `armador markdown-check` runs only inside a CI run.

## Homebrew formula

The tap `kikeenrique/homebrew-tap` is a separate repository, and `Formula/armador.rb` in it belongs to the
tap: its install steps, checksums and tests are not armador's to maintain. The model is pull, by hand.
`mise run release` never writes to the tap; once a release is published, the tap's maintainer or the owner
updates the formula there from the release's assets and `SHA256SUMS`, checks the archive's top-level
entries against what the formula installs, and commits in the tap. The owner pushes the tap.

The tap finds a published release on GitHub by itself: a release that keeps the archives' layout needs
no message from armador. A message to the tap's maintainer is owed only when the layout changes, as
below, and it goes with the release.

What a release keeps stable for the formula:

- The asset names `armador-<triple>.tar.gz`.
- The flat top level of each archive: `armador`, `Armador_ArmadorSupport.bundle/`, `license` and
  `ThirdParty/`, plus `lib/` when the package task bundles Swift runtimes (`package` creates `lib/` and
  adds the `@loader_path/lib` rpath before signing only when `swift-stdlib-tool` copies something; no
  released archive has needed one).

No release has carried `lib/` yet. `ARMADOR_PACKAGE_FORCE_LIB=1 mise run package` makes a test archive
with that layout, the toolchain's `libswiftCompatibilitySpan.dylib` copied into `lib/` and the rpath
added, so `mise run smoke-test` and `mise run release:notarize v<version> --local --no-publish` exercise
the `lib/` path: the smoke test requires the rpath and a valid signature on every library in `lib/`, and
the notarization signs those libraries before the executable. The binary does not link that copy, so the
run proves the layout and the signatures, not that dyld loads a bundled runtime. `release:ci` refuses to
run while the variable is set. A first release with `lib/` is announced to the tap's maintainer, since a
formula that installs only the listed entries would leave the runtime behind.

A file added to or removed from the top level, or a new architecture (for example an x86_64 macOS
archive), needs a change in the formula, so it is announced to the tap's maintainer with the release.

## Releasing an app with armador

An app's release is another flow, though its task has the same name: the owner's `mise run release` there runs
`release-tag`, the push of the tag and `release-all`, described in
[`../specs/testflight-delivery.md`](../specs/testflight-delivery.md) § The pipeline. Three things to know
before it:

- **Trial first.** Before an app's first release, `mise run release-all --trial` archives, audits, exports
  and validates every platform under one version, and tags, publishes and uploads nothing. It shows
  signing, entitlement and icon problems while there is no tag to abandon. With no App Store Connect
  record for the app yet, add `--skip-validate`.
- **A tree with changes.** `release`, `release-tag` and `release-all` refuse uncommitted changes to tracked files.
  `release-all --trial`, `archive`, `export`, `validate`, `publish-release`, `testflight`, `upload-all` and
  `status` do not: an archive made by hand from such a tree holds the changes, though the version record
  names only the commit. Untracked files are never counted: a source file not yet added to git stops
  nothing, even when the workspace builds it.
- **An archive by hand after the tag.** `release-all` still releases the tag at `HEAD`, and prints one line
  when the version record holds another version. `testflight`, `upload-all` and `publish-release` refuse a
  build that no release tag names, and `publish-release <tag>` refuses the tag when the last archive is
  another build.
