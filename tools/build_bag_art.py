"""Cuts the bagging counter art out of assets/source/bag.png.

Removes the device frame, clears what the app draws live, extends the picture
for taller screens, and cuts out the panda, bags and buttons. Run from the project
root:  python3 tools/build_bag_art.py
Needs Pillow, numpy and opencv-python-headless.
Coordinates match lib/features/bagging/presentation/bagging_scene.dart.
"""
import os

import cv2
import numpy as np
from PIL import Image, ImageDraw

SRC, OUT = 'assets/source/bag.png', 'assets/images/bag/'
X0, Y0, X1, Y1 = 16, 18, 1823, 835  # picture area inside the drawn frame
TOP, BOTTOM = 255, 120
os.makedirs(OUT, exist_ok=True)
src = np.asarray(Image.open(SRC).convert('RGB')).astype(np.float32)


def save(im, name):
    if not isinstance(im, Image.Image):
        im = Image.fromarray(im.clip(0, 255).astype(np.uint8))
    im.save(f'{OUT}{name}.webp', quality=92, method=4)


def hfill(a, l, t, r, b, blur=1.5):
    """Wipes a box by blending each row from its left edge to its right."""
    lc, rc = a[t:b, l - 3:l].mean(1, keepdims=True), a[t:b, r:r + 3].mean(1, keepdims=True)
    k = np.linspace(0, 1, r - l)[None, :, None]
    a[t:b, l:r] = cv2.GaussianBlur((lc * (1 - k) + rc * k).astype(np.float32), (0, 0), blur)


def patch(a, box, name):
    """A piece of the picture, feathered so it melts back into the scene."""
    l, t, r, b = box
    e = np.zeros((b - t, r - l), np.float32)
    e[4:-4, 4:-4] = 255
    im = Image.fromarray(a[t:b, l:r].clip(0, 255).astype(np.uint8)).resize(((r - l) * 2, (b - t) * 2), Image.LANCZOS)
    im.putalpha(Image.fromarray(cv2.GaussianBlur(e, (0, 0), 1.6).astype(np.uint8)).resize(im.size, Image.LANCZOS))
    save(im, name)


def pill(a, box, rad, name):
    l, t, r, b = box
    im = Image.fromarray(a[t:b, l:r].clip(0, 255).astype(np.uint8)).resize(((r - l) * 2, (b - t) * 2), Image.LANCZOS)
    m = Image.new('L', (im.width * 2, im.height * 2))
    ImageDraw.Draw(m).rounded_rectangle((3, 3, m.width - 4, m.height - 4), rad * 4, fill=255)
    im.putalpha(m.resize(im.size, Image.LANCZOS))
    save(im, name)


# ------------------------------------------------------------ cut-outs
a = src.copy()
R = 134  # carry each row on past the rounded corners
for y in range(Y0, Y1):
    d = max(Y0 + R - y, y - (Y1 - 1 - R), 0)
    ins = int(np.ceil(R - np.sqrt(max(R * R - d * d, 0)))) + (12 if d else 0)
    a[y, :X0 + ins] = a[y, X0 + ins:X0 + ins + 3].mean(0)
    a[y, X1 - ins:] = a[y, X1 - ins - 3:X1 - ins].mean(0)

yy, xx = np.mgrid[0:len(a), 0:a.shape[1]]
m = (np.hypot(xx - 112.5, yy - 74) < 53) & (xx < 112) & (yy < 72) & (np.hypot(xx - 112.5, yy - 74) > 41)
a = np.where(m[..., None], a[:, np.clip(225 - xx[0], 0, a.shape[1] - 1)], a)  # home button's rim, from its other side
patch(a, (1424, 330, 1688, 641), 'panda')
pill(a, (62, 24, 163, 125), 50, 'home')
pill(a, (1280, 20, 1386, 124), 52, 'help')

# ---------------------------------------------------------------- bags
BW, BH = 400, 400  # each bag's box; its middle and bottom line up in all of them
yy, xx = np.mgrid[0:BH, 0:BW].astype(np.float32)
MID, TOPY = 200, 382


