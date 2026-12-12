# ADR-0001: Multiplatform snapshot testing — one target per module, a platform-neutral canvas façade

> Imported from the app repository armador was extracted from; "ExampleApp" stands for that app.
> Later changes are recorded in this repository's own documents.

**Status:** Accepted (2026-07-19 — all phases implemented; endpoint revised, see the note below)
**Date:** 2026-07-18

> **Implementation status (2026-07-19).** Phase 0 done (including the iOS-drift go/no-go — GREEN, no
> reference drift from the fork). Phases 1–2 done. **Phase 3 done, with its follow-ups: the off-iOS record
> path routes through the host-less `ExampleApp-Snapshot` scheme, a macOS CI leg runs in both services, and
> all remaining `.fixed`/`.sizeThatFits` component suites are migrated to the cross-platform canvas.**
> **Endpoint REVISED (2026-07-19):** the original "make `SnapshotDevice` internal, façade the *only* public
> entry" goal does **not** fit reality — ~8 iOS **device/shell** suites (iPad regular chrome, compact-width
> map shell, landscape, sheet-detent math) legitimately need the iOS **device matrix** (`SnapshotDevice`'s
> `compactDevices`/`regularDevices`/`panelDevices` collections + per-device `config`/`renderTraits`/size),
> which the cross-platform component/window canvases can't express. So there are **two sanctioned public
> entries**: `SnapshotCanvas` (cross-platform component/window canvases) **and** `SnapshotDevice` (the
> iOS-device-matrix canvas). `SnapshotDevice` **stays public**; this ADR is Accepted on the shipped
> architecture. Per-suite visionOS exclusions surfaced (documented in the gotchas): a `Toggle` aborts the
> host-less visionOS render (UISwitch); some opaque-card content and one whole panel family render
> blank host-less.
> The living detail was kept in the app's implementation plan and test-coverage roadmap. Where the shipped
> API diverged from the sketch below:
> - The cross-platform component surface is a **`SnapshotCanvas.component(width:height:)`** factory
>   (backed by a `Layout.fixed` enum case), called per-assertion — **not** the `componentTrack`
>   array/`@Test(arguments:)` shape sketched here. Size is per-call, slug is the bare platform
>   (`-ios`/`-macos`/`-visionos`), scale pinned iOS @3× / visionOS·macOS @2×.
> - Component **colour scheme rides the view** (`.environment(\.colorScheme, …)`), so macOS component
>   canvases set **no `NSAppearance`** (NSHostingView honors `\.colorScheme`). The `NSAppearance`-carrying
>   macOS *window* canvases sketched below were not needed for the component migration and were dropped.
> - Real per-platform exclusions surfaced: `PhotoViewer` is `#if os(iOS) || os(macOS)` (it was
>   `#if canImport(UIKit)` on the mistaken grounds of being "UIImage-based"; it takes a `PlatformImage`),
>   `GlassIconButton` is `#if os(iOS) || os(macOS)` (`GlassEffectContainer` unavailable on visionOS).
>   Component-level glass otherwise renders fine on visionOS (the empty-glass trap found in Phase 2 was
>   specific to one full-window glass screen).

## Context

Product code is **multiplatform per module**: one framework target, four destinations
(`[.iPhone, .iPad, .mac, .appleVision]`, `Module.destinations`). Snapshot tests do **not** mirror
that today — every `<Module>SnapshotTests` target is iOS-only (`[.iPhone, .iPad]`, iOS 26), so:

- **macOS** (the `macOSAdopted` modules ship native `.mac`) has **zero** snapshot coverage.
- **visionOS** is a **proxy**: `SnapshotDevice.visionOSWindow` is a 720×900 `.pad`-idiom
  `ViewImageConfig` rendered on the **iOS host**, not a visionOS render. Three suites depend on it.

The fork of `swift-snapshot-testing` (revision `aa208402`, = 1.19.3 + a visionOS platform declaration
+ a macOS SwiftUI→`NSImage` strategy, adopted in the preceding commit) removes the library blockers.
With macOS coverage arriving next, the question is the **testing architecture**, decided now
while it is still foundational rather than retrofitted per platform.

Three forces make this non-trivial — a naïve "add destinations and re-record" fails on all three:

1. **The library surface diverges by platform.** iOS/visionOS render SwiftUI through
   `.image(layout:traits:)` over a `ViewImageConfig` → `UIImage`. macOS uses the fork's separate
   `.image(precision:perceptualPrecision:layout:appearance:scale:)` → `NSImage`, whose
   `SwiftUISnapshotLayout` has **only** `.fixed`/`.sizeThatFits` there (the `.device(config:)` case is
   compiled out on macOS; `ViewImageConfig` does not exist). So `SnapshotDevice` — built entirely on
   `ViewImageConfig` + `UITraitCollection` — **cannot** be the universal abstraction.
