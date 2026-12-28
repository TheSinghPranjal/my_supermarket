"""Cuts the shopping aisle art out of assets/source/aisle.png.

Removes the device frame, clears everything the app draws live (words,
numbers, list, shelves, trolley contents), extends the picture for taller
screens, and cuts out the produce, bear, buttons and icons. Run from the
project root:  python3 tools/build_aisle_art.py
Needs Pillow, numpy and opencv-python-headless.
Coordinates match lib/features/shopping/presentation/aisle_art.dart.
"""
import os

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SRC, OUT = 'assets/source/aisle.png', 'assets/images/aisle/'
X0, Y0, X1, Y1 = 14, 14, 1794, 851  # picture area inside the drawn frame
TOP, BOTTOM = 255, 120
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(3)
srcim = Image.open(SRC).convert('RGB')
src = np.asarray(srcim).astype(np.float32)
H, W, _ = src.shape
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)


def soft(mask, r):
    return cv2.GaussianBlur(mask.astype(np.float32), (0, 0), r)[..., None]


def save(im, name, quality=92):
    if not isinstance(im, Image.Image):
        im = Image.fromarray(im.clip(0, 255).astype(np.uint8))
    im.save(f'{OUT}{name}.webp', quality=quality, method=4)


def hfill(a, l, t, r, b):
    """Wipes a box by blending each row from its left edge to its right."""
    lc, rc = a[t:b, l - 3:l].mean(1, keepdims=True), a[t:b, r:r + 3].mean(1, keepdims=True)
    k = np.linspace(0, 1, r - l)[None, :, None]
    a[t:b, l:r] = cv2.GaussianBlur((lc * (1 - k) + rc * k).astype(np.float32), (0, 0), 1.5)


def inpaint(a, mask, r=5):
    m = (mask * 255).astype(np.uint8)
    out = cv2.inpaint(a.clip(0, 255).astype(np.uint8), m, r, cv2.INPAINT_TELEA).astype(np.float32)
    k = soft(mask, 1.2)
    k[mask] = 1
    return a * (1 - k) + out * k


def rgba(box, alpha, z=2):
    """Crop of the picture with a z-times-size alpha mask."""
    im = srcim.crop(box)
    im = im.resize((im.width * z, im.height * z), Image.LANCZOS)
    im.putalpha(Image.fromarray((alpha * 255).clip(0, 255).astype(np.uint8)))
    return im


# ------------------------------------------------------------- cut-outs
def grab(box, bg_poly=(), fg_poly=(), grow=0, wood=False):
    """Outlined object on the shelf → alpha at twice the size."""
    Z = 2
    pad = 8
    l, t, r, b = box[0] - pad, box[1] - pad, box[2] + pad, box[3] + pad
    im = srcim.crop((l, t, r, b)).resize(((r - l) * Z, (b - t) * Z), Image.LANCZOS)
    a = np.asarray(im)[..., ::-1].copy()
    m = np.full(a.shape[:2], cv2.GC_PR_FGD, np.uint8)
    m[:pad * Z] = m[:, :pad * Z] = m[:, -pad * Z:] = cv2.GC_BGD
    m[(b - pad - t) * Z:] = cv2.GC_BGD
    pts = lambda poly: np.array([[(x - l) * Z, (y - t) * Z] for x, y in poly], np.int32)
    for p in fg_poly:
        cv2.fillPoly(m, [pts(p)], cv2.GC_FGD)
    for p in bg_poly:
        cv2.fillPoly(m, [pts(p)], cv2.GC_BGD)
    cv2.setRNGSeed(1)
    cv2.grabCut(a, m, None, np.zeros((1, 65)), np.zeros((1, 65)), 6, cv2.GC_INIT_WITH_MASK)
    fg = ((m == 1) | (m == 3)).astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(fg)
    fg = np.isin(lab, [i for i in range(1, n) if st[i, 4] > 400]).astype(np.uint8)
    fg = cv2.morphologyEx(fg, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    # fill holes
    inv = np.pad(1 - fg, 1, constant_values=1)
    _, lab = cv2.connectedComponents(inv)
    fg = (lab[1:-1, 1:-1] != lab[0, 0]).astype(np.uint8)
    if wood:  # drop shelf wood caught between leaves and stems
        hsv = cv2.cvtColor(a, cv2.COLOR_BGR2HSV)
        w = ((hsv[..., 0] >= 5) & (hsv[..., 0] <= 22) & (hsv[..., 1] > 70) & (hsv[..., 1] < 205) &
             (hsv[..., 2] > 66) & (hsv[..., 2] < 188) & (fg > 0)).astype(np.uint8)
        w = cv2.morphologyEx(w, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
        n, lab, st, _ = cv2.connectedComponentsWithStats(w)
        w = np.isin(lab, [i for i in range(1, n) if st[i, 4] > 90]).astype(np.uint8)
        fg[cv2.dilate(w, np.ones((3, 3), np.uint8)) > 0] = 0
        n, lab, st, _ = cv2.connectedComponentsWithStats(fg)
        fg = np.isin(lab, [i for i in range(1, n) if st[i, 4] > 300]).astype(np.uint8)
    if grow:
        fg = cv2.dilate(fg, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * grow + 1,) * 2))
    al = cv2.GaussianBlur(fg.astype(np.float32), (0, 0), 1.0)
    al = np.clip(al * 1.6 - .45, 0, 1)
    return rgba((l, t, r, b), al), (l, t, r, b)


