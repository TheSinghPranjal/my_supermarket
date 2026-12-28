"""Cuts the scanning counter art out of assets/source/scan.png.

Removes the device frame, clears what the app draws live, extends the picture
for taller screens, and cuts out the turtle and buttons. Run from the project
root:  python3 tools/build_scan_art.py
Needs Pillow, numpy and opencv-python-headless.
Coordinates match lib/features/checkout/presentation/checkout_scene.dart.
"""
import os

import cv2
import numpy as np
from PIL import Image, ImageDraw

SRC, OUT = 'assets/source/scan.png', 'assets/images/scan/'
X0, Y0, X1, Y1 = 20, 13, 1824, 832  # picture area inside the drawn frame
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


def hold(l, t, r, b, x):
    """Wipes a box with the colours of column x, melting into its right edge."""
    lc, rc = a[t:b, x:x + 5].mean(1, keepdims=True), a[t:b, r:r + 3].mean(1, keepdims=True)
    k = np.clip((np.arange(l, r) - r + 60) / 60, 0, 1)[None, :, None]
    a[t:b, l:r] = cv2.GaussianBlur((lc * (1 - k) + rc * k).astype(np.float32), (0, 0), 2)


def settle(l, t, r, b):
    """Softens the step a wiped box leaves above and below itself."""
    a[t:b, l:r] = cv2.GaussianBlur(a[t - 12:b + 12, l:r], (1, 0), sigmaX=.01, sigmaY=5)[12:-12]


# ------------------------------------------------------------ cut-outs
a = src.copy()
R = 134  # carry each row on past the rounded corners
for y in range(Y0, Y1):
    d = max(Y0 + R - y, y - (Y1 - 1 - R), 0)
    ins = int(np.ceil(R - np.sqrt(max(R * R - d * d, 0)))) + (12 if d else 0)
    a[y, :X0 + ins] = a[y, X0 + ins:X0 + ins + 3].mean(0)
    a[y, X1 - ins:] = a[y, X1 - ins - 3:X1 - ins].mean(0)

yy, xx = np.mgrid[0:len(a), 0:a.shape[1]]
m = (yy >= Y0) & (yy < 72) & (xx < 118) & (np.hypot(xx - 118, yy - 78) > 54)  # awning beside the home button
a = np.where(m[..., None], a[:, 176:181].mean(1, keepdims=True), a)
d = np.hypot(xx - 118, yy - 78)  # its rim, mended from the other side
a = np.where(((d > 43) & (d <= 54) & (xx < 118) & (yy < 70))[..., None], a[:, np.clip(236 - xx[0], 0, a.shape[1] - 1)], a)
patch(a, (112, 266, 398, 550), 'tutu')
pill(a, (778, 641, 1214, 780), 68, 'auto')
pill(a, (1239, 641, 1702, 780), 68, 'pay')
pill(a, (65, 25, 172, 131), 52, 'home')

# --------------------------------------------------------------- plate
# Words, numbers and the lines on the receipt.
for box in ((304, 50, 588, 100), (1308, 48, 1364, 92), (1508, 48, 1562, 92), (1240, 353, 1316, 388),
            (1370, 244, 1718, 478), (1658, 502, 1712, 544), (322, 674, 654, 754)):
    hfill(a, *box)
hfill(a, 160, 162, 474, 244)
settle(180, 154, 455, 252)
settle(1372, 238, 1716, 250)

# The belt without its shopping; column 590 is clear from window to rail.
clear = a[330:548, 588:598].mean(1, keepdims=True).copy()
for l, t, r, b in ((600, 330, 772, 548), (470, 352, 600, 548), (406, 364, 472, 548)):
    k = np.clip(np.minimum(np.arange(r - l) + (30 if l > 410 else 0), (r - 1 - np.arange(l, r)) + (30 if r < 770 else 0)) / 14, 0, 1)
    k = k[None, :, None]
    a[t:b, l:r] = a[t:b, l:r] * (1 - k) + clear[t - 330:b - 330] * k

