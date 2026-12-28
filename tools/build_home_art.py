"""Cuts the home screen art out of assets/source/home_screen.png.

Removes the drawn device frame, blanks the counters (the app draws live
numbers), extends sky and pavement for taller screens, and cuts button sprites.
Run from the project root: python3 tools/build_home_art.py
Needs Pillow and numpy. Coordinates match lib/features/home/presentation/home_screen.dart.
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC, OUT = 'assets/source/home_screen.png', 'assets/images/home/'
X0, Y0, X1, Y1 = 13, 16, 1795, 855  # picture area inside the drawn frame
TOP, BOTTOM = 420, 77  # extra sky / pavement rows
rng = np.random.default_rng(4)

src = np.asarray(Image.open(SRC).convert('RGB')).astype(np.float32)
H, W, _ = src.shape
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)


def quilt(patch, h, w, f=24):
    """Fills h x w with feathered copies of a crayon texture patch."""
    ph, pw, _ = patch.shape
    ramp = lambda n: np.minimum(1, np.minimum(np.arange(1, n + 1), np.arange(n, 0, -1)) / f)
    win = (ramp(ph)[:, None] * ramp(pw)[None])[..., None]
    acc, wt = np.zeros((h + 2 * ph, w + 2 * pw, 3)), np.zeros((h + 2 * ph, w + 2 * pw, 1))
    for r, y in enumerate(range(0, h + ph, ph - f)):
        for x in range(-(r % 2) * (pw // 2) + pw // 2, w + pw, pw - f):
            p = patch[::-1, ::-1] if rng.random() < .5 else patch
            acc[y:y + ph, x:x + pw] += p * win
            wt[y:y + ph, x:x + pw] += win
    return (acc / np.maximum(wt, 1e-6))[ph // 2:ph // 2 + h, pw:pw + w].astype(np.float32)


def soft(mask, r):
    im = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))
    return (np.asarray(im).astype(np.float32) / 255)[..., None]


sky = src[20:130, 690:1072]
art = src.copy()

# 1. Frame: mirror the picture outwards across the rounded frame edge.
R = 127
cx, cy = np.clip(xx, X0 + R, X1 - R), np.clip(yy, Y0 + R, Y1 - R)
dx, dy = xx - cx, yy - cy
d = np.hypot(dx, dy)
out = d > R - 2
k = np.where(out, (2 * (R - 2) - d) / np.maximum(d, 1), 1)
sx = np.clip(cx + dx * k, 0, W - 1).round().astype(int)
sy = np.clip(cy + dy * k, 0, H - 1).round().astype(int)
art = np.where(out[..., None], src[sy, sx], art)
# The gear touches the frame top right, so that corner gets plain sky.
gear = ((xx - 1703) / 62) ** 2 + ((yy - 85) / 60) ** 2 <= 1
tr = (d > R - 6) & (xx > 1640) & (yy < 160) & ~gear
a = soft(tr, 1.2) * ~gear[..., None]
art = art * (1 - a) + quilt(sky, H, W) * a

# The bottom corners would mirror their flowers, so they get plain bush.
grass = src[833:852, 110:215]
a = soft((d > R - 5) & (yy > 760) & ((xx < 140) | (xx > 1668)), 1.5)
art = art * (1 - a) + quilt(grass, H, W, 6) * a

# 2. Blank the two counters with neighbouring cream crayon.
cream = src[54:95, 1382:1402]
strip = np.concatenate([cream, cream[:, ::-1]], 1)
for x in (1399, 1569):
    m = np.zeros((41, 40), bool); m[2:-2, 3:-3] = True
    a = soft(m, 1)
    art[54:95, x:x + 40] = art[54:95, x:x + 40] * (1 - a) + strip * a

core = art[Y0:Y1, X0:X1]
CH, CW, _ = core.shape

# 3. More sky, with the tree's leaves growing up into it.
up = quilt(sky, TOP, CW)
ref = core[:TOP][::-1]
leaf = np.zeros((TOP, CW), bool)
leaf[-128:, :410] = (ref[..., 1] > ref[..., 2] + 12)[-128:, :410]
im = Image.fromarray((leaf * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(7))
a = soft(np.asarray(im) > 0, .7)
# Round leafy clumps instead of a flat cut, with the same dark green outline.
crown = Image.new('L', (CW, TOP))
for x, y, q in ((10, 62, 48), (82, 50, 44), (150, 70, 40), (215, 60, 42), (290, 60, 46), (350, 50, 50), (60, 20, 60), (180, 20, 60)):
    ImageDraw.Draw(crown).ellipse((x - q, TOP - y - q, x + q, TOP - y + q), fill=255)
ImageDraw.Draw(crown).rectangle((0, TOP - 40, 410, TOP), fill=255)
small = crown.filter(ImageFilter.MinFilter(7))
crown, small = (soft(np.asarray(i) > 0, 1) for i in (crown, small))
leaves = ref * small + np.array([38, 110, 30], np.float32) * (1 - small)
a = a * crown
up = up * (1 - a) + leaves * a

# 4. More pavement and bushes below.
g = core.copy()
L, Rr = 600 - X0, 1195 - X0
mid = (L + Rr) // 2
g[:, L:mid] = core[:, L - (mid - L):L][:, ::-1]
g[:, mid:Rr] = core[:, Rr:Rr + (Rr - mid)][:, ::-1]
down = g[::-1][:BOTTOM].copy()
bush = np.zeros((BOTTOM, CW), bool)
xs = np.arange(CW)
side = (xs < 250 - X0) | (xs > 1527 - X0)
bush[:, side] = (down[..., 1] > down[..., 0] + 8)[:, side]
for r in range(BOTTOM):  # solid from the screen edge to the bush outline
    left, right = np.flatnonzero(bush[r, :300]), np.flatnonzero(bush[r, 1450:])
    if len(left): bush[r, :left.max() + 1] = True
    if len(right): bush[r, 1450 + right.min():] = True
inner = np.asarray(Image.fromarray((bush * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(9))) > 0
a = soft(inner, 1.5)
down = down * (1 - a) + quilt(grass, BOTTOM, CW, 6) * a

plate = np.concatenate([up, core, down])
save = lambda arr, name: Image.fromarray(arr.clip(0, 255).astype(np.uint8)).save(OUT + name, quality=92, method=6)
save(plate, 'scene.webp')
print('scene', plate.shape)

# 5. Button sprites (drawn at 1:1 over the scene, so they are invisible until pressed).
def pill(box, radius):
    x, y, r, b = box
    m = Image.new('L', ((r - x) * 4, (b - y) * 4))
    ImageDraw.Draw(m).rounded_rectangle((4, 4, m.width - 5, m.height - 5), radius * 4, fill=255)
    return np.asarray(m.resize((r - x, b - y), Image.LANCZOS))

BTN = dict(play=(270, 556, 567, 709), free=(568, 556, 893, 709), map=(894, 556, 1218, 709),
           store=(1219, 556, 1523, 709), progress=(666, 709, 1121, 851), gear=(1641, 25, 1765, 145))
for n, box in BTN.items():
    x, y, r, b = box
    s = np.dstack([art[y:b, x:r].clip(0, 255).astype(np.uint8), pill(box, 60 if n == 'gear' else 70)])
    Image.fromarray(s).save(f'{OUT}{n}.webp', quality=94, method=6)
    if n == 'play':  # recoloured, text removed: the "Continue" button
        c = s[..., :3].astype(np.float32)
        t0, t1, ty0, ty1 = 142, 268, 28, 120
        fill = quilt(src[575:592, 360:500], ty1 - ty0, t1 - t0, 5)
        m = np.zeros((ty1 - ty0, t1 - t0), bool); m[3:-3, 3:-3] = True
        a = soft(m, 2)
        c[ty0:ty1, t0:t1] = c[ty0:ty1, t0:t1] * (1 - a) + fill * a
        hsv = np.asarray(Image.fromarray(c.clip(0, 255).astype(np.uint8)).convert('HSV')).copy()
        green = (hsv[..., 0] > 48) & (hsv[..., 0] < 120)
        hsv[..., 0] = np.where(green, 250, hsv[..., 0])
        rgb = np.asarray(Image.merge('HSV', [Image.fromarray(hsv[..., i]) for i in range(3)]).convert('RGB'))
        Image.fromarray(np.dstack([rgb, s[..., 3]])).save(OUT + 'continue.webp', quality=94, method=6)