# id: (box, corner pieces of wood/crate that are certainly not produce)
PRODUCE = {
    'apple': (553, 256, 697, 336), 'banana': (714, 253, 840, 337), 'orange': (869, 256, 996, 336),
    'mango': (1025, 255, 1155, 336), 'grapes': (1173, 254, 1303, 339),
    'watermelon': (551, 395, 696, 482), 'strawberry': (714, 406, 861, 484), 'carrot': (877, 394, 1014, 484),
    'tomato': (1027, 401, 1151, 481), 'potato': (1171, 409, 1300, 482),
    'onion': (550, 540, 681, 626), 'cabbage': (710, 540, 840, 626), 'capsicum': (863, 540, 1003, 626),
    'cucumber': (1023, 556, 1153, 631), 'pumpkin': (1168, 541, 1300, 627),
}


# Crate corners that would otherwise come along with the produce.
CRATE = {
    'apple': [[(553, 312), (553, 336), (568, 336)]],
    'grapes': [[(1303, 306), (1303, 339), (1272, 339), (1290, 322)]],
    'carrot': [[(877, 452), (877, 484), (893, 484)], [(1014, 455), (1014, 484), (986, 484)]],
    'potato': [[(1171, 452), (1171, 482), (1187, 482), (1180, 462)]],
    'cucumber': [[(1153, 596), (1153, 631), (1096, 628)], [(1023, 575), (1038, 588), (1023, 600)]],
}


