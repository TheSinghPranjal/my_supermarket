"""Cuts the fruit, vegetables, crate and small icons out of
assets/source/aisle.png. The shop around them comes from build_shop_art.py.

Run from the project root:  python3 tools/build_aisle_art.py
Needs Pillow, numpy and opencv-python-headless.
Coordinates match lib/features/shopping/presentation/aisle_art.dart.
"""
import os

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC, OUT = 'assets/source/aisle.png', 'assets/images/aisle/'
os.makedirs(OUT, exist_ok=True)
srcim = Image.open(SRC).convert('RGB')
src = np.asarray(srcim).astype(np.float32)
H, W, _ = src.shape


def hfill(a, l, t, r, b):
    """Wipes a box by blending each row from its left edge to its right."""
    lc, rc = a[t:b, l - 3:l].mean(1, keepdims=True), a[t:b, r:r + 3].mean(1, keepdims=True)
    k = np.linspace(0, 1, r - l)[None, :, None]
    a[t:b, l:r] = cv2.GaussianBlur((lc * (1 - k) + rc * k).astype(np.float32), (0, 0), 1.5)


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


def cutouts():
    produce()
    flood((104, 494, 168, 558), 'one_apple', [(136, 530)])
    flood((100, 562, 172, 632), 'one_banana', [(150, 610)])
    flood((408, 500, 456, 545), 'check', [(427, 534)])
    for n, l, r, sx in (('bakery', 366, 436, 400), ('dairy', 515, 562, 538), ('drinks', 648, 696, 670),
                        ('pantry', 776, 832, 804), ('snacks', 916, 970, 943), ('frozen', 1050, 1114, 1082),
                        ('household', 1196, 1242, 1217), ('toys', 1324, 1380, 1352)):
        flood((l, 719, r, 782 if n not in ('snacks', 'toys') else 773), f'tab_{n}', [(sx, y) for y in (740, 750, 760, 766)])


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


if __name__ == '__main__':
    cutouts()
    crate()
