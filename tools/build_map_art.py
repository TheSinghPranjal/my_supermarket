"""Cuts the level select ("Game Map") art out of assets/source/game_map.png.

Removes the device frame, clears the tabs, cards, counters and scrollbar (the
app draws those live), extends the awning and floor for taller screens, and
cuts out the item pictures. Run from the project root:
python3 tools/build_map_art.py   Needs Pillow and numpy.
Coordinates match lib/features/missions/presentation/mission_select_screen.dart.
"""
from multiprocessing import Pool

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC, OUT = 'assets/source/game_map.png', 'assets/images/map/'
X0, Y0, X1, Y1 = 15, 15, 1793, 853  # picture area inside the drawn frame
TOP, BOTTOM = 255, 120
rng = np.random.default_rng(2)
srcim = Image.open(SRC).convert('RGB')
src = np.asarray(srcim).astype(np.float32)
H, W, _ = src.shape
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)


def soft(mask, r):
    im = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))
    return (np.asarray(im).astype(np.float32) / 255)[..., None]


def scene():
    # 1. Frame: mirror the picture outwards across the rounded edge.
    R = 137
    cx, cy = np.clip(xx, X0 + R, X1 - R), np.clip(yy, Y0 + R, Y1 - R)
    dx, dy = xx - cx, yy - cy
    d = np.hypot(dx, dy)
    k = np.where(d > R - 2, (2 * (R - 2) - d) / np.maximum(d, 1), 1)
    art = src[np.clip(cy + dy * k, 0, H - 1).round().astype(int), np.clip(cx + dx * k, 0, W - 1).round().astype(int)]

    # 2. Tabs: plain sky behind them, matched to the sky at both ends.
    y0, y1 = 106, 189
    t = np.linspace(0, 1, y1 - y0)[:, None, None]
    sky = np.repeat(np.array([100, 184, 252], np.float32) * (1 - t) + np.array([92, 160, 240], np.float32) * t, W, 1)
    for x, sgn in ((184, 1), (1633, -1)):
        side = src[y0:y1, x - 2:x + 3].mean(1, keepdims=True)
        f = np.clip(1 - (np.arange(W) - x) * sgn / 160, 0, 1)[None, :, None]
        sky = sky * (1 - f) + side * f
    a = (np.clip((xx - 183) / 6, 0, 1) * np.clip((1634 - xx) / 6, 0, 1) * np.clip((yy - y0) / 8, 0, 1) * (yy < y1))[..., None]
    full = art.copy(); full[y0:y1] = sky
    art = art * (1 - a) + full * a
    art[186:216, 360:428] = art[186:216, 432:500]  # the selected tab's pointer
    art[186:190, 225:1580] = art[186:190, 589:592].mean(1, keepdims=True)

    # 3. Board: empty wood where the cards and scrollbar were.
    g = rng.normal(0, 1, (H, W // 16 + 1)).astype(np.float32).repeat(16, 1)[:, :W]
    g = np.asarray(Image.fromarray((g * 40 + 128).clip(0, 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(3))).astype(np.float32) - 128
    wood = np.array([180, 105, 50], np.float32) + (g / g.std() * 2.2)[..., None]
    m = np.zeros((H, W), bool); m[215:787, 238:1594] = True
    a = soft(m, 2)
    art = art * (1 - a) + wood * a

    # 4. Counters.
    for l, r in ((1352, 1390), (1484, 1522)):
        t = np.linspace(0, 1, r - l)[None, :, None]
        art[36:76, l:r] = art[36:76, l:l + 1] * (1 - t) + art[36:76, r:r + 1] * t

    core = art[Y0:Y1, X0:X1]
    CH, CW, _ = core.shape
    is_green = lambda c: (c[..., 1] > c[..., 2] + 25) & (c[..., 1] > c[..., 0] - 5)

    # 5. Taller awning, with leaves climbing up both sides.
    top = core[:3].mean(0)
    top[762:1052] = top[762 + 309:1052 + 309]  # stripes behind the sign
    for l, r in ((168, 238), (1540, 1618)):  # and behind the round buttons
        f = np.linspace(0, 1, r - l)[:, None]
        top[l:r] = top[l] * (1 - f) + top[r] * f
    top[:168], top[1618:] = top[168], top[1618]
    up = np.repeat(top[None], TOP, 0)
    up[:, 731 - 2:731 + 3], up[:, 1062 - 2:1062 + 3] = core[0, 729:734], core[0, 1060:1065]
    n = 56
    idx = np.arange(TOP)[::-1] % (2 * n)
    ref = core[np.where(idx < n, idx, 2 * n - 1 - idx)]
    leaf = is_green(ref); leaf[:, 150:CW - 146] = False
    leaf = np.asarray(Image.fromarray((leaf * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))) > 0
    a = soft(leaf, .8)
    up = up * (1 - a) + ref * a

    # 6. More floor: tiles continuing to the same vanishing point.
    S = 4
    fl = Image.new('RGB', (CW * S, BOTTOM * S), (251, 229, 221))
    dr = ImageDraw.Draw(fl)
    xs = [x - X0 for x in (-60, 60, 165, 275, 375, 470, 577, 687, 765, 875, 987, 1105, 1217, 1320, 1435, 1555, 1660, 1770, 1880)]
    at = lambda x, y: x + (x - (880 - X0)) / 330 * y
    rows = [-20, 10, 48, 92, 145]
    for i in range(len(xs) - 1):
        for j in range(len(rows) - 1):
            if rng.random() < .3:
                dr.polygon([(at(x, y) * S, y * S) for x, y in ((xs[i], rows[j]), (xs[i + 1], rows[j]), (xs[i + 1], rows[j + 1]), (xs[i], rows[j + 1]))], fill=(250, 214, 210))
    for x in xs:
        dr.line([(at(x, 0) * S, 0), (at(x, BOTTOM) * S, BOTTOM * S)], fill=(226, 172, 168), width=7)
    for y in rows:
        dr.line([(0, y * S), (CW * S, y * S)], fill=(226, 172, 168), width=6)
    down = np.asarray(fl.resize((CW, BOTTOM), Image.LANCZOS)).astype(np.float32)
    ref = core[::-1][:BOTTOM]
    bush = is_green(ref); bush[60:] = False; bush[:, 240:1560] = False
    a = soft(bush, .8)
    down = down * (1 - a) + ref * a

    plate = np.concatenate([up, core, down])
    # A second bush in each bottom corner hides where the basket is cut off.
    for l, r, ox in ((28, 232, -78), (1565, 1705, 98)):
        b = plate[TOP + CH - 62:TOP + CH + 60, l:r].copy()
        a = soft(is_green(b) & (np.abs(b[..., 0] - b[..., 1]) > 12), .8)
        y = TOP + CH - 44
        xs0 = max(0, l + ox); xs1 = min(CW, r + ox)
        b, a = b[:, xs0 - l - ox:xs1 - l - ox], a[:, xs0 - l - ox:xs1 - l - ox]
        plate[y:y + 122, xs0:xs1] = plate[y:y + 122, xs0:xs1] * (1 - a) + b * a
    plate = plate.clip(0, 255).astype(np.uint8)
    Image.fromarray(plate).save(OUT + 'scene.webp', quality=92, method=4)
    print('scene', plate.shape)


def buttons():
    # 7. Round buttons.
    for n, (x, y, r) in dict(home=(221, 61, 45), gear=(1602, 61, 45), up=(1564, 246, 26), down=(1567, 753, 26)).items():
        c = Image.fromarray(src[y - r:y + r, x - r:x + r].astype(np.uint8)).resize((r * 6, r * 6), Image.LANCZOS)
        mk = Image.new('L', c.size); ImageDraw.Draw(mk).ellipse((5, 5, r * 6 - 6, r * 6 - 6), fill=255)
        c.putalpha(mk.filter(ImageFilter.GaussianBlur(1)))
        c.save(f'{OUT}{n}.webp', quality=92, method=4)


# 8. Item pictures: flood the card colour away from outside each dark outline.
Z = 3
ITEMS = {
    'banana': ((545, 256, 630, 334), [(590, 300)]), 'bread': ((803, 264, 905, 334), [(855, 300)]),
    'milk': ((1070, 257, 1145, 342), [(1107, 310)]), 'two': ((1320, 264, 1432, 332), [(1352, 300)]),
    'basket': ((284, 402, 376, 495), [(330, 470)]), 'cheese': ((546, 412, 640, 486), [(600, 460)]),
    'register': ((796, 402, 902, 494), [(850, 478)]),
    'scanner': ((1070, 412, 1168, 494), [(1090, 440), (1148, 425), (1148, 436), (1148, 446)]),
    'list': ((1328, 418, 1418, 497), [(1372, 460)]), 'grapes': ((296, 545, 380, 632), [(335, 595)]),
    'donut': ((543, 549, 635, 626), [(565, 590)]), 'cereal': ((810, 549, 890, 633), [(840, 580), (858, 615)]),
    'juice': ((1080, 546, 1138, 633), [(1108, 595)]), 'chips': ((1328, 549, 1410, 632), [(1368, 590)]),
    'frozen': ((298, 692, 384, 769), [(340, 735)]), 'carrot': ((548, 682, 648, 769), [(590, 735)]),
    'shelf': ((811, 693, 916, 770), [(819, 730)]), 'box': ((1062, 692, 1163, 770), [(1090, 740)]),
    'trophy': ((1334, 692, 1426, 772), [(1380, 715)]), 'lock': ((683, 261, 729, 311), [(695, 300)]),
    'star_empty': ((621, 316, 647, 344), [(634, 331)]), 'star': ((1430, 31, 1477, 78), [(1453, 55)]),
    'tab_cart': ((226, 126, 280, 174), [(252, 148)]), 'tab_apple': ((625, 120, 678, 174), [(650, 150)]),
    'tab_milk': ((969, 120, 1017, 174), [(985, 150)]), 'tab_shelf': ((1323, 122, 1383, 172), [(1328, 148)]),
}


def item(n):
    box, seeds = ITEMS[n]
    im = srcim.crop(box); im = im.resize((im.width * Z, im.height * Z), Image.LANCZOS)
    c = np.asarray(im).astype(int)
    bg = c.min(-1) > 178
    if n == 'tab_cart': bg = (c[..., 0] > 200) & (c[..., 1] > 150)
    p = Image.fromarray(np.pad(bg * 255, 1, constant_values=255).astype(np.uint8)).copy()
    ImageDraw.floodfill(p, (0, 0), 100)
    fg = Image.fromarray(np.where(np.asarray(p) == 100, 0, 255).astype(np.uint8)).copy()
    for x, y in seeds:
        pt = ((x - box[0]) * Z + 1, (y - box[1]) * Z + 1)
        if fg.getpixel(pt) == 255: ImageDraw.floodfill(fg, pt, 200)
        elif fg.getpixel(pt) == 0: print('seed misses', n, (x, y))
    al = Image.fromarray(((np.asarray(fg) == 200) * 255).astype(np.uint8)).crop((1, 1, im.width + 1, im.height + 1))
    im.putalpha(al.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1)))
    if n == 'two':  # the front fruit is also the single apple
        ap = im.crop((0, 0, 65 * Z, im.height)); q = np.asarray(ap).copy()
        X = np.arange(ap.width)[None] / Z + box[0]; Y = np.arange(ap.height)[:, None] / Z + box[1]
        keep = (((X - 1353) / 27) ** 2 + ((Y - 301) / 28) ** 2 <= 1) | ((Y < 284) & (X < 1374))
        q[..., 3] = q[..., 3] * soft(keep, 1)[..., 0]
        ap = Image.fromarray(q); ap.crop(ap.getbbox()).save(OUT + 'apple.webp', quality=92, method=4)
    im.crop(im.getchannel('A').getbbox()).save(f'{OUT}{n}.webp', quality=92, method=4)


def job(n):
    {'scene': scene, 'buttons': buttons}.get(n, lambda: item(n))()


if __name__ == '__main__':
    with Pool(4) as pool:
        pool.map(job, ['scene', 'buttons', *ITEMS], chunksize=1)
