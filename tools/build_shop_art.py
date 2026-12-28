"""Builds the shop itself (backdrop, shelves, bear, trolley, buttons) out of
assets/source/bakery.png.

Removes the device frame, clears everything the app draws live and extends
the picture for taller screens. Goods come from build_aisle_art.py and
build_goods_art.py. Run from the project root:  python3 tools/build_shop_art.py
Needs Pillow, numpy and opencv-python-headless.
Coordinates match lib/features/shopping/presentation/aisle_art.dart.
"""
import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = 'assets/images/aisle/'
X0, Y0, X1, Y1 = 16, 17, 1784, 853  # picture area inside the drawn frame
TOP, BOTTOM = 255, 120
rng = np.random.default_rng(3)
srcim = Image.open('assets/source/bakery.png').convert('RGB')
src = np.asarray(srcim).astype(np.float32)
H, W, _ = src.shape
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
disc = lambda r: cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1,) * 2)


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


def rounded(w, h, rad, z=2, inset=.5):
    m = Image.new('L', (w * z * 2, h * z * 2), 0)
    ImageDraw.Draw(m).rounded_rectangle([inset * z * 2, inset * z * 2, (w - inset) * z * 2 - 1, (h - inset) * z * 2 - 1],
                                        rad * z * 2, fill=255)
    return m.resize((w * z, h * z), Image.LANCZOS)


def cut(a, box, alpha, name):
    im = Image.fromarray(a[box[1]:box[3], box[0]:box[2]].clip(0, 255).astype(np.uint8)).resize(alpha.size, Image.LANCZOS)
    im.putalpha(alpha)
    save(im, name)


# --------------------------------------------------------------- shelves
SX0, SY0, SX1, SY1 = 505, 248, 1303, 652  # inside of the shelf unit


def shelves():
    def wall(rows, clean, cols, at):
        """Back wall: brightness down a gap between goods, planks across."""
        prof = np.median(src[rows[0]:rows[1], cols[0]:cols[1]], 1)
        prof = cv2.GaussianBlur(prof, (1, 0), sigmaX=.01, sigmaY=5)
        r = src[clean[0]:clean[1], SX0:SX1].mean(0)[None]
        low = cv2.GaussianBlur(r, (0, 0), sigmaX=22, sigmaY=.01)
        n = rows[1] - rows[0]
        t = np.clip((np.arange(n) + rows[0] - clean[1]) / 90, 0, 1)[:, None, None]
        glow = (low / low[:, at - SX0:at - SX0 + 1]) ** (1 - t * .85)
        return prof[:, None] * np.clip(r / low, .6, 1.3) * glow

    w1 = wall((264, 418), (290, 303), (716, 724), 720)
    top = src[SY0:303, SX0:SX1].copy()
    l, r = 684 - SX0, 1132 - SX0
    top[:18, l:r] = top[18:19, l:r]  # what the green sign hides
    k = np.linspace(0, 1, 20)[:, None, None]
    w1 = np.concatenate([top[:16], w1])
    w1[16:35] = top[16:35]
    w1[35:55] = top[35:55] * (1 - k) + w1[35:55] * k
    w2 = wall((472, 590), (474, 483), (707, 713), 710)
    full = lambda rows, l, r: np.repeat(np.median(src[rows[0]:rows[1], l:r], 1, keepdims=True), SX1 - SX0, 1)
    board = np.concatenate([full((418, 446), 717, 723), full((446, 460), 664, 724), src[460:472, SX0:SX1]])
    base = np.concatenate([full((590, 628), 707, 713), full((628, 644), 656, 778), src[644:SY1, SX0:SX1]])
    base[-8:] = np.median(src[644:SY1, 560:1250], 1, keepdims=True)
    board[-12:] = np.median(src[460:472, 560:1250], 1, keepdims=True)
    for b in (board, base):
        n = cv2.GaussianBlur(rng.normal(0, 1, b.shape[:2]).astype(np.float32), (0, 0), sigmaX=26, sigmaY=1)
        b += (n / n.std() * 2.2)[..., None]
        b[:] = cv2.GaussianBlur(b, (1, 0), sigmaX=.01, sigmaY=.8)
    two = np.concatenate([w1, board, w2, base])
    # Three rows for fruit and vegetables: crates stand on 370, 498 and 626.
    b = board[8:]
    three = np.concatenate([w1[:104], b, w2[:83], b, w2[:63], base])
    for a, name in ((two, 'shelf2'), (three, 'shelf3')):
        assert a.shape[0] == SY1 - SY0, (name, a.shape)
        save(a, name)


