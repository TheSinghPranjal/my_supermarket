"""Cuts the customers and the pointing glove out of the supplied pictures, so
they can move. Run from the project root:  python3 tools/build_people_art.py
Needs Pillow, numpy and opencv-python-headless.
Canvas sizes match lib/features/customers/presentation/shopper.dart.
"""
import os

import cv2
import numpy as np
from PIL import Image, ImageDraw

OUT = 'assets/images/people/'
os.makedirs(OUT, exist_ok=True)


def load(name, box):
    l, t, r, b = box
    im = Image.open(f'assets/source/{name}.png').convert('RGB').crop(box)
    return np.asarray(im.resize(((r - l) * 2, (b - t) * 2), Image.LANCZOS)).astype(np.float32)


def outside(rgb, step, seeds=(), walls=()):
    """Everything reached from the edge without crossing a drawn outline."""
    h, w = rgb.shape[:2]
    img = cv2.bilateralFilter(rgb.clip(0, 255).astype(np.uint8), 5, 12, 3).copy()
    m = np.zeros((h + 2, w + 2), np.uint8)
    for a, b in walls:
        cv2.line(m, (a[0] + 1, a[1] + 1), (b[0] + 1, b[1] + 1), 1, 3)
    edge = [(x, y) for x in range(0, w, 6) for y in (0, h - 1)] + [(x, y) for y in range(0, h, 6) for x in (0, w - 1)]
    for p in edge + list(seeds):
        if not m[p[1] + 1, p[0] + 1]:
            cv2.floodFill(img, m, p, 0, (step,) * 3, (step,) * 3, 4 | cv2.FLOODFILL_MASK_ONLY | (2 << 8))
    return m[1:-1, 1:-1] == 2


def solid(mask, open_=5):
    m = mask.astype(np.uint8)
    el = lambda n: cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (n, n))
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, el(open_))
    n, lab, st, _ = cv2.connectedComponentsWithStats(m)
    m = (lab == 1 + st[1:, 4].argmax()).astype(np.uint8)
    # fill pinholes, then draw the edge in by a hair to lose the background's glow
    c, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    cv2.drawContours(m, c, -1, 1, -1)
    return cv2.erode(m, el(3))


def save(rgb, mask, name):
    al = np.clip(cv2.GaussianBlur(mask.astype(np.float32), (0, 0), 1.2) * 1.6 - .3, 0, 1) * 255
    Image.fromarray(np.dstack([rgb, al]).clip(0, 255).astype(np.uint8)).save(f'{OUT}{name}.webp', quality=92, method=4)
    print(name, mask.shape[::-1])


def halves(p, name, body, hand):
    """[hand] moves behind [body]; both are masks over the same canvas."""
    save(p, body, f'{name}_body')
    save(p, hand, f'{name}_hand')


# ---------------------------------------------------------------- the glove
p = load('bag', (1140, 288, 1270, 412))
purple = (p[..., 2] > 90) & (p[..., 1] < 95) & (p[..., 0] < 130) & (p[..., 2] - p[..., 0] > 30)
yy, xx = np.mgrid[0:p.shape[0], 0:p.shape[1]]
purple &= ~((xx > 216) & (yy < 150) & (xx > 235))
c, _ = cv2.findContours(cv2.morphologyEx(purple.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8)), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
m = np.zeros(p.shape[:2], np.uint8)
cv2.drawContours(m, [max(c, key=cv2.contourArea)], -1, 1, -1)
m = cv2.morphologyEx(m, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (15, 15)))
rim = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (11, 11)))
k = np.clip(cv2.GaussianBlur(m.astype(np.float32), (0, 0), 1) * 1.4 - .2, 0, 1)[..., None]
save(p * k + 255 * (1 - k), rim, 'glove')

# ---------------------------------------------------------------- Milo
p = load('weigh', (1326, 244, 1634, 641))
yy, xx = np.mgrid[0:p.shape[0], 0:p.shape[1]]
m = solid(~outside(p, 5), 7)
low = (yy > 335) & (yy < 520)
halves(p, 'milo', m & ~(low & (xx < np.where(yy < 402, 112, 134))), m & low & (xx < np.where(yy < 402, 112, 152)))

im = Image.open('assets/images/reward/milo.webp').convert('RGBA')
q = np.asarray(im).astype(np.float32)
p = q[..., :3].copy()
yy, xx = np.mgrid[0:p.shape[0], 0:p.shape[1]]
gone = q[..., 3] < 250
o = outside(np.where(cv2.dilate(gone.astype(np.uint8), np.ones((5, 5)))[..., None] > 0, 255, p), 4,
            [(60, 480), (720, 420), (720, 700), (600, 640), (720, 60), (40, 60), (150, 600)])
