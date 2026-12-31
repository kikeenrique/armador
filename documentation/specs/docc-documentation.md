# DocC documentation

How armador builds, checks and publishes an app's in-source documentation: the catalog layout it
expects, the house standard a module's catalog is held to, the Mermaid diagram pipeline, and the
subcommands that render and validate it. Every command and flag is listed in
[`../reference/commands.md`](../reference/commands.md) § Docs & diagrams.

## Layout

armador expects a Tuist project whose modules sit under the modules folder (the common parent of the
module folders in `build/armador.json`, `Projects` by default); a Swift package's check reads its
targets instead (§ A Swift package). Each module carries a `.docc`
catalog **inside its `Sources/`** (Tuist discovers it there), and its Mermaid sources in a sibling
`Sources/Diagrams/` folder:

```
Projects/<Module>/Sources/
├── <Module>.docc/
│   ├── <Module>.md          # landing page
│   ├── <Concept>.md         # concept articles
│   └── Resources/           # rendered diagram PNGs (generated)
└── Diagrams/
    └── <operation>-flow.mmd # Mermaid sources (committed)
```

`armador docs --check` finds the catalogs as directories named `*.docc` at most three levels below
the modules folder, so a module without one is not checked at all. Each catalog's module is its directory
name without `.docc`. A Swift package nested in the app's repository has its own catalogs judged too
(§ A Swift package nested in an app).

All public types, methods and properties carry `///` doc comments, using `> Note:` and `> Important:`
callouts for gotchas.

Generated DocC output goes to `documentation/docc/` in the app, which the app keeps out of git.

## Tasks

The subcommands, as an app's mise tasks usually wrap them:

```bash
armador diagrams                 # render every module's .mmd → the sibling .docc/Resources/*.png
armador diagrams <Module>        # one module
armador diagrams --list          # the modules that have diagram sources
armador modules-graph            # Tuist's module graph → <app module>.docc/Resources/modules-graph.png

armador docs                     # build the merged archive of every module with a catalog
armador docs --articles-only     # skip symbol-graph compilation (fast)
armador docs --clean             # delete the previous output first
armador docs --check             # VALIDATE every catalog, warnings as errors
armador docs --check <Module>    # validate one module (fast: the edit loop's form)

armador docs-serve               # preview the merged archive locally
armador docs-export              # static site → documentation/docc/site/ (root base path)
armador docs-export /<base>      # static site under /<base>/
armador docs-setup               # one-time: warm the Tuist binary cache for faster doc builds
```

`armador docs` renders nothing itself: an app that wants the images current makes its `docs` task
depend on its `diagrams` and `modules-graph` tasks, and its `docs-export` task on `docs`, as mise
`depends`. Every argument list, path, line and the check's verdict is an ArmadorCore type with logic
tests (`DocsOptions`, `DocsCatalogs`, `DocsCheckInvocation`, `DocsCheckLog`, `DocsCheckVerdict`,
`DocsCheckPlan`, `DocsNestedPackage`, `DocsNestedDocc`, `DocsBuildInvocation`, `DocsExportInvocation`,
`DocsServeInvocation`, `DocsSetupInvocation`). How they behave:

- **Arguments** are read by hand: `--articles-only`, `--clean` and `--check` anywhere; any other `--`
  flag is ignored, never refused; any other argument names the module `--check` judges, the last one
  winning.
- **Before anything**, `docs` resolves the pinned Xcode (`XCODE_VERSION`) and requires
  `xcrun --find docc` (missing: an error, exit 1). `--clean` then deletes the merged archive,
  `documentation/docc/site` and `build/docc`.
- **Every docbuild** names the workspace explicitly (auto-detection breaks when a stray
  `Manifests.xcworkspace` from `tuist edit` is present) and builds for `generic/platform=iOS Simulator`.
- **The full build** doc-builds the workspace scheme (`<app>-Workspace`, `<app>` being the default
  scheme) into `build/docc` with xcodebuild directly, its output captured. When the gathered facts hold
  a project scheme of that same name, the scheme is passed as `<app>-Workspace (<app> Workspace)`, so
  that it names the workspace's (`DocsBuildInvocation.workspaceScheme(in:)`;
  [the gotchas](../reference/gotchas.md) § *Xcode lists a scheme with its container's name in*
  *parentheses in some workspaces only*). A failure prints xcsift's TOON summary of that output and
  exits 1. The archives of the modules with a catalog are merged. `build/docc` is a DerivedData of its
  own because the archives are read back from its `Build/Products` without asking xcodebuild where they
  went, and `--clean` deletes it as a whole.
  **`--articles-only`** runs `xcrun docc convert` on every catalog at once, each one's output in
  `documentation/docc/logs/<Module>.log` (a `Converted:` line per success, a `Note:` line counting the
  non-empty logs). Both end in `xcrun docc merge … --synthesized-landing-page-name <app>` into
  `documentation/docc/merged.doccarchive` (`Merged <n> modules → …`; a failed merge exits with docc's
  code). armador creates that folder first when it is missing, because `docc merge` does not
  (`DocsLayout.prepareMergedArchive(root:fileManager:)`).