# ------------------------------------------------------------------ bear
def bear():
    """Traced at 2.344 times the size, then snapped to its dark outline."""
    q = [(435, 580), (480, 550), (545, 528), (620, 530), (680, 550), (702, 570), (722, 557), (748, 565), (762, 598), (798, 632),
         (795, 655), (770, 674), (757, 677), (778, 712), (788, 752), (815, 746), (855, 756), (866, 742), (890, 738), (900, 726),
         (925, 720), (946, 735), (952, 757), (970, 770), (966, 785), (1015, 795), (1028, 815), (1020, 865), (978, 1024),
         (960, 1062), (935, 1066), (768, 1026), (768, 1078), (640, 1072), (540, 1068), (408, 1060), (403, 1040), (425, 1000),
         (440, 980), (432, 965), (452, 935), (495, 920), (420, 905), (370, 850), (357, 790), (363, 746), (330, 737), (300, 692),
         (297, 640), (325, 590), (370, 571), (415, 580)]
    l, t, r, b = 118, 216, 448, 466
    Z = 2
    pts = np.array([[(x / 2.344 - l) * Z, (y / 2.344 - t) * Z] for x, y in q]).round().astype(np.int32)
    shape = cv2.fillPoly(np.zeros(((b - t) * Z, (r - l) * Z), np.uint8), [pts], 1)
    im = srcim.crop((l, t, r, b)).resize(((r - l) * Z, (b - t) * Z), Image.LANCZOS)
    m = np.where(shape > 0, cv2.GC_PR_FGD, cv2.GC_PR_BGD).astype(np.uint8)
    m[cv2.dilate(shape, disc(5)) == 0] = cv2.GC_BGD
    m[cv2.erode(shape, disc(6)) > 0] = cv2.GC_FGD
    cv2.setRNGSeed(1)
    cv2.grabCut(np.asarray(im)[..., ::-1].copy(), m, None, np.zeros((1, 65)), np.zeros((1, 65)), 4, cv2.GC_INIT_WITH_MASK)
    fg = (((m == 1) | (m == 3)).astype(np.uint8) | cv2.erode(shape, disc(2))) & cv2.dilate(shape, disc(2))
    fg = (cv2.GaussianBlur(fg.astype(np.float32), (0, 0), 2) > .5).astype(np.float32)
    im.putalpha(Image.fromarray((cv2.GaussianBlur(fg, (0, 0), 1) * 255).astype(np.uint8)))
    save(im, 'bear')


def carrot():
    im = srcim.crop((100, 522, 176, 590)).resize((228, 204), Image.LANCZOS)
    c = np.asarray(im).astype(int)
    paper = (c.min(-1) > 165).astype(np.uint8)
    _, lab = cv2.connectedComponents(np.pad(paper, 1, constant_values=1), connectivity=4)
    _, lab = cv2.connectedComponents((lab[1:-1, 1:-1] != lab[0, 0]).astype(np.uint8))
    m = Image.fromarray(((lab == lab[110, 100]) * 255).astype(np.uint8))
    im.putalpha(m.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1)))
    save(im.crop(im.getchannel('A').getbbox()), 'one_carrot')


# Left and right edges of the department buttons.
TABS = ((185, 346), (351, 518), (524, 675), (682, 833), (839, 990), (997, 1152), (1158, 1311), (1318, 1470), (1476, 1631))


