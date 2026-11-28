"""Cuts the knight sprite sheets (art_source/knight_sheets/) into the game's animation strips.

Run:  python tools/slice_knight_sheets.py [preview_dir]
Reads  art_source/knight_sheets/<colour>_a.png  (rows: idle, walk, run, run_attack, attack1, attack2)
       art_source/knight_sheets/<colour>_b.png  (rows: attack3, protect, hurt, jump, dead, defend)
Writes godot/assets/sprites/<char>_<anim>.png   one strip per animation, frames side by side,
                                                 every frame the same size, feet on the bottom row.
Only the steel knight is used (human).

The sheets are 2x upscaled pixel art on a flat grey (162,162,162) background, with frames placed
by hand (not on a grid). So: find each row, split it into frames at the empty columns, remove the
grey, resize, snap the colours to one palette, then line every frame up on the feet and the body
centre (swords and slash trails are ignored when finding the centre, so they don't make the body jump).
High-detail mode: frames are cut at 2x their world size (the 64 px knight -> 96 px) and the game draws
them at 0.5x, so under the 2x camera one sprite pixel = one screen pixel, like the barbarian and elf.
Needs Pillow + numpy.
"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "art_source", "knight_sheets")
OUT = os.path.join(ROOT, "godot", "assets", "sprites")
CHARS = {"human": "steel"}   # elf and barbarian have their own sheets: tools/slice_char_sheets.py
BG = 162
LABEL_END = 440          # the row names are drawn left of this column
SCALE = 2                # source pixels per art pixel (the knight art is 64 px tall)
OUT_SCALE = 0.75         # source -> texture: 128 px tall on the sheet -> 96 px = 48 world px at 0.5x
COLORS = 40
VIVID = 8                # palette slots kept for vivid effect colours (see crisp)
ROWS = {
    "a": [("idle", 4), ("walk", 8), ("run", 7), ("run_attack", 6), ("attack", 5), ("attack2", 4)],
    "b": [("attack3", 4), ("protect", 1), ("hurt", 2), ("jump", 6), ("death", 6), ("defend", 5)],
}


def mask_of(rgb):
    """True on the character. The upscale blurred the grey into the edges, so any neutral grey
    pixel near the background brightness counts as background too (the art itself is tinted)."""
    c = rgb.astype(int)
    spread = c.max(axis=2) - c.min(axis=2)
    lum = c.mean(axis=2)
    greyish = (spread < 14) & (np.abs(lum - BG) < 45)
    return (np.abs(c - BG).sum(axis=2) > 30) & ~greyish


def runs(flags, min_gap):
    """[start, end) runs of True, joining runs separated by fewer than min_gap False entries."""
    idx = np.nonzero(flags)[0]
    out = []
    s = p = idx[0]
    for i in idx[1:]:
        if i - p > min_gap:
            out.append([s, p + 1])
            s = i
        p = i
    out.append([s, p + 1])
    return out


def split_frames(cols, count):
    """Split a row into `count` frames: merge the smallest gaps until the count matches."""
    parts = runs(cols, 1)
    while len(parts) > count:
        gaps = [parts[i + 1][0] - parts[i][1] for i in range(len(parts) - 1)]
        i = int(np.argmin(gaps))
        parts[i] = [parts[i][0], parts[i + 1][1]]
        del parts[i + 1]
    if len(parts) != count:
        raise SystemExit(f"expected {count} frames, found {len(parts)}")
    return parts


def body_centre(alpha):
    """x centre of the thick parts (erode away 1-2 px lines: swords, trails)."""
    m = alpha > 0
    e = m.copy()
    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-2, 0), (2, 0), (0, -2), (0, 2)):
        e &= np.roll(np.roll(m, dy, 0), dx, 1)
    ys, xs = np.nonzero(e if e.sum() > 20 else m)
    return float(xs.mean())


def crisp(anims, colors):
    """Snap every frame to one shared palette (no dithering): flat pixel-art colours, no webp noise,
    and the same colours in every frame so nothing flickers."""
    pixels = [np.array(im)[..., :3][np.array(im)[..., 3] > 0] for fr in anims.values() for im in fr]
    allpx = np.concatenate(pixels).astype(np.uint8)
    # a few slots are kept for vivid colours (magic glow, sparks): they're too rare to win a slot otherwise
    hi, lo = allpx.max(axis=1).astype(int), allpx.min(axis=1).astype(int)
    vivid = allpx[(hi - lo > 0.45 * hi) & (hi > 150)]
    n_vivid = VIVID if len(vivid) >= 40 else 0
    base = Image.fromarray(allpx[None], "RGB").quantize(colors - n_vivid, method=Image.Quantize.MEDIANCUT)
    cols = np.array(base.getpalette()[:3 * (colors - n_vivid)]).reshape(-1, 3)
    if n_vivid:
        # spread the vivid slots over hue families (gold, cyan, red...), biggest families first
        f = vivid.astype(float)
        mx, mn = f.max(axis=1), f.min(axis=1)
        d = np.maximum(mx - mn, 1e-6)
        h = np.where(f[:, 0] == mx, (f[:, 1] - f[:, 2]) / d,
                     np.where(f[:, 1] == mx, 2 + (f[:, 2] - f[:, 0]) / d, 4 + (f[:, 0] - f[:, 1]) / d))
        fam = (np.mod(h * 60, 360) // 45).astype(int)                     # 8 hue families of 45 degrees
        counts = np.bincount(fam, minlength=8)
        order = [i for i in np.argsort(-counts) if counts[i] >= 20]
        extra = []
        for rank in range(n_vivid):                                         # round-robin: 1 each, then 2nd each...
            i = order[rank % len(order)] if order else None
            if i is None:
                break
            extra.append(i)
        for i in sorted(set(extra)):
            k = extra.count(i)
            v = Image.fromarray(vivid[fam == i][None], "RGB").quantize(k, method=Image.Quantize.MEDIANCUT)
            cols = np.vstack([cols, np.array(v.getpalette()[:3 * k]).reshape(-1, 3)])
    # and 2 slots for bright near-white (swing trails, metal shine), also too rare for median cut
    light = allpx[(lo > 150) & (hi - lo < 40)]
    if len(light) >= 40:
        v = Image.fromarray(light[None], "RGB").quantize(2, method=Image.Quantize.MEDIANCUT)
        cols = np.vstack([cols, np.array(v.getpalette()[:6]).reshape(-1, 3)])
    pal = Image.new("P", (1, 1))
    pal.putpalette([int(c) for c in cols.flatten()] + [0] * (768 - cols.size))
    out = {}
    for name, frames in anims.items():
        fixed = []
        for im in frames:
            q = im.convert("RGB").quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB")
            fixed.append(Image.merge("RGBA", (*q.split(), im.getchannel("A"))))
        out[name] = fixed
    return out


def cut_sheet(path, rows):
    rgb = np.array(Image.open(path).convert("RGB"))
    m = mask_of(rgb)
    m[:, :LABEL_END] = False
    bands = runs(m.any(axis=1), 6)
    if len(bands) != len(rows):
        raise SystemExit(f"{path}: expected {len(rows)} rows, found {len(bands)}")
    anims = {}
    for (y0, y1), (name, count) in zip(bands, rows):
        frames = []
        for x0, x1 in split_frames(m[y0:y1].any(axis=0), count):
            sub_rgb = rgb[y0:y1, x0:x1]
            sub_m = m[y0:y1, x0:x1]
            rgba = np.dstack([sub_rgb, np.where(sub_m, 255, 0).astype(np.uint8)])
            im = Image.fromarray(rgba, "RGBA")
            # sharp resize to the high-detail size, then make alpha hard again
            w, h = max(1, round(im.width * OUT_SCALE)), max(1, round(im.height * OUT_SCALE))
            im = im.resize((w, h), Image.LANCZOS)
            a = np.array(im)
            a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
            im = Image.fromarray(a, "RGBA")
            bb = im.getbbox()
            im = im.crop(bb)
            frames.append(im)
        anims[name] = frames
    return anims


def main():
    preview = sys.argv[1] if len(sys.argv) > 1 else None
    all_anims = {}
    for char, colour in CHARS.items():
        anims = {}
        for part, rows in ROWS.items():
            anims.update(cut_sheet(os.path.join(SRC, f"{colour}_{part}.png"), rows))
        all_anims[char] = crisp(anims, COLORS)

    # one frame size for everything: widest reach left/right of the body centre, tallest frame
    left = right = top = 0
    for anims in all_anims.values():
        for frames in anims.values():
            for im in frames:
                c = body_centre(np.array(im)[..., 3])
                left, right = max(left, c), max(right, im.width - c)
                top = max(top, im.height)
    half = int(np.ceil(max(left, right))) + 2
    fw = half * 2
    fh = top + 2
    print(f"frame size {fw}x{fh}")

    for char, anims in all_anims.items():
        for name, frames in anims.items():
            strip = Image.new("RGBA", (fw * len(frames), fh), (0, 0, 0, 0))
            for i, im in enumerate(frames):
                c = body_centre(np.array(im)[..., 3])
                x = i * fw + int(round(half - c))
                y = fh - 1 - im.height          # feet on the last-but-one row
                strip.paste(im, (x, y), im)
            strip.save(os.path.join(OUT, f"{char}_{name}.png"))
            if preview:
                os.makedirs(preview, exist_ok=True)
                big = strip.resize((strip.width * 3, strip.height * 3), Image.NEAREST)
                bg = Image.new("RGBA", big.size, (40, 44, 60, 255))
                bg.alpha_composite(big)
                bg.save(os.path.join(preview, f"{char}_{name}.png"))
                frames_big = []
                for i in range(len(frames)):
                    f = bg.crop((i * fw * 3, 0, (i + 1) * fw * 3, fh * 3)).convert("RGB")
                    frames_big.append(f)
                frames_big[0].save(os.path.join(preview, f"{char}_{name}.gif"), save_all=True,
                                   append_images=frames_big[1:], duration=110, loop=0)
        print(char, {k: len(v) for k, v in anims.items()})


if __name__ == "__main__":
    main()
