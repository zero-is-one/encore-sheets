# Encore Sheets

Flutter app: digital sheet music reader and library manager. Tablet-first
(Android, iPad), plus macOS and Windows desktop.

## Conventions
- The Flutter version is pinned in .fvmrc: always run it as fvm flutter, never plain flutter.
- Analyze with `tool/analyze.ps1` (Windows) or `tool/analyze.sh` (macOS), never plain `fvm flutter analyze`: it queues runs so parallel agents take turns. Pass the paths you changed (`tool/analyze.ps1 lib/features/reader`) for routine checks, and analyze the whole project before committing. It must be clean.
- Every layout must work on tablet portrait, tablet landscape, and resizable desktop windows. Page turns must work by touch, pedal, and keyboard.
- Feature-first layout under `lib/`: `lib/features/<feature>/` (e.g. `library`,
  `reader`, `import`, `annotations`), shared code in `lib/core/`.
- Every user-visible string lives in `lib/l10n`.
- Keep files under ~500 lines. When a file would grow past that, split it
  first: move widgets into their own files, and logic into `lib/core/` or
  the feature's own subfolders.
- Keep checks fast. After each change, run the smallest check that covers it.
- The public website lives in `website/`: static HTML and CSS, no build step, published to Cloudflare Pages on push to `main`. It is not part of the Flutter app: `tool/analyze` doesn't cover it, and its text stays in the HTML, not `lib/l10n`. When a change adds, removes or renames a user-facing feature the site describes, update the site in the same PR.
- When the UI changes, update the website user guide in the same PR. This covers anything users see or do: a new, moved, renamed or removed screen, button, menu, setting, gesture or shortcut, or one that behaves differently. Search `website/guide/src/` for the old name, since a feature is often mentioned in several sections; document new features in the section they belong to; name things exactly as `lib/l10n/app_en.arb` does; and update any mockup in `website/guide/src/figures/` that shows what changed. Then run `fvm dart tool/guide/build_guide.dart` and commit its output (see `website/guide/src/README.md`). If users won't notice the change, say "No guide change" in the PR description. (The CI check for this, `.github/workflows/guide.yml`, is turned off for now; keep doing it by hand.)
- When asked for a new release, follow "Making a release" in `docs/releasing.md`: suggest the version and notes first, and start nothing until the user approves them.
- To put a build on a device, run `tool/dev.ps1 run -d <device>` (Windows) or `tool/dev.sh run -d <device>` (macOS), never plain `fvm flutter run`; find the id with `fvm flutter devices`. It stamps the branch and commit into the corner label, and from a worktree an Android build installs as its own app named after the worktree, beside the others.


## Rules

- Never copy other products' code, icons, text or templates; never drive or take data from commercial sheet music software.
- No GPL/LGPL/AGPL code, not even reading it
- Original/openly licensed assets only
