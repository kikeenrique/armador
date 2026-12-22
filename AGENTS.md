@.armador/wow.md

This repository is armador itself, and it follows the shared rules it delivers to every app. Its own pages
are `documentation/ways-of-working.md` and the board under `documentation/roadmap/`. Before a change is
finished, `mise run build`, `mise run test` and `mise run code-style-check` pass; a rename or a
documentation change also passes `mise run docs --check`.
