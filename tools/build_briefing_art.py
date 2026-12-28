"""Cuts the level popup out of assets/source/briefing.png.

Makes an empty panel (the app writes the title, story and items), plus the
panda, the crate and the buttons. Run from the project root:
python3 tools/build_briefing_art.py
Needs Pillow, numpy and opencv-python-headless.
Coordinates match lib/features/missions/presentation/mission_briefing.dart.
"""
import os

import cv2
import numpy as np
from PIL import Image, ImageDraw

SRC, OUT = 'assets/source/briefing.png', 'assets/images/briefing/'
os.makedirs(OUT, exist_ok=True)
srcim = Image.open(SRC).convert('RGB')
src = np.asarray(srcim).astype(np.float32)
H, W, _ = src.shape
Z = 2


def save(im, name):
    im.save(f'{OUT}{name}.webp', quality=92, method=4)


def crop(a, box, alpha=None):
    l, t, r, b = box
    im = Image.fromarray(a[t:b, l:r].clip(0, 255).astype(np.uint8)).resize(((r - l) * Z, (b - t) * Z), Image.LANCZOS)
    if alpha is not None:
        im.putalpha(Image.fromarray((alpha * 255).clip(0, 255).astype(np.uint8)).resize(im.size, Image.LANCZOS))
    return im


def mask(box, draw):
    """Antialiased mask; [draw] gets a pen working in picture pixels."""
    l, t, r, b = box
    k = 4
    m = Image.new('L', ((r - l) * k, (b - t) * k))
    draw(ImageDraw.Draw(m), lambda *p: [((x - l) * k, (y - t) * k) for x, y in p], k)
    return np.asarray(m.resize(((r - l) * Z, (b - t) * Z), Image.LANCZOS)).astype(np.float32) / 255


def rrect(box, rad):
    l, t, r, b = box
    return mask(box, lambda d, p, k: d.rounded_rectangle([*p((l + .5, t + .5))[0], *p((r - .5, b - .5))[0]], rad * k, fill=255))


def hfill(a, l, t, r, b):
    lc, rc = a[t:b, l - 3:l].mean(1, keepdims=True), a[t:b, r:r + 3].mean(1, keepdims=True)
    k = np.linspace(0, 1, r - l)[None, :, None]
    a[t:b, l:r] = cv2.GaussianBlur((lc * (1 - k) + rc * k).astype(np.float32), (0, 0), 2)


a = src.copy()
# Title: carry the plain ends of the banner across, following its curve.
curve = lambda x: ((x - 905) / 310) ** 2 * 15
ends = []
for x0 in (614, 1188):
    ends.append(np.mean([[src[int(round(195 + v + curve(x)))][x] for v in range(80)] for x in range(x0, x0 + 14)], 0))
for x in range(622, 1194):
    k = (x - 622) / 572
    col = (ends[0] * (1 - k) + ends[1] * k)[:, :]
    w = min(1, (x - 621) / 12, (1194 - x) / 12)
    y = int(round(195 + curve(x)))
    v = np.minimum(1, np.minimum(np.arange(80) / 6, (79 - np.arange(80)) / 6))[:, None] * w
    a[y:y + 80, x] = a[y:y + 80, x] * (1 - v) + col * v
hfill(a, 730, 332, 1292, 420)  # story
hfill(a, 1318, 434, 1405, 448)
hfill(a, 709, 446, 1405, 596)  # apple, crate
hfill(a, 709, 596, 1312, 620)
for box in ((386, 335, 594, 396), (386, 396, 640, 446), (386, 446, 706, 606), (450, 606, 706, 616)):
    hfill(a, *box)  # panda
# Its feet, up to the edge of the yellow button.
yy, xx = np.mgrid[0:H, 0:W]
button = np.hypot(np.maximum(np.maximum(612 - xx, xx - 820), 0), yy - 687.5) < 63
f = ((yy >= 614) & (yy < 658) & (xx >= 434) & (xx < 612) & ~button).astype(np.float32)
f = np.where(f > 0, cv2.GaussianBlur(f, (0, 0), 1.2) ** .3, 0)[..., None]
a = a * (1 - f) + a[598:606, 500:540].mean((0, 1)) * f

panel = (316, 160, 1486, 812)


def shape(d, p, k):
    d.rounded_rectangle([*p((337, 194))[0], *p((1462, 784))[0]], 57 * k, fill=255)
    top = [(x, 178.5 + ((x - 905) / 315) ** 2 * 21) for x in range(590, 1222, 3)]
    d.polygon(p(*top, (1222, 260), (590, 260)), fill=255)
    d.ellipse([*p((1418 - 48, 225 - 48))[0], *p((1418 + 48, 225 + 48))[0]], fill=255)


