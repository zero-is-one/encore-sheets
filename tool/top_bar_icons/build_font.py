"""Builds the reader top bar's icon font from the SVGs beside this script.

    pip install fonttools skia-pathops
    python tool/top_bar_icons/build_font.py

The SVGs are Tabler outline icons, v3.59.0 (MIT, see
assets/fonts/tabler/LICENSE), with only their stroke-width changed. Tabler
draws every icon with a stroke of 2, but at the bar's size lines that run
close together (the brush, the tools) look heavier than lines on their own
(the search glass). Each icon's stroke makes up for that, so all of them
look equally thick. To adjust one, edit the stroke-width in its SVG; a path
can carry its own.

Code points follow ICONS below and must match
lib/core/widgets/top_bar_icons.dart.
"""

import pathlib
import xml.etree.ElementTree as ET

import pathops
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path

HERE = pathlib.Path(__file__).parent
OUT = HERE.parents[1] / "assets/fonts/tabler/top-bar-icons.ttf"

# First is U+E000. Only add at the end.
ICONS = [
    "file-music",
    "playlist",
    "search",
    "music-plus",
    "brush",
    "bookmark",
    "tools",
    "metronome",
    "gauge",
    "wave-sine",
    "headphones",
    "note",
]
FIRST = 0xE000

EM = 2400  # 100 font units to one unit of the 24-unit grid
SCALE = EM / 24


def outline(svg, width=None):
    """The SVG's strokes as one filled path, in 24-unit SVG coordinates.

    [width] replaces the file's own stroke-width.
    """
    root = ET.parse(svg).getroot()
    base = width or float(root.get("stroke-width"))
    whole = pathops.Path()
    for el in root.iter("{http://www.w3.org/2000/svg}path"):
        if el.get("stroke") == "none":
            continue
        path = pathops.Path()
        # Big units: Skia's curves are only as fine as its coordinates.
        parse_path(
            el.get("d"), TransformPen(path.getPen(), (SCALE, 0, 0, SCALE, 0, 0))
        )
        path.stroke(
            float(el.get("stroke-width", base)) * SCALE,
            pathops.LineCap.ROUND_CAP,
            pathops.LineJoin.ROUND_JOIN,
            4,
        )
        path.convertConicsToQuads()
        path.simplify(fix_winding=True)
        whole = pathops.op(whole, path, pathops.PathOp.UNION)
    return whole


def glyph(path):
    pen = TTGlyphPen(None)
    # SVG's y runs down, a font's up; the em box is the 24-unit square.
    flip = TransformPen(Cu2QuPen(pen, 1), (1, 0, 0, -1, 0, EM))
    path.draw(flip)
    return pen.glyph()


def build(paths, out):
    """Writes a font with [paths] from [FIRST] on."""
    names = [".notdef"] + [f"icon{i}" for i in range(len(paths))]
    fb = FontBuilder(EM, isTTF=True)
    fb.setupGlyphOrder(names)
    fb.setupCharacterMap({FIRST + i: n for i, n in enumerate(names[1:])})
    glyphs = {".notdef": TTGlyphPen(None).glyph()}
    glyphs.update(zip(names[1:], map(glyph, paths)))
    fb.setupGlyf(glyphs)
    table = fb.font["glyf"]
    fb.setupHorizontalMetrics(
        {n: (EM, getattr(table[n], "xMin", 0)) for n in names}
    )
    fb.setupHorizontalHeader(ascent=EM, descent=0)
    fb.setupNameTable({"familyName": "TopBarIcons", "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=EM, sTypoDescender=0, usWinAscent=EM, usWinDescent=0)
    fb.setupPost()
    # The same bytes for the same SVGs.
    fb.updateHead(created=0, modified=0)
    fb.font.recalcTimestamp = False
    fb.save(out)


if __name__ == "__main__":
    build([outline(HERE / f"{name}.svg") for name in ICONS], OUT)
    print(f"Wrote {OUT}")