- **Output.** Status lines carry armador's UTC stamp; the indented diagnostics, error lines and log
  tail under a failed `--check` module and xcsift's summary print raw. Each docbuild's command line is
  echoed on stderr.
- **`docs-export`** replaces the site with `xcrun docc process-archive transform-for-static-hosting`
  under the given base path (default `/`) and prints docc's output only when it fails, exiting with
  docc's code. **`docs-serve`** exits 1 when there is no merged archive; otherwise it runs a small
  Python server on `$PORT` (default 8000) that redirects `/` to `/documentation`, falls back to
  `index.html` and sends no-cache headers. **`docs-setup`** runs
  `tuist cache warm --cache-profile only-external`, then `tuist generate --no-open`.
- **`diagrams`** needs `mmdr` on PATH (exit 1 without it). It renders each `.mmd` under a module's
  `Sources/` to `<name>.png` in the `Resources/` of the `.docc` catalog of the nearest enclosing
  `Sources/`. **`modules-graph`** runs `tuist graph` without test targets or external dependencies and
  keeps the picture as `modules-graph.png` in the app module's catalog (the app target the
  default scheme builds, default `Application`).

**Run `armador docs --check` before pushing a rename or a doc change**: it fails on orphaned
references, ambiguous links and missing diagrams, which is exactly what a rename breaks.

### What `--check` judges

Each module's scheme is doc-built into a clean `build/docc-check`, deleted before the first module,
because an incremental docbuild caches warnings and would pass falsely. The scheme is the module's own
name, except the app's module (the default scheme's app target, default `Application`), whose scheme
carries the app's name. A module fails on either
of two things:

- a DocC diagnostic under `<modules folder>/<Module>/`: its catalog or its own `///` comments. A scheme build
  also doc-builds the module's dependencies; their diagnostics are filtered out so one module's
  warning does not cascade under every dependent.
- a non-zero `xcodebuild` exit with no such diagnostic (a missing scheme, an ambiguous container, a
  dependency's documentation step failing). The check prints the log's `error:` lines, then its tail.

Every module is checked before the command exits; it ends with `DocC check FAILED:` and the failed
modules' names (exit 1), or with `DocC check passed — warnings-clean:` and the judged modules' names.
A check that judged no module ends with `DocC check passed — nothing judged: no module has a catalog.`,
so a pass on nothing never reads as a clean one.

### A Swift package

In a Swift package (`ProjectKind`), `docs --check` is the one `docs` form that runs; any other stops
with one `✗` line, exit 1, before anything is cleaned or built, because the merged archive is built
only for an app. The check reads the modules from the gathered package (`build/armador.json`), not
from a modules folder (ArmadorCore `DocsPackageModules`):

- **The modules** are the package's `regular` and `executable` targets, in the manifest's order; a
  test or plugin target is none. A module's catalog is the `*.docc` directory, at most three levels
  deep, in the target's own folder (`Sources/<Target>/<Target>.docc` by SwiftPM's default).
- **The scheme** is the target's name when a product of that name exists, which is the scheme Xcode
  generates for a package's product; any other target builds through the package's own scheme,
  `<package>-Package`.
- **The docbuild** runs at the package root with no workspace, for `generic/platform=macOS`, into the
  same clean `build/docc-check`, with the same per-target warnings-as-errors settings and
  `DOCC_SKIP_TARGETS` as an app's
  (`DocsCheckInvocation.packageXcodebuildArguments(scheme:derivedDataPath:skipTargets:)`). A symbol
  compiled only for another platform is absent from the graph it resolves against.
- **The verdict** is the app's, with the target's folder in place of `<modules folder>/<Module>/`: its
  own diagnostics, then a failed build with none (`DocsCheckVerdict(folder:log:exitStatus:)`).
- **A module without a catalog** is not checked, as in an app; a full check names those modules in one
  line, `– not checked, no catalog: <modules>`, which changes no exit status. `docs --check <Module>`
  judges the named target whether it has a catalog or not, and stops with a `✗` line, exit 1, when the
  package has no library or executable target of that name.

