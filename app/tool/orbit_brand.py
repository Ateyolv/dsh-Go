#!/usr/bin/env python3
"""Generate Ateyolv Orbit's brand and Android launcher art in a release checkout.

Run python3 -B app/tool/orbit_brand.py with Pillow. No original art is read.
The four path and gradient IDs are the input contract of make_brand_mark.py.
"""
from math import hypot
from pathlib import Path
import re
import runpy

from PIL import Image, ImageDraw, ImageOps

APP = Path(__file__).resolve().parents[1]
BRAND = APP / 'assets/brand'
RES = APP / 'android/app/src/main/res'
PICKER = APP / 'lib/ui/settings/appearance/app_icon_picker.dart'
MAKER = runpy.run_path(str(APP / 'tool/make_brand_mark.py'))

# In the 108dp canvas the launcher shows the middle 72dp. The orbit cuts
# across the A like a rising crossbar. The gaps keep the same shape in one ink.
ARCH = ('M 35.7 61.2 C 39.6 52.9 45.1 42.1 49.5 33.7 C 51.5 29.7 57 29.7 59 33.7 '
        'C 61.5 38.6 64 43.9 66.5 49.2 C 64.3 50.9 61.7 52.6 59 54 '
        'C 57.4 50.3 55.8 46.9 54.1 43.3 C 51.7 49 49.1 54.5 46.5 59.9 '
        'C 42.5 61.1 38.8 61.8 35.7 61.2 Z')
ORBIT = ('M 38.8 47.9 C 34.3 53.2 29.4 61.5 34.6 64.1 '
         'C 41.7 67.7 63.9 59.7 77.1 46.5 C 72.9 60.3 57.2 72.5 42.2 74.2 '
         'C 25.2 76.4 20.5 59 38.8 47.9 Z')
FOOT = ('M 64.4 67.8 C 67.2 66 69.6 64 71.8 62 C 72.6 63.8 73.8 66.2 74.8 68.4 '
        'C 77.2 74.1 69.3 77.8 66.6 72.2 C 66 70.7 65 69.1 64.4 67.8 Z')
STAR = ('M 71 30.5 C 72.3 30.5 71.7 36 78 36.9 C 79.5 37.2 79.5 38.2 78 38.6 '
        'C 72 39.7 72.5 45.2 71 45.2 C 69.5 45.2 70 39.7 63.9 38.6 '
        'C 62.4 38.2 62.4 37.2 63.9 36.9 C 70.2 36 69.7 30.5 71 30.5 Z')
TILE = ('M 54 18 C 71 18 79 18 85 24 C 90 29 90 37 90 54 '
        'C 90 71 90 79 85 84 C 79 90 71 90 54 90 C 37 90 29 90 23 84 '
        'C 18 79 18 71 18 54 C 18 37 18 29 23 24 C 29 18 37 18 54 18 Z')
BODY = ' '.join((ARCH, ORBIT, FOOT))
MONO = (('body', BODY), ('bubble-layer', STAR))
# Each ramp is either a linear segment (x1,y1,x2,y2) or a disk (cx,cy,r).
LAYERS = (
    ('body', 'tail', BODY, (43, 32, 62, 64)),
    ('fin-layer', 'fin', FOOT, (67, 65, 74, 77)),
    ('belly-layer', 'belly', ORBIT, (28, 72, 76, 48)),
    ('bubble-layer', 'bubble', STAR, (70, 33, 12)),
)
COLORS = {
    'glassDark': (('FAFFFD', 'A2E9EF'), ('86D5E3', 'E0FAFF'),
                  ('0BB6AF', '74FFE1'), ('FFF0AC', 'FF873F')),
    'glassLight': (('265572', '0A223F'), ('0C304F', '31627E'),
                   ('006779', '009487'), ('FFAD43', 'D94B19')),
}
AXIS = (18, 18, 90, 90)
INK = 'F5F7FB'
ICONS = {
    'mist': ('285876', '091832', 'glassDark'),
    'night': ('242448', '040718', 'glassDark'),
    'frost': ('FBFFFF', 'D4ECF1', 'glassLight'),
    'ink': ('292D32', '0B0E11', 'mono'),
}
DENSITIES = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}