2. **Platform APIs are compile-time-exclusive.** `ViewImageConfig.iPhone17Pro` does not exist on
   macOS; `NSAppearance` does not exist on iOS. A suite mentioning either must be excluded at
   **compile time** (`#if`), not skipped at runtime — a Swift Testing `.enabled(if:)` still has to
   compile on every slice.
3. **Widening destinations forces a decision on the whole existing corpus in the same change.** Once
   `<Module>SnapshotTests` builds for all destinations, every suite file is in the bundle on every
   platform slice, and today's ~30 files break three ways:
   - ~10 suites reference `SnapshotDevice` / iPhone-iPad `ViewImageConfig` presets, which are
     `#if os(iOS)` — they **fail to compile** on the macOS/visionOS slices.
   - ~13 `.fixed`/`.sizeThatFits` suites compile on macOS **and** visionOS, run there under their
     native names, and **clobber or red** the recorded iOS `.1.png` references (swift-snapshot-testing
     writes `__Snapshots__/<Suite>/<name>.png` — same suite + same name on two platforms is one file).
   - The visionOS-proxy suites use `.device(config: .visionOSWindow)`. On the visionOS slice the
     repo's 720×900 extension compiles out (`#if os(iOS)`) and the **fork's own**
     `ViewImageConfig.visionOSWindow` (1280×720, the HIG default window) takes over — silently diffing
     a wrong-sized render against the same reference.

## Decision

**One `<Module>SnapshotTests` target per module, building for all product destinations, a
platform-neutral canvas façade in `TestsCoreKit`, and an explicit suite taxonomy that puts every
existing file into one of two shapes — gated single-platform or migrated cross-platform.** There is
deliberately **no** "existing suites are untouched" claim: every suite file gets either a one-line
guard or a façade migration. Concretely:

### 1. `SnapshotCanvas` — the platform-neutral façade (`TestsCoreKit`)

A single type representing "a surface to render on," defined on every platform, resolving to
platform-native data:

- **iOS:** backed by today's `SnapshotDevice` (`ViewImageConfig` + the `renderTraits` scale-pin) —
  kept as an implementation detail. Its `ViewImageConfig` device switch is iOS-only and stays that
  way; it is **not** widened to other platforms.
- **visionOS:** backed by the fork's parametric `ViewImageConfig.visionOSWindow(width:height:)` at
  **720×900** — the app-faithful detail window (`ExampleAppApp` `.defaultSize(720, 900)`), preserving
  the current proxy's intent. Explicitly **not** the fork's 1280×720 default preset: that is the HIG
  generic window, not our surface, and adopting it would silently change every visionOS geometry.
- **macOS:** backed by `size` + `NSAppearance` + `scale`. macOS canvases **must pin `scale:`** —
  `nil` follows the host display's backing scale and makes references machine-dependent.
  `appearance:` gives light/dark via `NSHostingView.appearance`.

Canvases meaningful cross-platform (`.standard`, *tracks* like `.componentTrack`) exist on **all**
platforms and resolve to the platform-appropriate surface. Inherently single-platform canvases
(`.iPhone17Pro`, `.visionWindow`, `.macWindow(.dark)`) exist **only** on their platform, so misuse
fails to compile (the right failure).

**Endpoint (revised 2026-07-19):** the repo's `ViewImageConfig+visionOSWindow` extension was
deleted in Phase 2 (the fork's parametric call replaces it). `SnapshotDevice`, however, **stays public** —
the cross-platform component/window canvases can't express the iOS **device matrix** (per-device
`ViewImageConfig` + traits, `compactDevices`/`regularDevices`/`panelDevices` collections, sheet-detent
metrics) that ~8 device/shell suites genuinely need. So the public surface is **two sanctioned entries**:
`SnapshotCanvas` for cross-platform component/window canvases, `SnapshotDevice` for iOS-device-matrix
suites. There is no indefinite "migrate over time" tail — every *cross-platform* component suite is on the
façade; the device suites are deliberately iOS-device-specific, not a migration backlog.

### 2. `assertSnapshot(of:on:…)` — one call site, platform-dispatched (`TestsCoreKit`)

An overload that hides the `Format` divergence behind an internal `#if`:

```swift
// iOS/visionOS: .image(layout: .device(config: canvas.config), traits: canvas.renderTraits) → UIImage
// macOS:        .image(layout: .fixed(width: canvas.size.width, height: canvas.size.height),
//                      appearance: canvas.appearance, scale: canvas.scale)                   → NSImage
```

The macOS arm maps `canvas.size` → `.fixed(width:height:)` — there is no raw `size:` parameter on the
SwiftUI strategy (that belongs to the `NSView` strategy) and no `.device` case on macOS.

