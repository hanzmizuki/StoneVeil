"""Builds animation sheets for the three characters from their static sprite. No API, no cost.

Run:  python tools/make_anims.py [preview_dir]
Reads  godot/assets/sprites/<char>.png            (128x128, facing down, feet on the bottom row)
Writes godot/assets/sprites/<char>_{walk,attack,hurt,death}.png  (frames side by side, 128x128 each)
       godot/assets/sprites/slash.png                           (generic slash effect, 4 frames of 64x64)

How: the sprite is cut at the hips into an upper body and two legs, then each part is moved per frame
(walk = alternating leg lifts + body bob/sway, attack = lean back then lunge, hurt = recoil + white
flash, death = fall over). Needs Pillow + numpy.
If you later get hand-drawn frames, just replace the PNGs with the same names and frame counts.
"""
import math
import os
import sys

import numpy as np
from PIL import Image

SP = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "sprites")
F = 128
CHARS = ()   # all three now come from real sprite sheets (slice_knight_sheets.py, slice_char_sheets.py);
             # only slash.png is still made here. Put names back to regenerate the old puppet animations.
NEAREST = Image.NEAREST


def load(name):
    return Image.open(os.path.join(SP, name + ".png")).convert("RGBA")


def feet_info(im):
    """feet rows/columns: the shins+feet are the only part that moves while walking."""
    l, t, r, b = im.getbbox()
    h = b - t
    knee = int(t + h * 0.80)
    a = np.array(im)[..., 3]
    cols = np.nonzero(a[int(t + h * 0.90):b + 1].any(axis=0))[0]      # columns that have feet pixels
    x0, x1 = int(cols.min()) - 3, int(cols.max()) + 4
    mid = int(np.median(cols))
    return knee, x0, x1, mid, b


def lean(im, shear=0.0, dx=0, dy=0, squash=1.0):
    """Tilt the whole sprite around its feet (no cutting, so weapons stay in one piece).
    shear = pixels the top moves sideways relative to the feet; squash<1 compresses vertically."""
    l, t, r, b = im.getbbox()
    feet, hgt = b, max(1, b - t)
    out = im.transform(im.size, Image.AFFINE,
                       (1, shear / hgt, -shear * feet / hgt, 0, 1 / squash, feet - feet / squash), resample=NEAREST)
    if dx or dy:
        moved = Image.new("RGBA", im.size, (0, 0, 0, 0))
        moved.paste(out, (int(dx), int(dy)))
        out = moved
    return out


def flash(im, amount):
    a = np.array(im).astype(float)
    m = a[..., 3] > 0
    for c in range(3):
        a[..., c] = np.where(m, a[..., c] + (255 - a[..., c]) * amount, a[..., c])
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def compose(*layers):
    out = Image.new("RGBA", (F, F), (0, 0, 0, 0))
    for l in layers:
        out.alpha_composite(l)
    return out


