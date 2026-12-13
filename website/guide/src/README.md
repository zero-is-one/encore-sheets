# User guide source

The user guide at `/guide/` is built from these files:

- `NN-<id>.md`: one section each, in file name order. `<id>` is the
  section's anchor (`03-markup.md` → `/guide/#markup`), so keep it when
  renaming a section; other pages and older guides link to it.
- `page.html`: the page around the sections (header, intro, table of
  contents, footer).

After editing, rebuild and commit the output with the source:

    fvm dart tool/guide/build_guide.dart

The CI check that fails a pull request whose `website/guide/index.html`
doesn't match is turned off for now (`.github/workflows/guide.yml`).

## Markdown

A small subset, so the build needs no packages. Anything else fails the
build rather than rendering oddly.

- The first line is `## Section title`. Use `### Subheading` inside it.
- Blocks are separated by a blank line: paragraphs, `- ` lists and `1. `
  lists. Indent a line to continue the list item above it.
- Inline: `**bold**`, `*emphasis*`, `` `code` ``, `[text](url)`.
- Write links relative to the site root (`privacy.html#ai`), or `#id` for
  another section of the guide. No raw HTML: `<` and `&` are shown as typed.

## Writing

- Name buttons, menus and settings exactly as the app shows them in
  English (`lib/l10n/app_en.arb`), in **bold** when the reader taps them.
- Describe what's on `main`: `/guide/` is the latest guide, and released
  versions are frozen copies.

## Versions

Tagging a release (`v1.2.0`) runs `.github/workflows/guide-snapshot.yml`,
which freezes the guide as it was at that tag into `website/guide/1.2/` and
adds it to `versions.js`, the list the version picker reads. One copy per
minor version: a patch release refreshes it. Don't edit the frozen copies
by hand.
