# Gotchas — hard-won, non-obvious facts about the tooling armador drives

This file collects traps in Xcode, `xcodebuild`, `simctl`, Tuist, SwiftPM, xcsift, mise, result bundles,
simulators and CI runners that the code alone does not show. Each entry names the trap (the symptom to
search for) and the rule; armador's sources cite entries by their heading, so a heading is renamed only
together with every citation of it.

Names such as `ExampleApp`, `<App>` and `<Module>` stand for the app armador runs in and its modules.

---

## Tuist and Xcode project mechanics

### A brand-new file isn't compiled until `tuist generate` re-runs
Source globs resolve at *generate* time, and neither `armador build` nor `armador test` regenerates. A new
file (a new `*Tests.swift`, say) is not in its target until `tuist generate --no-open` runs: the lane stays
green, `passed_tests` does not grow, and the new test is absent from `build/TestResults-<suite>.xcresult`.
**Rule:** after adding or removing a file, `mise run generate` before the build or lane, and check
that the passed count went up. Editing an existing file needs no regenerate.

### `tuist xcodebuild build` can build against a STALE generated project after a manifest / new-file change
`tuist xcodebuild build` builds whatever project `tuist generate` last wrote. After a `Tuist/**` manifest
edit — a build setting, an `[sdk=…]` override, a `destinations` change — the change is not in the project
yet, and the build passes without exercising it (both arms of an `#if` compile).
**Rule:** `mise run generate` first, then build.

### A config-level `SWIFT_ACTIVE_COMPILATION_CONDITIONS` OVERRIDES the base-level one (doesn't merge)
A configuration-level setting replaces the same key in `baseSettings`; the two never concatenate. When
Debug already sets `SWIFT_ACTIVE_COMPILATION_CONDITIONS = "$(inherited) MOCKING"`, a new `#if` flag added to
`baseSettings` is shadowed: it appears 0 times in the generated `project.pbxproj`, every `#if FLAG` arm
compiles as off, and the build stays green. **Rule:** add the flag to the configuration dictionaries,
regenerate, and confirm it with `grep -c FLAG <App>.xcodeproj/project.pbxproj`.

### Version stamping is a SILENT no-op unless the app Info.plist references the build settings
armador's `archive` passes `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` as build settings; they reach the
app only because its Info.plist references them (`CFBundleShortVersionString = $(MARKETING_VERSION)`,
`CFBundleVersion = $(CURRENT_PROJECT_VERSION)`). Without the references Tuist's
`InfoPlist.extendingDefault` writes literal `1.0` / `1`, the archive ships mis-versioned, and
`altool --validate-app` does not notice. **Verify** a version change in the archive's Info.plist
(`PlistBuddy -c 'Print :CFBundleVersion'`), not by a green archive
([ADR-0002](../decisions/0002-testflight-delivery-architecture.md)).

### An UNKNOWN build-setting name is a SILENT no-op — confirm the spelling against the xcspec, not the sheet
`xcodebuild` writes any `KEY = value` into the project and `-showBuildSettings` echoes it back, so a
misspelled setting does nothing, with no diagnostic and a green build. Xcode's recommended-settings sheet
invites the mistake: its row titles are display strings, not keys
(`ENABLE_MODULE_VERIFIER_SUPPORTED_LANGUAGES` does not exist; the key is
`MODULE_VERIFIER_SUPPORTED_LANGUAGES`), and the sheet keeps listing the item.
**Rule:** confirm a name in the build-system specs — grep the `.xcspec` files under Xcode's
`XCBSpecifications.ideplugin/Contents/Resources/` (the module-verifier keys are in `ClangVerifier.xcspec`;
the display strings beside it are binary plists, read with `plutil -p`). No hit means no such setting;
`-showBuildSettings` only proves a value landed.

**Same family: `modules-verifier` swallows an unknown flag and exits 0.** `OTHER_MODULE_VERIFIER_FLAGS` is
appended to `modules-verifier <framework> [options] -- [<clang args>]`; a `-F<path>` before the `--` prints
usage, exits 0, and the `VerifyModule` step passes having verified nothing. Clang arguments go after `--`.
Evidence of a real run is the variant's `VerifyModule/…/termination.log` reading `status=0`, not a green
build.

### An emptied user cache leaves `Tuist/.build/checkouts` pointing at nothing
Each entry in `Tuist/.build/checkouts/` is a symbolic link into the machine-wide package cache
(`~/.cache/swifterpm/sources/<package>/<version>-<sha>`), and the binary cache lives in
`~/.cache/tuist/Binaries`. When something empties those folders, every worktree on the machine breaks at
once: `tuist generate` fails with "Package.swift not found at path …/Tuist/.build/checkouts/<package>", a
test run against the old workspace with "There is no XCFramework found at …/Binaries/<hash>/…", and
`tuist install` fails on the same dangling links, so it cannot repair them. `armador generate` looks for
such links before it runs Tuist and stops, naming them and this fix; it deletes nothing. **Fix, per
worktree:** remove `Tuist/.build` (a human decision), then `mise run generate --install --warm --generate`
(`tuist install`, a cache warm with `only-external`, `tuist generate --no-open`); with the Tuist server
configured the cache comes back as remote hits. An app that does not use the binary cache needs only
`mise run generate`.

### `tuist xcodebuild test --help` runs a test
`tuist xcodebuild test` passes unrecognised arguments through to xcodebuild, `--help` included: it starts a
test run, which a logged-in Tuist uploads as a failed run. Ask `tuist xcodebuild --help` instead. The
pass-through is what `armador test --xcodebuild via-tuist` is built on
([ADR-0005](../decisions/0005-xcodebuild-route-direct-or-via-tuist.md)).

### A failed build can poison incremental state → later "successful" builds run STALE code
A build that fails mid-phase — typically a lint script phase aborting the target around the Swift
compile — can leave the incremental record inconsistent. After the error is fixed, later builds report
success but do not recompile the changed file: a dependency framework keeps a binary with an old mtime,
and every edit "does nothing" in the simulator. **Confirm:** `stat -f '%Sm'` on
`<DerivedData>/…/<Module>.framework/<Module>` predates the edit, or a changed string literal is missing
from `strings <binary>`, or no `Compiling <File>.swift` line appears. **Recover:** `touch` the edited
files and rebuild with `--xcodebuild direct`, or build clean — a recovery step, not a per-edit ritual.
Before concluding a change had no effect, check that it reached the running app.

### `tuist xcodebuild` builds the **project** when given no `-workspace` — a DIFFERENT DerivedData from a `-workspace` build
`tuist generate` writes both `<App>.xcodeproj` and `<App>.xcworkspace`, and Xcode keys DerivedData off the
container's path. A bare `tuist xcodebuild build`/`test` builds the `.xcodeproj` into one folder; a lookup
with `-showBuildSettings -workspace …` reads the other, and installs a stale `.app` that survives `touch`,
rebuilds and simulator reboots. **Rule:** locate products from the same container that was built — never
paper over it with a custom `-derivedDataPath`. armador does this structurally: every command that builds
passes `-workspace`, and one `BuildInvocation` feeds both the build and
`AppLocator.showBuildSettingsArguments(for:)`, so both `--xcodebuild` routes share one folder. Only a
hand-typed bare `tuist xcodebuild` still hits this. **Which container owns a folder:**
`/usr/libexec/PlistBuddy -c 'Print :WorkspacePath' ~/Library/Developer/Xcode/DerivedData/<App>-*/info.plist`.

### xcodebuild in a folder with both a `Package.swift` and an Xcode project builds the project
Given no `-workspace` or `-project`, xcodebuild started in a folder that holds both an Xcode project and
a `Package.swift` opens the project, not the package. A local package an app generated with Tuist
depends on gets a generated, git-ignored `.xcodeproj` beside its `Package.swift`, so
`xcodebuild docbuild -scheme <Module>` started in that folder builds Tuist's project, not the package:
the second app's modules with third-party dependencies failed with "Unable to resolve module
dependency", and the `<Package>-Package` scheme did not exist. The app's generated workspace listed no
scheme for the package's modules either (`xcodebuild -list`). **Rule:** build such a package with
`swift package --package-path <folder>`, which reads only the manifest. `docs --check` does so for a
nested package: `dump-symbol-graph`, then `docc convert` per module
([`docc-documentation.md`](../specs/docc-documentation.md) § A Swift package nested in an app).

### A test target that imports a dependency it doesn't declare compiles from source by ACCIDENT — and breaks under the binary cache
Built from source, every framework lands in one shared `Build/Products/<config>` folder, so a test bundle
can `import` anything a sibling happened to build there. Under the binary cache
(`--cache-profile all-possible`) nothing puts the module there, and the lane fails with `Unable to resolve
module dependency: '<Module>' (in target '<Target>Tests' …)`.

**Detector:** `tuist inspect dependencies --only implicit` — Tuist's module-cache guide recommends exactly
this, and it belongs in CI. Its sibling `--only redundant` can report many edges by construction (for
instance when several test bundles share one dependency list): read it, don't gate on it. **Fix:** declare
every import in the manifest.

**A STATIC external that two targets import must become `.framework`** in `Tuist/Package.swift`'s
`productTypes`: declared from a framework and its test bundle, a static one makes every `tuist generate`
warn *"… it is a static product so may introduce unwanted side effects"* and the runtime print *"Class … is
implemented in both …"*. A product-type change re-keys the binary, so run
`tuist cache --cache-profile only-external` before the next build.

### A default scheme can be a leaf — pass the scheme actually changed
A leaf scheme with no edits relinks instantly, so a task run against one "passes" without compiling app or
feature changes. `armador build` and `armador test` each have a default scheme
(`TestInvocation.defaultScheme(for:)`), and the two need not be the same. **Rule:** always pass the scheme
that was changed.

### A main-actor warning on an Objective-C SDK declaration survives `SWIFT_TREAT_WARNINGS_AS_ERRORS`
A nonisolated function that reads `UIDevice.current`, `XCUIElement.identifier` or `NSApplication.shared`
compiles with a yellow `main actor-isolated property '…' can not be referenced from a nonisolated context`
— no "error in the Swift 6 language mode" suffix — although the target's `swiftc` line carries both
`-warnings-as-errors` and `-swift-version 6`. Swift imports every Objective-C declaration as though it were
`@preconcurrency` (SE-0337), which downgrades the Swift 6 error to a warning, and `-warnings-as-errors`
does not promote a downgraded diagnostic; it has no diagnostic group, so `-Werror <group>` cannot either.
The same read of a Swift `@MainActor` type is an error. Shown with a one-file control: `xcrun swiftc
-typecheck -swift-version 6 -warnings-as-errors` against the iOS simulator SDK. **Rule:** a log reader is
the net — `armador build`'s `-W`, `armador test --build-for-testing`'s `-W -E` (every test target), and
the SwiftPM tasks' build steps. A test run that builds as it tests lets it through, so on CI every job
that runs tests builds first. Fix it by isolating the function to the main actor.

### An incremental build prints no warning for a file it did not recompile
xcodebuild and SwiftPM print a file's diagnostics only when they compile it. Once the file is built, a
second `--build-for-testing` (or `armador build`, or a SwiftPM build) over unchanged sources is green
whatever the first run said: 0 `SwiftCompile` lines, 0 warnings, exit 0. **Rule:** a warning gate is only
as good as the run that compiled the file; locally, a re-run without a source change proves nothing —
change the file or pass `--clean` (`armador build`, `armador test`), which cleans the scheme first. Every
CI build step passes it, so a re-run of a red CI build step fails again on the same warning.

### SwiftPM colours its diagnostics even into a pipe — xcsift then reads no warning
`swift build … 2>&1 | xcsift -W -E` stays green over a real warning: SwiftPM prints
`<file>:<line>:<col>: \e[1;33mwarning: …` with no TTY attached, and xcsift does not read a `warning:`
behind an escape code. Its diagnostics also go to **stderr**, which a bare `| xcsift` never sees.
**Rule:** `--no-color-diagnostics` and `2>&1` on every SwiftPM step whose output xcsift reads.