The Xcode comes from `DEVELOPER_DIR`, as for an app (`ToolchainEnvironment`): a package that pins no
Xcode in `mise.toml` sets it in the untracked `.env.local`, or the command stops before building.
armador's own repository is a package that pins it: `XCODE_VERSION` is in its `mise.toml`,
`armador xcode-pin` writes the path into `.env.local`, and the check is its task
`mise run docs --check`, which its CI runs too. Its `[env]` names `Subprocess`,
`BagbutikAppStore` and `BagbutikGameCenter` in `DOCC_SKIP_TARGETS`: those dependencies' documentation links symbols they do not declare.

### A Swift package nested in an app

A Swift package at the first level of an app's repository (a folder holding a `Package.swift`, apart
from the `Tuist/` folder and the `build`, `.build`, `Derived` and `tmp` folders: ArmadorCore
`NestedPackages`) is judged after the app's own modules. xcodebuild cannot doc-build it: the app's
generated workspace lists no scheme for the package's modules, because Tuist maps them as framework
targets the app depends on, and xcodebuild started in the package's folder builds the Xcode project
Tuist generates there for a local package, not the package (see
[`gotchas.md`](../reference/gotchas.md), *xcodebuild in a folder with both a `Package.swift` and an
Xcode project builds the project*). So each package is built with `swift package` and each module
converted with `docc convert` (ArmadorCore `DocsNestedPackage`, `DocsNestedDocc`, `DocsCheckPlan`):

- **The modules** are read with `swift package dump-package` on the package's folder; a package that
  cannot be read stops the check with one `✗` line, exit 1. Each target's folder and catalog are made
  repository-relative (`<package>/<path>`), and the modules and catalogs are those of § A Swift
  package, on those folders.
- **The build** runs once per package:
  `swift package --package-path <package> dump-symbol-graph --minimum-access-level public` builds it
  for the host Mac and writes each of its modules' symbol graphs, `<Module>.symbols.json` and `<Module>@<Other>.symbols.json`, into a folder under the
  package's `.build`. The folder's place differs between SwiftPM versions and build systems
  (`.build/out/symbolgraph` in one setup, `.build/<triple>/symbolgraph` in others), so it is taken
  from the command's `Files written to <folder>` line on its standard output, and otherwise from the
  first of those places that exists. No DocC plugin is needed in the package.
- **Each judged module** gets its own graphs copied into a folder of its own,
  `build/docc-check/<package>/symbol-graphs/<Module>` under the repository's root. Then
  `xcrun docc convert` runs on the module's catalog with `--fallback-display-name <Module>`,
  `--fallback-bundle-identifier docc-check.<Module>`, `--additional-symbol-graph-dir` on that folder,
  `--output-path build/docc-check/<package>/<Module>.doccarchive` and `--warnings-as-errors`. Only the
  module's own graphs reach DocC, so a dependency's documentation is never judged and
  `DOCC_SKIP_TARGETS` plays no part here. The whole `build/docc-check` is deleted before the first
  module.
- **The verdict**: `ok` when `docc convert` exits 0; otherwise `FAILED`, with every line DocC printed
  under it, since each one is the module's own. A package whose `dump-symbol-graph` fails (it does not
  build for the Mac) fails each of its judged modules with the result
  `FAILED (its package does not build for the Mac: …)`, and shows the build's error lines and last
  lines once, under the first module.
- **A nested module without a catalog** is not judged, and is not named; an app with no catalog in its
  modules or in a nested package passes on the line that says nothing was judged.
  `docs --check <Module>` naming a nested package's module judges it through its package, whether it has
  a catalog or not (without one, DocC judges its symbols' documentation comments alone); any other name
  goes through the workspace.

### Third-party catalogs are not held to warnings-as-errors

`--warnings-as-errors` is scoped by target name, not passed as a flat `OTHER_DOCC_FLAGS`: a
command-line build setting reaches every target in the build, and a dependency whose catalog is not
warnings-clean would fail the whole docbuild before the module under check is judged. The check
resolves `OTHER_DOCC_FLAGS` per target through a `<NAME>_DOCC_MODE_<TARGET_NAME>` build setting, where
`<NAME>` is the default scheme's name in capitals so the setting cannot collide with one of a
dependency's. A target without a mode is `STRICT` (`--warnings-as-errors`); the named third-party
targets are `LENIENT`, so they still compile their documentation and only their warnings stop being
fatal.

The list is the app's configuration, not armador's: the app's `mise.toml` `[env]` sets
`DOCC_SKIP_TARGETS` to the target names, comma-separated (spaces around a comma are trimmed, empty
entries dropped), for example `DOCC_SKIP_TARGETS = "XMLCoder, ZIPFoundation"`. Unset or empty, no target
is exempt and every catalog in the build is held to warnings-as-errors. armador reads it in
`DocsCheckInvocation.skipTargets(environment:)`, a pure function pinned by logic tests. Name a target
only when its DocC is red for reasons outside the app's repository (undocumented or misnamed parameters,
unresolvable symbol links, stale disambiguation hashes in its own sources), and say why in a comment
beside the entry; never name one of the app's own.

