"""Cuts the weighing counter art out of assets/source/weigh.png.

Removes the device frame, clears what the app draws live, extends the picture
for taller screens, and cuts out the panda, crate and buttons. Run from the project
root:  python3 tools/build_weigh_art.py
Needs Pillow, numpy and opencv-python-headless.
Coordinates match lib/features/weighing/presentation/weighing_scene.dart.
"""
import os

import cv2
import numpy as np
from PIL import Image, ImageDraw

SRC, OUT = 'assets/source/weigh.png', 'assets/images/weigh/'
X0, Y0, X1, Y1 = 16, 15, 1824, 837  # picture area inside the drawn frame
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
dark = src.max(-1) < 42
for y in range(Y0, Y1):  # carry each row on past the rounded corners
    for x, step, end in ((230, -1, X0), (1690, 1, X1 - 1)):
        while x != end and not dark[y, x:x + 3 * step:step].all():
            x += step
        if step < 0:
            x += 7 if x > X0 else 1
            a[y, :x] = a[y, x:x + 3].mean(0)
        else:
            x -= 7 if x < X1 - 1 else 1
            a[y, x:] = a[y, x - 3:x].mean(0)

patch(a, (1326, 244, 1634, 641), 'panda')
pill(a, (62, 22, 168, 127), 52, 'home')
pill(a, (1148, 19, 1260, 128), 54, 'help')
pill(a, (765, 549, 1161, 667), 58, 'weigh')
pill(a, (1356, 649, 1691, 767), 58, 'next')


def cut(points, box, name):
    """A piece of the picture along a drawn outline."""
    l, t, r, b = box
    im = Image.fromarray(a[t:b, l:r].clip(0, 255).astype(np.uint8)).resize(((r - l) * 2, (b - t) * 2), Image.LANCZOS)
    m = Image.new('L', (im.width * 2, im.height * 2))
    ImageDraw.Draw(m).polygon([((x - l) * 4, (y - t) * 4) for x, y in points], fill=255)
    im.putalpha(m.resize(im.size, Image.LANCZOS))
    save(im, name)


CRATE = [(163, 566), (166, 562), (184, 536), (189, 533), (190, 564), (497, 564), (502, 532), (518, 528), (523, 531), (525, 640), (509, 684), (504, 689),
         (170, 689), (164, 684)]
cut(CRATE, (160, 520, 528, 692), 'crate')
hfill(a, 316, 398, 410, 471)  # the apple on the sign
cut([(286, 392), (292, 385), (348, 384), (351, 380), (372, 380), (375, 384), (432, 385), (440, 392), (440, 476), (433, 484), (374, 486), (374, 502),
     (351, 502), (351, 486), (292, 484), (286, 476)], (280, 374, 446, 524), 'sign')

# --------------------------------------------------------------- plate
for box in ((300, 54, 612, 104), (1368, 54, 1438, 98), (1562, 54, 1622, 98), (160, 165, 626, 320), (862, 452, 1096, 524)):
    hfill(a, *box)


def wall(l, t, r, b, row, soft=8, clear=0):
    """Carries the wall's upright stripes down from a clear row."""
    c = a[row - 5:row, l:r].mean(0, keepdims=True)
    c[:, :clear] = c[:, clear:clear + 1]
    q = np.clip(np.minimum(np.arange(l, r) - l, r - 1 - np.arange(l, r)) / soft, 0, 1)[None, :, None]
    a[t:b, l:r] = a[t:b, l:r] * (1 - q) + c * q


def wood(l, t, r, b, x0, x1, soft=6):
    """Repaints a stretch of counter from the columns on either side."""
    c0, c1 = src[t:b, x0:x0 + 5].mean(1, keepdims=True), src[t:b, x1:x1 + 5].mean(1, keepdims=True)
    k = np.linspace(0, 1, r - l)[None, :, None]
    q = np.clip(np.minimum(np.arange(l, r) - l, r - 1 - np.arange(l, r)) / soft, 0, 1)[None, :, None]
    a[t:b, l:r] = a[t:b, l:r] * (1 - q) + (c0 * (1 - k) + c1 * k) * q


# The scale's plate without its apples.
wall(758, 186, 1200, 299, 186, clear=20)
wood(756, 293, 1202, 350, 750, 1202, 3)
# Behind the crate, which is put back by the app with the right produce in it.
wall(154, 372, 536, 621, 372)
wood(150, 617, 580, 712, 143, 590)
# Behind the panda and the button.
wall(1366, 244, 1636, 616, 244)
wall(1322, 414, 1382, 506, 324, 3)
wood(1395, 617, 1570, 650, 1385, 1645)
wood(1328, 626, 1722, 792, 1318, 1716)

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
top = core[0].copy()
top[1160:1216] = top[1156]  # not the help button's rim
plate = np.concatenate([np.repeat(top[None], TOP, 0), core, down])
hang = cv2.resize(leaves, None, fx=1.2, fy=1.2, interpolation=cv2.INTER_CUBIC)[::-1]
k = cv2.GaussianBlur((cv2.resize(g, None, fx=1.2, fy=1.2)[::-1] > 127).astype(np.float32), (0, 0), .9)[..., None]
h, w = hang.shape[:2]
for y in range(TOP + 66 - h, -h, -45):
    c, q = hang[max(-y, 0):], k[max(-y, 0):]
    y = max(y, 0)
    plate[y:y + len(c), :w] = plate[y:y + len(c), :w] * (1 - q) + c * q
for y in range(TOP - 6 - h, -h, -45):  # higher on the right, clear of the lamp
    c, q = hang[max(-y, 0):, ::-1], k[max(-y, 0):, ::-1]
    y = max(y, 0)
    plate[y:y + len(c), CW - w:] = plate[y:y + len(c), CW - w:] * (1 - q) + c * q
for bottom, z in ((TOP + CH + 40, 1.0), (TOP + CH + 80, 1.45), (TOP + CH + BOTTOM, 1.7)):  # bushes in both corners
    c = cv2.resize(leaves, None, fx=z, fy=z, interpolation=cv2.INTER_CUBIC)
    k = cv2.GaussianBlur((cv2.resize(g, None, fx=z, fy=z) > 127).astype(np.float32), (0, 0), .9)[..., None]
    h, w = c.shape[:2]
    plate[bottom - h:bottom, :w] = plate[bottom - h:bottom, :w] * (1 - k) + c * k
    plate[bottom - h:bottom, CW - w:] = plate[bottom - h:bottom, CW - w:] * (1 - k[:, ::-1]) + c[:, ::-1] * k[:, ::-1]
m = Image.new('L', (CW, len(plate)))  # leaves never cover pills and buttons
dr = ImageDraw.Draw(m)
for l, t, r, b, rad in ((64, 24, 166, 125, 50), (188, 32, 635, 119, 42)):
    dr.rounded_rectangle((l - X0, t - Y0 + TOP, r - X0, b - Y0 + TOP), rad, fill=255)
k = cv2.GaussianBlur(np.asarray(m).astype(np.float32) / 255, (0, 0), .8)[TOP:TOP + CH, :, None]
plate[TOP:TOP + CH] = plate[TOP:TOP + CH] * (1 - k) + core * k
save(plate, 'scene')
print('scene', plate.shape)