def svg_gradient(name, axis, colors):
    if len(axis) == 4:
        x, y, u, v = axis
        kind = 'linearGradient'
        attrs = f'x1="{x}" y1="{y}" x2="{u}" y2="{v}"'
    else:
        x, y, radius = axis
        kind = 'radialGradient'
        attrs = f'cx="0" cy="0" r="{radius}" gradientTransform="matrix(1 0 0 1 {x} {y})"'
    # The generator expects the whole gradient on one line.
    stops = ''.join(f'<stop offset="{i}" stop-color="#{c}"/>' for i, c in enumerate(colors))
    return f'<{kind} id="{name}" gradientUnits="userSpaceOnUse" {attrs}>{stops}</{kind}>'


def master(style, tile=False):
    defs, paths = [], []
    if tile:
        defs.append(svg_gradient('tile-bg', AXIS, ICONS['mist'][:2]))
        paths.append(f'<path id="tile" fill="url(#tile-bg)" d="{TILE}"/>')
    if style == 'mono':
        paths.extend(f'<path id="{name}" fill="currentColor" d="{d}"/>' for name, d in MONO)
    else:
        for (name, ramp, d, axis), colors in zip(LAYERS, COLORS[style]):
            defs.append(svg_gradient(ramp, axis, colors))
            paths.append(f'<path id="{name}" fill="url(#{ramp})" d="{d}"/>')
    view = '18 18 72 72' if tile else '26 29 54 47'
    lines = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{view}">']
    if defs:
        lines.extend(['<defs>', *defs, '</defs>'])
    return '\n'.join([*lines, *paths, '</svg>', ''])


# Rasterize the very same cubic paths as the Dart generator at 3x xxxhdpi.
SIDE = 108 * 12


def mask(data):
    layer = Image.new('L', (SIDE, SIDE))
    pen = ImageDraw.Draw(layer)
    for polygon in MAKER['flatten'](MAKER['parse_d'](data), n=96):
        pen.polygon([(round(x * 12), round(y * 12)) for x, y in polygon], fill=255)
    return layer


def ramp(axis):
    x, y, *end = axis
    if len(end) == 2:
        u, v = end[0] - x, end[1] - y
        intensity = lambda a, b: (a * u + b * v) / (u * u + v * v)
    else:
        intensity = lambda a, b: hypot(a, b) / end[0]
    samples = [(i + 0.5) / 4 for i in range(432)]
    values = bytes(max(0, min(255, round(intensity(a - x, b - y) * 255)))
                   for b in samples for a in samples)
    return Image.frombytes('L', (432, 432), values).resize((SIDE, SIDE), Image.Resampling.BILINEAR)


def paint(shade, colors):
    return ImageOps.colorize(shade, '#' + colors[0], '#' + colors[1])


def foregrounds():
    layers = [(mask(data), ramp(axis)) for _, _, data, axis in LAYERS]
    images = {}
    for style, colors in COLORS.items():
        image = Image.new('RGBA', (SIDE, SIDE))
        for (alpha, shade), pair in zip(layers, colors):
            image.paste(paint(shade, pair), mask=alpha)
        images[style] = image
    mono = Image.new('RGBA', (SIDE, SIDE), '#' + INK)
    mono.putalpha(mask(BODY + ' ' + STAR))
    images['mono'] = mono
    return images


def png_icons():
    images = foregrounds()
    shade = ramp(AXIS)
    circle = Image.new('L', (SIDE, SIDE))
    ImageDraw.Draw(circle).ellipse((216, 216, 1079, 1079), fill=255)
    outlines = {'': mask(TILE), '_round': circle}
    for key, (a, b, style) in ICONS.items():
        name = resource_name(key)
        foreground = images[style]
        legacy = paint(shade, (a, b))
        legacy.paste(foreground, mask=foreground)
        layers = {'_foreground': foreground}
        for suffix, outline in outlines.items():
            legacy.putalpha(outline)
            layers[suffix] = legacy.crop((216, 216, 1080, 1080))
        for density, size in DENSITIES.items():
            directory = RES / f'mipmap-{density}'
            directory.mkdir(parents=True, exist_ok=True)
            for suffix, image in layers.items():
                n = size * 108 // 48 if suffix == '_foreground' else size
                image.resize((n, n), Image.Resampling.LANCZOS).save(directory / f'{name}{suffix}.png')


