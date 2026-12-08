"""Downloads the Text tool's ten fonts (SIL OFL / Apache, Google Fonts) as
static files named the way google_fonts looks them up in the assets, and
checks each against the hash the google_fonts package lists for it.

usage: python fetch_fonts.py <google_fonts package dir> <out dir>
"""
import hashlib
import os
import re
import sys
import urllib.request

pkg, out = sys.argv[1], sys.argv[2]

FAMILIES = {
    'Caveat': 'caveat',
    'Patrick Hand': 'patrickHand',
    'Kalam': 'kalam',
    'Inter': 'inter',
    'Roboto': 'roboto',
    'Fraunces': 'fraunces',
    'Lora': 'lora',
    'Merriweather': 'merriweather',
    'Roboto Mono': 'robotoMono',
    'Oswald': 'oswald',
}
# Regular, Italic, Bold, Bold Italic; Caveat also its Medium (the default
# weight notes are drawn in).
WANTED = [(400, 'normal'), (400, 'italic'), (700, 'normal'), (700, 'italic')]
NAMES = {100: 'Thin', 200: 'ExtraLight', 300: 'Light', 400: 'Regular',
         500: 'Medium', 600: 'SemiBold', 700: 'Bold', 800: 'ExtraBold',
         900: 'Black'}

VARIANT = re.compile(
    r"GoogleFontsVariant\(\s*fontWeight: FontWeight\.w(\d+),\s*"
    r"fontStyle: FontStyle\.(\w+),\s*\): const GoogleFontsFile\(\s*'([0-9a-f]+)',\s*(\d+),")


def variants(method):
    path = os.path.join(pkg, 'lib', 'src', 'google_fonts_parts',
                        f'part_{method[0]}.dart')
    src = open(path, encoding='utf-8').read()
    start = src.index(f'static TextStyle {method}(')
    end = src.index('static TextTheme', start)
    return {(int(w), s): (h, int(n)) for w, s, h, n in VARIANT.findall(src[start:end])}


for family, method in FAMILIES.items():
    v = variants(method)
    want = WANTED + ([(500, 'normal')] if family == 'Caveat' else [])
    folder = os.path.join(out, family.replace(' ', '').lower())
    os.makedirs(folder, exist_ok=True)
    for key in want:
        if key not in v:
            print(f'{family}: no {key}, synthesised')
            continue
        h, n = v[key]
        w, s = key
        part = NAMES[w]
        if s == 'italic':
            part = 'Italic' if w == 400 else part + 'Italic'
        name = f"{family.replace(' ', '')}-{part}.ttf"
        data = urllib.request.urlopen(f'https://fonts.gstatic.com/s/a/{h}.ttf').read()
        if len(data) != n or hashlib.sha256(data).hexdigest() != h:
            sys.exit(f'{name}: hash mismatch')
        open(os.path.join(folder, name), 'wb').write(data)
        print(f'{name} {n // 1024} KB')
    for lic in ('ofl', 'apache'):
        url = (f'https://raw.githubusercontent.com/google/fonts/main/{lic}/'
               f"{family.replace(' ', '').lower()}/"
               f"{'OFL.txt' if lic == 'ofl' else 'LICENSE.txt'}")
        try:
            text = urllib.request.urlopen(url).read()
        except Exception:
            continue
        open(os.path.join(folder, 'OFL.txt' if lic == 'ofl' else 'LICENSE.txt'), 'wb').write(text)
        print(f'{family}: {lic} licence')
        break
    else:
        print(f'{family}: NO LICENCE FOUND')