# ----------------------------------------------------------------- plate
def scene():
    # 1. Frame: carry each row on past the rounded corners.
    R = 134
    a = src.copy()
    for y in range(Y0, Y1):
        d = max(Y0 + R - y, y - (Y1 - 1 - R), 0)
        ins = int(np.ceil(R - np.sqrt(max(R * R - d * d, 0)))) + (4 if d else 0)
        a[y, :X0 + ins] = a[y, X0 + ins:X0 + ins + 3].mean(0)
        a[y, X1 - ins:] = a[y, X1 - ins - 3:X1 - ins].mean(0)

    # 2. Words and numbers.
    for box in ((250, 58, 462, 100), (1512, 58, 1564, 98), (1660, 58, 1708, 98), (1482, 499, 1698, 537),
                (186, 466, 392, 505), (90, 526, 428, 661), (150, 146, 446, 214), (784, 192, 1034, 248)):
        hfill(a, *box)
    a[138:224, 178:428] = cv2.GaussianBlur(a[126:236, 178:428], (1, 0), sigmaX=.01, sigmaY=5)[12:-12]

    # 3. The shelf's back board ended on its posts; pages now stop there.
    for l, r in ((510, 528), (1282, 1300)):
        k = np.linspace(0, 1, 66)[:, None, None]
        a[412:478, l:r] = a[411:412, l:r] * (1 - k) + a[478:479, l:r] * k

    # 4. Front of the trolley, drawn over the products inside it.
    l, t, r, b = 1425, 258, 1712, 424
    c = src[t:b, l:r]
    diff = np.abs(c - cv2.medianBlur(c.clip(0, 255).astype(np.uint8), 19).astype(np.float32)).max(-1)
    al = np.clip((diff - 14) / 26, 0, 1)
    Y, X = np.mgrid[t:b, l:r]
    al[(c[..., 1] - c[..., 0] > 42) & (c[..., 1] > 150)] = 0  # what shows through the wires
    al[(Y >= 323) & (Y <= 366)] = 1
    al[(Y < 283) | (Y >= 406)] = 1
    lean = (Y - 281) / 126
    al *= (X > 1428 + lean * 34) & (X < 1700 - lean * 33)
    al = cv2.GaussianBlur(al.astype(np.float32), (0, 0), .7)
    save(Image.fromarray(np.dstack([c, al * 255]).clip(0, 255).astype(np.uint8)), 'trolley_front')

    # 5. Round buttons, checkout, sign.
    for n, (x, y, r) in dict(home=(110, 79, 44), help=(1386, 79, 43), prev=(124, 771, 43), next=(1692, 771, 43)).items():
        cut(a, (x - r, y - r, x + r, y + r), rounded(2 * r, 2 * r, r), n)
    cut(a, (1351, 562, 1756, 681), rounded(405, 119, 59, inset=1), 'checkout')
    cut(a, (692, 180, 1124, 262), rounded(432, 82, 40, inset=1.5), 'sign')

    # 6. Departments: blank them all; the glowing one becomes a cut-out.
    y = a.copy()
    hfill(y, 380, 707, 492, 808)
    l, t, r, b = 342, 686, 530, 842
    m = Image.new('L', ((r - l) * 2, (b - t) * 2))
    ImageDraw.Draw(m).rounded_rectangle([(352 - l) * 2, (696 - t) * 2, (520 - l) * 2, (832 - t) * 2], 74, fill=255)
    cut(y, (l, t, r, b), m.filter(ImageFilter.GaussianBlur(5)), 'tab_on')
    hfill(a, 706, 707, 810, 808)
    hfill(a, 552, 707, 648, 808)
    # Bar and floor from beside Drinks take the place of the glow.
    part = cv2.resize(a[682:846, 677:838], (177, 164), interpolation=cv2.INTER_CUBIC)
    k = np.clip(np.minimum(np.arange(177), 176 - np.arange(177)) / 4, 0, 1)[None, :, None] * \
        np.clip(np.minimum(np.arange(164), 163 - np.arange(164)) / 8, 0, 1)[:, None, None]
    a[682:846, 346:523] = a[682:846, 346:523] * (1 - k) + part * k
    blank = a[702:825, 523:676].copy()
    mask = np.asarray(rounded(153, 123, 38, z=1, inset=2)).astype(np.float32) / 255
    for l, r in TABS:
        c = cv2.resize(blank, (r - l + 2, 123), interpolation=cv2.INTER_CUBIC)
        al = cv2.resize(mask, (r - l + 2, 123))[..., None]
        a[702:825, l - 1:r + 1] = a[702:825, l - 1:r + 1] * (1 - al) + c * al
    m = np.zeros((H, W), np.uint8)  # sparkles
    for l, t, r, b in ((350, 676, 364, 700), (512, 664, 526, 700)):
        m[t:b, l:r] = 255
    a = np.where(m[..., None] > 0, cv2.inpaint(a.clip(0, 255).astype(np.uint8), m, 4, cv2.INPAINT_TELEA), a).astype(np.float32)

    core = a[Y0:Y1, X0:X1].copy()
    CH, CW, _ = core.shape
    green = lambda c: (c[..., 1] > c[..., 2] + 40) & (c[..., 1] > c[..., 0] + 12)

    # 7. Taller: awning, lamp cords and sky run straight up.
    core[:5] = core[5:8].mean(0)
    top = core[:3].mean(0)
    top[:250] = top[250:256].mean(0)
    top[CW - 120:] = top[CW - 126:CW - 120].mean(0)
    plate = np.concatenate([np.repeat(top[None], TOP, 0), core])
    # Leaves hanging down from above.
    bush = np.asarray(Image.open('assets/source/leaves.png').convert('RGB')).astype(np.float32)[::-1]
    g = cv2.morphologyEx(green(bush).astype(np.uint8), cv2.MORPH_CLOSE, disc(2))

    def hang(y, x, z, flip=False):
        c = cv2.resize(bush, None, fx=z, fy=z, interpolation=cv2.INTER_CUBIC)
        k = soft(cv2.resize(g * 255, None, fx=z, fy=z, interpolation=cv2.INTER_CUBIC) > 127, .9)
        if flip:
            c, k = c[:, ::-1], k[:, ::-1]
        h, w = c.shape[:2]
        x = CW - w - x if flip else x
        ya, xa, xb = max(y, 0), max(x, 0), min(x + w, CW)
        c, k = c[ya - y:, xa - x:xb - x], k[ya - y:, xa - x:xb - x]
        plate[ya:ya + len(c), xa:xb] = plate[ya:ya + len(c), xa:xb] * (1 - k) + c * k

    keep = plate.copy()
    for y, x, z in ((TOP - 92, 62, 1.25), (TOP - 150, 0, 1.5), (TOP - 245, 0, 1.5), (TOP - 335, 0, 1.5)):
        hang(y, x, z)
    for y, x, z in ((TOP - 70, 0, 1), (TOP - 150, 0, 1.2), (TOP - 235, 0, 1.3), (TOP - 330, 0, 1.4)):
        hang(y, x, z, True)
    # Keep buttons and pills clear of them.
    Y, X = np.mgrid[0:len(plate), 0:CW].astype(np.float32)
    home = np.hypot(X - (110 - X0), Y - (TOP + 79 - Y0)) < 46
    pill = (Y > TOP + 26) & (((X > 140) & (X < 480)) | ((X > 1560 - X0) & (X < 1734 - X0)))
    k = soft(home | pill, .8)
    plate = plate * (1 - k) + keep * k

    # 8. More floor: tiles continuing towards the same vanishing point.
    Z = 4
    base = np.median(core[-8:, 200:1500].reshape(-1, 3), 0)
    fl = Image.new('RGB', (CW * Z, BOTTOM * Z), tuple(int(v) for v in base))
    dr = ImageDraw.Draw(fl)
    lc = tuple(int(v) for v in base * np.array([.93, .84, .9]))
    at = lambda x, y: x + (x - CW / 2) / 420 * y
    for x in range(-90, CW + 200, 172):
        dr.line([(at(x, 0) * Z, 0), (at(x, BOTTOM) * Z, BOTTOM * Z)], fill=lc, width=7)
    for y in (26, 88):
        dr.line([(0, y * Z), (CW * Z, y * Z)], fill=lc, width=7)
    down = np.asarray(fl.resize((CW, BOTTOM), Image.LANCZOS)).astype(np.float32)
    k = np.linspace(1, 0, 24)[:, None, None]
    down[:24] = down[:24] * (1 - k) + core[-3:].mean(0) * k
    plate = np.concatenate([plate, down])
    save(plate, 'scene')
    print('scene', plate.shape)


if __name__ == '__main__':
    shelves()
    bear()
    carrot()
    scene()