ANDROID = 'http://schemas.android.com/apk/res/android'


def resource_name(key):
    return 'ic_launcher' if key == 'mist' else 'ic_launcher_' + key


def background(a, b):
    x, y, u, v = AXIS
    return f'''<vector xmlns:android="{ANDROID}" xmlns:aapt="http://schemas.android.com/aapt"
    android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108">
    <path android:pathData="M0,0h108v108h-108z">
        <aapt:attr name="android:fillColor">
            <gradient android:type="linear" android:startX="{x}" android:startY="{y}" android:endX="{u}" android:endY="{v}">
                <item android:offset="0" android:color="#FF{a}" />
                <item android:offset="1" android:color="#FF{b}" />
            </gradient>
        </aapt:attr>
    </path>
</vector>
'''


def silhouette(size):
    def transform(match):
        value = float(match[0])
        return MAKER['f']((value - 54) * 0.34 + 12)

    paths = []
    for _, data in MONO:
        if size == 24:
            data = re.sub(MAKER['NUM'], transform, data)
        paths.append(f'    <path android:fillColor="#FFFFFFFF" android:pathData="{data}" />')
    return '\n'.join([f'<vector xmlns:android="{ANDROID}"',
                      f'    android:width="{size}dp" android:height="{size}dp"',
                      f'    android:viewportWidth="{size}" android:viewportHeight="{size}">',
                      *paths, '</vector>', ''])


def android_xml():
    drawable = RES / 'drawable'
    adaptive = RES / 'mipmap-anydpi-v26'
    drawable.mkdir(parents=True, exist_ok=True)
    adaptive.mkdir(parents=True, exist_ok=True)
    for key, (a, b, _) in ICONS.items():
        name = resource_name(key)
        (drawable / f'{name}_background.xml').write_text(background(a, b), encoding='utf-8')
        xml = f'''<adaptive-icon xmlns:android="{ANDROID}">
    <background android:drawable="@drawable/{name}_background" />
    <foreground android:drawable="@mipmap/{name}_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
'''
        for suffix in ('', '_round'):
            (adaptive / f'{name}{suffix}.xml').write_text(xml, encoding='utf-8')
    (drawable / 'ic_launcher_monochrome.xml').write_text(silhouette(108), encoding='utf-8')
    (drawable / 'ic_stat_dsh.xml').write_text(silhouette(24), encoding='utf-8')


def sync_picker():
    # The live previews already use BrandGlyph and the system's actual mask.
    dart = PICKER.read_text(encoding='utf-8')
    start = dart.index('  static const start = Offset(', dart.index('class AppIconArt {'))
    end = dart.index('  };', start)
    if set(re.findall(r'AppIcon\.(\w+) =>', dart[start:end])) != ICONS.keys():
        raise ValueError('Update Orbit palettes for the current AppIcon choices')
    x, y, u, v = AXIS
    lines = [f'  static const start = Offset({x}, {y});', f'  static const end = Offset({u}, {v});',
             '', '  static AppIconArt of(AppIcon icon) => switch (icon) {']
    for key, (a, b, style) in ICONS.items():
        tint = f', Color(0xFF{INK})' if style == 'mono' else ''
        lines.append(f'    AppIcon.{key} => const AppIconArt._(Color(0xFF{a}), Color(0xFF{b}), AppIconGlyph.{style}{tint}),')
    PICKER.write_text(dart[:start] + '\n'.join(lines) + '\n' + dart[end:], encoding='utf-8')


def main():
    BRAND.mkdir(parents=True, exist_ok=True)
    for suffix, style in [('light', 'glassLight'), ('dark', 'glassDark'), ('mono', 'mono')]:
        (BRAND / f'glyph-{suffix}.svg').write_text(master(style), encoding='utf-8')
    (BRAND / 'tile.svg').write_text(master('glassDark', tile=True), encoding='utf-8')
    MAKER['main']()
    sync_picker()
    android_xml()
    png_icons()
    print('Ateyolv Orbit: generated the brand masters, Dart glyph, icon picker palettes and Android icons.')


if __name__ == '__main__':
    main()
