#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Generate the Ateyolv Orbit companions, stickers, widget poses and activity masks.

Run `python3 app/tool/orbit_art.py` with Pillow (including WebP) installed.
The only artwork inputs are drawing instructions here. The three existing
pack.json files supply the app's IDs, hit boxes, grids and playback schedules.
For byte-for-byte rebuilds use the same Python, Pillow, zlib and libwebp versions.
"""
import json
from math import cos, pi, sin, tau
from pathlib import Path

from PIL import Image, ImageDraw

APP = Path(__file__).resolve().parents[1]
ASSETS = APP / 'assets'
WIDGET = APP / 'android/app/src/main/res/drawable-nodpi'
ORBI, SPRIG, LUMI = 'deepy-whale', 'whale-girl', 'pink-fish'
PETS = {ORBI: '小轨 Orbi', SPRIG: '星芽 Sprig', LUMI: '橙芒 Lumi'}
INK, ROCK, SLATE = '#10223c', '#1e3c59', '#376080'
PINE, TEAL, MINT = '#117c80', '#26c9b7', '#8ff5da'
SUN, GOLD, PEACH = '#ff8242', '#ffca59', '#ffab80'
ICE, SNOW, MILK = '#aedbe4', '#f1fffb', '#fff5db'


class Pen:
    """Local coordinate system. The origin of a companion is between its eyes."""

    def __init__(self, image, x, y, scale):
        self.image = image
        self.d = ImageDraw.Draw(image)
        self.x, self.y, self.k = x, y, scale

    def at(self, dx, dy, scale=1):
        return Pen(self.image, self.x + self.k * dx, self.y + self.k * dy, self.k * scale)

    def pt(self, x, y):
        return round(self.x + self.k * x), round(self.y + self.k * y)

    def width(self, value):
        return max(1, round(value * self.k))

    def oval(self, color, x, y, rx, ry=None, edge=None, width=3):
        if ry is None:
            ry = rx
        self.d.ellipse([self.pt(x - rx, y - ry), self.pt(x + rx, y + ry)],
                       color, edge, self.width(width))

    def box(self, color, x, y, w, h, radius, edge=None, width=3):
        self.d.rounded_rectangle([self.pt(x - w/2, y - h/2), self.pt(x + w/2, y + h/2)],
                                 round(radius * self.k), color, edge, self.width(width))

    def line(self, color, width, *points):
        pts = [self.pt(*p) for p in points]
        self.d.line(pts, color, self.width(width), joint='curve')
        if self.width(width) >= 3:
            for x, y in (points[0], points[-1]):
                self.oval(color, x, y, (self.width(width) - 1) / (2 * self.k))

    def poly(self, color, points, edge=None, width=3):
        self.d.polygon([self.pt(*p) for p in points], color)
        if edge:
            self.line(edge, width, *points, points[0])

    def flash(self, x, y, r, color=GOLD, edge=INK):
        points = [(x + r*a, y + r*b) for a, b in
                  [(0, -1), (.28, -.29), (.92, 0), (.28, .29), (0, 1), (-.28, .29), (-.92, 0), (-.28, -.29)]]
        self.poly(color, points, edge, 1.8)

    def star(self, x, y, r, color, edge=None, width=2, turn=0):
        a = [turn + i*pi/5 for i in range(10)]
        self.poly(color, [(x + q*sin(t), y - q*cos(t))
                          for i, t in enumerate(a) for q in [r if i % 2 == 0 else .57*r]], edge, width)


def arc(start, control, end):
    return [tuple((1-t)**2 * a + 2*(1-t)*t*b + t*t*c for a, b, c in zip(start, control, end))
            for t in (i / 16 for i in range(17))]


def saucer(p, sway, blink):
    # The light chases around the rim independently of the visor.
    p.line(INK, 4, (0, -19), (3*sway, -29))
    p.oval(SUN, 3*sway, -30, 5.5, edge=INK, width=2.6)
    p.oval(MILK, 3*sway - 1, -31, 1.6)
    p.oval(ROCK, 0, 17, 30, 14, INK)
    p.oval(TEAL, 0, 23, 19, 5)
    p.oval(MINT, 0, 24, 11 + 3*sway, 2)
    p.oval(PINE, 0, 10, 49, 13, INK)
    p.oval(TEAL, 0, 8, 45, 9)
    p.oval(MINT, -3, 6, 40, 6)
    p.box(ICE, 0, -3, 72, 43, 21, INK, 3.5)
    p.box(SNOW, -2, -6, 63, 31, 15)
    p.box(INK, 0, 0, 59, 29, 14)
    p.box(ROCK, 0, -2, 51, 21, 10)
    for j in range(-2, 3):
        p.oval(GOLD if j == blink else MINT, j*9, 19 - abs(j), 2.2, 1.7)
    for d in [-1, 1]:
        p.oval(SUN, 39*d, 7, 4.5, 4.5, INK, 2)


def rabbit(p, sway, droop):
    for d in [-1, 1]:
        start = (12*d, -16)
        tip = ((19 + 5*d + 9*droop)*d + 3*sway, -42 + 3*d + 12*droop)
        for color, width in [(INK, 17), (SNOW, 11), (TEAL if d == -1 else SUN, 5)]:
            p.line(color, width, start, tip)
    p.oval(TEAL, 0, -2, 36, 27, INK, 3.3)
    p.oval(MINT, -2, -5, 31, 21)
    for d in [-1, 1]:
        p.box(PINE, 34*d, 0, 12, 19, 5, INK)
        p.box(TEAL, 34*d, -2, 6, 10, 3)
    p.oval(ICE, 0, 0, 31, 23, INK, 2.6)
    p.oval(SNOW, 0, -1.7, 28.5, 18.5)
    p.flash(0, -14, 4.5, GOLD, None)
    p.line(SNOW, 2, (-24, -17), (-20, -20))


def plume(p, sway):
    tail = p.at(0, -3*sway)
    tail.poly(SUN, arc((9, 37), (24, 19), (45, 3)) +
              arc((45, 3), (56, 42), (9, 37)), INK, 3.5)
    tail.poly(MILK, [(32, 17), (44, 7), (45, 19), (41, 16), (39, 23), (36, 18)])
    tail.line(GOLD, 2.5, (32, 30), (36, 27))


def fox(p, sway, droop):
    for d in [-1, 1]:
        x, y = 32*d + 2*sway, -44 + 7*droop
        p.poly(SUN, arc((6*d, -20), (13*d, -34), (x, y)) +
               arc((x, y), (37*d, -26), (30*d, -7)), INK, 3.5)
        p.poly(ROCK, [(17*d, -23), (x-3*d, y+8), (29*d, -14)])
    p.oval(SUN, 0, -3, 34, 28, INK, 3.5)
    p.oval(GOLD, 0, -8, 28, 19)
    # Two tufts of cream fur form the cheeks and the bridge of the nose.
    half = [(0, 21), *arc((6, 21), (30, 21), (38, 9)), (33, 8), (40, 1), (31, 1),
            *arc((31, 1), (22, -20), (0, 1))]
    p.poly(MILK, half + [(-x, y) for x, y in reversed(half)], INK, 2.7)
    p.oval(INK, 0, 3, 3, 2)
    p.flash(0, -14, 6, SNOW, None)
    for d in [-1, 1]:
        p.line(SUN, 1.8, (26*d, 7), (31*d, 5))


def suit(p, kind, swing, step):
    if kind == LUMI:
        plume(p, swing)
    p.box(ROCK, 0, 23, 57, 30, 12, INK)
    for d in [-1, 1]:
        y = 37 - max(0, step*d)*7
        p.oval(ICE, d*14, y, 10, 7.5, INK)
        p.oval(SNOW, d*14 - 1, y-1, 6.5, 3.5)
    p.oval(SLATE, 0, 23, 23, 17, INK)
    p.oval(ROCK, 0, 24, 17, 14)
    p.line(MINT, 2, (-7, 34), (7, 34))


def scarf(p, kind, swing):
    cloth = SUN if kind == SPRIG else TEAL
    p.poly(cloth, [(6, 19), (32, 15 + 4*swing), (27, 21 + 3*swing), (32, 26 + 3*swing), (10, 24)], INK, 2.8)
    p.line(INK, 11, (-18, 17), (0, 22), (18, 17))
    p.line(cloth, 6, (-18, 17), (0, 22), (18, 17))
    p.oval(GOLD, 0, 24, 7, edge=INK, width=2.5)
    p.flash(0, 24, 4.5, MILK, None)


def face(p, kind, act, t, swing):
    bot = kind == ORBI
    eye = MINT if bot else INK
    happy = act in ('happy', 'tickle', 'smile-hearts', 'thumbs-up')
    sleep = act == 'sleep' or (act == 'stretch' and t < .35)
    blink = abs(t - .72) < .045 and not happy and act not in ('stretch', 'drag')
    gaze = {'look': 4*swing, 'think': 3, 'roam': -3 if bot else 0,
            'left': -3, 'right': 3}.get(act, 0)
    p = p.at(gaze, -2 if act == 'think' else 0)
    for d in [-1, 1]:
        x = 12*d
        shut = (act in ('left', 'poke') and d < 0) or (act == 'right' and d > 0)
        if happy or shut:
            p.line(eye, 3.5, (x-4, 1), (x, -3), (x+4, 1))
        elif sleep or blink:
            p.line(eye, 3.3, (x-4, 0), (x, 1), (x+4, 0))
        else:
            p.oval(eye, x, 0, 3.7, 5 if act != 'annoyed' else 3)
            if not bot:
                p.oval(SNOW, x-1, -2, 1.3)
            if act in ('cry', 'annoyed'):
                k = -1 if act == 'annoyed' else 1
                p.line(eye, 2.4, (x - 4*d, -7 - k*2), (x + 4*d, -7 + k*2))
        p.oval(PEACH if not bot else SUN, 19*d, 6, 4.2, 2.1)
    y = 8 if kind == LUMI else 6
    if act in ('drag', 'left', 'right', 'poke', 'stretch', 'think'):
        p.oval(eye, 0, y, 2.5, 3.3)
    elif happy:
        p.oval(eye, 0, y, 4.2, 4)
        p.oval(SUN, 0, y+1, 2.7, 1.9)
    else:
        depth = -2 if act in ('cry', 'annoyed') else 2
        p.line(eye, 2.6, (-3.7, y-1), (0, y+depth-1), (3.7, y-1))
    if act == 'cry':
        for d in [-1, 1]:
            p.oval('#52d3ff', 13*d, 8 + 5*((t + d*.2) % 1), 2.5, 4)


ACTIONS = {
    'idle-look': 'look', 'idle-spout': 'bubble', 'thinking': 'think',
    'typing': 'type', 'conducting': 'conduct', 'error': 'cry', 'notification': 'wave',
    'compacting': 'sweep', 'carrying': 'carry', 'sleeping': 'sleep', 'waking': 'stretch',
    'roam-hop': 'roam', 'swim': 'roam', 'react-left': 'left', 'react-right': 'right',
    'poke-left': 'left', 'poke-right': 'right', 'react-double': 'tickle',
    'react-drag': 'drag', 'dangle': 'drag',
}


def mittens(p, bot, act, t, enter):
    beat = sin(2*tau*t)
    for d in [-1, 1]:
        x, y = (31, 14) if bot else (23, 26)
        if act == 'type':
            x, y = 12, 21 + 4*d*beat
        elif act == 'think' and d == 1:
            x, y = 12, 14 + sin(t*tau)
        elif act == 'wave' and d == 1:
            x, y = 33 + 5*beat, -7 + 4*beat
        elif act in ('stretch', 'happy', 'music', 'conduct', 'tickle', 'smile-hearts'):
            x, y = 34, 4 + 7*d*beat
        elif act == 'thumbs-up' and d == 1:
            x, y = 31, 8 + 3*beat
            p.box(SNOW, x+1, y-7, 8, 16, 4, INK, 2.5)
        elif act in ('carry', 'building'):
            x, y = 15, 25 if not bot else 18
        elif act == 'sweep':
            x, y = 12 + 11*d*sin(t*tau), 20
        elif act in ('sleep', 'cry', 'annoyed'):
            x, y = (15, 17) if bot else (13, 21)
        elif act == 'drag':
            x, y = 28, 27 + d*beat*3
        elif act == 'roam':
            x, y = 31, 18 + 7*d*sin(t*tau)
        elif bot:
            continue
        x, y = (23 + enter*(x-23))*d, 26 + enter*(y-26)
        if not bot or y < 4:
            p.line(INK, 13, (d*21, 21 if not bot else 11), (x, y))
            p.line(TEAL, 8, (d*21, 21 if not bot else 11), (x, y))
        p.oval(ICE, x, y, 8, 8, INK, 2.7)
        p.oval(SNOW, x-.6, y-1.5, 4.6, 3.6)


def equipment(p, act, t, bot):
    y = 24 if bot else 32
    if act == 'type':
        p.box(ROCK, 0, y, 58, 15, 4, INK, 3)
        for j in range(-3, 4):
            p.box(SUN if j == int(14*t) % 7 - 3 else MINT, 7*j, y, 4.8, 4, 1)
    elif act == 'carry':
        p.box(SUN, 0, y-5, 33, 26, 4, INK, 3)
        p.line(GOLD, 6, (0, y-15), (0, y+4))
        p.line(MILK, 3, (-11, y-10), (11, y-10))
        p.oval(INK, 0, y-5, 6)
        p.flash(0, y-5, 5, GOLD, None)
    elif act == 'building':
        for n in range(4):
            drop = max(0, 1 - (4*t-n))**2
            x, z = (n % 2 - .5)*16, y - (n//2)*12
            if drop < 1:
                p.box([SUN, MINT, TEAL, GOLD][n], x, z - drop*11, 17, 14, 2, INK, 2.7)
    elif act == 'sweep':
        x = 18*sin(tau*t)
        p.line(INK, 6, (x-11, 12), (x+11, y))
        p.line(SUN, 2, (x-11, 12), (x+11, y))
        p.box(TEAL, x+9, y+1, 30, 10, 3, INK, 2.5)
        p.line(MINT, 2, (x, y+1), (x+16, y+1))
        p.flash(x-14, y+2, 5, GOLD)


def signals(p, act, t):
    sway, pulse = sin(t*tau), cos(t*tau)
    if act == 'think':
        for j in range(3):
            p.oval([TEAL, MINT, SUN][j], 17+12*j, -36 - 5*sin(t*tau-j), 4.3, edge=INK, width=2)
    elif act == 'wave':
        x, y = -33, -32 + sway*4
        p.oval(SUN, x, y, 11, edge=INK)
        p.line(MILK, 3.5, (x, y-5), (x, y))
        p.oval(MILK, x, y+4.6, 1.8)
    elif act == 'sleep':
        for i in [0, 1]:
            a = (t + i*.5) % 1
            x, y, r = 27+12*a, -26-21*a, 3.8+2*a
            p.line([PINE, TEAL][i], 3.6, (x-r, y-r), (x+r, y-r), (x-r, y+r), (x+r, y+r))
    elif act == 'bubble':
        for i in [0, 1, 2]:
            a = (t + i/3) % 1
            x, y, r = -36+5*sin(tau*a), -5-a*44, 1+7*sin(pi*a)
            p.oval(MINT, x, y, r, edge=PINE, width=2)
            p.oval(SNOW, x-r*.28, y-r*.28, r*.27)
    elif act in ('music', 'conduct'):
        for d in [-1, 1]:
            x, y = d*(37 + 2*sway), -25 - d*6*sway
            color = SUN if d < 0 else PINE
            p.line(color, 4, (x, y), (x, y-13), (x+6, y-9))
            p.oval(color, x-3, y, 5, 4)
        if act == 'conduct':
            p.line(INK, 3, (33, 5), (23 + 17*sway, -15))
            p.flash(23 + 17*sway, -15, 5)
    elif act in ('happy', 'tickle', 'stretch', 'thumbs-up'):
        for d in [-1, 1]:
            p.flash(38*d, -25 + d*6*sway, 7+2*d*pulse, SUN if d == 1 else GOLD)
    elif act == 'smile-hearts':
        for d in [-1, 1]:
            x, y = 36*d, -28 + d*5*sway
            p.poly(SUN, [(x-9, y-2), (x-5, y-6), (x, y-3), (x+5, y-6),
                         (x+9, y-2), (x, y+8)], INK, 2)
    elif act in ('poke', 'left', 'right'):
        d = 1 if act == 'right' else -1
        p.flash(39*d, -16+2*sway, 5+5*sin(t*pi), GOLD)
    elif act == 'annoyed':
        for d in [-1, 1]:
            p.line(SUN, 4, (30+d*9, -29), (30+d*3, -29), (30+d*3, -29+d*7))
    elif act == 'roam':
        p.line(TEAL, 3, (36, 19), (47-4*sway, 19))
        p.line(SUN, 3, (33, 26), (41+3*sway, 26))


def draw_pet(p, kind, action, t):
    # Entry strips settle into frame zero of the corresponding loop.
    enter = t*t*(3-2*t) if action.endswith('-in') else 1
    base = action.removesuffix('-in')
    act = ACTIONS.get(base, base)
    if action.endswith('-in'):
        t = (t-1)*.25
    bot = kind == ORBI
    swing, lift = sin(t*tau), (1-cos(t*tau))*.5
    dx, dy, step = 0, -2.2*lift, 0
    if act in ('roam', 'happy', 'stretch', 'tickle'):
        dy = -lift * (10 if bot else 5) * enter
        step = swing*enter
    elif act in ('poke', 'left', 'right'):
        dx = (-1 if act == 'right' else 1)*5*lift
    elif act in ('drag', 'sway', 'look'):
        dx = swing * (5 if act != 'look' else 2)
    elif act == 'type':
        dy = -2.6*abs(sin(2*t*tau))*enter
    elif act == 'carry':
        step = swing*enter
    p = p.at(dx, dy)
    if not bot:
        suit(p, kind, swing, step)
    droop = enter if act == 'sleep' else (1-t if act == 'stretch' else 0)
    head = p.at(0, 5*droop if not bot else 0)
    if bot:
        saucer(head, swing, int(t*5) - 2)
    elif kind == SPRIG:
        rabbit(head, swing, droop)
    else:
        fox(head, swing, droop)
    if not bot:
        scarf(p, kind, swing)
    visible = act if enter >= .45 else 'idle'
    face(head, kind, visible, t, swing)
    if enter > .08:
        equipment(p.at(0, 24*(1-enter), enter), act, t, bot)
    if act != 'hug':
        mittens(p, bot, act, t, enter)
    if enter > .35:
        signals(p.at(0, -5*(1-enter), .6+.4*enter), act, t)


# Keep the anchor fixed across changes of crop. The saucer lifts into its
# dedicated high hit box when held. Pixel packs use hard edges at sheet scale.
def pet_cell(kind, pack, action, anim, progress):
    w, h, box = anim['frameW'], anim['frameH'], anim['box']
    x, y, k = {ORBI: (29, 38, .294), SPRIG: (37, 39, .452), LUMI: (79, 91, 1.37)}[kind]
    if action == 'react-drag':
        y = 19
    aa = 1 if pack['pixelArt'] else 2
    s = aa*pack['scale']
    pad = 6*s
    cell = Image.new('RGBA', (w*aa + 2*pad, h*aa + 2*pad))
    pen = Pen(cell, pad+(x-box['x'])*s, pad+(y-box['y'])*s, k*s)
    draw_pet(pen, kind, action, progress)
    left, top, right, bottom = cell.getbbox()
    if min(left, top, cell.width-right, cell.height-bottom) < pad:
        raise ValueError(f'{kind}/{action} at {progress:.3f} exceeds its frame')
    cell = cell.crop((pad, pad, w*aa + pad, h*aa + pad))
    return cell if aa == 1 else cell.resize((w, h), Image.Resampling.LANCZOS)


def write_json(path, obj):
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


def pet_pack(kind):
    folder = ASSETS / 'pets' / kind
    path = folder / 'pack.json'
    pack = json.loads(path.read_text(encoding='utf-8'))
    pack.update(name=PETS[kind], author='Ateyolv Orbit', license='AGPL-3.0-only',
                source='Ateyolv Orbit · app/tool/orbit_art.py')
    for action, anim in pack['animations'].items():
        w, h, cols = anim['frameW'], anim['frameH'], anim['cols']
        frames = anim['frames']
        n = max(f['i'] for f in frames) + 1
        rows = (n + cols - 1) // cols
        if (pack['id'] != kind or anim['sheet'] != f'{action}.png' or not action.isascii()
                or not action.replace('-', '').isalnum()):
            raise ValueError(f'Unexpected pet sheet {kind}/{action}')
        sheet = Image.new('RGBA', (w*cols, h*rows))
        # Repeated indices remain holds or reverse passes, exactly as scheduled.
        end = n-1 if action.endswith('-in') or (not anim['loop'] and frames[-1]['i']) else n
        for i in range(n):
            cell = pet_cell(kind, pack, action, anim, i/end)
            sheet.paste(cell, (i % cols * w, i // cols * h))
        sheet.save(folder / anim['sheet'])
    write_json(path, pack)
    print(f'{PETS[kind]}: {len(pack["animations"])} sheets')


def orbit(angle, rx, ry, tilt):
    x, y = rx*cos(angle), ry*sin(angle)
    return x*cos(tilt)-y*sin(tilt), x*sin(tilt)+y*cos(tilt)


def activity_frame(level, phase):
    # Flutter supplies the colour with srcIn. Only the alpha plane is animated.
    canvas = Image.new('L', (480, 384))
    p = Pen(canvas, 240, 192, 4)
    a = phase*tau
    tilt = -.51 + .08*sin(a)
    for i in range(128):
        strength = (i/128)**2
        p.line(round(128+127*strength), 6+2*strength,
               orbit(a+i*tau/128, 48, 26, tilt), orbit(a+(i+1)*tau/128, 48, 26, tilt))
    p.flash(0, 0, 20+2*sin(a), 255, None)
    p.flash(-35, -29, 8 + sin(a), 255, None)
    p.oval(255, 36, 29, 4+cos(a))
    satellites = [(a, 9)]
    if level >= 3:
        satellites.append((a-pi, 6))
    if level == 4:
        satellites.append((a-.52, 5))
    for angle, r in satellites:
        x, y = orbit(angle, 48, 26, tilt)
        p.oval(0, x, y, r+3)
        p.oval(255, x, y, r)
    frame = Image.new('RGBA', (120, 96), 'white')
    frame.putalpha(canvas.resize(frame.size, Image.Resampling.LANCZOS))
    return frame


def activity():
    folder = ASSETS / 'whale'
    folder.mkdir(parents=True, exist_ok=True)
    levels = []
    for level, (count, delay) in enumerate([(1, 0), (24, 30), (24, 20), (36, 20)], 1):
        filename = f'whale_{level}.png'
        sheet = Image.new('RGBA', (min(count, 6)*120, ((count+5)//6)*96))
        for i in range(count):
            sheet.paste(activity_frame(level, i/count), (i % 6 * 120, i // 6 * 96))
        sheet.save(folder / filename)
        levels.append(dict(level=level, image=filename, frames=count, frameMs=delay,
                           source='app/tool/orbit_art.py'))
    write_json(folder/'whale.json', dict(frameWidth=120, frameHeight=96, columns=6, levels=levels))


def sticker(month):
    size = 720 if month else 576
    image = Image.new('RGBA', (size*2, size*2))
    p = Pen(image, size, size, size/100)
    p.oval(ROCK, 0, 0, 89, edge=SNOW, width=5)
    p.oval(INK, 0, 0, 76)
    p.oval(None, 0, 0, 80, edge=TEAL, width=1.1)
    path = [orbit(tau*i/144, 98, 43, -.45) for i in range(145)]
    p.line(TEAL, 2, *path)
    for i in (19, 48, 64, 97, 124):
        p.oval(GOLD, *path[i], 3.3, edge=INK, width=1)
    for x, y, r in [(-73, -25, 4), (-53, -39, 7), (-32, -66, 3), (38, -58, 3),
                    (57, -38, 6), (70, -14, 2), (67, 23, 5), (49, 48, 3),
                    (31, 67, 3), (-50, 40, 4), (-68, 14, 2), (-41, 60, 2)]:
        p.flash(x, y, r, MINT if r < 6 else GOLD, None)
    if month:
        p.oval(GOLD, -26, -28, 36)
        p.oval(INK, -13, -34, 34)
        p.flash(-18, -48, 7, MILK, None)
        draw_pet(p.at(21, -47, .65), ORBI, 'idle', .2)
        draw_pet(p.at(-35, 16, .87), LUMI, 'happy', .16)
        draw_pet(p.at(31, 20, .90), SPRIG, 'idle', .18)
        p.star(0, 52, 33, SUN, INK, 3)
        p.star(0, 50, 28, GOLD)
        p.line(INK, 6, (-6, 46), (1, 41), (1, 58))
        p.line(INK, 5, (-5, 59), (7, 59))
    else:
        draw_pet(p.at(0, -7, 1.32), SPRIG, 'hug', .15)
        p.star(0, 47, 41, SUN, INK, 4, -.12)
        p.star(-1, 45, 34, GOLD, turn=-.12)
        p.flash(-1, 45, 14, MILK, None)
        for d in [-1, 1]:
            p.oval(ICE, d*28, 44, 12, 11, INK, 3)
            p.oval(SNOW, d*28-1, 42, 8, 6)
    return image.resize((size, size), Image.Resampling.LANCZOS)


def widgets():
    WIDGET.mkdir(parents=True, exist_ok=True)
    for action, progress in [('idle', .12), ('happy', .28), ('sleeping', .4)]:
        image = Image.new('RGBA', (720, 720))
        p = Pen(image, 360, 388, 6.5)
        p.oval(ROCK, 0, 1, 46, edge=MINT, width=1.6)
        draw_pet(p, SPRIG, action, progress)
        if action == 'idle':
            p.flash(-38, -24, 7)
            p.flash(36, -29, 5, MINT)
        image.resize((240, 240), Image.Resampling.LANCZOS).save(WIDGET / f'companion_widget_{action}.png')


def main():
    for kind in PETS:
        pet_pack(kind)
    activity()
    stars = ASSETS / 'star'
    stars.mkdir(parents=True, exist_ok=True)
    for month, filename in [(False, 'star_whale.webp'), (True, 'star_month1.webp')]:
        sticker(month).save(stars / filename, lossless=True, method=6, exact=True)
    widgets()


if __name__ == '__main__':
    main()
