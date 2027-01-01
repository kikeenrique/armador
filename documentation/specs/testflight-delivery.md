# TestFlight delivery — local-first, multi-platform, tag-first

How armador archives, signs, retains and ships an app to App Store Connect and TestFlight for iOS and
iPadOS, macOS, visionOS and tvOS. The reasons (local-first ownership, the platform × type matrix, the
versioning scheme, retain before upload, a Swift command-line tool) are
[ADR-0002](../decisions/0002-testflight-delivery-architecture.md); armador as the single entry point for
an app's tooling is [ADR-0003](../decisions/0003-mise-swift-tooling-migration.md). Every command and
flag is listed in [`../reference/commands.md`](../reference/commands.md) § Release — TestFlight delivery.

## Delivery model

A release is **local-first**: the owner, on an Apple Silicon Mac, runs mise tasks in the app's
checkout. Each task is a one-line shim over `armador`, the command-line tool of this repository: the
app pins a prebuilt armador release in its `mise.toml`, `mise install` puts it on PATH, and the app's
`postinstall` hook runs `armador support-write`, which writes the shared tasks into the app's
`mise/tasks`. Destinations, export options and version stamping live in armador's Swift sources, so
no task carries an `xcodebuild` line.

A CI release job, if one is added, calls the same tasks, so a local run and a CI run are one
implementation. Reproducibility comes from the git tag, the tool pins in `mise.toml` (armador's
included), `Tuist/Package.resolved` and the pinned Xcode: rebuilds are functionally equivalent, not
byte-identical, because signatures and timestamps differ per run.

Everything that names the app comes from `build/armador.json`, which `mise run generate` gathers from
the app's Tuist manifests: the default scheme (the workspace's name, else the project's) names the
workspace, the scheme a release archives and the artifacts; the bundle id of the app that scheme builds
is how `status` finds the app in App Store Connect.

## Platforms × distribution types

Delivery is a matrix of **platform** (what is built) × **distribution type** (how it is signed and
exported). A platform is **archived once**, type-agnostic; each type is then an export of that one
`.xcarchive`, because `-exportArchive` re-signs for the chosen `method`.

| Platform | Archive destination | app-store artifact |
|---|---|---|
| iOS and iPadOS | `generic/platform=iOS` | `.ipa` (one universal archive covers both) |
| macOS | `generic/platform=macOS` | `.pkg` |
| visionOS | `generic/platform=visionOS` | `.ipa` |
| tvOS | `generic/platform=tvOS` | `.ipa` |

| Type | Xcode `method` | Platforms |
|---|---|---|
| `app-store` | `app-store-connect` | all |
| `ad-hoc` | `release-testing` | iOS, visionOS, tvOS |
| `development` | `debugging` | all |
| `developer-id` | `developer-id` | macOS |

**tvOS has released once, for the App Store.** One app's release records list a tvOS App Store `.ipa`, and
by its session's report the build is valid in App Store Connect; armador's own session saw none of those
runs. Its steps are iOS's with tvOS's destination and names, the types it takes are iOS's, and its ad-hoc
and development exports are untried. What the app provides is in
[the conventions](../reference/app-conventions.md) § 3.2.

watchOS is not in the matrix: a watch app ships inside its iOS app's archive (`Platform.isReleasable`).

A release exports **`app-store` only**; the other types are single-platform exports run by hand with
`mise run export <platform> <type>`. Only `app-store` artifacts are validated and uploaded.

## Versioning

App Store Connect shows a build as `marketingVersion (buildNumber)`:

- **`CFBundleShortVersionString`** (marketing): CalVer `YYYY.MM.MICRO`, e.g. `2026.07.100`, with a
  zero-padded month; `MICRO` is a release counter, default 100, set with `--micro`.
- **`CFBundleVersion`** (build): one integer `YYMMDDHHMM` in UTC, e.g. `2607190836`. It has no dot
  (Xcode Cloud accepts it), it only increases (the macOS rule), it needs no shared counter, and with a
  two-digit year it fits the App Store Connect field. UTC keeps two machines in different time zones
  from stamping colliding values.

The release tag is `v<marketing>_<build>`, e.g. `v2026.07.100_2607190836`: marketing and build, so
several builds of one marketing version each get their own tag. `armador version` prints the version a
tag made now would get; `--build` pins the build number instead of computing it.

The version is set when the tag is made and read back from it: `release-all` parses the tag and passes
its marketing version and build to every platform's archive, so all platforms share one build. A trial
(§ The trial) computes one version at its start for all its platforms. A lone `archive` computes its own
each time, except what `--marketing` and `--build` give, and never reads the recorded tag.

The version record, `build/release-version.json` (`VersionState`), follows the last archive: `armador tag`
writes it first and every archive rewrites it, a lone one with its own version, because the `export` after
it finds the archive through the record. `release-all` therefore does not depend on it when a release tag
points at `HEAD` (§ The pipeline).

The version settings in the app's manifests are never the source of a release's version. `archive` says
so before it builds, in one line with the two values and their origin (`ReleaseVersionOrigin`):
`▶︎ stamping version 2026.07.100, build 2607190836: both from the tag v2026.07.100_2607190836, not from the manifests' version settings`.

**The app's wiring (load-bearing).** `archive` passes `MARKETING_VERSION=` and
`CURRENT_PROJECT_VERSION=` as `xcodebuild` build settings. They reach the bundle only when the app's
Info.plist reads them: `CFBundleShortVersionString = $(MARKETING_VERSION)` and
`CFBundleVersion = $(CURRENT_PROJECT_VERSION)`, with defaults for development builds set in the app's
manifests. Without the `$( )` references the stamping is a silent no-op; altool `--validate-app` does
not catch it, only a duplicate build number at upload does. The generated `ExportOptions.plist` sets
`manageAppVersionAndBuildNumber = false`, so the export keeps the version as stamped.