def lut(frm, to):
    """Colours of one bag for the shades of another."""
    f, t = frm.reshape(-1, 3), to.reshape(-1, 3)
    f, t = np.sort(f.sum(1)), t[np.argsort(t.sum(1))]
    t = np.stack([np.convolve(np.pad(t[:, i], 40, 'edge'), np.ones(81) / 81, 'valid') for i in range(3)], 1)
    q = np.linspace(0, len(f) - 1, 256).astype(int)
    u = np.linspace(0, len(t) - 1, 256).astype(int)
    return lambda p: np.stack([np.interp(p.sum(-1), f[q], t[u, i]) for i in range(3)], -1)


def bag(cx, name, mend=None, recolour=None, blank=False):
    p = a[TOPY:TOPY + BH, cx - MID:cx - MID + BW].copy()
    if mend:
        mend(p)
    # Seed: the drawn outline, a little inside and a little outside, then let
    # the colours decide where the edge really is.
    poly = np.array([(-154, 88), (-146, 80), (-135, 74), (135, 74), (146, 80), (156, 88), (190, 362), (180, 376), (165, 383), (0, 386),
                     (-165, 383), (-180, 376), (-191, 362)], np.float32) + (MID, 0)
    body = np.zeros((BH, BW), np.uint8)
    cv2.fillPoly(body, [poly.astype(np.int32)], 1)
    e = lambda rx, ry: ((xx - MID) / rx) ** 2 + ((yy - 108) / ry) ** 2 < 1
    arch = (e(90, 101) & ~e(56, 62) & (yy < 108)).astype(np.uint8)
    seed = body | arch
    el = lambda n: cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (n, n))
    gc = np.where(cv2.dilate(seed, el(13)) > 0, cv2.GC_PR_BGD, cv2.GC_BGD).astype(np.uint8)
    gc[seed > 0] = cv2.GC_PR_FGD
    gc[cv2.erode(seed, el(15)) > 0] = cv2.GC_FGD
    gc[(p.min(-1) > 205) & (cv2.erode(body, el(15)) == 0)] = cv2.GC_BGD  # white rim
    cv2.grabCut(p.clip(0, 255).astype(np.uint8)[..., ::-1].copy(), gc, None, np.zeros((1, 65)), np.zeros((1, 65)), 4, cv2.GC_INIT_WITH_MASK)
    m = ((gc == 1) | (gc == 3)).astype(np.uint8)
    m = cv2.morphologyEx(cv2.morphologyEx(m, cv2.MORPH_CLOSE, el(7)), cv2.MORPH_OPEN, el(7))
    _, lab, st, _ = cv2.connectedComponentsWithStats(m)
    m = (lab == 1 + st[1:, 4].argmax()).astype(np.uint8)
    m &= cv2.dilate(m[:, np.clip(2 * MID - np.arange(BW), 0, BW - 1)], el(7))  # both sides alike: drops bits of counter
    # The capacity and, for the spare bag, its label are drawn by the app.
    hfill(p, MID - 48, 318, MID + 50, 358, .8)
    if recolour is not None:
        hsv = cv2.cvtColor((p / 255).astype(np.float32), cv2.COLOR_RGB2HSV)
        sel = np.clip((hsv[..., 1] - .12) * 6, 0, 1) * ((hsv[..., 0] > 170) & (hsv[..., 0] < 260))
        hsv[..., 0] += sel * recolour
        hsv[..., 1] *= 1 - .25 * sel
        p = cv2.cvtColor(hsv, cv2.COLOR_HSV2RGB) * 255
    if blank:
        lab = Image.fromarray(p.clip(0, 255).astype(np.uint8)).resize((BW * 4, BH * 4), Image.LANCZOS)
        ImageDraw.Draw(lab).rounded_rectangle((80 * 4, 135 * 4, 325 * 4, 298 * 4), 36 * 4, fill=(255, 243, 222), outline=(104, 44, 178), width=13)
        p = np.asarray(lab.resize((BW, BH), Image.LANCZOS)).astype(np.float32)
    Z = 2
    big = cv2.resize(p, None, fx=Z, fy=Z, interpolation=cv2.INTER_CUBIC)
    am = np.clip(cv2.GaussianBlur(cv2.resize(m.astype(np.float32), None, fx=Z, fy=Z), (0, 0), 2) * 2.2 - .7, 0, 1)
    # White sticker rim, fading out where the counter begins, as in the picture.
    rim = np.clip(cv2.GaussianBlur(cv2.dilate((am > .5).astype(np.float32), el(17)), (0, 0), 1.6) * 1.6 - .3, 0, 1)
    rim *= np.clip((205 - np.arange(BH * Z) / Z) / 14, 0, 1)[:, None]
    al = am + rim * (1 - am)
    rgb = (big * am[..., None] + 255 * (rim * (1 - am))[..., None]) / np.maximum(al, 1e-3)[..., None]
    out = np.dstack([rgb, al * 255]).clip(0, 255).astype(np.uint8)
    save(Image.fromarray(out), name)
    # What stands before the shopping: the front, its lip and the near handle.
    Y, X = np.mgrid[0:BH * Z, 0:BW * Z].astype(np.float32) / Z
    t = np.clip((X - MID) / 155, -1, 1)
    front = Y > 109 - 13 * t * t
    e = lambda rx, ry: ((X - MID) / rx) ** 2 + ((Y - 108) / ry) ** 2 < 1
    front = front | (e(92, 103) & ~e(69, 78) & (Y < 110))
    fm = cv2.GaussianBlur(front.astype(np.float32), (0, 0), 1) * am
    save(Image.fromarray(np.dstack([big, fm * 255]).clip(0, 255).astype(np.uint8)), f'{name}_front')