m = solid(~(o | gone), 9)
m &= ~((xx > 596) & (yy > 850))  # his shadow
low = (yy > 362) & (yy < 580)
halves(p, 'milo_joy', m & ~(low & (xx > np.where(yy < 412, 644, 618))), m & low & (xx > np.where(yy < 412, 644, 600)))

# ---------------------------------------------------------------- Tutu
p = load('paid', (132, 340, 424, 676))
m = ~outside(p, 5)
yy, xx = np.mgrid[0:p.shape[0], 0:p.shape[1]]
m &= ~((p[..., 2] > 170) & (p[..., 2] > p[..., 1] + 12) & (yy < 110))  # window
m = solid(m, 9)
m &= ~((p[..., 0] > 175) & (p[..., 1] > 130) & (p[..., 2] > 90) & (yy > 566) & (xx > 285) & (xx < 360))
save(p, m, 'tutu')

# ---------------------------------------------------------------- Ollie
p = load('briefing_ollie', (388, 334, 662, 622))
yy, xx = np.mgrid[0:p.shape[0], 0:p.shape[1]]
at = lambda x, y: ((380 + x / 4 - 388) * 2, (330 + y / 4 - 334) * 2)  # from the 4x close-up
m = ~outside(p, 5)
m &= ~((yy > at(0, 1040)[1]) & (p.min(-1) > 125) & (p.max(-1) - p.min(-1) < 70) & ((xx < at(345, 0)[0]) | (xx > at(805, 0)[0])
                                                                                     | ((xx > at(528, 0)[0]) & (xx < at(594, 0)[0]))))
m = solid(m & (yy < at(0, 1146)[1]), 9)
m &= ~((yy > at(0, 984)[1]) & (p.min(-1) > 125) & (p[..., 0] - p[..., 2] > 8) & (xx > at(534, 0)[0]) & (xx < at(590, 0)[0]))
bands = ((440, 585, 815, 815), (585, 735, 752, 735), (735, 872, 763, 763))  # from y, to y, body's edge, hand's edge
inside = lambda e: np.any([(yy >= at(0, b[0])[1]) & (yy < at(0, b[1])[1]) & (xx > at(b[e], 0)[0]) for b in bands], 0)
halves(p, 'ollie', m & ~inside(2), m & inside(3))

# ---------------------------------------------------------------- Poppy
p = load('weigh_poppy', (1292, 274, 1582, 656))
yy, xx = np.mgrid[0:p.shape[0], 0:p.shape[1]]
at = lambda x, y: ((1285 + x / 4 - 1292) * 2, (270 + y / 4 - 274) * 2)  # from the 4x close-up
m = ~outside(p, 5)
m &= ~((yy > at(0, 1300)[1]) & ((xx < at(338, 0)[0]) | (xx > at(902, 0)[0])))  # the shadow
m = solid(m & (yy < at(0, 1532)[1]), 9)
gap = (yy > at(0, 1304)[1]) & (yy < at(0, 1500)[1]) & (xx > at(606, 0)[0]) & (xx < at(662, 0)[0])
m &= ~(gap & (p.max(-1) > 135) & ((p[..., 1] > p[..., 0]) | (yy > at(0, 1384)[1])) & ((yy < at(0, 1376)[1]) | (p[..., 0] > 190)))
cuff = np.interp(yy, [at(0, 700)[1], at(0, 866)[1]], [at(308, 0)[0], at(236, 0)[0]])
low = (yy > at(0, 505)[1]) & (yy < at(0, 872)[1])
halves(p, 'poppy', m & ~(low & (xx < cuff)), m & low & (xx < cuff + np.where(yy > at(0, 700)[1], 10, 0)))

# ---------------------------------------------------------------- Coco
p = load('briefing_coco', (373, 311, 653, 651))
yy, xx = np.mgrid[0:p.shape[0], 0:p.shape[1]]
at = lambda x, y: (round((370 + x / 4 - 373) * 2), round((305 + y / 4 - 311) * 2))  # from the 4x close-up
box = lambda l, t, r, b: (xx > at(l, 0)[0]) & (xx < at(r, 0)[0]) & (yy > at(0, t)[1]) & (yy < at(0, b)[1])


def poly(*pts):
    k = np.zeros(p.shape[:2], np.uint8)
    cv2.fillPoly(k, [np.array([at(*q) for q in pts], np.int32)], 1)
    return k > 0