## The pipeline

**`mise run release`** (`armador release`) releases `HEAD` in one command, run by the owner from the
owner's own terminal. It takes the options of the steps it runs: `--build` and `--micro` of
`release-tag`; `--platforms`, `--xcodebuild`, `--skip-validate`, `--no-upload` and `--skip-upload-check`
of `release-all`. A trial stays `release-all --trial`. In order (`OneCommandRelease`):

1. **An agent session is refused** (exit 1) before anything is written and before every other check, the
   gathered facts among them: one where Claude Code's `CLAUDECODE` variable is set and not empty. The help
   still prints there.
2. **What needs neither the tag nor GitHub is checked**: the platforms, the pinned Xcode and the signing
   team, as `release-all` checks them, so none of them stops the release after its tag is pushed.
3. **The tag.** A release tag that already points at `HEAD` is reused, and `--build` and `--micro` then
   change nothing; with none, `HEAD` is tagged as `release-tag` does, with the same refusals. Several
   release tags at `HEAD` are the usage error `release-all` gives.
4. **The push of the tag, and only the tag**: `git push origin refs/tags/<tag>`, skipped when GitHub has
   the tag. The branch is not pushed. The release gate below judges the tag before the push, the missing
   push aside, so a tag that could not be released is not pushed. A failed push stops the command, says
   that the tag stays at `HEAD` and that the same command goes on with it, also after the owner has pushed
   the tag by hand; in a run with no controlling terminal it adds that ssh could not ask for a key's
   passphrase, and to unlock the key first.

   **A run with no controlling terminal is told so first**, before anything is tagged, so the log of a
   push that then fails already holds the cause. The warning says that ssh cannot ask for a passphrase and
   to unlock the key first (`ssh-add`). When the checkout's `mise.toml` has `redact = true` on a line that
   is not a comment, it names that as the cause: to replace redacted values in a task's output mise reads
   the output itself and starts the task with none of the terminal
   ([`gotchas.md`](../reference/gotchas.md)). Otherwise it says the run was started with no terminal. It
   does not stop the release: a key the agent already holds needs no question. A failed push repeats the
   cause.

   **A locked screen stops the release before the tag.** The export signs with the login keychain, which
   answers "User interaction is not allowed" while the Mac's screen is locked, as it is when the terminal
   is used from another device. The release reads the session's lock flag, the one the macOS UI preflight
   reads, and with the screen locked it stops with nothing tagged and says to unlock the Mac and keep it
   unlocked. A flag that cannot be read, as with no window-server session on CI, stops nothing. Only the
   start is checked: a screen that locks later still fails the export, and the rerun goes on with the tag.
5. **What `release-all <tag>` does**, its gate first. A tag that GitHub has as another object stops there.

A run that stopped is continued by running it again: the tag at `HEAD` is found and, once on GitHub, not
pushed again; the build starts over. For the same reason a second `release` at a commit already released
releases the same tag again and makes no new one.

The tag comes first. Every step after it builds exactly the pushed tag, so no step waits on a push
halfway through. The three steps the one command runs, each also run by itself:

1. **`mise run release-tag [--build N] [--micro N]`** (`armador tag`) refuses uncommitted changes to
   tracked files and an existing tag; tags `HEAD` with an annotated `v<marketing>_<build>`; records the
   version and `HEAD` in `build/release-version.json`; and stops.
2. **`git push origin <tag>`**, by the owner. As a task, the tag's push is done by `release` alone, which
   refuses an agent session; no other task pushes.
3. **`mise run release-all [tag]`** (`armador release-all`) does everything else, below.

`release-all` finds its tag in this order (`ReleaseTag.resolve`):

- **The tag given**, whatever else there is.
- **The release tag that points at `HEAD`**, a local tag of the form `v<marketing>_<build>`. The gate
  demands that `HEAD` is the tag's commit anyway, and no lone step changes where a tag points, while a
  lone `archive` does change the version record. When the record holds another version, one line says so
  before the run, naming the recorded version and the tag released. Several release tags at `HEAD` are a
  usage error that lists them and asks for the one to release.
- **The recorded version's tag**, when no release tag points at `HEAD`; the gate then says what is wrong.

With none of them it stops and names `mise run release-tag`. With its tag it goes on:

1. **The release gate** (`ReleaseGate`) stops it (exit 1, `Can't release <tag>:` and every problem on
   stderr, no usage text) unless the local tag exists,
   `HEAD` is the tag's commit, no tracked file has uncommitted changes, and GitHub has the tag with the
   same tag object as the local one. GitHub is asked through `gh api repos/{owner}/{repo}/git/ref/tags/<tag>`
   (HTTPS, `gh`'s own login), never over SSH, so no terminal is needed for a key's passphrase.
2. **Stale artifacts are cleared** (§ Staged artifacts and their builds).
3. **Per platform**, in the order of `--platforms` (default the default scheme's platforms, tvOS among
   them when that scheme builds it and watchOS never; a platform outside them is refused, naming the
   scheme and its platforms): `archive` with the
   tag's build and marketing version; the app's archive audit, if it has one (§ App hooks); `export`
   to `app-store`; `validate`, unless `--skip-validate` (for example before the App Store Connect app
   record exists).
4. **The GitHub Release**: `retain <tag>` (§ Permanent storage), before the upload, so the bytes are
   kept even if the upload fails.
5. **The upload**: `upload-all --platforms <the same list>`, unless `--no-upload`, which stops after the
   Release and prints the `mise run upload-all` to run later. `--skip-upload-check` is passed on.

`ReleasePlan` lists these steps, for a release and for a trial, and the command runs what it lists.

### The trial

**`mise run release-all --trial`** does for the requested platforms what a release does up to the
validation, and stops there: per platform the archive, the app's archive audit, the `app-store` export
and `validate`. It tags, publishes and uploads nothing, writes no record under `documentation/releases/`
and runs no upload check. `validate` does ask App Store Connect; `--skip-validate` leaves it out, and
`--platforms` and `--xcodebuild` apply as in a release.

- **It builds `HEAD` and needs no tag.** There is no release gate, and uncommitted changes are built
  rather than refused; the opening line and the summary name the commit, with `+ uncommitted changes`
  when tracked files have some.
- **One version for every platform**, computed at the start as `release-tag` computes it (with the default
  `MICRO`). A trial by hand, `archive` per platform, computes a build number per archive instead. The
  release that follows computes its own version in its tag.
- **Its files are apart, in `build/trial/`** (`ReleaseLayout.trial`): the version record, the archives,
  the exports and their build records. No release step reads that folder, so `release-all`, `retain` and
  `upload-all` cannot take a trial's file for a release's, even under the same build number, and a trial
  leaves a tag already recorded by `release-tag` and its staged artifacts as they are. The archives are
  not in Xcode's Organizer, from which one could be distributed by hand. The next trial empties the folder
  first.
- **A tag, `--no-upload` and `--skip-upload-check` are refused** with a usage error, since a trial has
  neither a tag nor an upload.

The closing summary starts `✓ TRIAL only: nothing was tagged, published or uploaded.` and gives the
version and the commit built (`ReleaseTrial`).

### The single steps

Each step is also a command of its own, run to redo just that step:

- **`mise run archive <platform> [--build N] [--marketing V]`** (`armador archive`) archives one
  platform into Xcode's Organizer folder with the given (or computed) version, and records the version
  and `HEAD` in `build/release-version.json`. Run alone, it does not run the app's archive audit and
  ends by saying so (§ App hooks).
- **`mise run export <platform> <type>`** (`armador export`) runs `xcodebuild -exportArchive` on the
  recorded version's archive with a generated `ExportOptions.plist`, into a fresh export directory;
  moves the product to `build/<app>-<platform>-<type tag>.{ipa,pkg}` (type tags `appstore`,
  `adhoc`, `development`, `developerid`) and records its build beside it. With no archive of the platform
  under the recorded build it stops. That is the state lone archives of two platforms leave, since the
  second rewrites the record: when the platform has archives of other builds where this one would be, the
  error names the one with the highest build and `mise run archive <platform> --build <the record's build>`,
  which archives again, from the code as it is now
  (`ReleaseLayout.missingArchiveError(_:version:archives:)`).
- **`mise run validate <platform>`** (`armador validate`) runs `altool --validate-app` on the app-store
  artifact (missing icons, bad entitlements, a duplicate build number) and uploads nothing.
- **`mise run publish-release [tag]`** (`armador retain`) creates the GitHub Release of the recorded build
  (§ Permanent storage); a tag that is not that build's is refused, and so is a build no release tag names.
- **`mise run testflight <platform>`** (`armador upload`) refuses a staged artifact that is not a release's
  (§ Staged artifacts and their builds), then runs the app's upload check and `altool --upload-package` on
  the app-store artifact; altool detects the platform. It takes no path to another file.
- **`mise run upload-all [--platforms …]`** (`armador upload-all`) makes the same check of all its
  platforms together, then runs the upload check once and the upload per platform.
- **`mise run status [platform] [--build N] [--limit K]`** (`armador status`) shows App Store Connect's
  processing state per build (`PROCESSING`, `VALID`, `INVALID`). A build uploaded moments ago can take a
  few minutes to be listed; an empty answer says so.

**A build reaches TestFlight or a GitHub Release only through a release tag.** The lone `archive` and
`export` make a build to look at or to install on a device, and `validate` may ask App Store Connect about
it, since validating uploads nothing; no armador command uploads it or files it.

`archive` reaches xcodebuild through `tuist xcodebuild archive` by default, or `xcodebuild archive`
with `--xcodebuild direct`, with the same arguments either way
([ADR-0005](../decisions/0005-xcodebuild-route-direct-or-via-tuist.md)). Those arguments include
`-allowProvisioningUpdates`, `CODE_SIGN_STYLE=Automatic` and `DEVELOPMENT_TEAM`, so signing is
automatic for the team.

Archives land at `~/Library/Developer/Xcode/Archives/<YYYY-MM-DD>/<app>-<platform> <build>.xcarchive`,
the date folder taken from the build number, not the clock. The path follows from the recorded
version alone, so `export` and `retain` find the archive with no directory search, and every build
shows in Xcode's Organizer. Archiving the same build again replaces its archive. A build number that
does not start with six digits (a hand-typed `--build`) files under a folder named after the app instead.

**`status` is the one release step that calls the App Store Connect HTTP API** (`game-center`, no release
step, is the other command that does: § Game Center resources), through
[Bagbutik](https://github.com/MortenGregersen/Bagbutik). It signs its own ES256 JWT from the same
credentials, so it needs the `.p8` file itself (§ Authentication). It finds the app by
the default scheme's bundle id: `GET /v1/apps?filter[bundleId]=…`, taking the one app whose bundle id matches
exactly; none (the key's team does not own the app) or more than one is an error naming the bundle id.
`ASC_APP_ID`, when set, names the app directly and skips the lookup; `ASCAppResolution` picks the
route and `status` logs which one it used.

## Staged artifacts and their builds

Each exported artifact records the build it was exported from in a file beside it,
`<artifact>.build` (`StagedArtifact`). That record lets the steps tell artifacts of one release from
leftovers:

- `release-all` clears every artifact of the platforms it builds, and any other platform's artifact
  staged under a different or unknown build. Another platform's artifact of the same build survives,
  so one tag can be released one platform per run.
- `retain` files only artifacts staged under the recorded build and logs each one it skips.
- `testflight` and `upload-all` send one release (`StagedRelease.check`) and refuse anything else with a
  usage error, before the app's upload check, for one platform as for several:
  - artifacts from different builds, or one with no record of its build;
  - a build that no local release tag names, which is what a lone `archive` and `export` leave, since a
    lone `archive` computes a build number of its own. The message names `mise run release-all`;
  - a build with a tag's version that the version record says was archived from another commit than the
    tag's.
- `retain` makes the same check of the recorded build before it writes anything.

The tag decides, not the command that made the archive. A release left with `--no-upload`, one platform per
run or all together, is therefore sent by a later `upload-all` or `testflight <platform>`, also after `HEAD`
has moved on or a lone `archive` has rewritten the version record. A step redone by hand with the tag's
own `--build` and `--marketing` at the tag's commit counts as the release's. What that check cannot see
is uncommitted changes in such an archive: no lone step looks at the working tree.

`build/` is the app's ephemeral, gitignored working directory: the version record, the export
options, the export directories, the artifacts and their records, the dSYM zips and the manifest.

## Permanent storage (retain)

TestFlight expires builds after about 90 days, so App Store Connect is not an archive. `retain`
(`mise run publish-release`) keeps a permanent copy per tag, before the upload:

- **A GitHub Release per tag**, published (a draft only with `--draft`), holding every artifact staged
  under the build, one `dSYMs-<platform>.zip` per platform from the Organizer archive, and a
  checksummed `release-manifest.json`.
- **A git-tracked record** at `documentation/releases/<tag>.json` in the app: marketing version, build,
  commit, and each artifact's name, size and SHA-256, so what shipped is known even if the binaries
  are pruned. Retaining the same build again keeps the record's original creation time.

The version comes from `build/release-version.json`; without it `retain` stops and names
`mise run release-tag`. The tag is that version's; a typed tag that is another's is refused with a usage
error (`ReleaseTag.toPublish`), because the files would be the recorded build's under another build's name.
That is the state a lone `archive` leaves after `release-tag`, and the message names
`mise run release-all <tag>`, which builds the tag. The commit recorded for it is the one
the archive was built from, not wherever `HEAD` is now: the commit in the version record, else the
tag's target.

`retain` never creates a tag: a tag made there would turn the build of a lone `archive` into a release. It
stops when the local release tag is missing or points at another commit than the build's (§ Staged
artifacts and their builds). It then checks, through `gh` as the gate does, that GitHub
has the tag with the same tag object, and runs `gh release create <tag> --verify-tag`, so the Release
attaches to the pushed tag. `--skip-github` writes the manifest and the record and stops before `gh`;
`--skip-git-hub` is an alias.

## App hooks

Two release steps exist only in some apps. armador knows when they run, not what they check: each is a
mise task of a fixed name, run when the task list in `build/armador.json` has it (`ReleaseHook`). A task
that needs fixed arguments passes them to the script it runs itself.

Wherever a hook can run, one line says what became of it (`ReleaseHook.outcomeLine`):

- `✓ release-archive-audit ios: the app's task ran and passed`
- `↷ release-upload-check: the app defines no such task, so nothing was checked`
- `⚠︎ release-upload-check: the app's task was SKIPPED (--skip-upload-check), so nothing was checked`

The two hooks:

- **`release-archive-audit`** runs as `mise run release-archive-audit <platform>` straight after each
  platform's archive in `release-all`, a trial included: for example an audit of the archive's
  intermediates, which the next platform's archive replaces. A lone `archive` does not run it: when the app defines the task,
  `archive` ends with one line saying the audit has not run, the command that runs it
  (`mise run release-archive-audit <platform>`), and that `release-all` runs it by itself
  (`ReleaseHook.pendingAuditLine`); when the app defines none, it ends with the line that says so.
- **`release-upload-check`** runs as `mise run release-upload-check` once before anything is uploaded, in
  `upload`, in `upload-all` and so in `release-all`: for example a check that something the build
  needs on a server is in place.

armador tells a hook what it checks through variables set for that process alone
(`ReleaseHookEnvironment`), never through extra positional arguments, which a task declaring one
argument would reject. A hook then has no need to guess its inputs (such as the newest archive named
for the platform), which goes wrong when steps are run by hand:

| Variable | `release-archive-audit` | `release-upload-check` |
|---|---|---|
| `ARMADOR_ARCHIVE_PATH` | the `.xcarchive` just written | not set: an upload sends an export |
| `ARMADOR_PLATFORM` | the platform archived (`ios`, `macos`, `visionos`, `tvos`) | the platform, when one is uploaded |
| `ARMADOR_SCHEME` | the scheme archived | the scheme |
| `ARMADOR_MARKETING_VERSION` | the archive's marketing version | the recorded version's, when its build is the one staged |
| `ARMADOR_BUILD_NUMBER` | the archive's build number | the build every staged artifact records, when they agree |

A hook run by hand (`mise run release-archive-audit ios`) gets none of these variables unless the owner
sets them.

A failing hook stops the release. A failed upload check exits 1 with its message on stderr and no usage
text, since the app's check failed, not the command line. The upload check runs on every upload, since
it holds no state and an upload cannot be taken back; `--skip-upload-check` skips it, with a warning,
only when what it checks is known to hold. There is no flag to skip the archive audit.

## macOS App Store specifics

macOS App Store distribution needs more than iOS and visionOS; altool validation rejects the `.pkg`
otherwise:

- **The installer identity.** The app-store `.pkg` export sets
  `installerSigningCertificate = "Mac Installer Distribution"`, an automatic selector that resolves to
  the *3rd Party Mac Developer Installer* identity in the keychain. That identity must be installed.
- **App Sandbox** (`com.apple.security.app-sandbox`) in the app's macOS entitlements (validation error
  90296), with only the grants the app uses.
- **`LSApplicationCategoryType`** in the app's Info.plist (validation error 90242); iOS and visionOS
  ignore it.

The embedded frameworks are signed on copy with the app's distribution identity during the archive,
so they need no team of their own. To check an artifact: unpack it and run `codesign -dvv` on each
`Frameworks/*.framework` (macOS: `Contents/Frameworks/`), then `codesign --verify --deep --strict` on
the app.

## Game Center resources

`armador game-center` compares the app's Game Center resources file with App Store Connect and writes
nothing; with `--apply` it then writes what differs (§ The writing form, below). Reading, checking, comparing,
planning and wording are ArmadorCore's `GameCenter…` types, unit-tested; the executable holds the command, the
reader (`AppStoreConnectGameCenterReader`) and the writer (`AppStoreConnectGameCenterWriter`), both tested
against canned answers.

**The file** is the `.gamekit` folder Xcode's Game Center editor writes: `gameCenterResources.json` and the
pictures in folders beside it. Without `--bundle`, `GameCenterBundleLocator` walks the repository, because no
gathered fact lists an app's resources. The walk skips hidden folders, `build`, `Derived`, `DerivedData`,
`Pods`, `Carthage`, `SourcePackages`, `node_modules` and `tmp`, and follows no symbolic link.

**Checked before any request**, every problem printed together (`GameCenterBundleParser`):

- `meta.version` is one armador knows; another version stops alone, since its shape is not known;
- the file holds no kind but achievements, leaderboards and activities: challenges, leaderboard sets and
  anything unknown are named, never skipped;
- each picture file exists inside the bundle and is a PNG or a JPEG of 1024 × 1024 pixels, read from its first
  bytes and not from its name (`GameCenterPictureHeader`). The App Store Connect help pages of achievements and of
  leaderboards say a picture "must be a .jpeg, .jpg, or .png file that's 1024 x 1024 pixels"; Apple's Human
  Interface Guidelines (`hig://general/game-center`) also name TIF and smaller sizes, as guidance for artwork,
  and armador holds the help pages' rule. One file may serve several languages: it is read once, and a fault of
  it is one line that says how many localizations use it (`GameCenterPictureCheck`);
- an achievement gives at most 100 points, a whole number, and all of them together, archived ones included, at
  most 1000 (`apple-docs://gamekit/rewarding-players-with-achievements`);
- each entry has a localization, and each entry and localization has the fields App Store Connect refuses to
  create one without (a test holds that list to Bagbutik's models);
- `defaultFormatter`, `formatterOverride`, `scoreSortType`, `submissionType` and `visibility` hold a value App
  Store Connect's interface names (`GameCenterKind.choices`, which a test holds to Bagbutik's enumerations), and
  `recurrenceStartDate` is a date;
- a vendor identifier is at most 100 characters: "This ID is limited to 100 characters (assumes single-byte
  characters)", say Apple's help pages of achievements and of leaderboards
  (`developer.apple.com/help/app-store-connect/reference/game-center/achievements/` and `…/leaderboards/`). It
  is measured in bytes;
