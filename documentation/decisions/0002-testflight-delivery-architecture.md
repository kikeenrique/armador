# ADR-0002: TestFlight delivery architecture — local-first, multi-platform

> Imported from the app repository armador was extracted from; "ExampleApp" stands for that app.
> Later changes are recorded in this repository's own documents.

- **Status:** **Accepted (2026-07-19)** — ratified 2026-07-18; flipped to Accepted when the first
  end-to-end release shipped for **iOS** (→ TestFlight + published GitHub Release). macOS + visionOS
  still to run. See the 2026-07-19 update below for the implementation refinements found while shipping.
- **Date:** 2026-07-18 (accepted 2026-07-19)
- **Deciders:** the app's owner
- **Extends / relates:** the app's multiplatform shell, native macOS and visionOS architecture decisions
  (the four platforms this delivers). How it works:
  [`../specs/testflight-delivery.md`](../specs/testflight-delivery.md).

## Context

The app ships iOS, iPadOS, macOS, and visionOS, but there is **no release (CD) pipeline** — the two CI
services (GitHub Actions, Codemagic) build + test only. We need a repeatable way to archive, sign,
version, upload to TestFlight, and permanently retain builds. The forces shaping the choice:

- **Releases are driven locally** by the developer, not owned by a CI service. Whatever CI does must be
  a thin mirror of the local path, never a divergent second definition.
