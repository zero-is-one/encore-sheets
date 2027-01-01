# Website

The public site that explains Encore Sheets. It is a static site: plain HTML
and CSS, no build step. Open `index.html` in a browser to preview it.

Pushing changes under `website/` to `main` publishes the folder to Cloudflare
Pages (`.github/workflows/website.yml`), as the `encore-sheets` project, at
https://encoresheets.com.

## Pages

- `index.html`: the pitch, a section for each main feature with a link to its
  part of the guide, switching from other apps, and the devices and languages.
  Its mockups are copies of the guide's, without the numbers: they use
  `guide/src/figures/figures.css`, so when a figure there changes, change the
  copy too.
- `guide/`: the user guide, built from Markdown in `guide/src/` (see its
  README), with a frozen copy per released version (`guide/1.2/`).
  `_redirects` sends the old `guide.html` there.
- `help.html`: common questions and how to get in touch.
- `privacy.html`: the privacy policy.
- `terms.html`: the terms of service.
- `404.html`: for addresses that don't exist. Its links start with `/`, as it
  shows at any depth.

The home page's download buttons are hidden in `index.html` (`data-download`).
When the site is published, `tool/website_downloads.mjs` shows the ones the
GitHub releases have a file for, fills in the version, and sends
`/download/mac`, `/download/windows` and `/download/android` to the page of the
newest release that has the file. It changes the files in place, so don't commit what it does if you run it to preview them.

`images/` has the home page's screenshots, drawn from the app's own screens
with a made-up library. After the reader's toolbar or the Setlists menu
changes, run `fvm flutter test tool/screenshots/screenshots_test.dart --name website`
and commit the new ones.

`video/` has the launch video and its cover picture. To make them again after
the UI changes, see `tool/launch_video/README.md`.

`index.html` uses `theme.css`, the web version of the app's dark theme (Work
Sans and EB Garamond, bundled in `fonts/`). `tool/website_samples/`, which isn't
published, shows its tokens and components (`kitchen-sink.html`) and example
page sections (`sections.html`). The other pages still share `style.css` and
the same header and footer: when you add a page, copy an existing one and add
it to the footer of all of them (the header has only the user guide, Help, Discord and GitHub).

The app's Support popup opens these pages (`lib/core/website.dart`): keep
their file names, or update the links there too.