**Reference naming — the exact mechanism.** In the library, the reference identifier is
`sanitizePathComponent(name)` when `named:` is passed, else an auto-incrementing per-test counter;
`sanitizePathComponent` replaces `\W+` with `-`. So the façade:

- names each reference by the canvas's **single short slug**, which is **globally unique across**
  **platforms** (`visionos`, `iphone17pro`, `ipadpro13`, `macos-dark`). Files come out as
  `<test>.<slug>.png` — or `<test>.<base>-<slug>.png` when the test supplies a `base` (dashed, since
  `sanitizePathComponent` turns any `\W` into `-`). No separate platform suffix is appended: the slug
  already identifies the platform, so `<test>.vision-window-visionos.png` would be redundant — it's
  just `<test>.visionos.png`.
- because passing `named:` **disables the counter**, façade suites follow the rule: **one canvas per**
  **(test, `base`) pair** — a distinct `base` when a single test pins more than one view.

One `__Snapshots__/<Suite>/` folder holds every platform's references side by side — no folder split,
no collisions.

### 3. The suite taxonomy — every file is one of two shapes

- **Inherently single-platform suites** (iPhone/iPad shell + chrome + device-matrix suites, the three
  visionOS window suites, future mac shell suites): **one** `#if os(<platform>)` guarding the whole
  file. They keep their **native** reference names — single-platform means no cross-platform
  collision, so the gated iOS suites need **no re-record**. The three visionOS suites migrate off the
  proxy (gate `#if os(visionOS)`, render on the real slice via the façade's 720×900 canvas, delete
  the stale iOS-proxy references) and re-record **once** on a visionOS simulator.
- **Genuinely cross-platform suites** (e.g. the DesignSystem component suites — surfaces that should
  look right on every platform): migrate to `assertSnapshot(of:on:)` over a platform-resolved track,
  **zero `#if`**, one platform-suffixed reference per platform:
  ```swift
  @Test(arguments: SnapshotCanvas.componentTrack)
  func render(_ canvas: SnapshotCanvas) { assertSnapshot(of: view, on: canvas) }
  ```
  These **re-record on iOS too** (the suffix changes the filename) — accepted, because the same
  change buys macOS + visionOS coverage of the design system.

Which of the ~13 `.fixed`/`.sizeThatFits` suites are worth cross-platform coverage vs a plain iOS
gate is a per-suite call made during migration (the plan budgets it as a real task, not a footnote).

### Wiring (the real locations)

- Snapshot target destinations → `[.iPhone, .iPad, .mac, .appleVision]`, deployment multiplatform
  26.0 (`Module+SnapshotTests.swift` / `Module+Target.swift`).
- The **conditioned** `SnapshotTesting` dependency lives only on the `.testsCoreKit` case in
  `Module+Sources.swift` — today `.when([.ios, .visionos])`, widened to include `.macos` in Phase 3.
  The suite targets themselves get `SnapshotTesting` via the **unconditioned** `.external` entries
  reused from `Module+UnitTests.swift` (`snapshotTestDependencies` = `unitTestDependencies`), which
  need no per-platform condition once the fork declares all three platforms.
- `AccessibilitySnapshot` stays `.when([.ios])`; `.accessibilityImage` suites stay `#if os(iOS)` — it
  has no mac/vision slice. The a11y host app (`<Module>AccessibilityHost`) belongs to the separate
  `<Module>AccessibilityTests` targets (`Module+AccessibilityTests.swift`) and is untouched; the
  snapshot targets are already always host-less.
- Stale comments that this change invalidates get updated with it: the `macOSTestAdopted` header in
  `Module+UnitTests.swift` (still says SnapshotTesting has "no visionOS SPM slice") and the library
  blocker prose in `SnapshotDevice.swift`.

### Scheme / CI / record

The `ExampleApp-Snapshot` scheme and the `test-snapshot` / `test-record` / `snapshot-record` mise
tasks are iOS-simulator-only today; they gain **per-destination** runs (visionOS simulator, macOS),
and recording spans **three environments**. macOS references are recorded and verified on the same
macOS version (the fork documents AppKit render drift across OS releases). Two checks stay open until
proven on a real target — see Consequences.

## Alternatives weighed

- **A separate `<Module>VisionSnapshotTests` / `…MacSnapshotTests` target per platform.** Cleanest
  isolation — but it splits the tests by platform when the product code is not split, multiplying
  targets (×3 per module) and duplicating support/schemes. Rejected: the code is one multiplatform
  target; the tests should be too.
- **"Add destinations, leave the suites alone."** Not an option, only a tempting-looking one: ~10
  suites fail to compile off-iOS, ~13 clobber their own iOS references from the mac/visionOS slices,
  and the visionOS proxy silently swaps to the fork's 1280×720 geometry. The corpus-wide
  gate-or-migrate pass is the cost of the decision, stated up front.