def produce():
    rects = {}
    for n, (l, t, r, b) in PRODUCE.items():
        w, h = r - l, b - t
        core = [[(l + w * .25, t + h * .5), (l + w * .75, t + h * .5), (l + w * .75, b - 4), (l + w * .25, b - 4)]]
        bg = [[(l, t), (l + w * .12, t), (l, t + h * .3)], [(r, t), (r - w * .05, t), (r, t + h * .1)],
              [(l, b), (l + 7, b), (l, b - 14)], [(r, b), (r - 7, b), (r, b - 14)]]
        bg += CRATE.get(n, [])
        im, (ox, oy, _, _) = grab((l, t, r, b), fg_poly=core, bg_poly=bg, grow=1, wood=n not in ('potato', 'strawberry'))
        if n == 'strawberry':  # the label hangs over the crate; mend its corner
            big = Image.new('RGBA', (im.width, im.height + 32))
            big.paste(im)
            at = lambda *q: [((x - ox) * 2, (y - oy) * 2) for x, y in q]
            lab = srcim.crop((ox, oy, ox + big.width // 2, oy + big.height // 2)).resize(big.size, Image.LANCZOS)
            ImageDraw.Draw(lab).polygon(at((776, 490), (818, 490), (818, 506), (770, 506)), fill=(243, 243, 249))
            m = Image.new('L', big.size)
            ImageDraw.Draw(m).polygon(at((742, 474), (829, 465), (831, 484), (816, 488), (816, 501), (744, 504)), fill=255)
            big.paste(lab, (0, 0), m.filter(ImageFilter.GaussianBlur(1)))
            im = big
        bb = im.getchannel('A').getbbox()
        im.crop(bb).save(f'{OUT}p_{n}.webp', quality=92, method=4)
        rects[n] = tuple(round(v, 1) for v in (ox + bb[0] / 2, oy + bb[1] / 2, ox + bb[2] / 2, oy + bb[3] / 2))
    for n, r in rects.items():
        print(f"  '{n}': Rect.fromLTRB{r},")


def flood(box, name, seeds, thr=150):
    """Outlined picture on a cream card."""
    Z = 3
    im = srcim.crop(box)
    im = im.resize((im.width * Z, im.height * Z), Image.LANCZOS)
    c = np.asarray(im).astype(int)
    bg = c.min(-1) > thr
    p = np.pad(bg, 1, constant_values=True).astype(np.uint8)
    _, lab = cv2.connectedComponents(p, connectivity=4)
    fg = (lab != lab[0, 0]).astype(np.uint8)
    _, lab = cv2.connectedComponents(fg)
    ids = {lab[(y - box[1]) * Z + 1, (x - box[0]) * Z + 1] for x, y in seeds} - {0}
    if not ids:
        print('seed misses', name)
    fg = np.isin(lab, list(ids))[1:-1, 1:-1].astype(np.uint8)
    fg = cv2.erode(fg, np.ones((3, 3), np.uint8))
    im.putalpha(Image.fromarray(fg * 255).filter(ImageFilter.GaussianBlur(1)))
    im.crop(im.getchannel('A').getbbox()).save(f'{OUT}{name}.webp', quality=92, method=4)


def rrect_alpha(w, h, rad, z=2, inset=0.5):
    m = Image.new('L', (w * z * 2, h * z * 2), 0)
    ImageDraw.Draw(m).rounded_rectangle([inset * z * 2, inset * z * 2, (w - inset) * z * 2 - 1, (h - inset) * z * 2 - 1],
                                        rad * z * 2, fill=255)
    return np.asarray(m.resize((w * z, h * z), Image.LANCZOS)).astype(np.float32) / 255


def cutouts():
    produce()
    flood((104, 494, 168, 558), 'one_apple', [(136, 530)])
    flood((100, 562, 172, 632), 'one_banana', [(150, 610)])
    flood((408, 500, 456, 545), 'check', [(427, 534)])
    for n, l, r, sx in (('bakery', 366, 436, 400), ('dairy', 515, 562, 538), ('drinks', 648, 696, 670),
                        ('pantry', 776, 832, 804), ('snacks', 916, 970, 943), ('frozen', 1050, 1114, 1082),
                        ('household', 1196, 1242, 1217), ('toys', 1324, 1380, 1352)):
        flood((l, 719, r, 782 if n not in ('snacks', 'toys') else 773), f'tab_{n}', [(sx, y) for y in (740, 750, 760, 766)])
    # Round buttons and checkout.
    for n, (x, y, r) in dict(home=(124, 71, 47), help=(1343, 71, 48)).items():
        rgba((x - r, y - r, x + r, y + r), rrect_alpha(2 * r, 2 * r, r)).save(f'{OUT}{n}.webp', quality=92, method=4)
    l, t, r, b = 1378, 573, 1755, 700
    rgba((l, t, r, b), rrect_alpha(r - l, b - t, 62)).save(f'{OUT}checkout.webp', quality=92, method=4)
    # Bear, cut along its white sticker edge; the list panel hides its feet.
    im, (ox, oy, _, _) = grab((188, 235, 418, 415), fg_poly=[
        [(215, 270), (330, 262), (335, 340), (230, 350)], [(250, 355), (320, 355), (330, 414), (245, 414)],
        [(350, 310), (405, 325), (385, 395), (340, 380)], [(225, 385), (250, 350), (255, 412), (222, 412)]],
        bg_poly=[[(188, 330), (205, 345), (188, 415)], [(350, 235), (418, 235), (418, 305), (365, 285)],
                 [(395, 414), (418, 340), (418, 414)], [(188, 235), (225, 235), (188, 262)]], grow=1)
    global bear_alpha, bear_at
    bear_alpha, bear_at = np.asarray(im.getchannel('A')), (ox, oy)
    bb = im.getchannel('A').getbbox()
    im.crop(bb).save(f'{OUT}bear.webp', quality=92, method=4)
    print('bear', ox + bb[0] / 2, oy + bb[1] / 2, ox + bb[2] / 2, oy + bb[3] / 2)


# --------------------------------------------------------------- shelves
SX0, SY0, SX1, SY1 = 528, 227, 1314, 672  # inside of the shelf unit


def shelves():
    w, h = SX1 - SX0, SY1 - SY0
    wl, wr = 555 - SX0, 1290 - SX0
    plank = src[364:392, 662:704].copy()
    plank[:4] = plank[4]
    plank = np.concatenate([plank, plank[:, ::-1]], 1)
    for name, tops in (('shelf3', [365, 510]), ('shelf2', [436])):
        a = np.zeros((h, w, 3), np.float32)
        starts = [SY0] + [t + 26 for t in tops]
        ends = [t for t in tops] + [658]
        for i, (s, e) in enumerate(zip(starts, ends)):
            k = np.linspace(0, 1, e - s)[:, None, None]
            top = np.array([166, 118, 84] if i == 0 else [104, 62, 40], np.float32)
            mid = np.array([158, 112, 80] if i == 0 else [142, 98, 70], np.float32)
            bot = np.array([128, 82, 54], np.float32)
            q = np.clip(k / .3, 0, 1)
            col = (top * (1 - q) + mid * q) * (1 - k ** 2) + bot * k ** 2
            band = np.repeat(col, w, 1)
            # side walls, darker, with a crisp corner line
            side = np.repeat(np.array([176, 104, 54], np.float32) * (.62 + .38 * np.sin(k * 3.0)), w, 1)
            band[:, :wl], band[:, wr:] = side[:, :wl], side[:, wr:]
            band[:, wl - 1:wl + 1] = band[:, wr - 1:wr + 1] = (98, 48, 22)
            for sx in (702, 852, 1002, 1148):
                band[:, sx - SX0:sx - SX0 + 2] *= .84
                band[:, sx - SX0 + 2:sx - SX0 + 3] *= 1.05
            a[s - SY0:e - SY0] = band
        n = cv2.GaussianBlur(rng.normal(0, 1, (h, w)).astype(np.float32), (0, 0), sigmaX=1, sigmaY=14)
        a[:, wl:wr] += (n / n.std() * 1.8)[:, wl:wr, None]
        # spotlights
        Y, X = np.mgrid[0:h, 0:w].astype(np.float32)
        first = tops[0] - SY0
        for lx in (629, 777, 930, 1077, 1218):
            spread = 24 + Y * .42
            g = np.exp(-((X - (lx - SX0)) / spread) ** 2) * np.exp(-Y / 42) * (Y < first)
            a += g[..., None] * np.array([92, 82, 30], np.float32)
        for t in tops:  # planks: slanted ends like the picture
            y = t - 7 - SY0
            for j in range(7):
                ins = int((7 - j) * 3.5)
                a[y + j, ins:w - ins] = np.array([214, 146, 84]) + j * 4
            y = t - SY0
            a[y:y + 28] = np.tile(plank, (1, w // plank.shape[1] + 1, 1))[:, :w]
            sh = np.linspace(.62, 1, 14)[:, None, None]
            a[y + 28:y + 42] *= sh
        a[658 - SY0:] = src[658:SY1, 698:708].mean(1, keepdims=True)
        y = 658 - SY0 - 9  # top of the base
        for j in range(9):
            ins = int((9 - j) * 2.8)
            a[y + j, ins:w - ins] = np.array([222, 154, 90]) + j * 3
        save(a, name)


def crate():
    # The mango crate shows the most wood; rebuild its inside and front.
    l, t, r, b = 1012, 300, 1160, 368
    a = src.copy()
    hfill(a, 1046, 340, 1126, 368)
    a[336:341, 1046:1126] = a[336:341, 1040:1041]
    c = a[t:b, l:r]
    Z = 4
    im = Image.fromarray(c.clip(0, 255).astype(np.uint8)).resize(((r - l) * Z, (b - t) * Z), Image.LANCZOS)
    p = lambda *q: [((x - l) * Z, (y - t) * Z) for x, y in q]
    d = ImageDraw.Draw(im)
    line, rim = (112, 48, 16), (226, 160, 96)
    d.polygon(p((1024, 304), (1148, 304), (1153, 336), (1018, 336)), fill=rim)
    d.line(p((1016, 336), (1022, 303), (1150, 303), (1156, 336)), fill=line, width=9, joint='curve')
    d.polygon(p((1029, 309), (1143, 309), (1147, 333), (1024, 333)), fill=(112, 58, 28))
    d.polygon(p((1029, 309), (1143, 309), (1144, 317), (1027, 317)), fill=(92, 44, 20))
    d.line(p((1024, 333), (1029, 309), (1143, 309), (1147, 333)), fill=line, width=5, joint='curve')
    d.line(p((1017, 335.5), (1155, 335.5)), fill=(240, 184, 118), width=12)
    d.line(p((1017, 333.6), (1155, 333.6)), fill=line, width=3)
    m = Image.new('L', im.size, 0)
    poly = p((1015, 335), (1020, 303), (1022, 301.5), (1150, 301.5), (1152, 303), (1157.5, 335), (1156, 363), (1153, 365.5), (1020, 365.5), (1016, 363))
    ImageDraw.Draw(m).polygon(poly, fill=255)
    m = m.filter(ImageFilter.GaussianBlur(3))
    im.putalpha(m)
    im.resize(((r - l) * 2, (b - t) * 2), Image.LANCZOS).save(OUT + 'crate.webp', quality=92, method=4)
    f = np.asarray(im.resize(((r - l) * 2, (b - t) * 2), Image.LANCZOS)).copy()
    f[:int((333 - t) * 2), :, 3] = 0
    Image.fromarray(f).save(OUT + 'crate_front.webp', quality=92, method=4)


# ----------------------------------------------------------------- plate
def scene():
    # 1. Frame: mirror the picture outwards across the rounded edge.
    R = 128
    cx, cy = np.clip(xx, X0 + R, X1 - R), np.clip(yy, Y0 + R, Y1 - R)
    dx, dy = xx - cx, yy - cy
    d = np.hypot(dx, dy)
    k = np.where(d > R - 3, (2 * (R - 3) - d) / np.maximum(d, 1), 1)
    # The top corners sit next to buttons, so hold the edge colour there.
    k = np.where((d > R - 5) & (yy < H / 2), (R - 5) / np.maximum(d, 1), k)
    a = src[np.clip(cy + dy * k, 0, H - 1).round().astype(int), np.clip(cx + dx * k, 0, W - 1).round().astype(int)]

    # 2. Bear: blurry shop behind it.
    m = np.zeros((H, W), bool)
    ba = cv2.dilate((cv2.resize(bear_alpha, None, fx=.5, fy=.5) > 20).astype(np.uint8), np.ones((13, 13), np.uint8)) > 0
    ox, oy = bear_at
    m[oy:oy + ba.shape[0], ox:ox + ba.shape[1]] = ba
    m[:236] = m[414:] = False
    m &= ~((xx > 345) & (yy < 262))  # bubble tail
    m[:, 420:] = False
    back = a.copy()
    hfill(back, 181, 236, 424, 416)
    back[236:416, 181:424] = cv2.GaussianBlur(back[236:416, 181:424], (0, 0), 6)
    k = soft(m, 1.5)
    a = a * (1 - k) + back * k

    # 3. Words and numbers.
    for box in ((284, 50, 512, 94), (1484, 50, 1541, 92), (1654, 50, 1706, 92), (838, 164, 1024, 211),
                (1464, 483, 1676, 523), (222, 428, 376, 470), (97, 492, 459, 669)):
        hfill(a, *box)
    hfill(a, 186, 143, 438, 213)
    v = np.linspace(0, 1, 24)[:, None, None]  # "Tap an item…"
    a[536:560, 1396:1742] = a[533:536, 1396:1742].mean(0) * (1 - v) + a[560:563, 1396:1742].mean(0) * v
    a[530:566, 1396:1742] = cv2.GaussianBlur(a[530:566, 1390:1748], (0, 0), 3)[:, 6:-6]

    # 4. Trolley: take the banana out, mend the wires, spell the sign.
    m = np.zeros((H, W), bool)
    m[334:396, 1494:1602] = True
    m[293:303, 1558:1580] = True
    a = inpaint(a, m, 4)
    y0, y1 = 334, 397
    clean = np.median(a[y0:y1, 1606:1690], 1, keepdims=True).astype(np.float32)
    clean = cv2.GaussianBlur(np.repeat(clean, 108, 1), (0, 0), 7)
    a[y0:y1, 1494:1602] = clean
    im = Image.fromarray(a.clip(0, 255).astype(np.uint8)).resize((W * 3, H * 3), Image.LANCZOS).crop((1480 * 3, 325 * 3, 1620 * 3, 405 * 3))
    dr = ImageDraw.Draw(im)
    q = lambda x, y: ((x - 1480) * 3, (y - 325) * 3)
    for (xa, xb) in ((1502, 1507), (1533, 1536), (1562, 1563), (1595, 1594)):
        dr.line([q(xa + 1.6, 334), q(xb + 1.6, 396)], fill=(110, 132, 200), width=6)
        dr.line([q(xa, 334), q(xb, 396)], fill=(226, 236, 253), width=8)
    for y in (344, 371):
        dr.line([q(1492, y + 1.6), q(1603, y + 1.6)], fill=(120, 142, 205), width=5)
        dr.line([q(1492, y), q(1603, y)], fill=(228, 238, 253), width=7)
    a[325:405, 1480:1620] = np.asarray(im.resize((140, 80), Image.LANCZOS)).astype(np.float32)
    hfill(a, 1506, 306, 1664, 331)
    im = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    font = ImageFont.truetype('assets/fonts/Fredoka.ttf', 21 * 4)
    font.set_variation_by_axes([600, 88] if font.get_variation_axes()[0]['maximum'] > 200 else [88, 600])
    t = Image.new('L', (220 * 4, 28 * 4), 0)
    ImageDraw.Draw(t).text((110 * 4, 14 * 4), 'MY SUPERMARKET', font=font, fill=255, anchor='mm')
    t = t.resize((220, 28), Image.LANCZOS)
    im.paste((255, 255, 255), (1586 - 110, 319 - 14), t)
    a = np.asarray(im).astype(np.float32)

    # The front of the trolley, drawn over the products inside it.
    l, t_, r, b = 1428, 236, 1748, 412
    c = a[t_:b, l:r]
    lum = c.mean(-1)
    diff = np.abs(c - cv2.medianBlur(c.clip(0, 255).astype(np.uint8), 21).astype(np.float32)).max(-1)
    al = np.clip((diff - 12) / 26, 0, 1)
    Y, X = np.mgrid[t_:b, l:r]
    al[(Y >= 302) & (Y <= 334)] = 1
    al[Y >= 396] = 1
    al[Y < 256] = 1
    # Only the basket itself; its sides lean inwards.
    lean = (Y - 240) / 160
    al = al * ((X > 1436 + lean * 28) & (X < 1741 - lean * 36))
    al = cv2.GaussianBlur(al.astype(np.float32), (0, 0), .7)
    save(Image.fromarray(np.dstack([c, al * 255]).clip(0, 255).astype(np.uint8)), 'trolley_front')

    # 5. Tabs: blank them all; the yellow one becomes a cut-out.
    y = a.copy()
    hfill(y, 222, 721, 292, 783)
    hfill(y, 194, 780, 316, 815)
    tl, tt, tr, tb = 175, 711, 334, 832
    y[719:728, 222:292] = y[719:728, 214:222].mean(1, keepdims=True)
    # Rounder at the top than at the bottom.
    q = np.mgrid[0:(tb - tt) * 2, 0:(tr - tl) * 2].astype(np.float32) / 2
    qx, qy = np.abs(q[1] - (tr - tl) / 2), q[0]
    rx, cxr = 66, (tr - tl) / 2 - 2 - 66
    ry = np.where(qy < 60, 56, 50)
    ey = np.where(qy < 60, np.maximum(58 - qy, 0), np.maximum(qy - (tb - tt - 2 - 50), 0))
    dist = np.hypot(np.maximum(qx - cxr, 0) / rx, ey / ry)
    on = np.clip((1 - dist) * 60 + .5, 0, 1)
    im = Image.fromarray(y[tt:tb, tl:tr].clip(0, 255).astype(np.uint8)).resize(((tr - tl) * 2, (tb - tt) * 2), Image.LANCZOS)
    im.putalpha(Image.fromarray((on * 255).astype(np.uint8)))
    im.save(OUT + 'tab_on.webp', quality=92, method=4)
    y = a.copy()
    smooth = lambda q, l, t, r, b: q.__setitem__((slice(t, b), slice(l, r)), cv2.GaussianBlur(q[t - 12:b + 12, l:r], (1, 0), sigmaX=.01, sigmaY=4)[12:-12])
    hfill(y, 363, 726, 440, 781)
    hfill(y, 349, 780, 453, 812)
    smooth(y, 363, 722, 440, 816)
    blank, mask = y[715:832, 335:467], rrect_alpha(132, 117, 48, z=1, inset=2)
    m = np.zeros((H, W), bool)
    for l, r in ((176, 333), (335, 467), (470, 603), (606, 738), (740, 870), (873, 1012), (1015, 1148), (1150, 1284), (1286, 1420)):
        c = cv2.resize(blank, (r - l, 117), interpolation=cv2.INTER_CUBIC)
        al = cv2.resize(mask, (r - l, 117))[..., None]
        a[715:832, l:r] = a[715:832, l:r] * (1 - al) + c * al
        if l == 176:  # and the glow around the yellow one goes
            m[715:832, l:r] = al[..., 0] > .2
            ring = cv2.dilate(m.astype(np.uint8), np.ones((17, 17), np.uint8)) > 0
            ring &= ~m
            ring[:, 331:] = False
            ring[834:] = False
            a = inpaint(a, ring, 4)

    l, t, r, b = 752, 150, 1110, 227  # shelves slide behind the green sign
    im = Image.fromarray(a[t:b, l:r].clip(0, 255).astype(np.uint8)).resize(((r - l) * 2, (b - t) * 2), Image.LANCZOS)
    im.putalpha(Image.fromarray((rrect_alpha(r - l, b - t, 37, inset=1.5) * 255).astype(np.uint8)))
    im.save(OUT + 'sign.webp', quality=92, method=4)

    core = a[Y0:Y1, X0:X1]
    CH, CW, _ = core.shape
    green = lambda c: (c[..., 1] > c[..., 2] + 25) & (c[..., 1] > c[..., 0] + 5)

    # 6. Taller: awning, lamp cords and sky run straight up; leaves mirror.
    top = core[:3].mean(0)
    top[:345] = top[345:350].mean(0)
    up = np.repeat(top[None], TOP, 0)

    plate = np.concatenate([up, core])
    # Leaves above the ones that were cut off: the corner bush, upside down.
    # The cut leaves fade upwards, out of focus, behind the new ones.
    fade = np.repeat(cv2.GaussianBlur(core[:2, :380], (0, 0), 3).mean(0)[None], 60, 0)
    q = np.linspace(0, 1, 60)[:, None, None] ** 1.5 * np.clip((370 - np.arange(380)) / 40, 0, 1)[None, :, None]
    plate[TOP - 60:TOP, :380] = plate[TOP - 60:TOP, :380] * (1 - q) + fade * q
    clump = cv2.resize(core[CH - 118:, :172][::-1], None, fx=1.5, fy=1.5, interpolation=cv2.INTER_CUBIC)
    k = soft(cv2.morphologyEx(green(clump).astype(np.uint8), cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8)), .8)
    h, w = clump.shape[:2]
    for y in (TOP - 164, TOP - 256, TOP - 346):  # lowest first; each hides the cut above it
        ya = max(y, 0)
        c, q = clump[ya - y:], k[ya - y:]
        plate[ya:ya + len(c), :w] = plate[ya:ya + len(c), :w] * (1 - q) + c * q
    # Keep the home button and title clear of them.
    plate[TOP + 10:TOP + 160, :345] = np.where(((np.mgrid[10:160, 0:345][1] > 56))[..., None], core[10:160, :345], plate[TOP + 10:TOP + 160, :345])
    up, core = plate[:TOP], plate[TOP:]

    # 7. More floor: tiles continuing towards the same vanishing point.
    Z = 4
    base = np.median(core[-14:, 1440:1540].reshape(-1, 3), 0)
    fl = Image.new('RGB', (CW * Z, BOTTOM * Z), tuple(int(v) for v in base))
    dr = ImageDraw.Draw(fl)
    lc = tuple(int(v) for v in base * np.array([.94, .84, .84]))
    at = lambda x, y: x + (x - CW / 2) / 420 * y
    for x in range(-90, CW + 200, 172):
        dr.line([(at(x, 0) * Z, 0), (at(x, BOTTOM) * Z, BOTTOM * Z)], fill=lc, width=7)
    for y in (22, 88):
        dr.line([(0, y * Z), (CW * Z, y * Z)], fill=lc, width=7)
    down = np.asarray(fl.resize((CW, BOTTOM), Image.LANCZOS)).astype(np.float32)
    k = np.linspace(1, 0, 24)[:, None, None]
    down[:24] = down[:24] * (1 - k) + core[-3:].mean(0) * k
    ref = core[::-1][:BOTTOM]
    bush = green(ref)
    bush[:, 175:1540] = False
    k = soft(bush, 1)
    down = down * (1 - k) + ref * k
    plate = np.concatenate([up, core, down])
    save(plate, 'scene')
    print('scene', plate.shape)


if __name__ == '__main__':
    cutouts()
    shelves()
    crate()
    scene()
