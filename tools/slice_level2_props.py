"""Cuts the props out of the Level 2 design sheet (godot/assets/design/level2_concept.jpg) into single PNGs.

Run:  python tools/slice_level2_props.py [preview.png]
Writes godot/assets/props/<name>.png  (transparent background, cropped to the object).

The sheet has a grid of dark cells on the right (props, natural assets, interactives). Each cell is cut at fixed
coordinates (x0, y0, x1, y1 on the 2752x1536 original); the cell's own background colour is removed and the small
corner label ("XY", "X3") is dropped by keeping only the big blobs. Needs Pillow + numpy.
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from slice_char_sheets import label  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "godot", "assets", "design", "level2_concept.jpg")
OUT = os.path.join(ROOT, "godot", "assets", "props")
K = 2752 / 2000.0      # the coordinates below were read off a 2000 px wide view of the sheet


def cells(names, x0, y0, w, h, per_row):
    out = {}
    for i, n in enumerate(names):
        if n:
            c, r = i % per_row, i // per_row
            out[n] = (x0 + c * w, y0 + r * h, x0 + (c + 1) * w, y0 + (r + 1) * h)
    return out


PROPS = {}
PROPS.update(cells(["crate", "barrel", "chest_open", "chest", "urn", "crystal", "pillar",
                    "crate_old", "barrel_old", "vase", "torch", "torch_wall", "brazier", "pillar_broken"],
                   1277, 380, 101.2, 112.5, 7))
PROPS.update({                      # the natural-asset cells are uneven, so explicit boxes (2000 px view)
    "tree_a": (1284, 650, 1418, 906), "tree_b": (1428, 650, 1560, 906), "fern": (1572, 652, 1720, 816),
    "grass_block": (1734, 652, 1880, 816), "vines": (1896, 652, 1978, 816),
})
PROPS.update(cells(["portal", "rune_plate", "gate"], 1278, 947, 130, 158, 3))


def cut(im, box):
    x0, y0, x1, y1 = [int(round(v * (K if i < 4 else 1))) for i, v in enumerate(box)]
    pad = 8                                              # stay off the cell border lines
    a = np.array(im.crop((x0 + pad, y0 + pad, x1 - pad, y1 - pad)).convert("RGB")).astype(int)
    bg = np.median(np.concatenate([a[:3].reshape(-1, 3), a[-3:].reshape(-1, 3)]), axis=0)
    m = np.abs(a - bg).sum(axis=2) > 48
    lab, k = label(m)
    sizes = [(int((lab == i).sum()), i) for i in range(1, k + 1)]
    if not sizes:
        return None
    biggest = max(s for s, _ in sizes)
    keep = np.zeros_like(m)
    for s, i in sizes:
        if s >= 0.12 * biggest:
            keep |= lab == i
    rgba = np.dstack([a.astype(np.uint8), np.where(keep, 255, 0).astype(np.uint8)])
    out = Image.fromarray(rgba, "RGBA")
    return out.crop(out.getbbox())


def main():
    os.makedirs(OUT, exist_ok=True)
    im = Image.open(SRC)
    got = {}
    for name, box in PROPS.items():
        c = cut(im, box)
        if c is not None:
            c.save(os.path.join(OUT, name + ".png"))
            got[name] = c
    print(len(got), "props", {k: v.size for k, v in got.items()})
    if len(sys.argv) > 1:
        sheet = Image.new("RGBA", (1600, 460), (30, 60, 30, 255))
        x = y = 0
        for c in got.values():
            if x + c.width > 1600:
                x, y = 0, y + 150
            sheet.alpha_composite(c.copy(), (x, y))
            x += c.width + 8
        sheet.save(sys.argv[1])


if __name__ == "__main__":
    main()
