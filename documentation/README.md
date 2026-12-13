# Documentation

armador's own documents, organized **by lifecycle**, not by date.

| Folder / file | Holds |
|---|---|
| [`specs/`](specs/) | How armador works today: [build and commands](specs/build-and-commands.md), the [testing strategy](specs/testing-strategy.md), [TestFlight delivery](specs/testflight-delivery.md) and [DocC documentation](specs/docc-documentation.md). |
| [`reference/`](reference/) | Stable facts: [`commands.md`](reference/commands.md) (the command index), [`app-conventions.md`](reference/app-conventions.md) (the tree, manifests, names and test plans an app must have) and [`gotchas.md`](reference/gotchas.md) (traps in the tooling armador drives). |
| [`reference/environment.md`](reference/environment.md) | Every environment variable armador reads or sets, grouped by who sets it, with its default, where it is read and the spec section behind it. |
| [`contributing/`](contributing/) | Working on armador itself: [releasing](contributing/releasing.md) (the release tasks, signing, notarization and the Homebrew formula). |
| [`decisions/`](decisions/) | Decision records, numbered from 0001: 0001–0009 imported from the app repository armador was extracted from, 0010 onward armador's own — immutable; superseded, never edited. |
| [`roadmap/`](roadmap/) | What is done and what is open: [armador as a standalone tool](roadmap/standalone-tool.md). `armador roadmap` prints its state. |
| [`plans/`](plans/) | Forward-looking plans for work in flight: [the extraction and the shared way of working](plans/2026-12-05-extraction-and-shared-wow.md). |
| [`ways-of-working.md`](ways-of-working.md) | The documentation convention armador's commands expect in an app, which this repository follows too: layout, where a document goes, roadmap item states, branch names and task ids, decision records. |