# The cashier's hand, which waves: cut out, with the wall put back behind it.
hand = [(265, 112), (282, 88), (328, 78), (372, 92), (386, 130), (386, 190), (416, 222), (436, 272), (462, 296), (452, 350), (424, 420), (392, 456),
        (352, 466), (300, 474), (252, 468), (196, 424), (164, 372), (158, 310), (164, 240), (196, 192), (264, 180)]
hand = [(970 + x / 5, 270 + y / 5) for x, y in hand]
l, t, r, b = 996, 280, 1068, 370
im = Image.fromarray(a[t:b, l:r].clip(0, 255).astype(np.uint8)).resize(((r - l) * 3, (b - t) * 3), Image.LANCZOS)
m = Image.new('L', (im.width * 2, im.height * 2))
ImageDraw.Draw(m).polygon([((x - l) * 6, (y - t) * 6) for x, y in hand], fill=255)
im.putalpha(m.resize(im.size, Image.LANCZOS))
save(im, 'thumb')
m = Image.new('L', (a.shape[1], len(a)))
dr = ImageDraw.Draw(m)
dr.polygon(hand, fill=255)
m = cv2.dilate(np.asarray(m), np.ones((23, 23), np.uint8))
sleeve = Image.new('L', (a.shape[1], len(a)))
ImageDraw.Draw(sleeve).polygon([(970 + x / 5, 270 + y / 5) for x, y in ((452, 262), (446, 300), (420, 400), (352, 478), (372, 540), (800, 700), (800, 0), (560, 0), (560, 250))], fill=255)
m = np.where(np.asarray(sleeve) > 0, 0, m)
k = cv2.GaussianBlur(m.astype(np.float32) / 255, (0, 0), 1)[..., None]
a = a * (1 - k) + a[:, 984:989].mean(1, keepdims=True) * k

# Behind the turtle: window, wall and floor, then the counter.
sky = np.repeat(a[270:352, 556:562].mean(1, keepdims=True), 230, 1)
mask = np.zeros((82, 230), np.float32)
mask[6:, 18:212] = 1
mask[24:, 6:] = 1
mask[:34, 212:] = 0  # the bubble's tail
mask[:, 222:] = 0  # the little rays
mask = cv2.GaussianBlur(mask, (0, 0), 2)[..., None]
a[270:352, 172:402] = a[270:352, 172:402] * (1 - mask) + sky * mask
left = a[350:518, 118:123].mean(1, keepdims=True).copy()
wall = a[350:518, 588:598].mean(1, keepdims=True).copy()
wall[118:] = wall[112:118].mean(0)  # the belt starts here
xs = np.arange(122, 426)
k = np.clip((xs - 122) / 190, 0, 1)[None, :, None]
k = np.maximum(k, np.clip((452 - np.arange(350, 518)) / 12, 0, 1)[:, None, None])  # all wall higher up
fill = left * (1 - k) + wall * k
mask = np.ones((168, len(xs)), np.float32)
yy = np.arange(350, 518)[:, None]
mask[(yy < 366) & (xs[None] > 398)] = 0  # the little rays
mask[(yy > 462) & (xs[None] > 384 - (yy - 470) * .1)] = 0  # the belt
mask[(yy < 446) & (xs[None] < np.interp(yy, [350, 400, 446], [180, 164, 128]))] = 0  # the shop shelf
mask = cv2.GaussianBlur(mask, (0, 0), 1.5)[..., None]
a[350:518, 122:426] = a[350:518, 122:426] * (1 - mask) + cv2.GaussianBlur(fill.astype(np.float32), (0, 0), 2) * mask
for y in range(515, 546):
    r = int(386 - max(y - 518, 0) * .85)
    a[y, 150:r] = a[y, 142:148].mean(0)

# Counter front behind the blue button, which is not always there.
hfill(a, 772, 634, 1222, 792, .8)