### `tuist generate` compiles the manifests with every warning suppressed — and xcsift refuses empty input
Tuist builds `Tuist/ProjectDescriptionHelpers` and compiles `Project.swift` printing no warning (the
`tuist` binary carries a `suppress-warnings` flag string; the behaviour is what was observed), so an
unused `let` in a helper passes `tuist generate`, `tuist dump` and every lane, exit 0; only `tuist edit`
shows it, in Xcode. **Rule:** `armador manifest-check` type-checks the manifests itself. Running it by
hand: a clean `swiftc -typecheck` prints nothing, and `xcsift` on empty stdin exits 64 ("No input
provided"), so the check reads output through xcsift only when the compiler printed some.

### An asset-catalog (actool) warning does not fail a build whose output is xcbeautify-formatted — the formatter drops its line before xcsift's `-W`
Non-compiler warnings are enforced only by xcsift's `-W` over the build log. `tuist xcodebuild` without
`--verbose` pipes xcodebuild through its formatter, which has no pattern for actool's
`…/Assets.xcassets:./<Name>.imageset/[universal]…: warning: The file "<Name>.png" … does not exist.` — the
line never reaches xcsift and the build stays green. armador's `via-tuist` route therefore passes
`--verbose` (`BuildInvocation.tuistOptions`) and both routes read raw output, so `armador build` fails on
it. **Rule:** any `tuist xcodebuild` whose warnings must gate runs with `--verbose`; never feed xcsift
formatted output ([ADR-0005](../decisions/0005-xcodebuild-route-direct-or-via-tuist.md)).

### A watch build prints "Could not get trait set for device" — an asset-catalog (actool) warning the app is not known to cause
Reported by the second app's session and read in that run's raw log; no build of armador's own shows it.

**The trap:** a watch build for testing that xcodebuild passed held one warning, under
`/* com.apple.actool.notices */`:
`…/Assets.xcassets: warning: Could not get trait set for device <model> with version <version>`. Apple's
asset catalog tool prints it while it compiles the phone app's catalog with the watch as the thinning
device. xcsift's `-W -E` counts it as an error and exits 1 under `** TEST BUILD SUCCEEDED **`.

**What armador does:** a build for testing and `armador build`, `run` and `shot` let that exact line
through and print it as let through; any other actool warning still fails them
([`../specs/build-and-commands.md`](../specs/build-and-commands.md) § *Build once, test elsewhere*). A run
that tests counts it as a warning and passes.

**The same line with no path:** an app with tvOS and visionOS reported it from its tvOS and its
visionOS build for testing, as `warning: Could not get trait set for device <model> with version <version>`
with nothing before it, for a TV and for a headset model. armador's session read the lines as that app's
session copied them from its raw logs, not the logs themselves: the line stands alone between
`/* com.apple.actool.notices */` and `/* com.apple.actool.compilation-results */`, with no whitespace
around it. The step is `CompileAssetCatalogVariant thinned`, in which the tool compiles two catalogs of the
app for the phone simulator in one call, with the TV or the headset as
`--filter-for-thinning-device-configuration`. The line is absent when the catalog is already compiled, so
not every build shows it, and it is in the logs of runs that test too, which pass. armador lets that form
through too. Not known: whether the two catalogs are why the path is missing, and whether `armador build`
on those platforms shows the line.

**Not proven:** that an app cannot remove the line. It rests on the device being an argument xcodebuild gives
the tool, and on the line being in every watch log of that checkout and in no other. A change in an app's
catalog, project or settings that makes the line go away, with the same watch and the same Xcode, would
refute it; the exemption then has no reason to stay.

### External-SPM-dep modules need a cache rebuild before they build macOS/visionOS
A module depending on an external package that the local binary cache holds only iOS slices of fails its
first macOS or visionOS build with *"unable to resolve module dependency"*. **Recipe:** `tuist generate` →
`tuist cache --cache-profile only-external` (rebuilds the externals as multi-platform XCFrameworks) →
`tuist generate` → build for macOS or visionOS. The remote cache serves those binaries only to a `tuist`
that sees the handle (§ *A running shell keeps the `.env.local` values mise's hook last exported*).

**The cache step only helps if the package declares the platform.** Tuist builds one slice per platform in
the dependency's `Package.swift` `platforms:`; an omitted platform gets none, and no warm can conjure it.
Upstream `swift-snapshot-testing` omits `.visionOS`, for example, so a visionOS build of it needs a fork:
the one [the conventions](app-conventions.md) recommend declares it.
Check `platforms:` first when an external will not resolve for one platform.

### Tuist's generated schemes group tests by NAME, not by dependency
With no scheme declared, Tuist 4.217 writes one `.xcscheme` per target under
`<Project>.xcodeproj/xcshareddata/xcschemes/`, but the app target's own scheme has no testables. The test
targets `<X>Tests` and `<X>UITests` land in a scheme named `<X>` that exists although no target has that
name, a UI-test target may get a scheme of its own, and `<Workspace>-Workspace.xcscheme` in the
workspace holds everything. "The scheme of target X tests the test targets that depend on X" is wrong.
**Rule:** read what a scheme builds and tests from its `.xcscheme` file (`armador generate` does), never
infer it from the manifests' dependencies.

### Xcode lists a scheme with its container's name in parentheses in some workspaces only
`xcodebuild -scheme '<app>-Workspace (<app> Workspace)'` works in one app and fails in another, which has
the scheme as plain `<app>-Workspace`. Read in the apps' scheme files: where the suffixed name works, the
project and the workspace each hold an `<app>-Workspace.xcscheme`; where it fails, the workspace alone
holds one. **Not proven by a run:** that a second scheme of the same name in the workspace's containers is
what makes Xcode add the suffix. **Rule:** never write the suffix as a constant; `armador docs` adds it
only when the gathered facts hold a project scheme of the same name.

### `tuist dump` needs no installed dependencies; `tuist generate` does
`tuist dump project`, `workspace` and `config` evaluate the manifests alone: on a checkout whose
`Tuist/Package.swift` dependencies were never installed they answer in about half a second and change
nothing in the checkout. `tuist generate`, and `tuist graph`, resolve the dependency graph and fail on
the same checkout until `tuist install` has run. **Rule:** what must work on a fresh checkout reads the
dump; a generation runs `tuist install` first when `Tuist/Package.swift` exists, as `armador generate`
does.

### A package manifest with two shapes chosen by an environment variable poisons Tuist's cached graph
A `Tuist/Package.swift` that declares different products or dependencies depending on an environment
variable is two manifests behind one file. Tuist caches the graph it resolved, so a run after the
variable changed can be served the graph of the other shape, and a generation that needs the variable
breaks under any tool that does not set it. **Rule:** one shape. Tuist maps only the products the app's
targets use, so declaring every product once costs nothing; a step that must run before generating
belongs in the app's own `generate` task, which then calls `armador generate`.

### Tuist 4.213 formats `tuist xcodebuild` output despite `--verbose`
With Tuist 4.213.0, `tuist xcodebuild build --verbose` still prints formatted output instead of
`xcodebuild`'s raw lines, and armador's filter reports a successful build as *incomplete*. Tuist 4.217.0
prints raw output; the versions between are untested. **Rule:** pin Tuist 4.217.0 or later in the app's
`mise.toml`; `armador machine` fails its check and `armador generate` stops on a lower one.

### A package that imports Testing warns at link time when it is built from source
Tuist raises a package's `platforms:` minimum only to its own floor (iOS 15, macOS 12), while Xcode's
`Testing.framework` is built for iOS 17 / macOS 14. Built from source on a cache miss, `SnapshotTesting`
(which imports `Testing`) links with `ld: warning: building for iOS-simulator-15.0 … but linking with dylib
'@rpath/Testing.framework…' which was built for newer version 17.0` — a zero-warnings break a cache hit
hides. **Fix:** `PackageSettings(targetSettings:)` in `Tuist/Package.swift` raises it to the project's
baseline — and a package that imports the raised one must follow it (or it fails *"module
'SnapshotTesting' has a minimum deployment target of iOS 26.0"*). Only a build from source shows it; run
one after raising a package.

### A STATIC cached external makes `dsymutil` warn about missing `.pcm` files in a build-for-testing run
`tuist cache` builds each external in a temporary `CacheWarm-<uuid>/derived-data` and deletes it, so a
static framework from a warm carries `-gmodules` debug info pointing at `.pcm` files that no longer exist.
A build-for-testing run (`dwarf-with-dsym`) then makes `dsymutil` warn for a bundle that pulled the static
objects in: *"…/CacheWarm-…/SDKExplicitPrecompiledModules/Foundation-<hash>.pcm: No such file or
directory"* and *"Linking a static library that was built with -gmodules, but the module cache was not
found"* — a zero-warnings break. **Rule:** a test-only external a bundle imports is `.framework` in
`Tuist/Package.swift`: linked rather than copied, its objects never reach the bundle's dSYM.

### A `tuist cache` warm leaves the workspace WITHOUT the test scheme — `tuist generate --no-open` before any lane
`tuist cache` rewrites the workspace for its own build (Tuist's module-cache guide: *"any CI steps that
need the workspace should run `tuist generate` first"*), and the rewritten one has no test scheme. Right
after a warm a lane fails in a second with *"The workspace named "<App>" does not contain a scheme named
"<App>-Tests"."* — nothing in the manifest is wrong. **Rule:** `mise run generate` (which runs
`tuist generate --no-open`) after every warm, before any lane. `armador generate --warm` on its own ends
with a line saying so and naming the generate to run, with the warm's profile; `--warm --generate` does
both in one run.

### Under `--cache-profile all-possible` a module's own scheme has no module in it — DocC fails with "Supported platforms … is empty"
`tuist generate --cache-profile all-possible` swaps every framework of the project for its cached
XCFramework, and a module's scheme keeps only its source targets (the tests, not the module — the
`.xcscheme` is still written, so listing scheme files proves nothing). Anything that builds a module
through its own scheme, such as a DocC check of that module, fails before compiling with
*"IDERunDestination: Supported platforms for the buildables in the current scheme is empty."* **Fix:** a
from-source generate before the step (`--no-open`, or `--cache-profile only-external`). The app scheme
and the test scheme are unaffected.

### A module binary uploaded from a developer Mac is a miss on the CI runner — a machine-specific setting in the hash
Tuist hashes build settings as written (it filters warning and compilation-cache keys, never signing) and
folds the project's settings into every target's hash. A machine- or account-specific value on a cacheable
target or at project level — the signing team, for one — gives the developer Mac and the team-less runner
different hashes for every module, so a binary one uploads never serves the other. **Rule:** the team goes
only on products that sign at build time, none of them cacheable; never put a machine-specific setting on
a framework or in the project settings. **Diagnose** a cross-machine miss by comparing
`tuist hash cache --configuration Debug --verbose` for one module on both machines.

### Tuist's selective testing is platform-blind — a pass on iOS marks macOS and visionOS covered
`tuist test`'s selective testing skips a test target whose `{name, hash}` a previous green run stored. For
a unit-test target the hash holds the manifest's **declared** destinations (the same set on every
platform) and, since Tuist 4.211.0, the toolchain — never the platform the run targets: the simulator
device and runtime enter the hash only for `.uiTests` (`TargetContentHasher`, since 4.48.0), and
`--platform` never reaches the hasher. Test runs do record their destinations on the server, but the skip
lookup ignores them. So a green iOS run would make the same unchanged target skip on macOS and visionOS.
Read from the Tuist 4.212.0 source, not run. The maintainers say the same: asked whether the test
destination is hashed, "No, it is not – but I'd say it should", and the model assumes "you are always
using the same destination", which "falls apart in a multi-platform testing scenario" (community.tuist.dev,
topic 136, *Stop using focus when testing*). It does not bite armador: it tests through
`tuist xcodebuild test` (the via-tuist route) or plain `xcodebuild`, and `tuist xcodebuild` has had no
selective testing since 4.126.0. Recheck if upstream adds the run platform to unit-test hashes. The
binary cache skips compiling, never testing, so it is safe to use meanwhile.

### `tuist generate <Target> …` prunes the rest — a lane run in that workspace runs only the focused tests
Tuist's focus mode keeps the named targets as source, their dependencies as binaries, and prunes
everything else — test-plan entries included — so a lane there stays green over a fraction of the plan,
and a bare `tuist generate <Module>` has no app or test scheme at all. Focus mode is for editing; **a lane
runs in a normally generated workspace** (`mise run generate`).

### A lint rule that only Xcode reports means the build phase ran a SwiftLint other than the mise pin
A bare `swiftlint` in a build phase resolves against Xcode's PATH (typically Homebrew's), while every other
gate runs the `mise.toml` pin; a newer binary's default-on rules then fire only in Xcode — a rule id absent
from `.swiftlint.yml`, from `swiftlint rules` on the pinned binary and from the repository. **Rule:** script
phases call `mise exec -- swiftlint`. After a version bump, check the number of enabled rules the pinned
binary reports.

### An `only_rules` list drops the parent config's rules, the opt-in ones included, and SwiftLint says nothing
With `parent_config`, a child's `opt_in_rules` and `custom_rules` join the parent's, but its `only_rules`
replaces the whole set: only the rules it names run, SwiftLint's defaults left out too, and the lint passes
on nearly everything. `swiftlint rules --config <file> --enabled` shows it, counting the custom rules as
one. **Rule:** an app's lint file has no `only_rules` list; `armador swiftlint-config-check` fails on one.

### A missing test scheme after a generate means its plans resolved to nothing, not that the scheme needs a build action
A test scheme with a `TestAction.testPlans([...])` test action and no build action is kept by Tuist as
long as one plan survives (`TreeShakePrunedTargetsGraphMapper`: `hasBuildTargets || hasTestTargets ||
hasTestPlans || …`). It vanishes — silently, with `tuist generate` green — when every plan resolves to
nothing, which a wrong `containerPath` does (next entry). **Rule:** run
`xcodebuild -showTestPlans -scheme <App>-Tests` and check the plans resolve before suspecting the scheme.
Never add a build action to anchor it: the scheme would survive with every plan inside it gone.

### A test plan's `containerPath` is resolved from TWO different directories — which is why the plans sit beside the manifest
Every entry in an `.xctestplan` carries `"containerPath": "container:<App>.xcodeproj"`, read two ways:
- **Tuist resolves it against the manifest directory** (the Tuist folder), drops every plan entry whose
  container misses, drops a plan with no entry left, and then writes no `<TestPlans>` at all — so
  `-testPlan <Name>` fails "unknown test plan" for a plan on disk and in the manifest, with no warning.
- **Xcode's test-plan editor resolves it against the plan file's own folder**, and lists every target as
  "(missing)" in red when no `<App>.xcodeproj` sits beside the plan, while `xcodebuild` runs it fine.

The two agree only where the manifest and the plan share a folder, so **each plan sits beside the
manifest that declares its scheme** (`Workspace.swift` or a `Project.swift`) — Tuist's own examples do
the same. armador's `test-matrix` and `check-test-plans` read each plan where the generated scheme points,
and `check-test-plans` checks that every entry's container, read from the plan's folder, is a gathered
project holding that target. A unit test that asserts the spelling and that every entry names an existing
target catches a rename.

### `xcodebuild` has NO tag flag — a Swift Testing tag filter is reachable only through a test plan
`xcodebuild` selects tests only with `-testPlan`, `-only-testing`, `-skip-testing` and
`-only-test-configuration`; `-only-testing:` matches identifiers, never tags. A tag filter is reachable
only through a plan whose entries carry `selectedTags` / `skippedTags`, the symbol spelled with its
leading dot (`".integrationContract"`). A target with no matching test in such a plan costs only its
build. Tuist cannot generate a tagged plan (no tag field in `ProjectDescription`), so tagged plans are
checked-in files ([ADR-0006](../decisions/0006-test-tuning-in-options-and-plans.md)).

### A SANDBOXED host app can't RECORD snapshots — its hosted test bundle can't write into the repo
**The trap:** recording a hosted macOS snapshot suite (one that runs inside the app) fails with *"You
don't have permission to save the file"*, the failure image lands in `~/Library/Containers/<id>/Data/tmp/`,
and verify runs keep passing — so it surfaces only at the next re-record, looking like nondeterminism. A
sandboxed host (the Mac App Store requires the sandbox) cannot write into the repository.

**The rule:** set `CODE_SIGN_ENTITLEMENTS[sdk=macosx*]` for the **Release** configuration only: archives
build Release, test runs build Debug unsandboxed. If a hosted macOS suite fails with only glyph-edge diffs
after a re-record, check that its references actually rewrote.

### Overriding `PRODUCT_NAME` on a host app breaks its *implicitly-hosted* test bundles (`TEST_HOST` + `@testable import`)
**The trap:** when the app target ships under another name (`PRODUCT_NAME` set to the commercial name),
`PRODUCT_NAME` also renames the executable and, by default, the Swift module. The bundles Tuist implicitly
hosts in the app then fail with "Could not find test host" (Tuist's inferred `TEST_HOST` uses the target
name for the executable: `ExampleApp.app/…/<Target>`) and *"Unable to resolve module dependency:
'<Target>'"*. Building and launching the app catches neither — only running the hosted suites does.

**The fix lives in the manifest:** pin `PRODUCT_MODULE_NAME` to the target name and set the hosted
bundles' `TEST_HOST` explicitly, so they resolve `ExampleApp.app/…/ExampleApp`. Do not also add the host
app as a dependency — Tuist warns of a duplicate target dependency.

### A `.when([.ios])` host-app dependency does NOT scope the `TEST_HOST` Tuist infers — blank it per non-iOS SDK
**The trap:** a multiplatform test bundle hosted on iOS only (host edge
`.target(name:condition: .when([.ios]))`) fails to link on macOS and visionOS:
`ld: library '…/<Host>.app/Contents/MacOS/…' not found` plus *"Unable to find a target which creates the
host product for value of $(TEST_HOST)"*. The condition scopes only the build dependency; Tuist still
writes an unconditional `TEST_HOST` / `BUNDLE_LOADER` into every configuration. `tuist generate` and the
iOS lane do not see it.

**The fix is subtraction:** write the base `TEST_HOST`/`BUNDLE_LOADER` explicitly and blank them per
non-iOS SDK — `macosx*`, `xros*` **and** `xrsimulator*` (an empty `TEST_HOST` is *Host Application:
None*). Verify in the generated pbxproj, not the manifest. `TEST_TARGET_NAME` may stay unconditional.

### Native macOS builds need a REAL signing identity under `automatic` — simulator SDKs ad-hoc sign on their own
Automatic signing with a team costs nothing on the simulator SDKs, which Xcode signs ad hoc, but a native
macOS build looks for a "Mac Development" certificate — which only a developer Mac holds. A CI macOS leg
then fails *"No signing certificate 'Mac Development' found"*, and no local run can catch it, because
local runs see the host's keychain. **Fix:** Debug signs macOS ad hoc (`CODE_SIGN_STYLE[sdk=macosx*] =
Manual`, `CODE_SIGN_IDENTITY[sdk=macosx*] = "-"`; a Debug app without entitlements); Release keeps
automatic signing for archiving. Frameworks and libraries are not signed at build time at all (empty
identity, `CODE_SIGNING_ALLOWED = NO`, `CODE_SIGNING_REQUIRED = NO`); the embedding app signs them.

### A DocC symbol link resolves ONLY against the module's own PUBLIC symbol graph
**The trap:** a \`\`Foo\`\` link fails a warnings-as-errors DocC check when `Foo` is `internal`, belongs to
another module (\`\`OtherKit/Repository\`\` too), is another module's catalog (`<doc:OtherKit>` resolves
only in a merged archive), or is compiled out on the platform the check builds (anything behind
`#if os(visionOS)` is absent from the iOS-Simulator symbol graph). A Topics group entry for an internal
symbol fails as "Only links are allowed in task group list items".