board = poly((845, 595), (905, 600), (920, 578), (1040, 585), (1045, 625), (1120, 650), (1115, 700), (1010, 1018), (960, 1020),
             (770, 968), (716, 942), (716, 900), (768, 780), (815, 640))
m = ~outside(p, 5, seeds=[at(775, 725)])
floor = (yy > at(0, 1184)[1]) & (p.min(-1) > 125)
m &= ~(floor & ((xx < at(345, 0)[0]) | (xx > at(772, 0)[0])))  # the shadow
gap = floor & box(534, 1184, 584, 1262)
whisker = (p.mean(-1) < 195) & (box(860, 405, 945, 540) | box(105, 535, 205, 670))
hidden = poly((752, 768), (778, 800), (783, 990), (690, 990), (690, 880))  # the shirt behind the clipboard
hand = solid(m & board, 9)
body = solid((m & ~board & (yy < at(0, 1366)[1])) | (hidden & board), 9).astype(bool) & ~gap | whisker
q = p.copy()
shirt = np.full_like(p, (128, 207, 242))
cv2.line(shirt, at(772, 785), at(778, 992), (22, 84, 120), 7, cv2.LINE_AA)
k = hidden & cv2.dilate(board.astype(np.uint8), np.ones((5, 5), np.uint8)).astype(bool)
q[k] = shirt[k]
save(q, body, 'coco_body')
save(p, hand, 'coco_hand')

# ---------------------------------------------------------------- Kiki
box = (180, 288, 392, 544)
p = load('scan_penguin', box)
h, w = p.shape[:2]
yy, xx = np.mgrid[0:h, 0:w]
at = lambda x, y: (int((150 + x / 4 - box[0]) * 2), int((270 + y / 4 - box[1]) * 2))  # from the 4x close-up
m = ~outside(p, 5, walls=[(at(405, 1003), at(730, 1003)), (at(925, 940), at(905, 1010)), (at(905, 1010), at(862, 1075))])
belly = at(0, 1003)[1]
m &= ~((yy > belly) & (xx > at(424, 0)[0]) & (xx < at(712, 0)[0]))
m &= ~((yy > at(0, 930)[1]) & (xx > at(912, 0)[0] - (yy - at(0, 1000)[1]).clip(0) * .6))
m &= ~((p[..., 1] > 115) & (p[..., 2] > 165) & (p[..., 2] - p[..., 0] > 60) & (yy > 60) & (yy < 150) & ((xx > 370) | (xx < 20)))
m &= ~((p[..., 0] > 150) & (p[..., 0] > p[..., 2] + 12) & (yy > 440) & ~((xx > 130) & (xx < 290) & (yy < belly)))
m = solid(m, 9)
save(p, m, 'kiki_half')

# Kiki standing: a tummy and feet drawn to match, behind the picture.
H, Z = 660, 4
low = Image.new('RGBA', (w * Z, H * Z))
d = ImageDraw.Draw(low)
line = (18, 10, 44, 255)


def egg(cx, cy, rx, ry, fill, edge=0):
    for g, col in ((edge, line), (0, fill)):
        d.ellipse([(cx - rx - g) * Z, (cy - ry - g) * Z, (cx + rx + g) * Z, (cy + ry + g) * Z], fill=col)


mid = at(565, 0)[0]
for s in (-1, 1):
    egg(mid + s * 62, 622, 48, 21, (250, 158, 22, 255), 6)
    egg(mid + s * 62 - 6, 615, 32, 9, (255, 196, 66, 255))
egg(mid, 470, 142, 146, (38, 56, 104, 255), 6)
tum = p[belly - 22:belly - 10, at(600, 0)[0]:at(690, 0)[0]].mean((0, 1))
egg(mid, 462, 108, 136, (*(int(v) for v in tum), 255))
full = np.asarray(low.resize((w, H), Image.LANCZOS)).astype(np.float32).copy()
sh = np.clip((np.arange(H) - 480) / 130, 0, 1)[:, None, None] ** 1.5  # a little shade towards the feet
full[..., :3] = full[..., :3] * (1 - .13 * sh * np.array([1, 1, .6]))
al = np.clip(cv2.GaussianBlur(m.astype(np.float32), (0, 0), 1.2) * 1.6 - .3, 0, 1)[..., None]
fa = full[:h, :, 3:] / 255
oa = al + fa * (1 - al)
full[:h, :, :3] = (p * al + full[:h, :, :3] * fa * (1 - al)) / np.maximum(oa, 1e-3)
full[:h, :, 3:] = oa * 255
Image.fromarray(full.clip(0, 255).astype(np.uint8)).save(f'{OUT}kiki.webp', quality=92, method=4)
print('kiki', (w, H))