The list only bites on a **from-source** generation (`tuist generate --no-open --cache-profile none`).
A project generated with its externals from the binary cache, the default, links prebuilt frameworks
and builds no dependency documentation at all.

Proving the check bites: a deliberately broken symbol link in a catalog (a Topics entry naming a
symbol that does not exist) reds that module with `error: '<Name>' doesn't exist at '/<Module>'`.

## Module DocC standard

`armador docs --check <Module>` enforces this (the build fails on any DocC warning):

- **Landing page** (`<Module>.md`): an Overview, an Architecture section embedding a rendered diagram,
  and a **Topics** section curating *every* public symbol, with no uncurated public API.
- **Concept articles** for the non-obvious parts, linked with `<doc:…>` from the landing page. A Topics
  `### heading` never has the same name as an article: the `<doc:Name>` link then resolves ambiguously.
- **`sequenceDiagram` flows** (`Sources/Diagrams/<operation>-flow.mmd`) for the runtime behaviour that
  carries the design; structural views can be `erDiagram` or `flowchart`.
- **Symbol links must resolve**: use \`\`Type/case(\_:)\`\` for enum cases with payloads, and never
  link a `private` symbol (it is not in the doc graph).
- **A public member a module adds to another module's type** is in the module's own graph under that
  module's name: \`\`SwiftUICore/View/someModifier(\_:)\`\` (a bare `View/…` path resolves nowhere).
  The landing page can link it from prose; DocC files it under its generated *Extended Modules*
  section.
- **The check builds for the iOS Simulator only**, so a symbol compiled only for visionOS or macOS is
  absent from the graph it resolves against: name it as a code literal, never a symbol link.
- **A symbol link resolves only against the module's own public symbol graph.** An internal symbol,
  another module's symbol, a platform-excluded source and a Topics entry for an internal type are
  absent from it, so each is written as a plain code literal or prose.
- **Reference decision records by repository-relative path** (`documentation/decisions/NNNN-*.md`) or
  plain text, **never** a `github.com` URL.
- **Warnings-clean**: `armador docs --check <Module>` passes.

## Adding a new diagram

1. Create the `.mmd` in `Projects/<Module>/Sources/Diagrams/`.
2. Reference it from a `.docc` page with no extension: `![Alt text](diagram-name)`.
3. Run `armador diagrams <Module>` (or the app's task over it) to render the PNG into the sibling
   `<Module>.docc/Resources/`.

House convention: prefer `sequenceDiagram` for runtime flows, named `<operation>-flow.mmd`.

**Renderer limits (mmdr):** it panics on `rect rgb()` blocks and on deeply nested `alt`/`else`; avoid
both. Below the panic it draws several constructs wrongly without any error, so **read the rendered PNG
of every diagram added or changed**:

- **`sequenceDiagram` blocks.** `alt`/`else` and `par` misplace their guards, labels and frames even at
  one level of nesting. Keep a block's labels short, and state concurrency in the article's text
  rather than in a `par`.
- **Notes.** A `Note` at a block boundary (directly before or after a block such as `alt` or `opt`)
  or as the only content of a branch breaks the layout. Give every branch at least one message.
- **Branch labels that wrap** slide below their arrows. Keep each label to one short line.
- **Self-messages** (`A->>A`) misplace their labels. Draw the self-step as a `Note over A` instead.
- **Participant names** longer than about 24 characters overflow their box. Give a long type name a
  shorter display name (`participant VM as <short name>`).
- **`stateDiagram-v2`** renders flat machines and drops composite (nested) states **silently**. Keep a
  machine flat; `direction LR` with short labels and few back-edges is clean, `direction TB` tangles.
  A transition left off the picture goes in a table under it.
- **`classDiagram`** with many dependency arrows into one class (a view model depending on a dozen
  protocols) tangles into an unreadable picture. Use a table instead and say so on the page.

## Adding a new module's `.docc` catalog

1. Create `Projects/<Module>/Sources/<Module>.docc/` with a landing page `<Module>.md`.
2. Add any diagrams under `Sources/Diagrams/`.
3. `tuist generate --no-open` (Tuist discovers a `.docc` inside `Sources/`).
4. `armador diagrams <Module>`, then `armador docs --check <Module>` to verify.

## Decision records in DocC

Decision records come in two tiers: one scoped to a module lives in that module's own catalog, as an
article; one that crosses modules lives in `documentation/decisions/`. The app's decisions index lists
both.

## Related

- [`../ways-of-working.md`](../ways-of-working.md): where a new doc goes, and how decision records are
  written.
- The shared way of working (`Support/wow.md`) § Docs: what each docs folder holds.
