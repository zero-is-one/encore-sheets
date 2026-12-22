# Launch video

Makes the launch video, wide (1920 × 1080) and tall (1080 × 1920), from the
app's own screens with a made-up library. No device or video editor is needed.
After the UI changes, run:

    node tool/launch_video/build.mjs

It takes about 12 minutes and writes to `build/launch_video/`:

| File | What it is |
|---|---|
| `launch.mp4`, `launch.jpg` | the wide video and its cover picture |
| `launch-tall.mp4`, `launch-tall.jpg` | the tall ones |
| `check-launch.png`, `check-launch-tall.png` | every scene side by side, to look over |

`build/` isn't in git: copy the videos somewhere safe.

## What you need

- Node 22 or later.
- ffmpeg 4 or later with x264. If the wrong one is found, set `FFMPEG` to the
  path of the right one.
- Chrome or Edge. Playwright's headless Chromium is used first if it is there.
  Set `BROWSER` to use another.

## When the UI changes

1. Film the app again and look at the result, before drawing the whole video:

       node tool/launch_video/build.mjs capture stills

2. Open both `check-` pictures and go through the list below.
3. Fix what is off (see the next section), and repeat only what you need:
   `stills` after changing the layout, `capture:ink stills` after changing how
   one scene is filmed. The scenes are `turn` (also films the library),
   `turns`, `phone`, `android`, `ink`, `setlist` and `tall_setlist`.
4. Make the videos: `node tool/launch_video/build.mjs music video`. Leave out
   `music` if `audio.wav` is already there and the music didn't change.
5. Watch both from start to end, with sound.
6. Put the wide one on the website: `node tool/launch_video/build.mjs web`.
   It writes a smaller copy to `website/video/`: commit that.

**What to check**

- Library: the Scores list is open over the page and full of scores.
- Markup: the red pen is picked in the bar, and the pen on screen touches the
  end of the line it is drawing. The marks sit on the right notes.
- Setlist: the white tap circle lands on each **+**, and the piece appears in
  the setlist right after.
- Page turns: the page really changes three times.
- Everyone on the same page: all devices show the same music.
- Tall: no headline under the red areas. Apps cover those with their own buttons.
- The words are still true: features, "On iPad, Android, Mac and Windows" and
  the web address.

## What to change when

The capture finds most things by their icon or name, and stops with an error
when one is gone. The places it can't notice are marked **by eye**.

| What changed | Where to fix it |
|---|---|
| The Scores button or its icon | `scene('turn')` in `capture_test.dart` |
| The Annotate button (brush) | `scene('ink')` in `capture_test.dart` |
| The bar where pens are picked | `scene('ink')`: the red pen is tapped at a fixed place, `Offset(202, 31)`. **By eye** |
| The **+** beside a piece, or a sample piece's name | `setlist` and `picks` in `capture_test.dart`. The tap circle follows by itself |
| Where the page sits on the screen (a taller bar, new margins) | `scene.html`: `P`, which puts the pen on the page (page top 53, size 834 × 1081), and `.sheet`, which cuts the bar off the opening sheets (top 55, height 1077). **By eye** |
| The first sample score's music | the ink positions in `scene('ink')`, and the same numbers in scene `B` of `scene.html`. They are fractions of the page. **By eye** |
| How long the Scores list takes to open | `scene.html`: the film of the library stops at frame 44. **By eye** |
| The logo | the `#logo` symbol in `scene.html` |

### Words

All words are in `scene.html`: some in the HTML, some in the `words(...)`
lines. `layout_tall.mjs` turns that page into the tall one by replacing pieces
of it, so if you change a line it replaces, the build stops and shows the text
it was looking for. Update that text there.

### Timing

The video is 700 frames at 30 a second (23.3 seconds). The music has 50 frames
to a bar, and the scenes change on a barline: frames 200, 300, 400, 500
and 600. In `scene.html`, `CUT` has these times 25 frames earlier, because the
opening was stretched afterwards. Keep a scene to whole bars. To make the video
longer or shorter, also change `FRAMES` in `build.mjs`, the `700` in
`piano_test.dart` and the bars in `notes.mjs`.

### Music

The opening of Couperin's *Les Barricades Mystérieuses*, played by the app's
own piano sound (`assets/sounds/piano.sf2`, CC0). `notes.mjs` holds the notes,
read from the 1888 Augener print, which is in the public domain. So nobody has
to be paid or credited. For other music, use only old, public domain prints:
many files of notes found online have a license of their own.

## If it stops

- `Exception: operation failed` or `did not complete` while filming: the
  computer ran out of memory. Close other apps and film the scene it stopped at
  and those after it: `capture:ink capture:setlist` and so on.
- `missing` or `No + button`: the UI or `scene.html` changed. See the table
  above.

## The files

| File | What it does |
|---|---|
| `build.mjs` | runs the steps: `capture`, `music`, `stills`, `video`, and `web` when asked |
| `capture_test.dart` | films the app's screens, frame by frame |
| `scene.html` | the scenes: devices, words, movement |
| `layout_tall.mjs` | the tall layout, made from `scene.html` |
| `render.mjs` | draws the frames with a headless browser |
| `notes.mjs`, `piano_test.dart`, `room.mjs` | the notes, the piano, the sound of a hall |

The made-up library comes from `tool/screenshots`, so changing it there changes
the video too.