- **`SnapshotDevice` widened to cover macOS/visionOS.** Its device switch is `ViewImageConfig`-based
  and `#if os(iOS)`; widening means faking a `ViewImageConfig` on macOS. Rejected; it becomes the
  iOS backing of the façade instead.
- **The fork's default visionOS geometry (1280×720).** It models the generic HIG window, not our
  detail surface; adopting it re-records every visionOS reference against a shape the app never
  shows. Rejected: the façade pins 720×900 via the fork's parametric `visionOSWindow(width:height:)`.
- **Runtime skip (`.enabled(if: os == …)`) instead of `#if`.** Doesn't compile — wrong-platform
  rendering APIs are absent on the slice, not merely inapplicable. Rejected.
- **Per-platform `__Snapshots__` folders.** Splits references by platform (the thing we're avoiding);
  the `named:` suffix keeps one folder. Rejected.

## Consequences

- Snapshots cover **all four platforms from one target set**; adding macOS is additive (a mac backing
  + mac canvases), not a restructuring.
- **visionOS glass *appearance* can't be pixel-snapshotted — but every platform still gets a**
  **reference.** A visionOS glass surface (`SurfaceCard(glass: true)` → `.glassBackgroundEffect`) is
  system-composited *outside* the app render tree, so a 2D capture of it as-is is empty (verified
  2026-07-18; not a size-class/hover/lazy/env bug — all ruled out) — a **false oracle**. Coverage per
  platform is preserved two ways: opaque content snapshots faithfully as-is; glass content opts into the
  snapshot-only `EnvironmentValues.snapshotClearGlass` flag, which renders `SurfaceCard` as a **clear**
  card (content + hairline) so the snapshot pins the **layout** (not the glass look). So the "one
  snapshot per platform" goal holds, with the understood caveat that visionOS glass refs are layout
  proxies. Also: the visionOS host defaults renders to **dark**, so the façade pins `.regular` size
  classes and suites pin `.light` for paper content.
- **One-time corpus migration**: every suite file gets a platform gate or a façade migration (the
  taxonomy pass, budgeted in the plan). Gated iOS suites keep their references byte-for-byte;
  migrated cross-platform suites re-record on iOS too; the three visionOS suites re-record once on a
  real simulator. The iOS-host proxy (`.pad` idiom + `renderTraits` scale hack for visionOS) is
  **retired**.
- **`SnapshotDevice` stays public** (revised 2026-07-19): it is both the iOS backing of `SnapshotCanvas`'s
  device canvases **and** the direct public API for the iOS device/shell suites (device-matrix collections +
  per-device metrics the component/window canvases can't express). `ViewImageConfig+visionOSWindow.swift`
  is deleted in Phase 2 (replaced by the fork's parametric call inside the façade).
- **CI/record cost rises and changes shape** — the snapshot scheme runs per destination, and
  recording requires an iOS sim, a visionOS sim, and a macOS host. Explicit and intended; the cost
  tracks real coverage.
- **Open checks** (tracked in the plan, resolved before the ADR flips to Accepted):
  - Whether a Swift Testing `@Test(arguments:)` with an **empty** argument collection runs zero cases
    and reports green (the "a platform with no canvases self-skips" property). Not verifiable from
    the toolchain source here — an explicit spike.
  - Whether a host-less `.unitTests` bundle for `.mac` is healthy under the shared `settings()` /
    Info.plist (the helper stamps iOS-flavored keys — `UILaunchScreen`, orientations); expected
    harmless on a test bundle, verified when Phase 3 generates.
  - macOS render determinism across machines/OS versions with `scale:` pinned; mitigated by
    recording on the pinned CI macOS version.

## References

- The app's snapshot cross-platform implementation plan (phases and tasks).
- The app's platform-adoption decisions (multiplatform shell strategy, native macOS architecture,
  visionOS architecture) — the decisions this serves.
- `Projects/TestsCoreKit/Sources/Snapshot/` (`SnapshotDevice.swift`,
  `ViewImageConfig+visionOSWindow.swift`), `Tuist/ProjectDescriptionHelpers/Module+SnapshotTests.swift`,
  `Module+Sources.swift`, `Module+UnitTests.swift`, `Module+Target.swift`,
  `Module+AccessibilityTests.swift`.
- Fork API: `Sources/SnapshotTesting/Snapshotting/SwiftUIView.swift` (`SwiftUISnapshotLayout`, the
  macOS SwiftUI→`NSImage` strategy), `Common/View.swift` (`visionOSWindow(width:height:)`),
  `AssertSnapshot.swift` (`named:` vs counter, `sanitizePathComponent`).