**The rule:** write a plain code literal in all of those cases
([DocC documentation](../specs/docc-documentation.md)).

### `TestResults-*.xcresult` can be STALE — a failed run may not overwrite it
`armador test` deletes `build/TestResults-<suite>.xcresult` just before its test line, so a run that fails
**earlier** — resolving the toolchain or the simulator, booting the device — leaves the previous run's
bundle in place, and it reports that run's result, `"result": "Passed"` included. Symptom: the bundle's
test names do not match the suite just run.

**Rule:** take pass/fail from the run summary; open the bundle only to get the `failureText` / snapshot
diff for a failure the summary already reported. `xcrun xcresulttool get test-results tests` also lists
the test names, which is the cheapest way to confirm the bundle belongs to the run.

### A cold build of package dependencies prints libtool "has no symbols" warnings — and `armador build` fails on a warning
Reported by an app, not observed by armador: the second app's session saw it.

**The trap:** `armador build` fails on a warning. A cold build of package dependencies that carry
per-platform assembly or empty platform stubs made the archive tool, `libtool`, print "has no symbols"
warnings by the hundred, so the build failed on warnings from code the app does not own. Other apps
with such dependencies will meet the same; which dependencies do it was not recorded.

**The fix:** the second app silenced them with
`OTHER_LIBTOOLFLAGS = $(inherited) -no_warning_for_no_symbols` on its package targets.

### A macOS app without `LSApplicationCategoryType` warns "No App Category is set" — and `armador build` fails on a warning
Reported by an app, not observed by armador.

**The trap:** Xcode prints the warning for a macOS app whose Info.plist names no category, and the
commands that fail on a warning stop on it.

**The fix:** the app sets `LSApplicationCategoryType` in its manifest's Info.plist. A Mac App Store upload
requires the key anyway ([`../specs/testflight-delivery.md`](../specs/testflight-delivery.md) § macOS App
Store specifics).

## mise, SwiftPM and armador itself

### A running shell keeps the `.env.local` values mise's hook last exported — edit the file or move the Xcode pin mid-session and a bare `tuist` there runs stale (no handle; or the old Xcode's binaries)
`.env.local` (`TUIST_FULL_HANDLE`, `DEVELOPER_DIR`) is loaded by `mise.toml`'s `[env] _.file`.
`mise run` and `mise exec` read it on every call; a running shell — an agent tool's session shell
included — holds what mise's hook last exported. After an edit, a bare `tuist` there runs with the
old values, and a missing handle fails silently: the Tuist manifest receives `nil`, and the remote cache
is never consulted. **The tell:** `0 remote hits` on a machine that should have the handle — check
`printenv TUIST_FULL_HANDLE` in that shell before suspecting the server. **Rule:** after editing
`.env.local`, call `tuist` through `mise exec -- tuist …` or a `mise run` task, or re-run the hook
(`eval "$(mise hook-env -s zsh)"`). The same staleness hits a tool bump: a long-lived `PATH` can still find
the old binary, so verify a bump with `mise which tuist` / `mise exec -- tuist version`, never a bare name.

