# Website

The public site that explains Encore Sheets. It is a static site: plain HTML
and CSS, no build step. Open `index.html` in a browser to preview it.

Pushing changes under `website/` to `main` publishes the folder to Cloudflare
Pages (`.github/workflows/website.yml`), as the `encore-sheets` project, at
https://encoresheets.com.

## Pages

- `index.html`: the pitch, a feature overview, and switching from other apps.
- `guide/`: the user guide, built from Markdown in `guide/src/` (see its
  README), with a frozen copy per released version (`guide/1.2/`).
  `_redirects` sends the old `guide.html` there.
- `help.html`: common questions and how to get in touch.
- `news.html`: what's new, newest first.
- `privacy.html`: the privacy policy.
- `terms.html`: the terms of service.

`index.html` uses `theme.css`, the web version of the app's dark theme (Work
Sans and EB Garamond, bundled in `fonts/`). `kitchen-sink.html` shows its
tokens and components, and `sections.html` example page sections. The other
pages still share `style.css` and the same header and footer: when you add a
page, copy an existing one and add it to the nav and footer of all of them.

The app's Support popup opens these pages (`lib/core/website.dart`): keep
their file names, or update the links there too.