def mend_yellow(p):  # the arrow lies over the right half: mirror the left
    p[:126, MID:] = p[:126, 1:MID + 1][:, ::-1]


def mend_blue(p):  # the hand hides the top of the handle: borrow the green one
    g = a[TOPY:TOPY + BH, 361 - MID:361 - MID + BW]
    f = lut(g[40:70, 105:135], p[40:70, 105:135])
    green = (g[..., 1] - np.maximum(g[..., 0], g[..., 2]) > 12) | (g.max(-1) < 95)
    k = cv2.GaussianBlur(green.astype(np.float32), (0, 0), .7)[:36, :, None]
    new = f(g[:36]) * k + 255 * (1 - k)
    k = np.clip((36 - np.arange(36)) / 6, 0, 1)[:, None, None]
    p[:36] = p[:36] * (1 - k) + new * k


bag(361, 'fresh')
bag(795, 'bakerySnacks', mend_yellow)
bag(1207, 'cold', mend_blue)
bag(1207, 'home_more', mend_blue, 70, True)

# --------------------------------------------------------------- plate
for box in ((276, 50, 650, 96), (1500, 52, 1550, 90), (1682, 52, 1730, 90), (1572, 662, 1726, 746)):
    hfill(a, *box)


def wipe(l, t, r, b, x0, x1, soft=10):
    """Repaints a box with columns x0 (left) to x1 (right), soft at both sides."""
    c0, c1 = src[t:b, x0:x0 + 5].mean(1, keepdims=True), src[t:b, x1:x1 + 5].mean(1, keepdims=True)
    k = np.linspace(0, 1, r - l)[None, :, None]
    q = np.clip(np.minimum(np.arange(l, r) - l, r - 1 - np.arange(l, r)) / soft, 0, 1)[None, :, None]
    a[t:b, l:r] = a[t:b, l:r] * (1 - q) + (c0 * (1 - k) + c1 * k) * q


# The tray without its words and shopping.
wipe(505, 148, 1278, 380, 380, 1400, 4)
# Wall, floor and counter where the bags stood.
wipe(166, 372, 572, 812, 574, 574, 24)
wipe(158, 588, 586, 812, 574, 574, 5)
wipe(584, 372, 1010, 812, 574, 1002)
wipe(1000, 372, 1364, 452, 1002, 1366)
wipe(1000, 452, 1412, 812, 1002, 1408, 6)
# Behind the panda; the tray's corner is the mirrored left one.
wipe(1440, 372, 1690, 450, 1358, 1688)
wipe(1412, 450, 1690, 640, 1406, 1688, 5)
a[336:376, 1584:1692] = a[333:336, 1584:1692].mean(0)
a[336:376, 1540:1592] = a[333:336, 1592:1595].mean((0, 1))
m = Image.new('L', (a.shape[1], len(a)))
ImageDraw.Draw(m).rounded_rectangle((163, 134, 1586, 372), 42, fill=255)
k = cv2.GaussianBlur(np.asarray(m).astype(np.float32) / 255, (0, 0), 1)[318:378, 1440:1594, None]
a[318:378, 1440:1594] = a[318:378, 1440:1594] * (1 - k) + a[318:378, 1748 - 1593:1748 - 1439][:, ::-1] * k
pill(a, (1422, 638, 1784, 778), 68, 'mybag')