**A pin move is the same trap with a louder symptom.** `mise install` rewrites `DEVELOPER_DIR` in
`.env.local` for the new `XCODE_VERSION`, but a shell — or an agent session — started before the move
still exports the old one. A bare `tuist generate` there hashes and links the binary cache for the OLD
Xcode, and the next build, which reads the new pin, fails with *"Unable to resolve Swift module dependency
to a compatible module: '<Package>'"* … *"SDK does not match"*. It is not a cache-key collision, and a
`tuist cache` reporting local hits does not mean the two Xcodes share a key: the hash does carry the
toolchain (§ *Tuist's binary-cache hash includes the Xcode/Swift version*), and `tuist hash cache` gives
the same package different hashes under the two pins. `armador` called bare, outside `mise run` /
`mise exec`, reads the same stale environment and reports the old pin. **Rule:** after a pin move,
generate with `mise run generate` (or from a fresh shell), and run `armador` only
through mise.

### A Tuist handle with no login makes `tuist generate` FAIL — it does not fall back to a local-only generate
With `TUIST_FULL_HANDLE` set and the server login lapsed, `tuist generate` stops with *"Token for Tuist was
not found. Run 'tuist auth login' to authenticate yourself."* and generates nothing. **Fix:** the developer
runs `tuist auth login` (interactive — not an agent), or removes the handle line from `.env.local`. CI
authenticates with `TUIST_TOKEN` instead.

### A mise `github:` binary that dies silently with exit 137 is unsigned — macOS SIGKILLs an unsigned arm64 executable
**The trap:** `mise install` reports the tool installed, `mise which` finds it, and running it prints
nothing and exits 137. No "killed" line, no Gatekeeper dialog: the kernel refuses to start an arm64 Mach-O
with no code signature at all (`codesign -dv` says "code object is not signed at all"). A release asset
built without signing hits this; a Homebrew formula for the same tool can hide the problem by ad-hoc
signing in its install step. **The fix** is the same signature, as a `postinstall` on the pin:
`codesign --force --sign - --timestamp=none "$MISE_TOOL_INSTALL_PATH/<binary>"`. Observed with a
pre-release build of AXe; manzanero's release asset is signed and needs none
(`specs/build-and-commands.md` § *manzanero is a mise pin too*).

### `mise ls-remote` leaves out a release younger than `minimum_release_age`
**The trap:** right after a release, `mise ls-remote github:<owner>/<tool>` ends one version behind, also
after `mise cache clear`, while `mise install` with the new version pinned fetches it. The list is not
stale: mise hides a release younger than its `minimum_release_age` setting, and says so in one line on
standard error, `1 newer github:<owner>/<tool> release hidden by minimum_release_age`, which a pipe or a
filter that keeps standard output alone drops. Observed on the day of an armador release, whose version
the list left out with that line. Not checked: where the setting's value came from on that Mac, and
whether `mise outdated` and `mise upgrade` hide the release the same way.

### An env file loaded with `redact = true` takes the terminal away from every mise task
**The trap:** a task that has to ask something on the terminal gets no answer and no question. ssh inside
`git push` fails at once with `Permission denied (publickey)` in place of "Enter passphrase for key",
although the same push typed in the same terminal asks. With `_.file = [{ path = ".env", redact = true }]`
in `mise.toml`, mise reads the task's output itself to replace the values, and starts the task in a
session of its own with none of the terminal: standard input, output and error are not the terminal,
`/dev/tty` cannot be opened, and `ps` shows `??` for the task. A project without a redacted value keeps
the terminal, which is why the same task works in one repository and not in another. The sign in a log is
mise's `[redacted]` in a line the task printed. Measured with mise 2026.12.19 under a pseudo-terminal,
mise started by a shell: no redaction, the task has the terminal; redaction, it has none; redaction with
`mise run --raw`, or with `#MISE raw=true` or `#MISE interactive=true` in the task's header, it has the
terminal again and **nothing is redacted**, the value is printed as it is. Unlocking the key first
(`ssh-add`) needs no terminal in the task.

### A fail-at-end zsh task needs a renamed loop variable and a trailing `exit 0` — `status` is read-only
**The trap:** a zsh task that collects per-step exit codes exits 1 although every step passed — and
`zsh -n` accepts both causes:
- **`status` is a read-only alias for `$?` in zsh.** `for status in …` fails with
  `read-only variable: status`, which under `set -e` aborts after the summary has printed. Use another
  name.
- **A false `if` test is the script's last status.** A tail of
  `if [[ "$STATUS" -ne 0 ]]; then exit "$STATUS"; fi` exits 1 when all passed. End with `exit 0`.

Capture each step as `( … ) || STATUS_x=$?` so `set -e` does not abort on a red step.

### armador must compile on Linux — and a Mac cannot tell you it doesn't
armador's package compiles and its tests pass on Linux as well as macOS, so every file must compile on
Linux, macOS-only commands included. `mise run linux` cross-compiles the whole package from a Mac with the
Static Linux SDK and encodes the traps:
- **A Darwin-only API needs no Darwin import** — `sysctlbyname` arrives through `import Foundation`, so
  only a compile finds it. Guard with a positive `#if canImport(Darwin)` and give the other arm an honest
  fallback (`SystemInfo`).
- **`URLSession` lives in `FoundationNetworking` on Linux** — guard the import with
  `#if canImport(FoundationNetworking)`.
- **A manifest's `#if os(Linux)` tests the host evaluating it**, so it drops a dependency in a
  cross-compile ("no such module 'Crypto'"). Declare the package unconditionally and restrict the product
  with `.when(platforms: [.linux])` in `Package.swift`.
- **The cross-compile needs the swift.org toolchain matching the installed Xcode** — Xcode's own cannot
  use the Static Linux SDK, and a mismatched one can crash compiling manifests
  (`unknown argument: '-target-arch-variant'`). Move the task's toolchain version with every Xcode bump.
- **Bagbutik's zlib module map names `/usr/include/zlib.h`**, absent in a cross-compile sysroot; the task
  maps it onto the SDK's header with a clang VFS overlay. A native Linux build needs nothing.

### An ignored SIGPIPE is inherited by every child, unless the launcher resets it
**The trap:** a process that ignores SIGPIPE, so that a write to a closed pipe fails instead of ending it,
passes the ignored signal on through `exec`. A child that relies on the signal to stop (`yes`, or any
program that never checks its writes) then keeps running with nobody reading, and a shell script cannot
undo it: POSIX forbids a shell to reset a signal that was ignored when it started. Two more surprises come
with ignoring it: `FileHandle.write(_:)` answers the failed write with an Objective-C exception, which
ends the process all the same, where `write(contentsOf:)` throws; and swift-subprocess's own `.sequence`
and `.data` inputs throw, which loses the child's exit code and output.

**The rule:** armador ignores the signal in its own process only, at the start of `main()`, and starts every
child through `Shell`: swift-subprocess resets all signal dispositions in the child, on macOS and on Linux.
A launch by any other means must reset SIGPIPE itself. `ShellBrokenPipeTests` pins that a child is still
ended by the signal ([`../specs/build-and-commands.md`](../specs/build-and-commands.md) § *armador's `Shell`*).

### Output read through a pipe that prints at the end does not show when a command failed
A task piped into a reader that prints only at the end (`tail`, for one) shows every line at once, so a
wait that took minutes and one that failed immediately look the same. armador's status lines still tell
them apart, since each carries the UTC second it was printed; the final `Error: …` line does not: the
argument parser prints it, with no stamp, so the time between the last status line and the failure is
lost. **Rule:** run the task plain, as `.armador/wow.md` § Commands asks, and time the command when the
duration of a failure matters.

### App Store Connect refuses a Game Center text with a narrow no-break space, in the middle of a run
**The trap:** a localization's name with U+202F, the narrow no-break space French numbers are written with,
is refused with a 409, "'name' must not contain invalid whitespace characters". The text looks right in
every editor, and the refusal comes at that one write, after the ones before it were made.

**What was seen, by an app's session's report of the owner's first `game-center --apply`:** the run
stopped at write 159 of 484 on such a name; with the word fixed in the app, the next run went on from
there. A later run stopped once at a picture, on a request that timed out; that picture then showed as
`AWAITING_UPLOAD`, and the run after sent its bytes to the same picture and ended with App Store Connect
holding everything the file does. The same reports settle three things nobody knew: the key's role may
write; a new entry's first version is in `PREPARE_FOR_SUBMISSION` and takes localizations and pictures;
ten localizations may each be sent the same picture file. Which other spaces App Store Connect refuses
has not been seen.

**The rule:** the check of `armador game-center` refuses a text with U+202F before anything is asked, and
tells any other space that is not the plain one as a note. A run that stopped is run again: it writes only
what is missing, and the comparison says of a waiting picture that the next `--apply` sends its bytes.
A request that times out is sent again by the run itself, up to three times, unless it is a creation, which may
have happened: that stops the run, and the next one looks before it creates.

### A push over ssh fails at once with "Permission denied (publickey)" and no question — ssh had no terminal to ask on
**The trap:** with a key that has a passphrase and an empty ssh agent, ssh asks for the passphrase on the
process's controlling terminal. A run that has none gets no question and no hint: the push fails at once,
and its output reads as a key the server does not know. In a background process group the push is
suspended instead.

**What armador saw in its own probe**, with a throwaway key that has a passphrase, an empty agent and an
ssh server on the same Mac, real git started by armador's `Shell.run`:
- on a pseudo-terminal, directly and inside a mise task, ssh asked "Enter passphrase for key", so neither
  armador nor mise takes the terminal away;
- with no controlling terminal the output was exactly "Permission denied (publickey)." and "fatal: Could
  not read from remote repository."; only `ssh -v` said why: "read_passphrase: can't open /dev/tty: Device
  not configured".

**The rule:** unlock the key first (`ssh-add`), or push from a terminal. `armador release` cannot tell this
failure from a refused key by git's output, so when its push fails in a run with no controlling terminal
it adds that ssh could not ask (`OneCommandRelease.pushFailureLines`). To see ssh's own reason, push with
`GIT_SSH_COMMAND='ssh -v'`.

### A debug `swift test` in armador's shared `.build` invalidates the release binary
**The trap:** a release build of armador after a debug `swift test` in the same package pays a full
rebuild with no source change — it looks like a flaky build. SwiftPM shares one scratch tree between the
configurations, and the debug re-plan invalidates the release binary.

**The rule:** a build that must keep its products apart from the debug ones gets its own
`--scratch-path` inside `.build/` (so `.gitignore` covers it), as `mise run linux` does with
`.build/linux-static`. Apps are unaffected: they install armador as a pinned prebuilt release through
mise and build nothing of it.

---

## CI runners and services

### `[skip ci]` is read from the push's HEAD commit only — it skips every commit under it, code included
GitHub Actions decides the skip from the head commit's message alone: a push of code commits with a
`docs — … [skip ci]` commit on top builds nothing, and the code commits show no run at all — not a red
one, none. Only a manual `workflow_dispatch` (which ignores the marker and `paths-ignore`) builds them. The
token is a substring match over the whole message — body, backticks and a sentence saying it is *not*
being used all count, on GitHub and Codemagic alike. **Rules:** use the marker only when every commit
pushed with it is non-code; never write the literal bracketed token anywhere else in a message — say "the
skip-ci marker". The same holds for `[ci skip]`, `[no ci]`, `[skip actions]` and `[actions skip]`.

### A step killed by a limit or a cancel leaves its test session running
**Symptom:** the step is red (GitHub shows it timed out or cancelled), but xcodebuild runs the rest of the
plan, the macOS app and the UI-test runner keep driving the runner's desktop, and the next job on a
self-hosted runner starts underneath them and collides — a fresh simulator booted under those leftovers
can time out XCTest's first launch. **Cause:** on a timeout or cancel the runner (actions/runner
`ProcessInvoker`) signals only the step's top shell — SIGINT, then SIGTERM, then a kill of that one
process — never its process group, so `mise` → task script → `armador test` → `tuist xcodebuild` →
`xcodebuild` receive nothing; the app and the runner are launched by the system's test service, not as
xcodebuild's children, so they would outlive it anyway. Teaching armador to forward signals cannot help:
none reaches it. **Rule:** CI kills nothing — no `timeout-minutes`, `cancel-in-progress: false`, no
cleanup step. After cancelling a run by hand, run `armador test-cleanup` on the runner (`--dry-run` first
lists what it would end); it touches only that checkout.

### Two branches pinned to different Xcodes on one runner break each other's next build — "SDK does not match"
**Symptom:** a PR lane that passed before fails within two minutes, at compile time, on every module:
*"Unable to resolve Swift module dependency to a compatible module: '<Module>'"* with the note *"Found
incompatible module '…/DerivedData/<App>-…/Build/Products/Debug/<Module>.framework/…': SDK does not
match"*. The lane's own `mise run machine` reports the right pin. **Cause:** a self-hosted runner keeps
one DerivedData folder per checkout path, and every branch builds in the same `_work` checkout. A branch
pinned to another Xcode ran in between and rebuilt that folder's frameworks against its SDK; the next
build on the older pin finds modules it refuses to load. **Rule:** while one branch moves the pin, the
others are red on the runner until they take that pin. Merge the pin bump into a branch once it lands,
rather than re-running its lanes. The same error on a developer Mac after a pin move is a stale shell
instead: § *A running shell keeps the `.env.local` values mise's hook last exported*.

### A GitHub job that "fails" in seconds with ZERO steps is the account's Actions quota, not the lane
Signature: `failure` in about 5 s, no steps, an empty runner name, and one annotation: *"The job was not
started because recent account payments have failed or your spending limit needs to be increased."*
Nothing ran, so there is nothing to triage. It clears at the monthly reset or with a spending-limit change.
Read a job's annotations with `gh api`.

### A job cancelled after about 15 minutes with no runner is GitHub's shortage, not the code
Signature: a job on a preview macOS image (`xcode-27`) stays queued, then ends `cancelled` with no steps
and the annotation *"The job was not acquired by Runner of type hosted even after multiple attempts"*.
The run as a whole can be marked failed, so it reads as a red build until the job is opened. No runner
of that image took the job; nothing of the code ran. **Rule:** before triaging a failed run, check that
a step ran; when none did and the annotation is this one, rerun it (`gh run rerun <run>`), later if the
image is still short of runners. A release workflow cancelled this way after `mise run release` built
the release on the Mac needs no rerun ([releasing](releasing.md) § The flow). It has been seen both for
two jobs created in the same second and for a job alone; armador's own macOS jobs take turns
([releasing](releasing.md) § The group the macOS jobs share).

### `codesign` fails once with "timestamps differ by N seconds"
Signature: signing with `--timestamp` stops with *"timestamps differ by 223 seconds - check your system
clock"*, and the same command passes on the next try. Seen at two releases of armador, this wording in the
owner's console, where the task's own retry passed; why the times differed there is not known.
One known way to it is a keychain password dialog answered minutes late. **Rule:** sign again before
touching the clock; `mise run release:notarize` does so by itself, three tries in all. If every try
fails, then check the Mac's clock.

### `cmagic build logs` can SILENTLY TRUNCATE a failing step — triage from the artefact's own raw log
The served step log can stop mid-step with no truncation marker — no `Test case '` lines, no
`** TEST FAILED **` — and read as a complete log of a step that never reached the tests; it is not a
fixed size cap. **Rule:** classify a red Codemagic step from the artefact's own
`build/xcodebuild-<suite>.log`, never from `cmagic build logs` alone. On a step killed mid-test the
`.xcresult` is unreadable too, so the raw log and the `.ips` files are the only evidence.

### Hundreds of `error:` strings in a GREEN macOS test log are an absent Shortcuts daemon — don't chase them
A passing macOS test run logs hundreds of `Unable to get synchronousRemoteObjectProxy … "connection to
service named com.apple.linkd.autoShortcut"` and `Unable to re-register with Process Instance Registry`
lines, and every build warns `appintentsmetadataprocessor: Metadata extraction skipped. No
AppIntents.framework dependency found`. Inferred harmless: a headless session has no Shortcuts daemon,
and an app without App Intents has nothing to extract. Read the verdict from `failed_tests` and
`** TEST SUCCEEDED **`, never from an `error:` count.

### Codemagic's dependency cache is WRITE-ONCE per 14-day life — it is NEVER updated mid-life
Codemagic seeds a workflow's cache from its first successful build and then never updates it (*"Skip
caching dependencies as cache already exists"*) until the 14-day expiry or a manual clear
(`cmagic caches delete`). It has no key, so once anything rolls Tuist's binary hashes (next entry) the
warm rebuilds every external, every build, silently — the warm logs `Using cache binaries for the
following targets:` followed by nothing. Caches are per workflow, so a "warm" workflow cannot feed the
others; the cross-machine answer is the Tuist remote cache.

### Tuist's binary-cache hash includes the Xcode/Swift version — so the GitHub `actions/cache` key must too
An external's hash covers its sources, its settings and the toolchain, and is otherwise reproducible
across machines, so an Xcode bump alone rolls every external without touching `Package.swift`. **Rule:** a
cache that may hold Tuist output is keyed on `mise.toml` (the Xcode and Tuist pins) and
`Package.resolved` as well as `Package.swift`. Codemagic has no key to rotate (previous entry).

### `actions/cache` silently DROPS a `~/`-relative path — the Tuist Binaries half never round-tripped
The symptom is a healthy exact-key hit followed by `0 remote hits, 0 local hits, N misses`. The action
stores an out-of-workspace path relative to the workspace (`gtar -P -C <workspace>`), so a `~/…` entry
does not come back, and `${{ env.HOME }}` is empty (the `env` context holds only workflow-set variables).
Cache only workspace paths (`Tuist/.build`): a self-hosted runner keeps its own `~/.cache/tuist`, and a
fresh VM gets binaries from the Tuist remote cache. Codemagic's `$HOME/…` in `cache_paths` is a real shell
expansion and works. An empty store logs `0 local hits`; a stale-hash store logs misses with a populated
`Binaries/` — read the warm's summary line.

**`actions/cache` traps:** keys are write-once (*"Cache hit occurred on the primary key …, not saving"*),
so a poisoned entry needs a new salt in the key or `gh cache delete`; jobs sharing a key race, so one job
owns the save; the combined action skips its post-save when the job fails, so use
`actions/cache/restore` + `actions/cache/save` with `if: always()`.

### Codemagic's `mise install` needs an authenticated `GITHUB_TOKEN` or it intermittently 403s on GitHub's anonymous rate limit
`mise install` resolves its tools through the GitHub API, and unauthenticated calls are capped per IP. On
Codemagic's shared VM pool that budget is often spent, so the tool-install step intermittently fails with
HTTP 403 — the same commit passes on another VM. **Fix:** every workflow references a secure environment
group holding a no-scope `GITHUB_TOKEN` (`environment.groups` in `codemagic.yaml`), which mise reads
automatically. An **invalid** token fails differently: a deterministic 401 Bad credentials, typically in
the window of a token rotation. A warm mise cache hides token problems (`mise install` becomes a no-op),
so a 401 on a lane's first, cold run is the stored credential, not the lane.

### GitHub Actions ARTIFACT storage bills GB-HOURS — deleting frees space but not the month's accrual
Artifact storage is billed as GB-months accrued hourly: deleting artifacts stops future accrual, but what
the cycle has accrued stays until the monthly reset — and with no payment method, uploads are blocked
while over quota (hence `continue-on-error: true` on an upload step). `actions/cache` is a separate pool
and never counts. Download an artifact before deleting it; a 410 means no copy exists. Levers:
`failure()`-only `.xcresult` uploads and a short `retention-days`.

### Codemagic `pull_request` triggers are dead until the WEBHOOK delivers pull_request events
`triggering.events: [pull_request]` only routes events that arrive, and a webhook set up push-only never
sends them: PR workflows silently never fire. **Fix** (UI-side): enable pull-request events on the
repository's codemagic.io webhook and check its Recent Deliveries. Editing `codemagic.yaml` never fixes
it — PR builds read the yaml from the source branch.

### `actions/upload-artifact` keeps the folders after the path's first wildcard — the consumer finds `<x>/file`, not `file`
An upload of `path: a/*/file` stores the hierarchy from the first wildcard on, so the artifact holds
`<x>/file` for each match, and `actions/download-artifact` recreates that folder under its own `path`. A
consumer that expects the file at the top of the download finds nothing. armador's release workflow
uploads `tmp/dist/*/armador-*-unknown-linux-musl.tar.gz`, so the artifact carries the `<version>/` folder:
`linux-run` reads `dist/<version>/…`, and the macOS job extracts into `tmp/dist` to land the archives in
`tmp/dist/<version>/`. **Rule:** every consumer of an artifact whose path holds a wildcard expects the
folder that wildcard matched.

### The official Swift container image has neither curl nor wget — `jdx/mise-action` cannot fetch mise
A job that runs in the `swift:<version>-<distribution>` image fails in the `jdx/mise-action` step: the
action downloads mise with curl or wget, and the image carries neither. **Rule:** install one before the
action (armador's Linux CI job runs `apt-get install -y --no-install-recommends curl zstd`; zstd lets
`actions/cache` use its usual compression).

### A tool pinned through mise's `github:` backend installs only where its release publishes an asset for the platform
mise's `github:` backend installs a tool from the release assets of the pinned version, so on a platform
with no matching asset `mise install` fails, and so does every task that needs the tool. The xcsift pinned
in armador's `mise.toml` publishes no aarch64 Linux asset, so armador's Linux CI job runs on x86_64 only;
the release workflow's `linux-run` still runs the aarch64 binary, which needs no mise tool. **Rule:**
before adding a CI platform, check that every `github:` pin publishes an asset for it.

---

## Simulators and devices

### Xcode 27 has no Simulator.app — the simulator GUI is Device Hub, and armador opens NEITHER
With only Xcode 27 installed, `open -a Simulator` fails *"Unable to find application named 'Simulator'"*.
No test needs a GUI — every `xcodebuild` / `simctl` command boots its device itself — and armador opens
none: `sim-prep`, `run` and `shot` are `simctl` only and print `✓ sim booted (headless): <device> —
<runtime> (<udid>)`. **Rules:** no step opens the simulator GUI; never resolve it by name (`open -a`
searches every installed Xcode and can open the one not in charge — the pin decides). For a person who
wants to watch, the app moved:

| Xcode | Path | Bundle id | Process |
|---|---|---|---|
| ≤ 26 | `<Xcode>.app/Contents/Developer/Applications/Simulator.app` | `com.apple.iphonesimulator` | `Simulator` |
| 27 | `<Xcode>.app/Contents/Applications/DeviceHub.app` | `com.apple.dt.Devices` | `DeviceHub` |

Device Hub also opens from *Xcode ▸ Open Developer Tool ▸ Device Hub* or `devices://`. Its bundle
executable is `DevicesTrampoline`, but the process that stays up is `DeviceHub`, and `killall DeviceHub`
does not quit it. A hand-run `ps` diagnosis covers both process names, since a branch may still pin an
older Xcode.

### Every sim task pins the runtime via `SIM_OS_VERSION` — never `OS=latest`
**The trap:** installing a newer simulator runtime makes snapshots fail deterministically locally while
CI stays green — `OS=latest` resolves to the newest installed runtime, and references are bound to one.

**The rule:** the runtime is a pin in `mise.toml` `[env]`, beside `XCODE_VERSION`: `SIM_OS_VERSION` for iOS
and visionOS, `SIM_OS_VERSION_WATCHOS` and `SIM_OS_VERSION_TVOS` for the other two, with no fallback.
armador resolves the device on that runtime (`SimulatorList` reads only its `-- <platform> <version> --`
section) and composes a UDID destination (`platform=iOS Simulator,id=<udid>`, no `name=`/`OS=`). Bump the
pin, and re-record, only when the canonical runtime moves; a one-off elsewhere is
`SIM_OS_VERSION=<version> mise run …` ([testing strategy](../specs/testing-strategy.md)).

### Every checkout gets its OWN simulator, named `<model> (<worktree dir>)` — and the `simctl` mechanics behind it
**The trap:** parallel sessions sharing one simulator per model break each other with no code cause — an
erase mid-suite, crossed installs, clones inheriting another session's state. So
`SIM_DEVICE_IOS`/`SIM_DEVICE_VISIONOS` default to `<model> (<checkout dir>)` (`WORKTREE_TAG` in
`mise.toml` `[env]`), and armador creates the device when missing (`SimulatorEnsure`, inside
`build`/`test`/`sim-erase`/boot). References are bound to the device **type** + runtime, not the name.

**The `simctl` and mise mechanics that are easy to get wrong:**
- **A device-type display name is not its identifier** — read it off `simctl list devicetypes`, from the
  **last** parenthesised group (names contain parentheses too).
- **`Apple Vision Pro` is two models** (`…Apple-Vision-Pro-4K` vs `Apple Vision Pro (at 2732x2048)` →
  `…Apple-Vision-Pro`), so the lookup is exact — a `contains` match changes every visionOS render.
- **visionOS runtime identifiers are `xrOS-*`** — read them off `simctl list runtimes available`, never
  compose them.
- **mise's Tera cannot parenthesise a filter inside a filter argument** — hence a separate
  `WORKTREE_DIR = "{{ config_root | basename }}"` line (`[env]` entries resolve in order).
- **`X = "{{ env.X | default(…) }}"` is a one-off override** (`SIM_OS_VERSION=<v> mise run …`); the
  exception is `WORKTREE_TAG`, whose template reads `SIM_WORKTREE_TAG`.

### `simctl create` allows DUPLICATE device names; a name-based `-destination` then fails with *multiple devices matched*
**The trap:** `xcrun simctl create` accepts an existing name and adds a second device, and a name-based
`-destination` then fails *"multiple devices matched the request"* with `totalTestCount: 0` — reads like a
filter bug. A device name derived from a generic CI checkout path (`…/clone` → `iPhone 18 Pro (clone)`)
also collides with CoreSimulator's own clone naming.

**The rules:** address simulators by UDID (`platform=iOS Simulator,id=<udid>`, `BuildDestination`); pin
the device tag on CI (`SIM_WORKTREE_TAG`). `SimulatorEnsure` matches names exactly (a `Clone N of <name>`
or `<name> (clone)` is another device), re-checks a miss without the `available` filter before creating,
and stops on an unavailable or duplicated name with each device's UDID, state, runtime and the
`xcrun simctl delete <udid>` step (`SimulatorEnsurePlan`).

### `simctl boot` failing with EINVAL, then silence: armador waited on a device that was never going to boot
**The trap:** `simctl boot` fails with `NSPOSIXErrorDomain, code=22 … Invalid argument` (CoreSimulator's
unified log: `SimRenderingServices rejected boot … Invalid connectionUUID specified.`, typically after a
previous session's XPC interruptions), and boot code built the obvious way then waits forever:
- `try? simctl boot` swallows **every** failure, not only the already-booted refusal (`SimError` 405,
  exit 149, `Unable to boot device in current state: Booted`).
- `simctl bootstatus <udid>` without `-b` waits for someone else to boot the device — forever.
- `print`ed status lines are block-buffered off a terminal, so a killed run loses them.

Read CoreSimulator's side with
`/usr/bin/log show --predicate 'process BEGINSWITH "com.apple.CoreSimulator"'` (`log` is a zsh builtin).
`Unable to discover any Simulator runtimes` on every `simctl` call is noise.

**armador fails fast** (`SimulatorBoot`, the one boot path behind `sim-prep`, `run` and `shot`): a failed
boot is fatal unless the device then lists `Booted`; boot + `bootstatus` share one deadline
(`SimulatorBootPlan.bootWaitLimit`); each failure names the UDID, simctl's status and text and the
device's state, and an expiry names the command that was stopped and the bound it had; stdout is
line-buffered with UTC timestamps. It does not retry a refused boot — a retry would hide a
CoreSimulator fault. Whether the device was already running is read from
`simctl list devices` before the boot, never from `simctl boot`'s answer: a device listed `Booted` gets
no boot call and reads `was already running` (`SimulatorBootPlan.outcomeBeforeBoot`); trusting the
boot's answer reads `booted by this run` for devices that were already up.

### `simctl list devices booted` with no `--set` cannot see a test lane's clones
**The trap:** `xcrun simctl list devices booted` shows no devices while a lane's clones are booted —
xcodebuild keeps them (`Clone N of <device>`) in its private set `~/Library/Developer/XCTestDevices`.
List both sets (`--set ~/Library/Developer/XCTestDevices`), resolving the path from the home directory.

**And a clone's `system.log` is empty:** `~/Library/Logs/CoreSimulator/<udid>/system.log` is the legacy
ASL file, and simulator processes log through `os_log`. Read a clone live with
`xcrun simctl spawn <udid> log show --last <N>m` while it is booted; after the fact, the launch-refusal
reason is in xcodebuild's `simctl diagnose` output in the `.xcresult` staging directory.

### Simulator daemon crash reports (SIGTERM_TIMEOUT) pile up when xcodebuild shuts down a device it booted
**The trap:** `~/Library/Logs/DiagnosticReports` fills with `SIGTERM_TIMEOUT` reports from simulator
daemons. A simulator *shutdown* can kill daemons past their SIGTERM deadline — xcodebuild shutting down a
device it had to boot itself, a parallel run tearing down its `Clone N of <device>` clones, a hand
`simctl shutdown`, `sim-restart-core`. Whether a crash report raises a dialog is the crash reporter's
mode (§ *Crash dialogs for background processes on a Mac in developer crash-report mode*).

**The rule: a direct run must find its device booted, and nothing shuts it down.** `armador test` boots
the destination before any direct run (`--no-parallel` or a worker cap of one) and leaves it booted; its
header says `▶ device: booted by this run, left running (…)` or `▶ device: was already running (…)`
(`TestDeviceBootPolicy`). A parallelizable plan tests on clones: in an app, such a run left the original
device Shutdown after the run, its log naming `Clone 1 of <device>`, so the boot bought nothing. A
`-testPlan` run with no typed parallelism therefore reads its plan first: a plan with a parallelizable
target is not booted (`▶ device: not booted by this run (the test plan tests in parallel, on clones, …)`),
a plan whose every target is serial is a direct run, and a plan armador cannot read is booted with a
line that promises nothing about the device afterwards. Clone runs
still produce the reports by design; a run that must avoid them is
`armador test <platform> <App>-Tests -testPlan <Plan> --no-parallel`.

### "Multiple Runtime Warnings" with no children: the test tree does not say which warnings a test had
**The trap:** a test that recorded several runtime warnings gets one node in
`xcrun xcresulttool get test-results tests`,
`{"name": "Multiple Runtime Warnings", "nodeType": "Runtime Warning"}`, with no children in Xcode's own
bundles, so reading the tree alone prints the grouping text as if it were a warning.
`get test-results test-details --test-id <id>` holds no warning either. `get test-results summary` lists
every runtime warning of the bundle (`runtimeWarnings[].message`) without naming the test, and
`get test-results activities --test-id <id>` holds each of the test's as an activity titled with its text,
nested under a step such as "Wait for <app> to idle".

**armador's read** (`XcresultRuntimeWarningTexts`): one summary call per bundle, then one activities call
per test whose node is the childless group, at most 20; an activity title that is one of the summary's
messages is one of the test's warnings. A group no read lists stays one line, `— several runtime
warnings (the result bundle does not list them here)`, and the count says `at least`.

### Crash dialogs for background processes on a Mac in developer crash-report mode
**The trap:** the desktop fills with crash dialogs, simulator services among them. With
`defaults read com.apple.CrashReporter DialogType` answering `developer`, macOS shows a dialog for every
crashing process, background services included; the default mode (the key unset, or `crashreport` /
`basic`) shows them only for apps. What makes the services crash is not established; the dialogs are the
mode's.

**The fix:** `defaults delete com.apple.CrashReporter DialogType` restores the default. `armador machine`
reports the mode and warns in `developer` mode.

### A fresh build's first crash report can arrive late, so "no crash" straight after a crash may mean "not written yet"
**The trap:** `armador crashes` (through `manzanero crashes`) reports no crash moments after the app
crashed. After the first crash of a freshly built app, the system can take up to about half a minute to
write the report into `~/Library/Logs/DiagnosticReports`; until then there is nothing to read.

**The rule:** read the crashes again after that delay before concluding there was none. A CI step that
ends a UI run with `crashes --fail-on-crash` can miss a crash from the run's last half minute; a lane
that must catch it waits that long before the step.

### The CoreSimulator SERVICE log is the instrument for timing the build→test handoff — and it rotates
`~/Library/Logs/CoreSimulator/CoreSimulator.log` records xcodebuild's requests of `CoreSimulatorService`
**with timestamps** — the only place the build→test window shows as events. Grep, in order:
`Clone device request`, `Boot requested`, `Requesting install of`, `Requesting launch of`,
`Requesting spawn of …/xctest`.

**The traps:** it rotates to `CoreSimulator.prev.log` on every service restart, so copy both aside before
anything that may bounce the service (`sim-restart-core`, a reboot, an erase). And an **empty** per-clone
`MobileInstallation/mobile_installation.log.0` means the clone never reached install, not that install
failed; find the clone's UDID with `xcrun simctl --set ~/Library/Developer/XCTestDevices list devices`
(§ *`simctl list devices booted` with no `--set`*).

### A "dirty" local sim degrades RealityKit orbit input to near-dead — erase before trusting a red 3D UI test
**The trap:** after several back-to-back suites on one device, 3D UI tests degrade — the RealityView stops
presenting while the orbit camera moves, or a test that passed in isolation goes red — while the same
build passes on a fresh device. It is accumulated simulator state, not a regression.

**The rule:** rerun after a full reset of the device (the source device clones inherit from) and
`armador sim-prep`: an app's UI-test task runs `armador sim-reset <platform>`, the full reset on visionOS,
and `armador sim-erase <platform>` or `sim-reset --full` gives it on another platform. The light reset, the
default off visionOS, does not clear this state. A session never erases or resets a simulator by hand outside
that task; when the host graphics stack itself has stalled, erasing is not enough, and a person decides on
`sim-restart-core`.

### `UIPasteboard.general` blocks indefinitely on a freshly cloned headless simulator
**The trap:** a test that touches `UIPasteboard.general` (read or write) passes locally and hangs on CI —
on a freshly cloned headless simulator the pasteboard daemon is not running, the XPC call never returns,
and the unfinished bundle wedges the whole `xcodebuild test` action.

**The rule:** never unit-test against the system pasteboard — inject a pasteboard abstraction and assert
on the fake. `armador test` enables per-test timeouts (`-test-timeouts-enabled YES` + an allowance) so a
hung test fails fast, and tees the raw stream so the hanging test is visible live. In an incomplete
bundle, the target whose `Staging/1_Test/Diagnostics/<Target>*/StandardOutputAndStandardError.txt` lacks
a "Test run with N tests … passed" line is the one that hung.

### A `simctl privacy grant location` made before the app is installed does not stick
On the iOS and visionOS 27.0 simulators, a `simctl privacy grant location` made while the app is **not
installed** (after an erase, before `armador test` installs it) is not applied: the app's first
authorization callback reports `notDetermined` and it prompts. The same grant on an installed app works.
**Rule:** the lane grants nothing (`armador sim-prep` has no grant flag); a UI test that needs location
resets with `resetAuthorizationStatus(for: .location)` and answers the prompt after its own tap. A denial
persists across launches. Where the prompt lives:

- **iOS:** an `alert` in `com.apple.springboard`.
- **visionOS:** SpringBoard is not running; the prompt is in `com.apple.RealityNotifications` (container
  `com.apple.RealityNotifications.SystemAlert`), not an `alert`, but
  `host.buttons["Allow While Using App"]` finds its buttons.
- **macOS:** no reset exists (`XCUIProtectedResource.location` is iOS-family only).

### `simctl status_bar --time` takes a date in one shape only, converts it to the Mac's local time, and must be set last
Seen in the app armador came from, on the iPad simulator, not observed by armador. The facts below are
that app's session's report.

**The trap:** the iPad's status bar shows the day beside the clock, and fixing that day with
`simctl status_bar <udid> override --time <ISO 8601 date-time>` goes wrong in three ways:

- a date-time without fractional seconds, or without a zone, is refused ("Invalid, non-ISO date/time
  string");
- the time is converted to the Mac's local time: `…T09:41:00.000Z` read "10:41" on a Mac at UTC+1. A
  `TZ` set for the command does not change the conversion;
- with a battery or signal override in the same call, or in a later one, the weekday is wrong: "Sun 9
  Jan" for Tuesday 9 January 2007. Why is not known.

The date-time set alone, after the other overrides, read right, and stayed right through an appearance
change and an app launch.

**The rule:** battery and signal first, then the date-time in a call of its own, with fractional seconds
and the Mac's own zone offset. `armador showcase` takes its calls from `ShowcaseStatusBar`, which does this.

### After an erase and boot, the iPhone Duo can refuse to switch displays
**The trap:** right after `sim-erase` (or `sim-reset --full`) + `sim-prep`, `axe hinge` can set the angle
and still never switch the active display, so AXe gives up after its 8 s wait ("Send the angle again after a
moment; if the display still does not switch, shut down and boot the simulator again"). On the iOS 27.2
Duo simulator neither waiting, nor re-sending the angle, nor going through the other pose reliably brings
the display over, and the shutdown and boot AXe suggests is what the erase already did.

**What the state is:** after the erase and boot, `axe posture --json` lists the inactive display lit as
well (`"active": false, "backlight": "activeOn"`), which the one-line summary of the active display never
shows. With both displays lit AXe calls the active display "unknown" and gives up, while the posture
already shows the fold taken: what fails is AXe's own wait.

**With manzanero:** `manzanero fold` / `unfold` wait, up to 20 s, until the asked-for display is awake
AND the other one is off, so the both-lit state is what the wait settles rather than what makes it give
up; a fold right after an erase and boot takes at the first send.

**The lanes do not fold from outside.** armador only names the display a
`--device duo-cover|duo-inner` run asks for (`TEST_RUNNER_ARMADOR_DUO_DISPLAY`); the app's UI tests set
`XCUIDevice.hinge` to that display's angle before each launch and wait until the app's window has that
display's shape, failing the test with the hinge and window they read when it does not. Whether this
state after an erase and boot also holds up a hinge set from inside a test is unobserved.

**The rule:** a Duo test that never reaches its display is read from its `.xcresult` (the launch's
failure names the window and screen sizes); the device is left as it is, and the reset is a person's.
By hand, `manzanero fold` / `unfold` still settle a lit inactive display, as above.

### iPhone Duo: a screenshot of the dark display FAILS the test, and the orientation outlives the run
Observed on the iOS 27.3 Duo. `XCUIScreen.screenshot()` on the display the hinge has not lit records a
test failure ("Failed to create screenshot. Cannot screenshot inactive display"), and `XCUIScreen` has
no property saying which screen is lit; reading the target display's size before a fold failed every
fold test that way, and so did one taken after the window had moved to the inner display. Separately,
`XCUIDevice.shared.orientation` persists beyond the test and the run: a cover left in landscape by an
earlier run came up 678×466 at the next launch ("Interface orientation changed to Landscape Left"), and
the flow under test then failed. **Rule:** never screenshot a Duo screen to find the display; read the
window's shape — in portrait the cover's window is taller than wide and the inner display's wider — and
set `.portrait` with the hinge before every posed launch; a flow that wants landscape turns after
launching, and a test that folds or turns puts the device back in its teardown.

### `manzanero rotate` does not turn the iPhone Duo's displays
**The trap:** `manzanero rotate` (0.3.0) sets the device orientation through `devicectl`, which reports
`outcome: success` and the new `deviceOrientation`, yet on the Duo simulator neither display's interface
turns. Observed on the iOS 27.3 Duo with the app in front: on the inner display all four orientations
left the interface 951 × 669, landscape, and on the cover `landscape-left` and `landscape-right` left it
466 × 678, portrait. AXe's `rotate` did turn them. Apple's `XCUIDevice.shared.orientation`, set from
inside a UI test, turns both displays (cover 678 × 466 ↔ 466 × 678, inner 951 × 669 ↔ 669 × 951; on the
inner display `.portrait` gives the wide window).

**The rule:** manzanero is an exploration tool, so this limits only a hand check: to turn a Duo display
by hand, use the simulator's own rotate. Test infrastructure — the lanes, armador's test and showcase
paths, CI — never turns a device from outside; the tests and the showcase flow turn it with
`XCUIDevice`. Re-test on a new manzanero release with `manzanero rotate` and `manzanero tree` on each
display.

### `XCUIScreen` returns the iPhone Duo's inner display one pixel short
**The trap:** on the iOS 27.3 Duo simulator the inner display is 669 × 951 pt at @3x, and its framebuffer
(`simctl io <udid> enumerate`, and the app's own `UIScreen`) is 2007 × 2853 pixels, yet
`XCUIScreen.screenshot()` from a UI test returns a 2006 × 2852 image, one pixel short on each side, in
both orientations. The cover, the iPhone and the iPad come back whole. Divided by 3 and truncated, the
inner display's pictures come out 668 × 950.

**The rule:** read a capture's size in points as its pixels over the scale **to the nearest whole point**,
never truncated; armador's showcase does (`ShowcasePictureSize.downscaled(by:)`), both for the @1x
picture it writes and for the size check of a `--native` run.

### `devicectl` photographs the primary display, which on the Duo is the cover, even when it is dark
**The trap:** `xcrun devicectl device capture screenshot` without `--display-unique-id` returns the cover
display's 1398×2034 pixels; with the device unfolded that picture is black and nothing says why.
`info displays` lists both displays with their `uniqueId`, `active` and `backlightState`; capture the one
whose backlight is on. The inner display returns 2853×2007 (951×669 at @3x).

---

## visionOS simulator

### UI-automate the visionOS sim with XCUITest, not AXe
AXe is coordinate-based and fails on the visionOS simulator (`describe-ui`: "No translation object
returned for simulator"; `tap`: "Unable to determine rotated simulator orientation") — the window floats
in a simulated room, so screen coordinates map to nothing; `simctl openurl` stops at an unconfirmable
"Open in app?" prompt. Observed with AXe; manzanero on the visionOS simulator is untried. **Rule:** drive
it with XCUITest, which queries the accessibility tree and maps
`tap()` to a pinch on the element — the same UI-test plan as the other platforms, through `armador test`.
Three conditions:

- **Native `.appleVision` UI-test destinations need a recent Tuist**; generation fails on an older one
  (tuist/tuist#11512) — never downgrade past the pin. The first `tuist generate` after editing the UI-test
  destinations can show a stale error; re-run it.
- **Always serial:** parallel testing runs on a CLONE of the device, where the runner dies "never
  finished bootstrapping"; the plan's `parallelizable: false` runs on the device itself, headless
  (`armador sim-reset` + `sim-prep` are `simctl` only, and `xcodebuild` itself passes
  `param_testing_suppressSimulatorApp = 1`). No GUI step comes back without evidence
  (§ *Xcode 27 has no Simulator.app*).
- **The lane grants no location permission:** a test that needs it answers the prompt itself — a prompt
  left floating in the room flakes the audit. Why: § *A `simctl privacy grant location` made before the*
  *app is installed does not stick*.

Flows that depend on app state deep-link with a DEBUG launch argument, since spatial content is not
accessibility-drivable everywhere.

### Picture the visionOS sim with `simctl` (XCUITest returns a 1×1 pixel or an app-layer render, never the composite); audit a11y with `performAccessibilityAudit()`
On visionOS, no XCUITest screenshot shows what the person sees:

- **`XCUIScreen.main.screenshot()` and `XCUIScreen.screens[0].screenshot()` return a 1×1 px image**
  (about 4 KB on disk). The simulator has one `XCUIScreen` and it has no framebuffer behind it.
- **`XCUIApplication().screenshot()`, `app.windows.firstMatch.screenshot()`**
  **and `element.screenshot()` return real pixels, but an app-layer render without the compositor** — an
  opaque dark fill where the glass should be, no passthrough room, and the SwiftUI chrome and the
  RealityKit layer at inconsistent scale and offset (the element crop also treats points as pixels).
- **`xcrun simctl io <udid> screenshot` returns the spatial composite** — the room, the glass window and
  the RealityKit content placed correctly. It is the capture path Apple documents for the simulator
  ("Capturing screenshots and videos from Simulator"; "Interacting with your app in the visionOS
  simulator"). Apple's page for `XCUIScreen.main` lists visionOS among its platforms, but its text says
  what the main screen is on macOS, iOS and tvOS only, and no Xcode release note mentions `XCUIScreen` on
  visionOS.

So window placement and size are checked with `armador shot` (`simctl`), not with a UI test. `simctl`
cannot navigate, so a state below the fold can be asserted by XCUITest but not pictured. Observed on
Xcode 27.2 / visionOS 27.2.

- **An all-black capture means a stuck simulator, not a failed app** — a person reboots it; Device Hub is
  opened by hand, never by a command (§ *Xcode 27 has no Simulator.app*).
- **A window at the frame's edge is the capture's single fixed pose,** not necessarily the app's
  placement; allow settle time for network-backed content.
- **`performAccessibilityAudit(for:_:)` works on the visionOS simulator** and can gate visionOS UI tests.

### The visionOS simulator's backboardd aborts in a loop until the Mac's microphone prompt for SimulatorTrampoline is answered
**The trap:** a visionOS lane fails to launch its test host ("The system shell (SurfBoard) probably
crashed … XPC error", then a spiral of per-test timeouts and a wall of backboardd `EXC_CRASH / SIGABRT`
`.ips` reports, none from the app). On a Mac whose microphone permission for the simulator's
`SimulatorTrampoline` is undecided, booting a visionOS simulator raises a macOS prompt (**"Allow
"SimulatorTrampoline.xpc" to access your microphone?"**); until it is answered, backboardd aborts in a
loop (`[com.apple.coreaudio:default] Initialize: RPC timeout. Apparently deadlocked. Aborting now.`, or
"Start:") and SurfBoard cannot launch apps. Answering Allow stops it. A red visionOS run with these
signatures is an environment verdict, not a code regression.

**Variant at host-app launch:** *"Failed to install or launch the test runner … The system shell
(SurfBoard:<pid>) probably crashed"* (or *"Early unexpected exit … never finished bootstrapping"*), with
every red test collateral of that one launch crash; `failed_tests: 0` **with exit 65** is this signature
too. A healthy leg boots `- xctest` and `- <App>` clones; a failing one never creates `- <App>`.

**Where it applies:** a self-hosted Mac or a developer Mac needs the prompt answered once by a person;
GitHub's hosted macOS 27 image pre-approves it in provisioning. Codemagic's VMs do not, so a build step
there runs `armador sim-grant-microphone --apply` through password-free sudo, writing the grant into the
per-user `TCC.db` and restarting `tccd`
([ADR-0008](../decisions/0008-sim-grant-microphone-writes-protected-tcc-database.md)).

**macOS 27 moved the per-user `TCC.db`** into a `tccd`-owned container
(`/private/var/containers/Data/ProtectedSystem/<UUID>/Data/Library/Application Support/com.apple.TCC/TCC.db`);
`~/Library/Application Support/com.apple.TCC/` does not exist, so `sqlite3`'s "unable to open database
file" there means missing, not SIP. Apple treats TCC's on-disk settings as undocumented; MDM profiles can
only deny microphone access. When counting aborts, scope `log show` to backboardd — a predicate quoting
"Apparently deadlocked" matches its own invocation.

### visionOS sim backboardd crash-looping on AudioToolbox = HOST coreaudiod wedge — erase/recreate won't fix it
Symptom: a visionOS run dies "never finished bootstrapping" / "Test crashed with signal kill" — in any
lane; in a unit lane as exactly the app-hosted bundles failing, while the host-less bundles pass. Check
for `backboardd-*.ips` reports: a SIGABRT loop under `launchd_sim` in the shell's spatial-audio start
(`re::AudioManager_PHASE_Async::configureAndStartEngine` → `AURemoteIO::Start` → `_ReportRPCTimeout`).
The visionOS shell starts spatial audio at boot and aborts when the **host's** `coreaudiod` does not
answer, so every app launch fails while the device stays booted; iOS simulators are unaffected.

- **No simulator-side remedy works** — erase, recreate, `sim-restart-core` (which cannot reach a host
  daemon); a green reset is never evidence the wedge cleared. The fix is host-side and needs root:
  `sudo killall coreaudiod` (or `launchctl stop`/`start` of `com.apple.audio.coreaudiod`), then boot the
  device again — a person's step, never an agent's.
- **Confirm without root:**
  `xcrun simctl spawn <udid> log show --last 30m --predicate 'process == "backboardd"'` prints
  `Start: RPC timeout. Apparently deadlocked. Aborting now.`; stranded
  `com.apple.audio.SandboxHelper` processes accumulate meanwhile.
- **Count reports by `captureTime`** — filenames lag it by up to ~90 s.
- **On a Codemagic VM** the same stack is the microphone-prompt state (previous entry).

### The visionOS UI lane degrades with REPETITION — instant (~0.1 s) failures reading fixtures from a `Dead/temp…` path mean erase the device, not debug the code
**The trap:** after repeated visionOS UI runs, one dies mid-suite (*"Restarting after unexpected exit,
crash, or test timeout"*) and every later test fails in about 0.1 s reading the test bundle's resources at
a path under `…/com.apple.containermanagerd/Dead/temp.…/<Target>-Runner.app/…`. It names the resources,
but the runner bundle is being torn down while its tests read them (`Bundle(for:)`). `sim-restart-core`
does not clear it; an erase does.

**The rules:** instant, uniform failures across unrelated tests are an environment signal — rerun on an
erased device before reading anything into them. Judge a suspicious visionOS failure against a freshly
erased device before recording it as a defect: a real one reproduces there, a flake does not.

### RealityKit UI tests must run SERIAL on CI — parallel sim clones exhaust the runner's shared GPU
**The trap:** 3D UI tests pass in isolation and fail under parallel clones — a different 3D test red each
run: hangs past the execution allowance, flaky audits, `RequestDenied` runner launches. Each clone mounts
a live `RealityView` with its own drawable pool on the runner's one shared GPU, and the pools exhaust it.
It is contention, not machine size; retries and a worker cap of 2 do not fix it.

**The rule:** the UI-test plan runs its targets `"parallelizable" : false`. Never parallelize it to save
time.

### visionOS sim CoreLocation works ONLY via the Simulator GUI, not `simctl`
`simctl location … set` / `start` exit 0 on the visionOS simulator but deliver nothing — the app gets only
`kCLErrorLocationUnknown`. A location set by hand in the simulator GUI's Features ▸ Location does deliver
fixes, so locate is checkable there, just not scriptable.

---

## macOS UI tests

### macOS UI tests on an UNATTENDED runner die "enabling automation mode" — the retracted grant is real overnight
**The trap:** the UI-test runner fails with `XCTFuture Code=1000 "Timed out while enabling automation
mode"` 60 s after "Running tests…" — zero tests, exit 65 — or an overnight run fails with *"Failed to
activate application"*. An unattended self-hosted Mac has nobody to approve the automation consent, and a
locked screen blocks UI automation even after consent. Hosted and Codemagic VMs come provisioned and do
not hit it.

**The fix on such a runner:** `sudo automationmodetool enable-automationmode-without-authentication`, and
keep the console session unlocked during CI windows; a red on a locked machine is the lock, not a code
regression. **Interactively** the grant lasts the login session: the first macOS UI run times out unless
the Automation Mode dialog (which can hide behind the frontmost window) is approved — re-run watching for
it rather than reaching for `automationmodetool`.

**A reboot drops the grant too.** The first macOS UI run after the runner restarts fails the same way,
"Timed out while enabling automation mode", although nothing else changed. Run the `automationmodetool`
command above again after every reboot of the runner.

### A macOS XCUITest that can't foreground its app is an AUTOMATION-MODE denial, not a product bug
Two symptoms of a missing Automation Mode grant, neither a code failure:

- **Loud:** every run fails at runner start —
  `The test runner failed to initialize for UI testing. (Underlying Error: Authentication canceled. …)`
  — because macOS's authorization prompt is pending. It is host-wide until someone at the machine
  answers it; an agent shell cannot.
- **Quiet:** `app.launch()` succeeds, then 60 s later
  `Failed to activate application '<bundle id>' … (current state: Running Background)` points at the
  test's `launch()` line. The tell is an unrelated, known-green flow failing the same way.

`automationmodetool` printing *"Automation Mode is disabled"* only means the permanent grant (a one-time
interactive admin step) is absent; runs still pass once the prompt is answered, so try a run before
calling macOS UI verdicts unobtainable. `Application … Disabled` at the top of a failure hierarchy appears
in passing runs too and is not a tell. Never flip a platform gate on a run that never started.

### A macOS UI run on a locked or sleeping Mac fails in bulk — "Running Background", or no window
**The trap:** with Automation Mode granted, a macOS UI run still goes red by the dozen —
`Failed to activate application '<bundle id>' … (current state: Running Background)`, or the main app
up with no window — on tests that pass elsewhere. On one Mac, three runs of a 54-test plan failed 27, 17
and then 37 tests; the same plan run with the Mac unlocked, awake and untouched was green. Each red run
spent about 40 minutes failing tests one timeout at a time. It looks like flaky tests or a slow app; it is
the desktop: on a locked screen or a sleeping display XCTest cannot bring the app to the foreground.

**The rule:** `armador test` checks before a macOS UI run — the console user, the screen lock, the
displays — and stops at once with exit 75 and a `❌ preflight:` line naming the condition; a run that
starts holds a display-sleep assertion so the idle timer cannot sleep the display or lock the screen
part-way (`MacUITestPreflight`). Unlock the Mac, wake the display, leave it alone during the run, and
re-run. `armador test-preflight` gives the same verdict without starting a run. The lock flag the check
reads is an undocumented session key, present only while the screen is locked, so its absence reads as
unlocked: if a macOS release stops writing it, a locked screen passes the preflight with its ok line, and
this entry's symptom is back to read by eye. A lock taken by hand mid-run is not preventable and still
fails the rest of the run.

### Every test of a macOS UI run fails to activate the app — a left-over test host, or a locked screen
**The trap:** every test of a macOS UI run fails the same way,
`Failed to activate application '<bundle id>' … (current state: Running Background)`, and none has an
assertion of its own. It reads as a broken app; it is the Mac's state. Two causes were seen in an app:

- **A test host left over from an earlier run** held the foreground. Quitting it made the next run pass.
  `armador test` now stops a macOS UI run before building when a UI-test runner of an earlier run of the
  same checkout is still alive, naming it by name and pid; it ends nothing itself. `armador test-cleanup`
  ends what the checkout's test runs left running (`--dry-run` lists it first). The check sees only the
  `<Target>-Runner.app` processes; another app left in front is not detected, and still fails the run
  this way.
- **A locked screen**: the window server's session carried `CGSSessionScreenIsLocked`. The preflight
  reads that key and stops the run (the entry above); unlock the Mac and run again.

A real failure has an assertion of its own. The shared rules (`Support/wow.md` § Tests) carry the same
reading for every app.

### On macOS, XCTest's automatic screen capture records the whole desktop of the Mac running the tests
**The trap:** a test plan that sets no capture option gets XCTest's default: automatic screen capture, as
video, kept for each failed test. On a simulator the video shows only the simulator's screen, which is
what triage wants. On macOS the UI-automation runner captures the Mac's **whole desktop**: every window,
notification and app open on that Mac lands in the `.xcresult`, and from there in CI artifacts and
archives. Nothing in the test, the scheme or the xcodebuild line says so.

**The switch is a plan configuration option, `"uiTestingScreenshotsLifetime" : "keepNever"`** in the
configuration's `options` (the other values are `keepAlways` and `deleteOnSuccess`, the default), the Test
Plan editor's *Automatic Screen Capture*. **Not `systemAttachmentLifetime`**, the name the same setting
has in a scheme and in the `.xctestrun`: written into a plan, xcodebuild ignores it silently. The
`.xctestrun` a `build-for-testing` run writes shows which one took
(`plutil -p <products>/Tests/0/UITests.xctestrun`): with `systemAttachmentLifetime` in the plan every
configuration still reads `SystemAttachmentLifetime => deleteOnSuccess`; with
`uiTestingScreenshotsLifetime` the `NoScreenCapture` entries read `keepNever`. Apple's article *Improving
code assessment by organizing tests into test plans* names the setting but not the JSON key.

**What armador does:** xcodebuild has no flag for it, so an app's `UITests` plan, and its `OnRequest`
plan when it has one, carries two configurations, `ScreenCapture` (default options) and
`NoScreenCapture` (`keepNever`), and `armador test` selects one by platform with
`-only-test-configuration` on every run of the plan; the Showcase plan's `Window`, which the Mac's canvas
selects, sets `keepNever` too ([testing strategy](../specs/testing-strategy.md) § *UI-test lane*,
which also lists what armador refuses). An explicit `XCTAttachment(screenshot:)` is a test's own attachment
and is not governed by this option.

**The Xcode GUI caveat (unverified):** Apple's article says Xcode runs a plan's tests once per
configuration. Running the `UITests` plan from Xcode's Test action would then run every test twice, the
`ScreenCapture` pass included, which on macOS records the desktop. Run macOS UI tests through the app's UI
lane task or `armador test macos … -testPlan UITests`, or, in Xcode, run a single test from the
`NoScreenCapture` configuration.

### macOS UI tests run 3–8× slower, or hang on a spinner, when Screen Time's App & Website Activity sync is on — `dmd` answers every policy query 10 s late
**The trap:** every macOS UI test slows down by the same amount on every attempt, a test that took 15 s
takes 60 s, and the run drags on with a different test named red each time. The app can sit on a spinner
while the test log shows `Capturing element debug description` or `waiting with 30.00s responsiveness
timeout`. It survives a reboot, iOS and visionOS simulator lanes on the same Mac are unaffected, and no
code change explains it.

**The cause, from a spindump and `dmd`'s log:** every accessibility snapshot XCTest takes makes AppKit
walk the menu bar, and the Edit menu's character-palette item asks HIServices whether the Globe key is
available (`HIS_XPC_GetGlobeKeyAvailability`; the text cursor's Caps Lock query takes the same road).
HIServices asks LaunchServices for the app's device-management policy, which asks `/usr/libexec/dmd`, the
Screen Time policy daemon. With App & Website Activity sync on, `dmd` tries to categorise the app through
ContextKit, gets `com.apple.siri.context Code=7 "Feature is disabled or unavailable"`, logs `[Policy]
Failed fetching categories for bundle identifiers`, and answers only after about 10 s. A snapshot that
makes two or three such queries costs 20–30 s, on the main thread of the app under test. `dmd` cannot be
restarted: `launchctl kickstart` and `killall dmd` are both refused under System Integrity Protection.

**The fix on the runner:** System Settings › Screen Time › App & Website Activity: untick its sync across
devices. Every macOS UI test returned to its usual duration on the next run, with no reboot.
**To tell it apart:** `log show --last 5m --predicate 'process == "dmd"'` printing `Error querying
ContextKit` every few seconds while the tests run, and `sample <app pid>` showing the main thread inside
`DMFPolicyMonitor requestPoliciesForBundleIdentifiers:`.

### On macOS 27 `XCUIElement.tap()` no longer drives a SwiftUI control — use `click()`
Symptom: on macOS 27 every UI test whose step has to change the screen times out at its own wait, while
query-only tests pass. `tap()` synthesizes a touch (runner log: `[DisplayManager] Found 1 displays
containing rect …`) that AppKit no longer delivers to a SwiftUI control; `click()`, a pointer move or
`typeKey` take the mouse/keyboard path (`Could not find any displays containing rect (inf, inf, 0.0, 0.0)`
— benign) and land. A bare SwiftUI `Button` splits the same way, and Automation Mode and the
accessibility grant are not the cause. Drags are the same: `press(forDuration:thenDragTo:)` is swallowed
too.

**Rule:** activate controls and drag through one shared helper that uses `click` on macOS and touch
elsewhere, forked with `#if os(macOS)` because `click()` is not documented for visionOS. Apple's `tap()`
page still lists macOS with no note, and the Xcode 27 release notes are silent, so this rests on
measurement; re-read the `tap()` page after an Xcode bump. A test that drives drags and asserts only that
the app is foregrounded passes vacuously — assert a state change.

### An ad hoc signed macOS UI-test host cannot read fixtures in the test runner's container — `deny(1) file-read-data`
Reported by an app, not observed by armador: the second app saw it on its macOS UI runs.

**The trap:** the app's macOS UI tests copy their fixtures into the sandboxed test runner's container
and launch the host app on the copy, as the conventions page describes
([§ 4.7](app-conventions.md#47-fresh-data-for-each-launch-of-the-ui-tests)). With the host signed ad
hoc, every test failed, and the system log showed `System Policy: … deny(1) file-read-data` on the
runner's container path. Signed with the team's development certificate, the same tests passed.

**The rule:** on macOS, a UI test that hands the host fixtures from the runner's container needs a
host signed with the team's certificate; a CI run with no team cannot use that route.

---

### Two checkouts' macOS UI test runs at the same time fail each other
**The trap:** a macOS UI run fails tests that pass alone, with elements that are "not hittable" and fields
that do not appear within their wait, while another checkout's macOS UI run is going. Both drive the one
pointer, keyboard and front window of the session. Measured on a Mac with a load average under 20: alone,
one app's plan passed 9 of 9 and another's 28 of 29; overlapped, the second failed 8 of 29 and the first
4 of 9 in one run, and passed 9 of 9 in another that also overlapped, so an overlap does not always show.
Load alone is not needed to explain it. Run one checkout's macOS UI tests at a time. armador's preflight
stops a macOS UI run while another checkout's UI-test runner is alive, and names it.

## xcodebuild test runs, result bundles and xcsift

### Run every test suite through `armador test` — never write a bare `xcodebuild test` in a task
**The trap:** a copy-pasted `xcodebuild test` in a task drifts silently from the lanes — its worker cap,
destination and flags stop matching. And piping `xcodebuild` live into `xcsift` shows nothing until the
end (xcsift buffers the whole stream), so a hang is invisible.

**The rule:** `armador test` is the single place any suite runs `xcodebuild test`; every test task and
`snapshot-record` goes through it, and a lane's tuning lives in its test plan
([ADR-0006](../decisions/0006-test-tuning-in-options-and-plans.md)). It composes the UDID destination
(`BuildDestination`), caps parallel workers with `WorkerCap.resolve` (each worker is a full simulator
clone, so an uncapped run can exhaust a small runner), and `tee`s the raw stream to the console and
`build/xcodebuild[-<label>].log` before running xcsift on the saved log — a killed run still leaves a
partial log.

### `passed_tests` drifts by ±1 between identical runs — a flake-retry is counted twice, never chase the number
**The trap:** xcsift's `passed_tests` differs between identical runs with `failed_tests: 0` in both — a
retried flake that passes is counted twice, and the drift can exceed one. It is not a missing or extra
test.

**The rule:** a count quoted as a baseline is the `.xcresult` figure. armador's run summary
(`build/TestSummary-<label>.md`) prints the bundle's own counts, unless it carries `(from the log —
result bundle unreadable)`, in which case it is xcsift's and drifts (`TestRunResults.logFallbackNote`).

### xcodebuild's own failure-diagnostics collection costs 600 s per failed ATTEMPT on the 27.0 runtimes — and never produces a bundle
**The trap:** after any failed test attempt (retries included) xcodebuild's default
`-collect-test-diagnostics on-failure` collects device diagnostics, which on the 27.0 runtimes never
completes — 600 s of silence, then
`Failure collecting diagnostics from simulator: Timed out after 600.0 seconds while waiting for a response
from the invoked process`.

**The fix:** every test plan carries `"diagnosticCollectionPolicy" : "Never"` (capitalised — `never`
makes the plan unreadable), and `armador test` passes `-collect-test-diagnostics never` on a run without a
plan (`TestInvocation`). Nothing is lost — the `.xcresult` attachments come from the test runner. A
collection that still appears is the runner-launch denial shape (§ *Silence after a runner-launch failure
is xcodebuild's OWN `simctl diagnose`, not a hang*). A run killed mid-silence leaves the `.xcresult`
unreadable: read `build/xcodebuild-<label>.log`, then the `.ips` files — a zero test count there is no
evidence that nothing failed.

### `-retry-tests-on-failure` hides flaky attempts — read xcsift's `flaky_tests`, a retried attempt is a finding
**The trap:** a retried run's verdict is its **last** attempt, so a test that failed twice and passed on
the third reads green like any other. `armador test` refuses the retry flags, so this binds any run
whose bundle still records a retried attempt. xcsift's `flaky_tests` list is parsed from the log, so it
can disagree with the bundle's attempts: an `XCTExpectFailure` expected failure reads to it as a failed
attempt.

**The rule:** read armador's reconciled lines, not xcsift's raw list — confirmed retries as `⚠︎ flaky:`,
contradicted ones as `▶ not flaky: …`, and `(unconfirmed — xcsift only)` when the bundle is unreadable
(`FlakyTestReconciliation`); the run summary's counts come from the `.xcresult`. A retried attempt is a
finding, green or not.

### A SERIAL simulator lane run with `-parallel-testing-enabled YES` pays for a CLONE that buys nothing — run `workers=1` lanes direct
**The trap:** a one-worker parallel run creates a simulator clone that buys no parallelism — and under
host load a clone can fail to become ready for minutes (its per-clone
`MobileInstallation/mobile_installation.log.0` stays empty: install was never reached). A cloned lane also
prints no `Test case …` line until the session closes, so its stdout has no marker at the build→test
boundary; direct and macOS runs stream live.

**The rule:** a resolved worker count of 1 runs direct on the device — `armador test` does it itself
(`WorkerCap.runsDirectOnDevice(workers:)`; the `▶ machine:` line ends `direct on device`). Never give a
snapshot lane that captures Liquid Glass workers to save time: two app-hosted bundles on one clone capture
frames with the glass never composited.

### An xcodebuild that loses the simulator's system shell HANGS FOREVER — it does not fail the bundle
**The trap:** when CoreSimulator's pre-launch terminate of an app-hosted test bundle returns
`NSPOSIXErrorDomain Code=64 "Host is down" … "The system shell probably crashed."`, xcodebuild logs it
and then produces no output and never exits — **if no other test worker is still running**. With several
workers the others finish and close the run (exit 65); a serial run hangs until the CI timeout. It is not
the 600 s "waiting for a response" idle — no such line appears.

**What follows:** test allowances cannot help (no test is executing). The job-level CI timeout is the
bound; on GitHub the killed step's tee'd raw log still uploads, while a Codemagic VM killed by
`max_build_duration` ships no artefacts. Diagnose by re-running.

### A process xcodebuild leaves behind kept `armador test` alive after xcodebuild exited
**The trap:** a reader of an OS pipe (`tee` in `xcodebuild … | tee <log>`) sees end-of-file only when
**every** process holding the write end has closed it, not when xcodebuild exits. A process xcodebuild
started can inherit that end, and one it leaves behind then keeps `tee`, and armador, waiting with
xcodebuild's exit code already read and never reported. Read in the code, and reproduced with a shell
script that leaves a `sleep` behind; not reproduced with xcodebuild. It fits a test run that did not end,
reported once from an app's CI, but whether that run was in this state is not known.

**The rule:** never join two children with one OS pipe. `Shell.pipe` reads the producer itself and ends the
consumer's input when the producer exits; what a leftover process prints after that is lost. A test line
that stays silent then points to an xcodebuild that has not exited: list the live processes before
cancelling the run.

### "Failed to create promise" when installing a test runner is the simulator's install service, not the suite
**The trap:** a UI-test step reds with *"Simulator device failed to install the application. Failed to
create promise. (Failed to set metadata for `<bundle>`.xctrunner)"*, and under it *"Couldn't communicate
with a helper application … connection to service named com.apple.installcoordinationd"*
(`NSCocoaErrorDomain` 4097). The suites before it passed, none failed, and the `.xcresult` names no
failing test; the one suite whose runner could not be installed simply never ran. Seen on a CI runner on
the first run on a fresh iOS 27.2 runtime; re-running the failed job passed in full. **Rule:** read it as
infrastructure, re-run the job once, and investigate if it comes back. A reset of the runner's simulator
service is a person's decision, never an agent's.

### Silence after a runner-launch failure is xcodebuild's OWN `simctl diagnose`, not a hang
**The trap:** after an `SBMainWorkspace` RequestDenied runner-launch failure, xcodebuild goes silent for
minutes and looks hung. It is **collecting**: a grandchild (`xcodebuild` → `xcrun simctl` → `simctl`)
runs `simctl diagnose … --timeout=600 --output=<xcresult>/Staging/…/simctl_diagnostics` per clone, and
that output is exactly what names why SpringBoard denied the launch. A one-level `pgrep -P <xcodebuild>`
does not see it.

**The rule:** do not kill the silence. Any silence-based timeout (CI-side or in-lane) must treat a live
collector (`simctl diagnose`, `log collect`/`show`, `sysdiagnose`, `xcresulttool`) found by walking the
process tree as activity up to its own 600 s, and a CI step limit must stay above it.

### A `-only-testing` filter that matches nothing exits 0 — a *vacuous* "success" that runs and records nothing
**The trap:** `xcodebuild test -only-testing:<id>` with an id that matches nothing exits 0 ("TEST
SUCCEEDED", 0 tests), so a re-record "succeeds", runs nothing and rewrites no PNG. Ids that cannot match:
- **a Swift Testing function named without its parentheses** (`Target/Suite/testFunc`, which works only
  for XCTest); a Swift Testing function is named `Target/Suite/testFunc()`, or filter at the suite level;
- **a two-segment XCTest id** where target and class share a name — the id is always
  `<target>/<class>/<method>` (`FooUITests/FooUITests/testBar`).

**The rule:** armador's tripwire fails an `-only-testing` run that executed 0 tests (`TestCommand`, from
the bundle's `totalTestCount`); xcodebuild alone does not. When some selectors match and others do not,
the run is green and armador names each dead one:
`⚠︎ -only-testing:<selector> matched no test that ran`, with the `()` spelling when the selector looks
like a Swift Testing function without it. Record snapshots with `armador snapshot-record` for the whole
target, no per-test id, and check `git status` shows the PNG changed. `-only-testing` scopes execution,
never the build: a plan run still compiles every test target, so use a per-module scheme for targeted
work.

### An `-only-testing` suite with ZERO runnable tests costs xcodebuild's full 600 s timeout — and still reports success
**The trap:** an `-only-testing` list names a suite that exists but has no runnable test on this platform
(every test `-skip-testing`'d out, or compiled away by an `#if os(…)` gate). xcodebuild prints
`Test suite '<Name>' started`, then idles up to its 600 s "waiting for a response" timeout before
reporting TEST SUCCEEDED — green, right count, no error line. A fast local machine idles far less, hiding
the CI cost. armador's 0-tests tripwire fires only when that suite is the whole run.

**The rule:** keep hand-forwarded suite lists per platform and exclude the empty class, never lengthen a
timeout. The tell in a raw log: a trailing `Test suite '…' started` with no `passed` line and an
`IDETestOperationsObserverDebug … elapsed` about 600 s past the last test.

### A run without building installs every platform's test runner — and exits 65 with every test passing
**The trap:** a test plan lists one UI-test target per platform (iPhone and iPad, Apple Watch, Mac). The
`.xctestproducts` bundle built from it holds every platform's runner, with or without `-testPlan` at
build time, and `xcodebuild test-without-building … -testPlan UITests` tries to install all of them on
the run's one device. Seen with Xcode 27.3 on an iPhone, an iPad and an Apple Watch simulator. The signs:
- the other platforms' runners fail to install, in words that differ by runner and device: "This app is
  not made for this device", "Needs to Be Updated", "WatchKit app being installed is missing …". The
  result bundle's common text is "Failed to install or launch the test runner";
- every real test passes and the run still exits 65;
- the result bundle records each runner as a failure, `<Target>-Runner encountered an error`, and xcsift
  counts none: `⚠︎ xcsift counted 0 failed tests; the result bundle records 2`.

**The rule:** a run without building selects the plan's targets for its platform. armador does it from the
plan and `build/armador.json`: it adds `-only-testing:<target>` for each and prints them on a
`▶ test targets:` line, unless the caller typed an `-only-testing`; a plan with no enabled target for the
platform stops before xcodebuild
([`../specs/build-and-commands.md`](../specs/build-and-commands.md) § Build once, test elsewhere). When
runners still fail, the `⚠︎ xcsift counted` line says how many of the failures are runners, not tests.
The same selectors typed by hand made the iPhone, iPad and watch runs pass.

**Not known:** why a run that builds (`xcodebuild test` with the same plan) showed no install error on
the iPhone, the iPad and the Mac, and whether one does on the watch.

### UI tests written with Swift Testing run from Xcode 27.3 — and differ from XCTest in four ways
Xcode 27.3's release notes: "Xcode now supports writing UI tests with Swift Testing and
`XCUIAutomation`." Xcode 27.2 does not. A probe in an app, on the iPhone and watch simulators (macOS
not tried), ran Swift Testing UI tests beside XCTest ones in one run, counted right, and a failed
`#expect` failed its test with its message, file and line. What differs:

- **`-only-testing` names a function with its parentheses**: `<Target>/<Suite>/<function>()`. Without
  them the selector matches nothing, silently. armador prints
  `⚠︎ -only-testing:<selector> matched no test that ran — Swift Testing names a function with its`
  `parentheses: …` for each such selector, and the 0-test tripwire still stops a run that ran nothing.
- **An assertion of the other framework is a warning on a passing test.** An `XCTFail` or `XCTAssert…`
  inside a Swift Testing test, the usual shape of a shared UI-test helper, is recorded with warning
  severity and the test passes. The release notes: "When you call an XCTest or Swift Testing assertion
  within a test from the opposite framework, you will see a runtime issue with warning severity if the
  assertion failed. Control this behavior with the new Swift Testing and XCTest Interoperability setting
  in your test plan." The plan key is `testInteropMode` (`none`, `limited`, `complete`, `strict`;
  absent reads as `limited`), read from Xcode's own plan model; every plan sets `complete`
  ([conventions § 4.3](app-conventions.md#43-the-tuning-every-plan-carries)), so such an assertion
  fails its test. armador lists what passed tests recorded:
  `⚠︎ N passed tests recorded M warnings (a warning does not fail a test):`.
- **An automation failure does not end the test at that line.** The test goes on past the failed call,
  then the runner exits; xcodebuild prints
  `Restarting after unexpected exit, crash, or test timeout; summary will include totals from previous`
  `launches.`, starts a new runner, and the tests after the failing one run again there. State a suite
  keeps is rebuilt, and data a failed test left in the runner's temporary folder is gone. armador prints
  `⚠︎ the test runner was relaunched N times …` whenever the raw log holds that line.
- **xcsift counts the old runner's results too.** The result bundle counts each test once; xcsift's
  failed count adds the failures of the tests the old runner started before it exited, and it loses the
  automation failure's message, file and line. armador's mismatch line then names the relaunch and says
  the bundle's figure is the one to trust.

### A Swift Testing UI test can start inside the previous test's teardown — about 30 s in, every wait returns at once
Reported by an app, not observed by armador: the second app saw it on iOS and macOS UI runs after its
UI suites moved to Swift Testing.

**The trap:** a UI test fails at random, about 30 s after it starts: every wait returns at once and
every query finds nothing, while the same test passes alone. Swift Testing can start a UI test while
XCUIAutomation's teardown of the previous test is still running on the main thread, in a nested run
loop with a 30 s limit (it ends the previous test's screen recording and starts the next one's). The
new test runs inside that run loop; when the 30 s pass, XCTest interrupts every wait nested in it, the
new test's own waits included.

**The rule:** a fixed pause before each test is not enough: the teardown was seen to take up to 9.7 s
on iOS, and a macOS run failed with a 1 s pause. No API says when the teardown is over, so the app's
fix reads the main thread's stack. A suite trait, applied to each test of the suite, samples the main
thread's stack with `backtrace()` before the test and starts it only once no frame has belonged to the
XCUIAutomation library for 0.5 s; one clear sample is not enough, as the main thread is free for a
moment between the end of one recording and the start of the next. The sketch:

- find XCUIAutomation's image with `dladdr` on one of its classes (`XCUIApplication`), and, on the main
  actor, take the frames `backtrace()` returns whose image is that one; `Thread.callStackSymbols`
  does not serve, as it follows the async callers, not what the main thread runs underneath;
- poll off the main actor every few milliseconds until that set has stayed empty for 0.5 s, and record
  an issue instead of running the test when it never empties within a bound;
- after the test, compare the stack's depth with the depth before it: a shallower stack means the test
  ran on top of a wait the check did not recognise, which is recorded as an issue rather than passed
  over.

### Typing on the iPad simulator can stall a UI test 60 s at a time — "App animations complete notification not received"
Reported by apps, not observed by armador: the app armador came from traced it on Xcode 27.3 with an
iPad simulator, and the second app sees the same message.

**The trap:** at the first `typeText`, the system log shows "Hardware keyboard attached" and "Setting
keyboard minimized = 1", then "= 0" about 2 s later: the software keyboard drops to its shortcuts bar
and comes back. During that, UIKit reports some of the keyboard's own animations wrongly to XCTest's
animation hook: a start twice with one stop, or a stop about 30 ms before its start. XCTest never lets
its count of running animations go below zero, so the count never returns to zero, and the wait for
the app to be idle runs its full 60 s, logged as "App animations complete notification not received".
None of the app's code is on the stack. It was seen only with several simulators running at once, and
is far rarer on an iPhone. The same miscount also follows a device rotation and a fold transition, with
no known fix. The second app sees the message after typing into a secure field on an iPad, with 60 s at
every later step of the test; the cause was not traced there.

**The rule:** type by tapping the on-screen keys (`app.keyboards.keys`, with the `more` and `shift`
controls for digits, symbols and capitals) instead of `typeText`; a character with no key fails the
test. That worked in the app armador came from, and it is weaker than it sounds: the host was short of
memory in those rounds. The second app's session reports the stall fixed the same way, its iOS test
helpers tapping the on-screen keys: three iPad runs in a row then passed every test, the ones that type
into a secure field among them, and its iPhone and Mac runs passed too.

### An erased simulator's first keyboard shows the slide-to-type introduction — it swallows the test's first typing
Seen in the app armador came from, not observed by armador. The facts below are that app's session's report.

**The trap:** after a simulator is erased, the first time its keyboard comes up it is covered by the
slide-to-type introduction, and the introduction swallows the first typing of a UI test. The panel is in
the app's own accessibility tree, not the system's: a view with the identifier
`UIContinuousPathIntroductionView` inside the keyboard's `UIInputSetHostView`, holding one `UIButton`
("Continue", no identifier). The keys stay in the tree, marked visible, behind it, so a list of keys looks
normal while a tap on a key lands on the panel.

**The fix** that app used: its UI-test typing helper dismisses the panel itself.
- Before typing, and again before each tap on a key that changes the keyboard's plane (`more`, `shift`),
  it looks for that identifier anywhere in the app.
- If the panel is there, it taps the panel's one button, found by type and not by its English label, waits
  up to 5 seconds for the panel to go, and records an XCTest activity.
- When a plane change still fails, the error says whether the panel covers the keys.
- There is no fallback to `typeText` and no second tap of a key.

Confirmed in that app's CI, reported by its session: on an iPhone simulator erased before the run, the
helper logged that the introduction covered the keys and was dismissed, and the typing test passed.

**Not used, and why:**
- `addUIInterruptionMonitor`: the tap on the key went through and only the keys did not change, so XCTest's
  interruption check most likely found nothing (inferred, not shown); and a monitor covers only the class
  that registers it.
- Resetting `DidShowContinuousPathIntroduction` in `com.apple.keyboard.preferences` with
  `simctl spawn … defaults write`: it showed the panel once on a hand launch but not in the next test run,
  so that preference is not the only condition.

### A wait on `isHittable` can fail while the element is being replaced
Seen in the app armador came from, not observed by armador. The facts below are that app's session's report.

**The trap:** a test waits on an element's `isHittable`, and the wait can fail the test at a moment when
the element is being replaced. An element being replaced reads a frame of infinite origin and zero size,
and asking `isHittable` then records "Activation point invalid" as a test failure instead of returning
false.

**The fix** that app used: a wait that asks `isHittable` only once the element's frame is settled. Each
check:
- reads `exists` first, because a snapshot of a missing element retries for about 3 seconds before it
  throws;
- then reads the frame from `snapshot()`;
- asks `isHittable` only when the frame is finite, not empty, inside the window, and equal to the frame
  read about a second earlier.

The tests that had failed this way were green in two CI runs in a row, reported by that app's session.

**Cost and limit:** a control that is ready at once still pays that second. The wait narrows the race and
does not close it: an element replaced between a check's frame read and its hittability read still fails.

**A separate case:** a control that exists before it is drawn, under a loading state with a valid frame,
needed only a plain condition wait on hittability.

**Where it did not help:** a step where the keyboard stayed up after a `typeText` Return. The settle wait
ran its full 15 seconds and the step still failed. That case has no recorded fix.

### XCTest's typing makes iPadOS report a physical keyboard — the software keyboard is no signal to wait on
Seen in the app armador came from, not observed by armador. It extends the entry above on typing on the
iPad simulator.

**The trap:** typing through XCTest makes iPadOS report a physical keyboard, so the on-screen keyboard is
not there to see. The software keyboard is therefore not a signal a test can wait on.

**The rule:** a test on the iPad does not wait for the software keyboard.

### A test cut off by its time allowance skips its teardown — the device keeps what the test changed
Reported by an app, not observed by armador: the app armador came from saw it on a UI run.

**The trap:** `armador test` runs every test under a time allowance: without a test plan it passes
`-test-timeouts-enabled YES`, `-default-test-execution-time-allowance 120` and
`-maximum-test-execution-time-allowance 300` (the defaults of `--default-allowance` and
`--max-allowance`); with `-testPlan` the plan's `testTimeoutsEnabled`,
`defaultTestExecutionTimeAllowance` and `maximumTestExecutionTimeAllowance` apply, which every plan
sets to the same values ([conventions § 4.3](app-conventions.md#43-the-tuning-every-plan-carries)),
and a typed flag overrides them. A test the allowance stops does not run its teardown: in that app a
UI test cut off this way left the device in landscape, and three later tests failed.

**The rule:** state a test changes on the device (the orientation, the iPhone Duo's hinge, a
permission, a setting) is reset at the start of the next test or suite, not only in teardown.

### A test scheme that mixes platforms builds them all — a macOS run builds the iOS and watch targets, an iOS run the Mac host
Reported by an app, not observed by armador: the second app saw it with its shared tests scheme.

**The trap:** with a test scheme whose targets span platforms, a run for a macOS destination also
builds the scheme's iOS-only and watch-only targets, and an iOS run builds the Mac host app. Its
watch run showed the same: a `UITests` plan run on the watch tested only the watch target, while
xcodebuild built the whole tests scheme's build action. A scheme-wide build-for-testing off iOS builds
the iOS-only targets as an iPhone slice, which can fail to link
([`../specs/build-and-commands.md`](../specs/build-and-commands.md) § Build once, test elsewhere).

**What follows:** every run of such a scheme pays for building the other platforms' targets; read a
slow or failed build for a target of another platform than the run's as this, not as the run's own.

### Record MISSING snapshot refs (`record=missing`), never blanket `record=all` — it launders regressions into the golden file
**The trap:** `--record-snapshots all` overwrites **every** reference in the run with the current render,
so a regression becomes the new expected output and the test is green forever.

**The rule:** record `missing` only — a new test via `armador snapshot-record`, which writes absent
references and verifies the rest. To update an existing reference on purpose, delete that one PNG and
record missing, then open the image before committing. armador sets the library's
`TEST_RUNNER_SNAPSHOT_TESTING_RECORD` from the flag; never export it.

### macOS snapshots fail in bulk on a Mac whose main display has a scale of 1
**The trap:** a single-resolution main display (one pixel per point) can make Mac snapshots fail against
references recorded in 2x pixels: the content is the same and the picture is blurred. It looks like a
rendering regression or a font change; it is the display.

**What was reported, by an app's session:** with a virtual display of 2016 x 1024 at single resolution as
the Mac's only display, `armador test-preflight` said ok and the macOS Snapshot plan then failed most of
its tests; on the built-in display the same plan passed. armador has not reproduced it. **What armador**
**read itself:** a built-in Retina display's mode (`CGDisplayCopyDisplayMode`) gives 2056 points and 4112
pixels across, a scale of 2. What the same call answers for a virtual display has not been seen.

**The rule:** `armador test` reads the main display's scale before a macOS snapshot run, recording runs
included, and at a scale of 1 prints a warning that starts
`⚠︎ preflight: the main display's scale is 1, one pixel per point — the run goes on` (`MacSnapshotPreflight`).
When snapshots then fail in bulk, connect a Retina display, or select a 2x resolution, make it the main
display and run again before reading the failures as a regression. Do not keep a reference recorded on such
a display unless it was checked: a blurred picture would become the reference. A scale that cannot be read
is a warning too. A UI run gets neither, since it compares no pixels.

**Why it is a warning and not a stop:** the check rests on that one report from one virtual display; an app
may draw its pictures at 2x whatever the display, and then nothing is blurred; and what a CI Mac's display
reports is not known, so a stop could refuse a Mac where the snapshots pass.

### macOS snapshots drift by a few hundred px between the record host and a CI runner on IDENTICAL macOS+Xcode — `precision: 1` cannot survive it
A macOS snapshot can fail on a CI runner while passing on the record host with the same macOS and Xcode
builds and a byte-identical reference (attachment PNG hashes differ only by re-encoding — never conclude
"reference drift" from a checksum): a hundred-odd pixels of stroke antialiasing differ between GPUs.
Re-recording only moves the red to the other machine. **Rule:** a central `precision: 0.999` pixel-count
budget, set once per capture helper, with `perceptualPrecision` unchanged. It is a jitter budget: a
snapshot that still fails at 0.999 is structural and gets fixed, never widened; and a count cannot see an
element smaller than the budget, so guard such an element structurally. **Telling drift from a
regression:** antialiasing drift sits at pixel-match ≥ 0.9999 with the worst perceptual value near the
bar, while a layout change is far coarser — then open the attachments, because when numbers and images
disagree, the images win. Extract them from the `.xcresult` with
`xcrun xcresulttool export attachments --path <bundle> --output-path <dir> --test-id "<Suite/test(args:)>"`.

### xcsift's `-c` produced NO coverage from an xcodebuild log and cost ~14 s per suite — its reader is SwiftPM-only
**The trap:** `xcsift -c` over a saved `build/xcodebuild-*.log` never emits a `coverage` block and spends
seconds walking the tree for a SwiftPM `.build/` layout an xcodebuild run lacks; `--coverage-path` at the
`.profdata` or the `.xcresult` does not help. Its coverage reader is SwiftPM-only here.

**The rule:** `TestInvocation.xcsiftArguments` passes no `-c`, and the test tasks report no coverage. If
coverage is wanted, read the `.xcresult` with `xcrun xccov view --report --json`. The post-pass uses
`--slow-threshold` (armador's `--slow-threshold <seconds>`), which works on raw logs.

### xcsift's `--xcbeautify` on RAW xcodebuild output invents a "Test did not complete" failure
**The trap (xcsift as pinned in `mise.toml`):** in `--xcbeautify` mode xcsift treats every line starting
`✔ ` as an xcbeautify pass — and Swift Testing prints `✔ Test "X" passed after …`. So on a log with
`** TEST FAILED **` the last Swift Testing test to start is reported as "Test did not complete (possible
crash or timeout)" though the `.xcresult` has it passed, and green runs over-count `passed_tests`. Real
xcbeautify output does not trigger it: xcbeautify rewrites the line as `✔ "X" (0.4 seconds)` and drops
the `✔ Test run with …` summary, and xcsift counts that correctly. So this is a misuse of the flag, not an
upstream bug. Repro:

```sh
printf '%s\n' '◇ Test "X" started.' '✔ Test "X" passed after 0.4 seconds.' '** TEST FAILED **' \
  | xcsift --xcbeautify -f toon     # failed_tests: 1; without the flag: 0
```

**The rule:** pass `--xcbeautify` only when the input really is formatted. armador feeds xcsift raw
output on every route — test lanes tee raw xcodebuild, and `armador build` runs `tuist xcodebuild` with
`--verbose` (`BuildInvocation.tuistOptions`), which bypasses Tuist's formatter — so neither
`TestInvocation` nor `BuildInvocation` passes it.

### xcsift's `status` is NOT the run's verdict — it disagrees with armador's exit code in both directions
**The trap (xcsift as pinned in `mise.toml`):**
- **A retry-rescued run reads `failed`** — the failed attempt stays in the log.
- **A log cut short mid-test by a kill reads `success`** — no failure is in it yet (cut during the build:
  `incomplete`).
- **Per-test durations exist only above `--slow-threshold`** — there is no all-tests timing table, so
  anything needing a test's duration runs xcsift with a threshold at or below its own cut.
- **With `GITHUB_ACTIONS=true` it appends `::error`/`::notice` lines** after the output, so `-f json` read
  on a GitHub runner has trailing non-JSON lines.

**The rule:** never quote xcsift's `status`, counts or failed list as the lane's result. The run summary's
status is armador's (`TestLaneStatus`, from the exit code), its counts come from the `.xcresult`, and
`XcsiftTestReport` strips the annotation lines and treats every field as optional. xcsift still feeds the
build-error list, the near-allowance warning and the slow tests, each labelled as its reading of the log.

### xcsift's closing block can say `failed_tests: 0` on a failed run
**The trap (xcsift as pinned in `mise.toml`):** xcsift counts a
`Test case '<test>' failed on '<device>' (<n> seconds)` line only when `Test case` starts the line. A
parallel run on simulator clones interleaves the output of several processes, so a result line can arrive
with a leading space or with another process's text glued before it, and then xcsift counts nothing. A
red run (exit 65, three failed tests in the `.xcresult`) can so close on `status: failed` with
`failed_tests: 0`. Fed one clone-form failure line in each shape after a `Test Suite 'All tests' started`
header and before `** TEST FAILED **`, `xcsift -w -f toon` counts:

| Line shape | 1.7.4 | 1.7.6 |
|---|---|---|
| starts the line | 1 | 1 |
| wrapped in a terminal colour sequence | 0 | 1 |
| a leading space | 0 | 0 |
| another line's text glued before it | 0 | 0 |

**Where the lines stand matters too.** A parallel run on clones prints its result lines after
`** TEST SUCCEEDED **` or `** TEST FAILED **`, in a block that opens with `Testing started`; before the
marker it prints none. xcsift reads and counts them there, so a log cut at the marker gives it
`failed_tests: 0` and no `passed_tests` on any parallel run. armador cuts the log there to keep Tuist's
debug lines out, and lets the block's own lines through
([`../specs/build-and-commands.md`](../specs/build-and-commands.md) § *On `armador test`*). Anything else
that feeds xcsift a parallel run's log must not stop at the marker.

**The rule:** read the counts from the result bundle. After xcsift's block and the summary paths,
`armador test` prints `▶ results (result bundle): N passed · N failed · N skipped` and the failed tests'
names: that line is the figure to trust. When xcsift's failed count differs from the bundle's it also
prints `⚠︎ xcsift counted N failed tests; the result bundle records M`, which marks a run where the TOON
block is wrong ([`../specs/build-and-commands.md`](../specs/build-and-commands.md) § After every run).
`XcsiftCloneFailureTests` pins the shapes xcsift counts, before the marker and after it.