# Two lamps from the picture of the finished checkout (assets/source/scan_done.png).
lit = np.asarray(Image.open('assets/source/scan_done.png').convert('RGB')).astype(np.float32)
yy, xx = np.mgrid[0:len(a), 0:a.shape[1]].astype(np.float32)
for cx, cy, top_y in ((549, 156, 114), (1139, 122, 80)):
    warm = cv2.GaussianBlur(np.clip((lit[..., 0] - lit[..., 2] + 6) / 34, 0, 1), (0, 0), .6)
    warm = np.maximum(warm, np.clip((lit.min(-1) - 200) / 30, 0, 1))
    r = np.hypot((xx - cx) / 58, (yy - cy) / 46)
    k = np.zeros(a.shape[:2], np.float32)
    k[:len(lit), :lit.shape[1]] = warm[:len(a), :a.shape[1]]
    k *= (r < 1) & (yy > top_y)
    halo = np.clip(1 - np.hypot((xx - cx) / 78, (yy - cy - 14) / 52), 0, 1)[..., None] ** 1.4 * .6
    a = a * (1 - halo) + np.array([255, 236, 120]) * halo
    if top_y < 100:  # its cord runs up over the awning
        cord = np.clip(3.2 - np.abs(xx - cx), 0, 1) * (yy <= top_y + 6)
        a = a * (1 - cord[..., None]) + np.array([92, 44, 34]) * cord[..., None]
    b = np.zeros_like(a)
    b[:len(lit), :lit.shape[1]] = lit[:len(a), :a.shape[1]]
    a = a * (1 - k[..., None]) + b * k[..., None]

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
plate = np.concatenate([np.repeat(top[None], TOP, 0), core, down])
hang = cv2.resize(leaves, None, fx=1.2, fy=1.2, interpolation=cv2.INTER_CUBIC)[::-1]
k = cv2.GaussianBlur((cv2.resize(g, None, fx=1.2, fy=1.2)[::-1] > 127).astype(np.float32), (0, 0), .9)[..., None]
h, w = hang.shape[:2]
for y in range(TOP + 66 - h, -h, -45):
    c, q = hang[max(-y, 0):], k[max(-y, 0):]
    y = max(y, 0)
    plate[y:y + len(c), :w] = plate[y:y + len(c), :w] * (1 - q) + c * q
    plate[y:y + len(c), CW - w:] = plate[y:y + len(c), CW - w:] * (1 - q[:, ::-1]) + c[:, ::-1] * q[:, ::-1]
for bottom, z in ((TOP + CH, 1.05), (TOP + CH + 40, 1.25), (TOP + CH + 80, 1.45), (TOP + CH + BOTTOM, 1.7)):  # bushes in both corners
    c = cv2.resize(leaves, None, fx=z, fy=z, interpolation=cv2.INTER_CUBIC)
    k = cv2.GaussianBlur((cv2.resize(g, None, fx=z, fy=z) > 127).astype(np.float32), (0, 0), .9)[..., None]
    h, w = c.shape[:2]
    plate[bottom - h:bottom, :w] = plate[bottom - h:bottom, :w] * (1 - k) + c * k
    plate[bottom - h:bottom, CW - w:] = plate[bottom - h:bottom, CW - w:] * (1 - k[:, ::-1]) + c[:, ::-1] * k[:, ::-1]
m = Image.new('L', (CW, len(plate)))  # leaves never cover the home button and title
dr = ImageDraw.Draw(m)
for l, t, r, b, rad in ((66, 26, 171, 130, 51), (180, 34, 600, 118, 40)):
    dr.rounded_rectangle((l - X0, t - Y0 + TOP, r - X0, b - Y0 + TOP), rad, fill=255)
k = cv2.GaussianBlur(np.asarray(m).astype(np.float32) / 255, (0, 0), .8)[TOP:TOP + CH, :, None]
plate[TOP:TOP + CH] = plate[TOP:TOP + CH] * (1 - k) + core * k
save(plate, 'scene')
print('scene', plate.shape)