core = a[Y0:Y1, X0:X1].copy()
CH, CW, _ = core.shape
leaves = np.asarray(Image.open('assets/source/leaves.png').convert('RGB')).astype(np.float32)
g = ((leaves[..., 1] > leaves[..., 2] + 40) & (leaves[..., 1] > leaves[..., 0] + 12)).astype(np.uint8)
g = cv2.morphologyEx(g, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8)) * 255

core[:4] = core[4:7].mean(0)
floor = np.median(core[-8:, 400:1400].reshape(-1, 3), 0)
Z = 4
fl = Image.new('RGB', (CW * Z, BOTTOM * Z), tuple(int(v) for v in floor))
dr = ImageDraw.Draw(fl)
lc = tuple(int(v) for v in floor * np.array([.94, .86, .9]))
for x in range(-90, CW + 200, 172):
    dr.line([(x * Z, 0), ((x + (x - CW / 2) / 420 * BOTTOM) * Z, BOTTOM * Z)], fill=lc, width=7)
for y in (26, 88):
    dr.line([(0, y * Z), (CW * Z, y * Z)], fill=lc, width=7)
down = np.asarray(fl.resize((CW, BOTTOM), Image.LANCZOS)).astype(np.float32)
k = np.linspace(1, 0, 24)[:, None, None]
down[:24] = down[:24] * (1 - k) + core[-3:].mean(0) * k
top = core[0].copy()  # only the awning goes on upwards, in even stripes
top[1290:1345] = top[1286]
for x in range(312, -1, -1):
    top[x] = top[x + 129]
for x in range(1475, CW):
    top[x] = top[x - 129]
plate = np.concatenate([np.repeat(top[None], TOP, 0), core, down])
hang = cv2.resize(leaves, None, fx=1.2, fy=1.2, interpolation=cv2.INTER_CUBIC)[::-1]
k = cv2.GaussianBlur((cv2.resize(g, None, fx=1.2, fy=1.2)[::-1] > 127).astype(np.float32), (0, 0), .9)[..., None]
h, w = hang.shape[:2]
for y in range(TOP + 66 - h, -h, -45):
    c, q = hang[max(-y, 0):], k[max(-y, 0):]
    y = max(y, 0)
    plate[y:y + len(c), :w] = plate[y:y + len(c), :w] * (1 - q) + c * q
    plate[y:y + len(c), CW - w:] = plate[y:y + len(c), CW - w:] * (1 - q[:, ::-1]) + c[:, ::-1] * q[:, ::-1]
for bottom, z in ((TOP + CH + 40, 1.0), (TOP + CH + 80, 1.45), (TOP + CH + BOTTOM, 1.7)):  # bushes in both corners
    c = cv2.resize(leaves, None, fx=z, fy=z, interpolation=cv2.INTER_CUBIC)
    k = cv2.GaussianBlur((cv2.resize(g, None, fx=z, fy=z) > 127).astype(np.float32), (0, 0), .9)[..., None]
    h, w = c.shape[:2]
    plate[bottom - h:bottom, :w] = plate[bottom - h:bottom, :w] * (1 - k) + c * k
    plate[bottom - h:bottom, CW - w:] = plate[bottom - h:bottom, CW - w:] * (1 - k[:, ::-1]) + c[:, ::-1] * k[:, ::-1]
m = Image.new('L', (CW, len(plate)))  # leaves never cover pills and buttons
dr = ImageDraw.Draw(m)
for l, t, r, b, rad in ((1424, 640, 1782, 776, 66), (64, 26, 161, 123, 48), (174, 36, 673, 111, 36), (1598, 36, 1760, 109, 36)):
    dr.rounded_rectangle((l - X0, t - Y0 + TOP, r - X0, b - Y0 + TOP), rad, fill=255)
k = cv2.GaussianBlur(np.asarray(m).astype(np.float32) / 255, (0, 0), .8)[TOP:TOP + CH, :, None]
plate[TOP:TOP + CH] = plate[TOP:TOP + CH] * (1 - k) + core * k
save(plate, 'scene')
print('scene', plate.shape)