- the file holds at most 100 achievements (`apple-docs://gamekit/rewarding-players-with-achievements`: "Your game
  can have a maximum of 100 achievements"), archived ones included as for the points, and at most 500
  leaderboards, the most an app with leaderboard sets may have
  (`developer.apple.com/help/app-store-connect/configure-game-center/manage-leaderboards/`);
- a score range has both ends or neither, and they differ: "if they're added, both values must be set and they
  must not be equal", says the help page of leaderboards;
- a recurring leaderboard has its start date, duration and rule together. The help page on managing leaderboards
  gives it as a step of creating one, "Complete the Start Date and Time, Duration, and Restarts Interval fields",
  and the GameKit page `apple-docs://gamekit/creating-recurring-leaderboards` asks for the same three;
- each localization of an achievement has its picture; a leaderboard's may go without, since the help page of
  leaderboards calls its picture optional;
- no localization or picture is keyed to an entry or a language that is not there;
- no text holds a narrow no-break space (U+202F), which App Store Connect refuses as an "invalid whitespace
  character"; another space that is not the plain one is a note, since which others it refuses is not known.

**Activities** are read from the keys Xcode's editor writes: `gameActivities`, `gameActivityLocalizations`,
`gameActivityDefaultImages` (one picture per activity, at the bundle's root) and
`gameActivityAssociatedResources` (`GameCenterActivityLinks`), a list that alternates a kind's word and an object
of activity identifier to entry identifiers. The checks above on identifiers, texts, required fields and
localizations hold for them too, `playStyle` is one of the values the interface names, and:

- an activity has its default picture, since Xcode's editor adds none without one; the file exists inside the
  bundle and is a PNG or a JPEG;
- no default picture and no link is of an activity the file does not hold, and no link leads to a leaderboard the
  file does not hold;
- the word of the links is `Leaderboard`, the only one seen; another is named, since armador sends leaderboard
  links only;
- `gameActivityImages` (a picture per language) and `gameActivityFallbackURLs` are empty or absent. Xcode's
  framework names both keys, and armador does not send what they hold.

**Printed as a note**, which stops nothing:

- an attribute armador does not know;
- 101 to 500 leaderboards: Apple's help page allows more than 100 only with leaderboard sets, which the file
  cannot show, since armador refuses a file that holds sets and an app may have them in App Store Connect alone;
- a score range whose start is over its end: the help page asks only that the two differ;
- a leaderboard linked to two activities: the interface's model of a leaderboard holds one;
- a locale that is not one of the fifty in Apple's table (`GameCenterLocales`), on the page "Managing metadata in
  your app by using locale shortcodes"
  (`developer.apple.com/documentation/appstoreconnectapi/managing-metadata-in-your-app-by-using-locale-shortcodes`;
  the offline copy lacks the table). It is a note because Apple's description of the request that creates a Game
  Center localization refers to that page for its `locale` in the first version of the interface only; the
  second version's description, the one armador writes with, is empty.

**Not checked**, with the reason:

- the longest or shortest name, description, reference name or suffix of an achievement or a leaderboard: the help
  pages and the interface's request pages give those fields and no length;
- the characters of a vendor identifier: the help pages call it "alphanumeric", which read strictly refuses the dots
  of the identifiers App Store Connect takes;
- `formatterSuffix` and `formatterSuffixSingular` need no check: "This suffix is optional", says the help page of
  leaderboards of each;
- which spaces App Store Connect refuses beside U+202F: no page found names any;
- a score outside a 64-bit integer, which the help page of leaderboards rules out: armador reads the file's numbers
  as floating point, which cannot tell the last ones apart;
- the length of a recurrence. The help page on managing leaderboards says "a minimum recurrence of five minutes, a
  maximum recurrence of 30 days", and the GameKit page that the restart interval is not shorter than the
  duration; no page found gives the form of `recurrenceRule`, which would have to be read for it;
- a picture past its header: a file cut short after it passes;
- the pixels of an activity's default picture, and how many activities an app may have: no page found gives
  either. `--verbose` prints the pixels.

**Asked of App Store Connect** to compare, GET requests alone; without `--apply`, `ReadOnlyRequestLog` refuses any
other method and counts them, and the last line prints the count:

| Request | Gives |
|---|---|
| `GET /v1/apps?filter[bundleId]=…` | the app's id, unless `ASC_APP_ID` names it |
| `GET /v1/apps/{id}/gameCenterDetail` | the Game Center record; none means Game Center is not enabled |
| `GET /v1/gameCenterDetails/{id}/gameCenterAchievementsV2` | the achievements and their versions |
| `GET /v1/gameCenterDetails/{id}/gameCenterLeaderboardsV2` | the leaderboards and their versions |
| `GET /v2/gameCenterAchievementVersions/{id}/localizations` | one achievement's texts and pictures |
| `GET /v2/gameCenterLeaderboardVersions/{id}/localizations` | one leaderboard's texts and pictures |
| `GET /v1/gameCenterDetails/{id}/gameCenterActivities` | the activities, their versions and their links to leaderboards |
| `GET /v1/gameCenterActivityVersions/{id}/localizations` | one activity's texts |
| `GET /v1/gameCenterActivityVersions/{id}` | one activity's default picture |

The requests for localizations and for a default picture run once per entry that both sides have. Lists are read
200 to a page, all pages. An entry's newest version is the one compared, and the report names it with its state.

**The three requests for activities are sent only when the file holds an activity**, so an activity App Store
Connect alone has is not told for a file without any. Bagbutik has no request that lists an activity's links:
they come included with the activities, at most 50 for each. When App Store Connect counts more than it gave, a
link of the file that is not among them is reported as not compared, and is not sent. A picture an activity has in
one language is not read.

The lists are those of the second version of Apple's interface, where localizations and pictures belong to a
version of the entry; Bagbutik marks the first version's lists as deprecated. Apple's pages do not say that the
second version lists every entry made through the first. The record's request therefore also includes the
vendor identifiers the first version lists, at most 50 achievements and 50 leaderboards. An entry only the
first version lists is reported as present and not compared, never as new. A group's own entries are not
read, and a note says so.

**Compared** by vendor identifier, then by locale (`GameCenterComparison`). An attribute the file does not hold
is not compared; an empty value and an absent one are the same. An entry only App Store Connect has is
reported in one line, without its localizations. A link of an activity to a leaderboard is new, unchanged or
only in App Store Connect. Pictures are compared by size, since the interface gives no
checksum: an equal size is reported as such, not as equal content. A picture App Store Connect has not
finished processing, or failed to, is a problem line of the summary.

**Exit status without `--apply`:** 0 when the comparison ran, whatever it found, and with a failed picture too; 1
for a bundle with a problem or a failed read; 64 for a wrong command line, no bundle or several. A read that
times out or loses its connection is repeated as in the writing form (below); any other failed read, an answer
429 among them, is not: one line names the HTTP status and says that nothing was written.

### The writing form

`armador game-center --apply` (`GameCenterApply`) writes what the comparison calls new or changed, and nothing
else. **Only the owner runs it:** an agent session is refused before any request, by the rule `release` has
(`OneCommandRelease.agentSessionRefusal`). **A run is not undone by armador**, since armador deletes nothing.

It checks and compares as above, prints both, makes the plan from that comparison (`GameCenterPlan`, a pure
function) and prints the count of each kind of step with the app's id and bundle id. A value that cannot be put in
a request stops it there, should the bundle's check have let one through. Then it asks on the controlling
terminal, under a line that says `--verbose` shows every value to be written; anything but `yes` stops it with
nothing written. `--yes` skips the question. With neither a terminal nor `--yes` it exits 64 before any
request.

**The order**, each kind finished before the next, one request at a time:

| Step | Requests |
|---|---|
| enable Game Center, only for an app without a record | `POST /v1/gameCenterDetails` |
| create each new entry with its first version, the activities last | `POST /v2/gameCenterAchievements`, `…Leaderboards`, `POST /v1/gameCenterActivities`; `GET …/{id}/versions` when the answer does not name the version; `POST /v1/gameCenterActivityVersions` when a new activity has none |
| change the attributes that differ | `PATCH /v2/gameCenterAchievements/{id}`, `…Leaderboards/{id}`, `PATCH /v1/gameCenterActivities/{id}` |
| create each new localization, then change those that differ | `POST /v2/gameCenterAchievementLocalizations`, `…LeaderboardLocalizations`, `POST /v1/gameCenterActivityLocalizations`; `PATCH …/{id}` |
| send each new picture: create it with its name and size, send the bytes, mark it as sent | `POST /v2/gameCenterAchievementImages`, `…LeaderboardImages`, `POST /v1/gameCenterActivityImages`; one `PUT` per part to the address the answer gives; `PATCH …/{id}` |
| send the bytes of each picture that still waits for them | `GET …Images/{id}`, then as above without the creation |
| link each activity to the leaderboards it lacks, one request per activity | `POST /v1/gameCenterActivities/{id}/relationships/leaderboardsV2` |

Then it reads everything back, again after 10, 20, 40 and then every 60 seconds while pictures are processed, for
at most `--processing-timeout` seconds of waiting (600 by default), and prints the comparison again.

**Each localization has a picture of its own.** A picture file that serves ten languages is created and sent ten
times. An activity has one default picture, which belongs to its version. The interface takes no checksum with
these pictures; App Store Connect compares the bytes it got with the size the picture was created with.

**Never sent:** `WritingRequestLog` lets through GET requests and the writes above, by method and kind of resource,
and refuses everything else, so no DELETE, no submission for review and no release. The one relationship it lets
a write go to is an activity's links to leaderboards, by POST, which adds links and takes none away. It counts the
requests by method and kind of resource, and the picture transfers, which go to other hosts and carry no token, apart.

**Skipped, each with a line in the plan**, and the run then ends with 1:

- an entry that differs and whose newest version is in any state but `PREPARE_FOR_SUBMISSION`, with its
  localizations, pictures and links: it needs a new version, and what a new version starts with is not known.
  Apple's page lists the states and does not say which can be edited, so only that one is written to. The state of
  a leaderboard does not keep an activity from being linked to it;
- a link to a leaderboard that App Store Connect links to another activity: the interface gives a leaderboard one
  activity, so the new link could take it from the other. It is removed there first;
- a link to a leaderboard that is itself skipped and not there;
- `archived`, in both directions, and a new entry the file has archived;
- a value the file has emptied: the library's requests leave an empty value out, so it cannot be cleared;
- a picture whose processing `FAILED`: Apple's page on uploading says to delete it and start again, which is
  done in App Store Connect;
- an entry that could not be compared.

What only App Store Connect has is printed, left, and no reason to fail.

**A picture is never replaced.** The same page says that a picture already sent is deleted before another is
made, and armador deletes nothing. A picture whose size differs from the file's is named with both sizes and
skipped, with the word to delete it in App Store Connect and run again; the run then ends non-zero.

**There is no state file.** A run that stopped is run again: it compares again and writes only what is missing. A
picture that was created and never marked as sent is in the state `AWAITING_UPLOAD`; its bytes are sent to that
same picture, unless its size is not the file's.

**An answer 429** (`RequestPatience`) is waited out for the seconds of its `Retry-After` header, or 60 when it has
none, with a printed line, and the same request is sent again; after an hour of waiting for one request the run
stops. Apple documents a header with the requests left in the hour and none with a time.

**A request that times out or loses its connection** (`URLError` `timedOut` and `networkConnectionLost`) is sent
again where that cannot make anything twice (`UnansweredRequestPolicy`, which `RequestPatience` follows), at most
three times, after 5, 15 and 30 seconds, each with a printed line that names the request and the pause:

| Method | Sent again | Why |
|---|---|---|
| `GET` | yes | it only reads; a list of several pages is repeated from the first |
| `PATCH` | yes | it sets the same values again |
| `PUT` of a picture's bytes | yes | the same bytes go to the same place |
| `POST` | never | the creation may have happened, and a second one could make it twice |

After the third repeat the run stops. No other network failure is repeated: without an internet connection the
request does not leave and the connection seldom comes back within the pauses, and a host that is not found or
refuses the connection does so again.

**A creation left without an answer** stops the run with one more line: it may or may not have reached App Store
Connect, and the next run compares first and creates only what is missing. That holds for each kind of creation,
with a test of each against the store in memory:

- the Game Center record is read first, so one that was created is used and not created again;
- an entry is found by its vendor identifier, and its version, created in the same request, is read with it, so its
  localizations go to that version though its id was never received;
- a localization is found by its locale under the version;
- a picture is found under its localization, or an activity's under its version, waiting, and its bytes are sent to
  that same picture;
- the links of an activity are read with it, and only those missing are sent.

It rests on App Store Connect listing what it created by the time of the next run. An entry listed without a version
would be named in the plan as needing one and skipped, never created again.

**What one run has shown of activities.** By the fourth app's session's report of a run by its owner, not seen by
armador: one new activity, its ten localizations, its default picture and its two links were written at the
first try, and a comparison afterwards found everything unchanged.

- App Store Connect took a default picture of 3840 × 2160 pixels, an opaque PNG. No other size was tried.
- The new activity arrived with its first version: armador read the version and sent no request to create one.
- One POST carried both links, and two leaderboards in `PREPARE_FOR_SUBMISSION` took `activityProperties`.

Not known still: in which other states an activity's version may be changed, since armador writes only in
`PREPARE_FOR_SUBMISSION`, as for the other kinds; and whether a leaderboard's Play button works before the
activity is published.

**Any other failed write** stops the run with the step, the reason, what was done by kind and that it is to be run
again.

**Exit status with `--apply`:** 0 only when nothing of the file differs, nothing was skipped and every picture was
processed; 1 for a stop, a question not answered `yes` or anything left; 64 as above.

## Authentication

JWT through an App Store Connect API key (`.p8`), used for validation, upload, `status` and `game-center`
(`ASCCredentials`). `archive` and `export` pass `-allowProvisioningUpdates` without the key: signing
uses the account Xcode is signed in with. Resolution order; the environment wins, so CI can
inject credentials without a file:

1. `ASC_KEY_ID` and `ASC_ISSUER_ID`, with an optional `ASC_P8_PATH`. Without `ASC_P8_PATH`, altool
   searches its default folders for `AuthKey_<key_id>.p8`, and `status` and `game-center` cannot
   sign: they need `ASC_P8_PATH` or the file route below.
2. A Fastlane-shaped JSON (the key id, the issuer id, an optional `key_filepath`) at `ASC_API_KEY_PATH`, else
   the first `*.json` in `~/.appstoreconnect/private_keys/`. The key is the JSON's same-name `.p8`
   sibling unless `key_filepath` names it. The JSON holds ids only; the key material stays in the
   `.p8`, outside every repository.

armador passes the key to altool with `--api-key`, `--api-issuer` and `--p8-file-path`; `status` and
`game-center` read the `.p8` to sign their own token. A missing or blank value stops the command with a message naming
what to set. A dry check of the credentials:
`xcrun altool --generate-jwt --apiKey <key id> --apiIssuer <issuer id> --p8-file-path <path>`.

The app's App Store Connect id, `ASC_APP_ID`, is optional and only `status` and `game-center` read it: unset, they
find the app through the key by the default scheme's bundle id (§ The pipeline), so the key alone is
enough. It is account-specific, so when set it lives in the untracked `.env.local` or the CI service's
variables. With neither `ASC_APP_ID` set nor a bundle id gathered, both stop before any request.

### Signing team

The signing team is per developer and account-specific, so it is never a literal in a tracked file. It
is set once in the developer's armador file, `~/.config/armador/config.toml` (under
`XDG_CONFIG_HOME` when that is set): `team` in `[general]`,
or in `[app.<name>]` for one app, which wins over `[general]`; never in an app's `mise.toml`.
`DEVELOPMENT_TEAM` overrides the file; on CI, which has no such file, it is one of the service's
variables. armador passes the team to every archive and into the generated `ExportOptions.plist`; it
has no default. `archive`, `export` and `release-all` check it before anything else (`DeveloperConfig`):
unset, empty or whitespace-only everywhere, the command stops with a message naming the file and the
variable. `release-all` checks it before
the release gate, so a missing team stops the release before GitHub is asked anything or a staged
artifact is cleared.

Tuist manifests run in their own process and see only `TUIST_`-prefixed variables, and cannot read the
developer's file, so armador hands them the team: every `tuist` it starts (`install`, `generate`, each
`dump`, `graph`, `tuist xcodebuild`) gets `TUIST_DEVELOPMENT_TEAM` set to the team resolved as above
(`TuistTeamEnvironment`, applied by `Shell`). The app's name for `[app.<name>]` comes from the gathered
facts, or in `generate`, which may run before they exist, from a first `tuist dump workspace` (else
`dump project`) run without the variable. A `TUIST_DEVELOPMENT_TEAM` already set and not blank is left as
it is; with no team anywhere nothing is set and nothing fails, since package work and lanes that sign
nothing need none. The value is never shown: armador echoes a command's arguments, not its environment,
and the `DEVELOPMENT_TEAM=` argument `archive` passes is echoed as `DEVELOPMENT_TEAM=[REDACTED]`
(build-and-commands.md § armador's `Shell`).
The app does not derive the variable in `mise.toml`, and a `tuist generate` run by hand outside armador
gets no team. An app whose manifests set the team writes the
team only on the targets that sign at build time (the app, example and host apps, test bundles and
UI-test runners), never on the project or a framework target, so it cannot enter a module's
binary-cache hash; leaving the build setting out when the variable is unset is not the same as writing
it empty, which would pin every target to no team and break automatic signing.

Building and testing need no team: only an archive for distribution signs with it. A future CI
release lane would take it by name from the CI service's variables.

## Tooling

The release logic is part of armador, built from this repository and installed in an app as a pinned
prebuilt release. Its subcommands mirror the steps (`version`, `tag`, `archive`, `export`, `validate`,
`retain`, `upload`, `status`) and the orchestrators `release`, `release-all` and `upload-all` chain them,
so there is one implementation of each step.

The pure, testable logic lives in the `ReleaseCore` library: version computation and parsing
(`ReleaseVersion`), the version record (`VersionState`) and the build-commit resolution, the release
gate (`ReleaseGate`), the steps of a release and of a trial (`ReleasePlan`), the one command's refusal
and steps (`OneCommandRelease`), staged-artifact records (`StagedArtifact`), app hooks (`ReleaseHook`),
`ExportOptions` templating, the manifest and checksums, credential resolution (`ASCCredentials`), the
app-id route (`ASCAppResolution`), platform parsing, the `status` table and the on-disk layout
(`ReleaseLayout`). It is covered by Swift Testing. The executable holds the argument-parsing commands
and the orchestration that launches `git`, `gh`, `tuist`, `xcodebuild`, `altool` and `ditto`; those
need signing credentials and a pushed tag, so they are exercised by real release runs, not mocked.

## Re-building a shipped tag

`git checkout <tag>` restores the exact `mise.toml` (armador's pin included) and
`Tuist/Package.resolved`; then `mise install`, `mise run generate`, and the
single steps from `mise run archive <platform> --build <build> --marketing <marketing>` to
`mise run testflight <platform>`. Rebuilt artifacts are functionally equivalent, not byte-identical:
check them by version and behaviour, not by checksum. `release-all` needs `HEAD` at the tag, which a
checkout of the tag gives.

## Not yet decided

- Releases run locally only; there is no CI release lane.
- Xcode Cloud's role, if any.
- The `developer-id` and notarization flow for macOS distribution outside the App Store: the export
  type exists, nothing more.
- Whether a release generates the workspace from source (`--cache-profile none`), as Tuist's
  module-cache guide advises for archives, instead of the plain `tuist generate --no-open` the tasks
  assume today.