- The repo rule (the agent instructions' build-system section): **never inline `xcodebuild`** — every
  invocation goes through a single source of truth (today `mise` tasks + `mise/lib/xcode-common.sh`).
- **TestFlight is not archival** — builds expire after ~90 days, so permanent self-storage is required.
- A **new CI line (Xcode Cloud)** is likely, and Xcode Cloud imposes constraints (integer-only build
  numbers; builds the scheme itself rather than our tasks) that the design must not be incompatible with.
- Apple renamed export methods and dropped bitcode; the versioning keys are numeric-only with a field
  ceiling. Every Apple-facing claim in the plan was verified against Apple docs and altool 26.40.1.

## Decision

Build delivery as a **local-first, `mise`-driven pipeline** with these ratified facets:

- **(a) Ownership — local-first; CI is an optional fallback.** Release logic lives in `mise` tasks
  (backed by a Swift CLI, (e)); a tag-triggered CI job, if enabled, calls the *same* tasks. No
  CI-owned, separately-defined release.
- **(b) Platform × distribution type is a matrix, archive-once.** Three archives (iOS universal =
  iPhone+iPad, macOS `.pkg`, visionOS) re-exported per **opt-in** `method` — `app-store-connect` /
  `release-testing` (ad-hoc) / `debugging` (development); `developer-id` available for future macOS
  direct distribution. A typical release exports `app-store` only. The `.xcarchive` is method-agnostic,
  so one archive serves every type via export-time re-signing.
- **(c) Versioning — CalVer marketing + single-integer date-time build.**
  `CFBundleShortVersionString` = `YYYY.MM.MICRO` (`2026.07.100`); `CFBundleVersion` = `YYMMDDHHMM`
  (`2607161430`, UTC). The build number is a **bare integer (no dot)** so Xcode Cloud accepts it, is
  strictly monotonic (satisfies the macOS "always increment across versions" rule), is stateless (no
  shared counter), and fits the ~uint32 field ceiling (2-digit year). We own it —
  `manageAppVersionAndBuildNumber = false`.
- **(d) Upload/retain/storage — retain before upload, permanent per tag.** Upload is an artifact-in
  step via `xcrun altool --upload-package` (not `exportArchive --upload`; only `app-store` type
  uploads). **Retain runs first**: every produced artifact + dSYMs + a manifest are stored permanently
  in a **GitHub Release keyed to the `v` tag** (TestFlight's 90-day expiry makes ASC non-archival), so
  a failed upload never loses a binary.
- **(e) Tooling — a standalone Swift CLI, not shell.** The pipeline is implemented as a
  `swift-argument-parser` executable under `Projects/tools/` (own `Package.swift`), invoked by thin
  `mise` task shims — preserving the "no inline `xcodebuild`, one source of truth" rule while gaining
  typed versioning, a `Codable` manifest, checksums, and Swift Testing coverage. This is intended as
  the **pilot** for migrating the rest of `mise`'s shell tooling (`xcode-common.sh`, `test-common.sh`)
  to Swift; **that broader migration is a separate decision and will get its own ADR when undertaken** —
  it is not ratified here.

## Alternatives weighed

- **CI-owned release (a tag job owns delivery).** Rejected — contradicts local-first and would create a
  second build definition divergent from the local tasks.
- **`xcodebuild -exportArchive` with `destination: upload`.** Rejected — it uploads *during* export, so
  it can't take a pre-built, already-retained artifact; the artifact-in `altool` step keeps upload
  decoupled and retryable.
- **Rely on App Store Connect / TestFlight for storage.** Rejected — TestFlight expires builds after
  ~90 days; not archival.
- **Period-separated / full-year build number (`YYYYMMDD.HHMM`).** Rejected — the dot is invalid for
  Xcode Cloud, and 12 digits overflow the integer field ceiling.
- **Keep tooling in shell (`release-common.sh`).** Rejected — version/manifest/checksum logic is clunky
  and untestable in shell; a Swift CLI is testable and typed. (A pinned third-party upload CLI was also
  rejected: `altool` is already installed and sufficient.)

## Consequences

- Delivery works the same locally and in any CI mirror; the reproducibility surface stays the git tag +
  `mise.toml` + `Tuist/Package.resolved` + pinned Xcode. Re-builds are *functionally equivalent*, not
  byte-identical — verify by version/behavior, not checksum.
- A new **`Projects/tools/` Swift package** enters the repo (first non-app executable target beyond
  `keyObfuscator.swift`); it compiles in CI (marginal in GA/Codemagic, a real cost in ephemeral Xcode
  Cloud runs).
- Permanent artifacts + dSYMs live in **GitHub Releases per tag**; a git-tracked release record under
  `documentation/releases/` complements them.
- **Xcode Cloud** can adopt this: it bootstraps Tuist via `ci_scripts` (mise + `tuist generate`), and
  the dot-free build number is compatible. Its **role** (test-gate vs official store path) is
  deliberately **left open** and does **not** block this ADR.
- **Still owed (tracked in the plan's Open decisions, not this ADR):** CI-fallback service choice; the
  macOS *Mac Installer Distribution* identity for `.pkg`; the `developer-id` + notarization sub-flow;
  the separate ADR for the broader `mise` shell→Swift tooling migration; the Xcode Cloud role.

## Update — refinements from the first delivery (2026-07-19)

Shipping iOS surfaced details that refine (not reverse) the decision:

- **Version stamping needs Info.plist references, or it's a silent no-op.** Facet (c) is only effective
  because the app Info.plist references `$(MARKETING_VERSION)` / `$(CURRENT_PROJECT_VERSION)`; Tuist's
  literal `1.0` / `1` defaults otherwise win and the build ships mis-versioned (altool `--validate-app`
  does not catch it). Defaults for both live in the app target for dev/CI builds.
- **The release tag is a first-class git object, tagged `v<marketing>_<build>`.** Refining (d): `retain`
  creates an annotated `git tag -a` at the build commit and the GitHub Release only *attaches* to the
  pushed tag — the tag is never a side-effect of publishing a draft. The tag carries both marketing and
  build (`v2026.07.100_2607181747`) so every build is uniquely tagged. Pushing the tag is a manual gate.
  The "build commit" is the commit `archive` recorded (persisted in `build/release-version.json`), not
  `HEAD` at retain time — so the standard "push the tag, then re-run `retain` to attach the Release" step
  survives the after-run docs commit that moves `HEAD` forward (derived from `HEAD`, the second `retain`
  aborted; fixed 2026-07-19 for the visionOS ship).
- **Archives land in Xcode Organizer.** Implementation of (b): `archive` writes to
  `~/Library/Developer/Xcode/Archives/<date>/ExampleApp-<platform> <build>.xcarchive` — a deterministic
  path derived from the version, so builds are browsable in Organizer while `export`/`retain`
  reconstruct the path without a search. A coordinated multi-platform release pins `--build`.
- **The app ships under its commercial name "ExampleApp".** `PRODUCT_NAME` = commercialName for the
  `.app` and the runnable **scheme** is named `ExampleApp` (so Organizer lists it by name); the internal
  Tuist target + source folder stay `Application`, avoiding a folder/DocC rename.
- **macOS App Store distribution requires app-side compliance beyond signing.** Shipping macOS (the
  third platform) surfaced two `altool` validation errors iOS/visionOS never hit: `LSApplicationCategoryType`
  must be set (90242), and the app must carry the `com.apple.security.app-sandbox` entitlement (90296).
  The delivery *tooling* is unaffected (archive/export/sign `.pkg`/validate all worked); the fix is a
  category key plus a macOS-SDK-scoped entitlements file (`CODE_SIGN_ENTITLEMENTS[sdk=macosx*]`, so
  iOS/visionOS signing is untouched) granting only what the app uses (network client + location). The
  `.pkg`'s installer certificate is the "Mac Installer Distribution" automatic selector, which resolves
  to the `3rd Party Mac Developer Installer` identity — the only macOS-specific signing prerequisite.

## References

- [`../specs/testflight-delivery.md`](../specs/testflight-delivery.md) (how it works); the app's delivery
  roadmap and its decision log (status).
- The app's multiplatform shell, native macOS and visionOS architecture decisions.
- Apple: `xcodebuild -exportArchive` / `-exportOptionsPlist` (`method`, `manageAppVersionAndBuildNumber`),
  `CFBundleVersion` / `CFBundleShortVersionString`, `altool --upload-package` (26.40.1), Xcode Cloud
  custom build scripts. Tuist CI guide (Xcode Cloud `ci_post_clone`).

## Superseded in part

The release flow has since become tag-first: the release tag leads the flow instead of being created by
`retain` after the archives, as facet (d) and its update describe. tvOS has joined the archives of facet
(b) as a fourth. The current flow is described in
[`../specs/testflight-delivery.md`](../specs/testflight-delivery.md).