m = mask(panel, shape)
shadow = cv2.GaussianBlur(np.roll(m, 8 * Z, 0), (0, 0), 7 * Z) * .42
im = np.asarray(crop(a, panel)).astype(np.float32)
al = m + shadow * (1 - m)
rgb = im * (m / np.maximum(al, 1e-4))[..., None] + np.array([40, 10, 60]) * (1 - m / np.maximum(al, 1e-4))[..., None]
save(Image.fromarray(np.dstack([rgb, al * 255]).clip(0, 255).astype(np.uint8)), 'panel')


def patch(box, name, cut=None):
    """A piece of the same panel, feathered so it melts back into it."""
    l, t, r, b = box
    e = np.zeros((b - t, r - l), np.float32)
    e[3:-3, 3:-3] = 1
    if cut:
        cut(e, l, t)
    save(crop(src, box, cv2.GaussianBlur(e, (0, 0), 1.4)), name)


def panda(e, l, t):
    e[:448 - t, 640 - l:] = 0  # speech bubble tail
    e[:396 - t, 594 - l:] = 0  # sparkles
    e[606 - t:, :450 - l] = 0  # trees
    e[button[t:t + e.shape[0], l:l + e.shape[1]]] = 0


def crate(e, l, t):
    e[594 - t:, 1312 - l:] = 0  # trees
    e[:448 - t, :1318 - l] = 0  # speech bubble


patch((386, 335, 706, 658), 'milo', panda)
patch((1072, 434, 1405, 620), 'crate', crate)
for name, box in dict(not_now=(550, 628, 882, 747), go=(905, 628, 1268, 747)).items():
    save(crop(src, box, rrect(box, 59)), name)
box = (1372, 179, 1464, 271)
save(crop(src, box, rrect(box, 46)), 'close')

# Bella waves from the side of the picture.
l, t, r, b = 1582, 452, 1790, 796
g = srcim.crop((l, t, r, b)).resize(((r - l) * Z, (b - t) * Z), Image.LANCZOS)
bgr = np.asarray(g)[..., ::-1].copy()
gm = np.full(bgr.shape[:2], cv2.GC_PR_BGD, np.uint8)
poly = lambda v, *q: cv2.fillPoly(gm, [np.array([((x - l) * Z, (y - t) * Z) for x, y in q], np.int32)], v)
poly(cv2.GC_PR_FGD, (1648, 460), (1690, 520), (1735, 480), (1772, 500), (1755, 580), (1755, 640), (1786, 690), (1775, 755), (1722, 790), (1628, 790), (1612, 690), (1588, 650), (1605, 590), (1650, 540))
poly(cv2.GC_FGD, (1620, 600), (1660, 555), (1720, 560), (1745, 600), (1720, 650), (1640, 650))
poly(cv2.GC_FGD, (1640, 665), (1690, 665), (1700, 745), (1630, 745))
poly(cv2.GC_FGD, (1685, 712), (1775, 700), (1765, 745), (1695, 750))
poly(cv2.GC_FGD, (1660, 480), (1680, 540), (1700, 545), (1690, 500))
poly(cv2.GC_FGD, (1728, 540), (1745, 500), (1760, 500), (1745, 550))
cv2.setRNGSeed(1)
cv2.grabCut(bgr, gm, None, np.zeros((1, 65)), np.zeros((1, 65)), 6, cv2.GC_INIT_WITH_MASK)
fg = ((gm == 1) | (gm == 3)).astype(np.uint8)
fg = cv2.morphologyEx(fg, cv2.MORPH_OPEN, np.ones((7, 7), np.uint8))
fg = cv2.morphologyEx(fg, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
_, lab, st, _ = cv2.connectedComponentsWithStats(fg)
fg = (lab == 1 + st[1:, 4].argmax()).astype(np.float32)
g.putalpha(Image.fromarray((cv2.GaussianBlur(fg, (0, 0), 1.3) * 255).astype(np.uint8)))
save(g.crop(g.getchannel('A').getbbox()), 'bella')

# Milo without the card behind him, for the counter scenes.
im = Image.open(f'{OUT}milo.webp').convert('RGBA')
c = np.asarray(im).astype(int)
card = (np.abs(c[..., :3] - np.array([255, 241, 221])).max(-1) < 46) | (c[..., 3] < 250)
_, lab = cv2.connectedComponents(np.pad(card.astype(np.uint8), 1, constant_values=1), connectivity=4)
fg = (lab[1:-1, 1:-1] != lab[0, 0]).astype(np.uint8)
fg = cv2.morphologyEx(fg, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)))
_, lab, st, _ = cv2.connectedComponentsWithStats(fg)
fg = (lab == 1 + st[1:, 4].argmax()).astype(np.float32)
im.putalpha(Image.fromarray((np.clip(cv2.GaussianBlur(fg, (0, 0), 1.4) * 2 - 1, 0, 1) * 255).astype(np.uint8)))
# The button hid one foot: mirror the other.
a = np.asarray(im).copy()
a[578:, 271:] = 0
a[578:, 304:420] = a[578:, 155:271][:, ::-1]
im = Image.fromarray(a)
im.save(f'{OUT}milo_cut.webp', quality=92, method=4)
