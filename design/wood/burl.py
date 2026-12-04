"""Procedurally generates an original burl-walnut woodgrain texture.

Domain-warped fractal noise gives the swirling figure; scattered "eyes"
(small dark knots with rings) give the burl character. Run:
  python3 design/wood/burl.py OUT.jpg WIDTH HEIGHT [SEED]
"""
import sys
import numpy as np
from PIL import Image

out = sys.argv[1]
W, H = int(sys.argv[2]), int(sys.argv[3])
seed = int(sys.argv[4]) if len(sys.argv) > 4 else 7
rng = np.random.default_rng(seed)


def smooth(cells_w, cells_h):
    g = rng.random((cells_h, cells_w)).astype(np.float32)
    im = Image.fromarray((g * 255).astype(np.uint8), 'L').resize((W, H), Image.BICUBIC)
    return np.asarray(im, np.float32) / 255.0


def fbm(base, octaves=5):
    total, amp, norm = 0.0, 1.0, 0.0
    for o in range(octaves):
        f = base * 2 ** o
        total = total + amp * smooth(max(2, int(f * W / 1000)), max(2, int(f * H / 1000)))
        norm += amp
        amp *= 0.5
    return total / norm


def sample(field, x, y):
    x = np.clip(x, 0, W - 1.001)
    y = np.clip(y, 0, H - 1.001)
    x0, y0 = x.astype(int), y.astype(int)
    fx, fy = x - x0, y - y0
    a = field[y0, x0]; b = field[y0, x0 + 1]
    c = field[y0 + 1, x0]; d = field[y0 + 1, x0 + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)

# Two rounds of domain warping for the swirled burl figure.
wx, wy = fbm(12), fbm(12)
x1 = xx + (wx - 0.5) * 150
y1 = yy + (wy - 0.5) * 150
base = fbm(20, 6)
warped = sample(base, x1, y1)
wx2, wy2 = fbm(30), fbm(30)
x2 = x1 + (wx2 - 0.5) * 45
y2 = y1 + (wy2 - 0.5) * 45
figure = sample(fbm(36, 5), x2, y2)

# Growth rings follow the warped field: contour bands.
rings = np.sin((warped * 0.6 + figure * 0.8) * 55.0) * 0.5 + 0.5
rings = rings ** 1.2

# Eyes: dark pin knots with a lighter halo and a dark rim.
eyes = np.zeros((H, W), np.float32)
n = int(W * H / 5000)
for _ in range(n):
    cx, cy = rng.random() * W, rng.random() * H
    r = rng.uniform(2, 5)
    x0, x1b = int(max(0, cx - r * 5)), int(min(W, cx + r * 5))
    y0, y1b = int(max(0, cy - r * 5)), int(min(H, cy + r * 5))
    d = np.hypot(xx[y0:y1b, x0:x1b] - cx, yy[y0:y1b, x0:x1b] - cy) / r
    eyes[y0:y1b, x0:x1b] += np.exp(-d ** 2 * 1.5) - 0.35 * np.exp(-(d - 2.2) ** 2 * 2)
eyes = sample(eyes, xx + (wx2 - 0.5) * 30, yy + (wy2 - 0.5) * 30)

# Tone: mostly figure + rings, eyes darken.
t = 0.70 * figure + 0.20 * rings + 0.30 * warped
t = (t - t.min()) / (t.max() - t.min())
# Mottle: push toward light/dark clouds like burl veneer.
t = 0.5 + np.tanh((t - 0.5) * 2.2) / (2 * np.tanh(1.1))
t = (t - t.min()) / (t.max() - t.min())
t = np.clip(t - 0.45 * np.clip(eyes, 0, 1) + 0.12 * np.clip(-eyes, 0, 1), 0, 1)
t = np.clip((t - 0.12) / 0.8, 0, 1)

# Warm burl palette: deep brown -> russet -> amber -> honey.
stops = np.array([0.0, 0.3, 0.6, 0.85, 1.0])
cols = np.array([
    [46, 16, 6],
    [104, 38, 12],
    [164, 72, 28],
    [200, 106, 50],
    [226, 146, 84],
], np.float32)
rgb = np.stack([np.interp(t, stops, cols[:, i]) for i in range(3)], -1)

# Fine pore streaks and a touch of grain noise.
pores = smooth(W // 2, H // 40)
rgb *= (0.92 + 0.08 * pores)[..., None]
rgb += rng.normal(0, 3, rgb.shape)
Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(out, quality=80)
print(out)
