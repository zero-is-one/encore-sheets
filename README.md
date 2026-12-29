<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/brand/logo-on-dark.svg">
    <img src="assets/brand/logo.svg" alt="Encore Sheets logo" width="140">
  </picture>
</p>

<h1 align="center">Encore Sheets</h1>

<p align="center">
  A digital sheet music reader and library manager for musicians.<br>
  Built for tablets first: Android and iPad, plus macOS (Apple silicon) and Windows desktops.
</p>

---

## Features

- **Library:** import, organize, search and tag your scores, with setlists and
  Trash.
- **Import:** PDFs, images, templates and Encore score or setlist
  files. You can also scan pages with the camera, with page detection and
  perspective correction.
- **Reader:** page, scroll and reflow display modes. Turn pages by touch,
  pedal, keyboard, MIDI or face gestures. Includes find-in-score, bookmarks and
  links.
- **Markup:** pen, highlighter, shapes, stamps, text and layers, with stylus
  pressure and tilt and full undo.
- **Score editing:** crop, straighten and rearrange pages. Changes are written
  back to the PDF.
- **Rehearsal tools:** metronome, tuner, recorder, piano, and your own
  audio with page cues. A practice logbook tracks your reading time.
- **Perform:** setlist playback, and a clean page shown on a second screen.
- **Ensemble:** share the current page with other players on the local
  network, pairing by QR code.
- **Sync and backup:** sync directly with another device over Wi-Fi (or
  Bluetooth between Android devices), or through a folder in Google Drive,
  Dropbox, OneDrive, Nextcloud or on a WebDAV server. Continuous backups to
  several places with checkpoints, daily snapshots, and a recovery screen if
  the library is ever damaged.
- **AI connections:** an optional local MCP server that lets an assistant you
  pair read and change your library: scores, pages, markings, setlists and
  the practice log. It is asked to suggest a backup before it changes things.
- **Localized:** UI strings live in ARB files under `lib/l10n`.

## Getting started

The Flutter version is pinned in [`.fvmrc`](.fvmrc), so use
[FVM](https://fvm.app) rather than a global Flutter install:

```sh
fvm install
fvm flutter pub get
fvm flutter devices
tool/dev.ps1 run -d <device>
```

On macOS, use `tool/dev.sh` instead. Both stamp the branch and commit into the
build, and install an Android build from a git worktree as its own app.

Before you open a pull request, run the checks:

```sh
tool/analyze.ps1   # tool/analyze.sh on macOS
fvm flutter test
```

Windows builds with plugins need Developer Mode turned on.

### Android setup

Android builds need JDK 17 or later and the Android SDK. Once per machine:

1. Install a JDK (on Windows, `winget install Microsoft.OpenJDK.17`) and set
   `JAVA_HOME` to it.
2. Unzip Android's command-line tools to `cmdline-tools/latest` inside an SDK
   folder, such as `C:\Android\Sdk`. Set `ANDROID_HOME` to the SDK folder and
   add its `platform-tools` to `PATH`. On Windows, keep the SDK out of
   `AppData`: the Claude desktop app's shells see a virtualized copy of it.
3. Point Flutter at both:
   `fvm flutter config --android-sdk <SDK folder> --jdk-dir <JDK folder>`.
4. Run `fvm flutter doctor`, and install the SDK packages and accept the
   licenses it asks for.

## Project layout

```
lib/
  core/          shared code: storage, library model, widgets
  features/      one folder per feature (library, reader, import, setlists,
                 midi, ensemble, sync, ai, ...)
  l10n/          translations (ARB)
assets/          bundled scores, fonts, sounds and brand artwork
test/            tests, mirroring lib/
```

Contributor and agent conventions are in [AGENTS.md](AGENTS.md).

## Contributing

- Every layout must work in tablet portrait, tablet landscape and resizable
  desktop windows.
- Every user-visible string goes in `lib/l10n`.
- Keep files under about 500 lines. Split them before they grow past that.
- Use only original or openly licensed code and assets. No GPL, LGPL or AGPL
  code.
- By contributing, you agree that your contribution is licensed under the
  Apache License 2.0, like the rest of the code.

## License

The code is licensed under the [Apache License 2.0](LICENSE). The Encore
Sheets name, logo and app icons are not: see the [brand notice](BRAND.md).
Third-party fonts, icons, sounds and models keep their own licenses.