def sheet(frames):
    s = Image.new("RGBA", (F * len(frames), F), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        s.alpha_composite(f, (i * F, 0))
    return s


def walk(im, n=6):
    knee, x0, x1, mid, bottom = feet_info(im)
    feet = {}
    for side, (a, b) in (("l", (x0, mid)), ("r", (mid, x1))):
        f = im.copy()
        f.paste((0, 0, 0, 0), (0, 0, F, knee - 3))                     # keep shins+feet (3px overlap above knee)
        f.paste((0, 0, 0, 0), (0, 0, a, F)); f.paste((0, 0, 0, 0), (b, 0, F, F))
        feet[side] = f
    body = im.copy()
    for side, (a, b) in (("l", (x0, mid)), ("r", (mid, x1))):          # body = everything except the moving feet
        body.paste((0, 0, 0, 0), (a, knee, b, F))
    out = []
    for i in range(n):
        s = math.sin(2 * math.pi * i / n)
        lift_l, lift_r = max(0.0, s) * 6, max(0.0, -s) * 6
        bob = -round(1.5 * abs(s))
        out.append(compose(
            feet["r"].transform(im.size, Image.AFFINE, (1, 0, 0, 0, 1, round(lift_r)), resample=NEAREST),
            feet["l"].transform(im.size, Image.AFFINE, (1, 0, 0, 0, 1, round(lift_l)), resample=NEAREST),
            lean(body, shear=1.6 * s, dy=bob)))
    return out


def attack(im):
    # (shear, dx, dy, squash)
    keys = [(-5, -1, 0, 1.00),    # anticipate
            (-12, -3, -1, 1.02),  # wind-up (lean back, stretch)
            (15, 6, 2, 0.95),     # strike (lunge forward, squash)
            (10, 4, 1, 0.97),     # follow-through
            (2, 1, 0, 1.00)]      # recover
    return [lean(im, k[0], k[1], k[2], k[3]) for k in keys]


def hurt(im):
    keys = [(-11, -4, 0, 0.97, 0.55), (-6, -2, 0, 0.99, 0.2), (-1, 0, 0, 1.0, 0.0)]
    return [flash(lean(im, sh, dx, dy, sq), fl) if fl else lean(im, sh, dx, dy, sq) for sh, dx, dy, sq, fl in keys]


def death(im, n=6):
    pad = Image.new("RGBA", (F * 3, F * 3), (0, 0, 0, 0))
    pad.alpha_composite(im, (F, F))
    out = []
    for i in range(n):
        k = i / (n - 1)
        e = 1 - (1 - k) ** 2                                  # ease-out
        r = pad.rotate(-84 * e, resample=NEAREST, center=(F + F // 2, F + F - 2))   # fall to the right
        r = r.crop(r.getbbox())
        sc = min(1.0, 124 / max(r.size))
        if sc < 1.0:
            r = r.resize((max(1, round(r.width * sc)), max(1, round(r.height * sc))), NEAREST)
        f = Image.new("RGBA", (F, F), (0, 0, 0, 0))
        f.alpha_composite(r, ((F - r.width) // 2, F - 2 - r.height))
        out.append(flash(f, 0.45 * (1 - k * 1.6)) if k < 0.6 else f)
    return out


def slash(n=4, size=64):
    """Crescent that sweeps open toward the right (angle 0). Rotate it to the aim direction in Godot."""
    yy, xx = np.mgrid[0:size, 0:size]
    cx = cy = (size - 1) / 2
    r = np.hypot(xx - cx, yy - cy)
    th = np.degrees(np.arctan2(yy - cy, xx - cx))
    frames = []
    for i in range(n):
        start, end = -72, -72 + 144 * (i + 1) / n
        along = np.clip((th - start) / max(1, end - start), 0, 1)
        mid = 24.0
        half = 1.5 + 4.5 * np.sin(np.pi * along) * (1.0 - 0.35 * i / n)  # thick in the middle, thin at the tips
        m = (th >= start) & (th <= end) & (np.abs(r - mid) <= half)
        fade = 1.0 - 0.18 * i
        core = np.abs(r - mid) <= half * 0.45
        a = np.zeros((size, size, 4), np.uint8)
        a[m] = (120, 215, 255, int(255 * fade))                # cyan edge
        a[m & core] = (235, 250, 255, int(255 * fade))          # white core
        frames.append(Image.fromarray(a))
    s = Image.new("RGBA", (size * n, size), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        s.alpha_composite(f, (i * size, 0))
    return s


def main():
    prev_dir = sys.argv[1] if len(sys.argv) > 1 else None
    for c in CHARS:
        base = load(c)
        sheets = {"walk": walk(base), "attack": attack(base), "hurt": hurt(base), "death": death(base)}
        for name, frames in sheets.items():
            sheet(frames).save(os.path.join(SP, "%s_%s.png" % (c, name)))
        if prev_dir:
            os.makedirs(prev_dir, exist_ok=True)
            rows = [("idle", [load(c + "_idle").crop((i * F, 0, (i + 1) * F, F)) for i in range(4)])] + list(sheets.items())
            pv = Image.new("RGBA", (F * 6, F * len(rows)), (60, 66, 90, 255))
            for y, (_, fr) in enumerate(rows):
                for x, f in enumerate(fr):
                    pv.alpha_composite(f, (x * F, y * F))
            pv.save(os.path.join(prev_dir, c + "_anims_preview.png"))
        print(c, {k: len(v) for k, v in sheets.items()})
    slash().save(os.path.join(SP, "slash.png"))
    if prev_dir:
        s = slash()
        bg = Image.new("RGBA", s.size, (60, 66, 90, 255))
        bg.alpha_composite(s)
        bg.resize((s.width * 3, s.height * 3), NEAREST).save(os.path.join(prev_dir, "slash_preview.png"))
    print("slash 4 frames")


if __name__ == "__main__":
    main()
