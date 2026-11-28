"""Cuts the monster sprite sheets (art_source/monster_sheets/<monster>_<a|b>.png) into animation strips.

Run:  python tools/slice_monster_sheets.py [goblin|orc|werewolf] [preview_dir]     (no name = all)
Writes godot/assets/sprites/<monster>_<anim>.png   one strip per animation, every frame the same size,
                                                    feet on the bottom row, facing right.

The sheets are the same family as the knight sheets: 2x upscaled pixel art on flat grey (162), labels on
the left, 5 rows per sheet, frames placed by hand. Rows are found automatically; inside a row each
figure is cut out as a blob (tails and claws often reach into the next frame's columns), figures that
really touch are split at their thinnest column, small blobs (swipe marks) join the nearest figure.
Scale is the knight's (0.75: 2 art pixels -> 1.5 texture pixels), drawn at 0.5x in the game, so all
monsters keep their true size next to the human. Needs Pillow + numpy.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from slice_char_sheets import label  # noqa: E402
from slice_knight_sheets import body_centre, crisp, mask_of, runs  # noqa: E402  (mask_of drops the grey edge blur)

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "art_source", "monster_sheets")
OUT = os.path.join(ROOT, "godot", "assets", "sprites")
BG = 162
LABEL_END = 250          # row names are drawn left of this column
SCALE = 0.75             # same as the knight
MIN_BLOB = 40
COLORS = 40

# monster -> sheet -> rows top to bottom: (name, frames)
MONSTERS = {
    "goblin": {
        "a": [("idle", 6), ("idle2", 5), ("walk", 8), ("run", 7), ("attack", 6)],
        "b": [("attack2", 6), ("attack3", 6), ("jump", 8), ("hurt", 3), ("death", 4)],
    },
    "orc": {
        "a": [("idle", 7), ("walk", 8), ("run", 8), ("run_attack", 5), ("attack", 5)],
        "b": [("attack2", 4), ("attack3", 4), ("jump", 8), ("hurt", 3), ("death", 5)],
    },
    "werewolf": {
        "a": [("idle", 8), ("walk", 8), ("run", 7), ("run_attack", 7), ("jump", 8)],
        "b": [("attack", 6), ("attack2", 4), ("attack3", 5), ("hurt", 2), ("death", 2)],
    },
}




def figure_masks(m, count):
    """One mask per frame, left to right."""
    lab, k = label(m)
    blobs = []
    for i in range(1, k + 1):
        bm = lab == i
        size = int(bm.sum())
        if size < MIN_BLOB:
            continue
        xs = np.nonzero(bm.any(axis=0))[0]
        blobs.append([size, int(xs.min()), int(xs.max()), bm])
    biggest = max(b[0] for b in blobs)
    figs = sorted([b for b in blobs if b[0] >= 0.3 * biggest], key=lambda b: b[1])
    small = [b for b in blobs if b[0] < 0.3 * biggest]
    # two figures joined by a tail or a claw: split the widest one at its thinnest column
    while len(figs) < count:
        j = max(range(len(figs)), key=lambda i: figs[i][2] - figs[i][1])
        size, a, b, bm = figs[j]
        cols = bm.sum(axis=0)
        lo, hi = a + (b - a) * 3 // 10, a + (b - a) * 7 // 10
        cut = lo + int(np.argmin(cols[lo:hi + 1]))
        left, right = bm.copy(), bm.copy()
        left[:, cut:] = False
        right[:, :cut] = False
        figs[j:j + 1] = [[int(left.sum()), a, cut - 1, left], [int(right.sum()), cut, b, right]]
    while len(figs) > count:                        # a loose piece counted as a figure: smallest joins in
        j = min(range(len(figs)), key=lambda i: figs[i][0])
        small.append(figs.pop(j))
    masks = [f[3].copy() for f in figs]
    for size, a, b, bm in small:
        gap = [max(0, f[1] - b, a - f[2]) for f in figs]
        centre = (a + b) / 2
        best = min(range(count), key=lambda j: (gap[j], abs(centre - (figs[j][1] + figs[j][2]) / 2)))
        masks[best] |= bm
    return masks


def cut_sheet(path, rows):
    rgb = np.array(Image.open(path).convert("RGB"))
    m = mask_of(rgb)
    m[:, :LABEL_END] = False
    bands = [b for b in runs(m.any(axis=1), 6) if b[1] - b[0] > 15]
    if len(bands) != len(rows):
        raise SystemExit(f"{path}: expected {len(rows)} rows, found {len(bands)}")
    anims = {}
    for (y0, y1), (name, count) in zip(bands, rows):
        sub, sm = rgb[y0:y1], m[y0:y1]
        frames = []
        for fm in figure_masks(sm, count):
            im = Image.fromarray(np.dstack([sub, np.where(fm, 255, 0).astype(np.uint8)]), "RGBA")
            im = im.crop(im.getbbox())
            im = im.resize((max(1, round(im.width * SCALE)), max(1, round(im.height * SCALE))), Image.LANCZOS)
            rgb_part = im.convert("RGB").filter(ImageFilter.UnsharpMask(radius=1.0, percent=60, threshold=2))
            im = Image.merge("RGBA", (*rgb_part.split(), im.getchannel("A")))
            px = np.array(im)
            px[..., 3] = np.where(px[..., 3] >= 128, 255, 0)
            im = Image.fromarray(px, "RGBA")
            frames.append(im.crop(im.getbbox()))
        anims[name] = frames
    return anims


def build(monster, preview):
    anims = {}
    for part, rows in MONSTERS[monster].items():
        anims.update(cut_sheet(os.path.join(SRC, f"{monster}_{part}.png"), rows))
    anims = crisp(anims, COLORS)
    left = right = top = 0
    for frames in anims.values():
        for im in frames:
            c = body_centre(np.array(im)[..., 3])
            left, right, top = max(left, c), max(right, im.width - c), max(top, im.height)
    half = int(np.ceil(max(left, right))) + 2
    fw, fh = half * 2, top + 2
    for name, frames in anims.items():
        strip = Image.new("RGBA", (fw * len(frames), fh), (0, 0, 0, 0))
        for i, im in enumerate(frames):
            c = body_centre(np.array(im)[..., 3])
            strip.paste(im, (i * fw + int(round(half - c)), fh - 1 - im.height), im)
        strip.save(os.path.join(OUT, f"{monster}_{name}.png"))
        if preview:
            os.makedirs(preview, exist_ok=True)
            big = strip.resize((strip.width * 2, strip.height * 2), Image.NEAREST)
            bg = Image.new("RGBA", big.size, (40, 44, 60, 255))
            bg.alpha_composite(big)
            bg.save(os.path.join(preview, f"{monster}_{name}.png"))
    print(monster, f"frame {fw}x{fh}", {k: len(v) for k, v in anims.items()})


def main():
    args = sys.argv[1:]
    names = [a for a in args if a in MONSTERS] or list(MONSTERS)
    rest = [a for a in args if a not in MONSTERS]
    for n in names:
        build(n, rest[0] if rest else None)


if __name__ == "__main__":
    main()
