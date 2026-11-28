"""Builds the Level 2 (Whispering Ruins) art the game draws: a pixel tile set and game-sized props.

Run:  python tools/make_ruins_level.py [preview.png]
Writes godot/assets/tiles/ruins_tiles.png   16x16 tiles in one row (index = ID below), drawn at 2x (32 px)
       godot/assets/props/game/<name>.png    props from godot/assets/props/ scaled to 2x their world height
                                              (the game draws them at 0.5x: 1 texture pixel = 1 screen pixel)

The design sheet (godot/assets/design/level2_concept.jpg) is isometric, so its tiles can't sit on our top-down
grid. These tiles are drawn here instead, in the sheet's palette (mossy green, warm dirt, pale ruin stone,
turquoise water, brown cliffs), from a fixed seed so every run of the tool gives the same pixels.
Needs Pillow + numpy.
"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
TILES_OUT = os.path.join(ROOT, "godot", "assets", "tiles", "ruins_tiles.png")
PROPS_IN = os.path.join(ROOT, "godot", "assets", "props")
PROPS_OUT = os.path.join(ROOT, "godot", "assets", "props", "game")
T = 16

# tile index -> name (data/level2_map.gd uses the same order)
ID = ["grass", "grass2", "grass3", "dirt", "path", "path2", "water", "water2", "cliff", "ruin_wall",
      "bridge", "rune_floor", "stairs", "grass_dark"]

# prop -> height in WORLD px (texture = 2x that)
PROP_HEIGHT = {
    "barrel": 26, "barrel_old": 26, "brazier": 32, "chest": 24, "chest_open": 26, "crate": 28, "crate_old": 26,
    "crystal": 30, "fern": 26, "gate": 72, "pillar": 46, "pillar_broken": 38, "portal": 56, "rune_plate": 22,
    "torch": 34, "torch_wall": 34, "tree_a": 104, "tree_b": 104, "urn": 26, "vase": 28, "vines": 48,
}

rng = np.random.default_rng(20261129)


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.uint8)


def noise_tile(base, dots, density):
    """base colour plus random single-pixel specks: dots = [(colour, share)]"""
    t = np.tile(hexc(base), (T, T, 1))
    r = rng.random((T, T))
    acc = 0.0
    for col, share in dots:
        m = (r >= acc) & (r < acc + density * share)
        t[m] = hexc(col)
        acc += density * share
    return t


def grass(v):
    t = noise_tile(["#4f7f34", "#4a7a31", "#527f37"][v], [("#3f6a29", 0.5), ("#64953f", 0.35), ("#7aa94a", 0.15)], 0.35)
    for _ in range(2 + v):                     # little blades
        x, y = rng.integers(1, T - 1), rng.integers(2, T - 1)
        t[y, x] = hexc("#83b552")
        t[y - 1, x] = hexc("#6a9b43")
    if v == 2:                                  # a tiny flower
        x, y = rng.integers(3, T - 3), rng.integers(3, T - 3)
        t[y, x] = hexc("#f2d36b")
    return t


def dirt():
    return noise_tile("#7a5a3c", [("#6a4c31", 0.5), ("#8b6a47", 0.4), ("#5b412a", 0.1)], 0.4)


def path(v):
    t = np.tile(hexc("#5f5a50"), (T, T, 1))      # mortar
    stones = [(0, 0, 7, 6), (8, 0, 8, 5), (0, 7, 5, 4), (6, 6, 6, 5), (13, 6, 3, 5), (0, 12, 8, 4), (9, 12, 7, 4)]
    if v:
        stones = [(0, 0, 5, 5), (6, 0, 10, 6), (0, 6, 9, 5), (10, 7, 6, 4), (0, 12, 6, 4), (7, 12, 9, 4)]
    for (x, y, w, h) in stones:
        shade = rng.choice(["#a7a493", "#9d9a89", "#b0ad9b"])
        t[y:y + h - 1, x:x + w - 1] = hexc(shade)
        t[y, x:x + w - 1] = hexc("#c3c0ad")       # lit top edge
        if rng.random() < 0.5:                     # moss in a corner
            t[y + h - 2, x] = hexc("#5f8a3a")
    return t


def water(v):
    t = noise_tile("#2b86a8", [("#2577a0", 0.6), ("#3497b8", 0.4)], 0.3)
    for y in range(2 + v, T, 5):                   # ripple lines, shifted between the two frames
        for x in range(T):
            if (x + y * 2 + v * 3) % 7 < 3:
                t[y, x] = hexc("#6ccfe6")
    return t


def cliff():
    t = noise_tile("#5b4b3d", [("#4a3c30", 0.5), ("#6c5a49", 0.4), ("#3a2f26", 0.1)], 0.45)
    t[0:3] = noise_tile("#4f7f34", [("#3f6a29", 0.5), ("#64953f", 0.5)], 0.4)[0:3]   # grass lip on top
    t[3] = hexc("#2f261e")
    for y in (8, 13):                               # rock strata
        t[y, rng.integers(0, 6):rng.integers(9, T)] = hexc("#3e3229")
    return t


def ruin_wall():
    """Darker, warmer stone than the path, with a lit top lip and a shadowed bottom face, so a wall reads as
    standing up out of the ground instead of being more floor."""
    t = np.tile(hexc("#3d3a33"), (T, T, 1))            # dark mortar
    for row, y in enumerate(range(2, T - 3, 4)):
        off = 0 if row % 2 == 0 else 4
        for x in range(-off, T, 8):
            x0, x1 = max(0, x), min(T, x + 7)
            if x1 > x0:
                t[y:y + 3, x0:x1] = hexc(rng.choice(["#6b6455", "#736b5b", "#625b4d"]))
                t[y, x0:x1] = hexc("#857c69")
    t[0:2] = hexc("#9a9180")                             # lit top lip
    t[2] = hexc("#2a2722")
    t[T - 3:T] = hexc("#2b2823")                         # shadowed front face at the bottom
    t[T - 3, ::3] = hexc("#3a362f")
    t[rng.integers(5, 11), rng.integers(2, 13)] = hexc("#5f8a3a")   # moss
    return t


def bridge():
    t = np.tile(hexc("#8f8b7c"), (T, T, 1))
    for x in range(0, T, 4):                         # stone slabs across the river
        t[:, x] = hexc("#6f6b5e")
        t[:, x + 1:x + 4] = hexc(rng.choice(["#aaa695", "#b3af9e", "#a29e8d"]))
    t[0:2] = hexc("#5f5b50")                         # parapet edges
    t[T - 2:T] = hexc("#5f5b50")
    return t


def rune_floor():
    t = np.tile(hexc("#7d8a8c"), (T, T, 1))
    t[0, :] = t[:, 0] = hexc("#5c6769")
    t[1:, 1:] = noise_tile("#8e9b9c", [("#7f8c8d", 0.6), ("#a1aeae", 0.4)], 0.3)[1:, 1:]
    if rng.random() < 0.5:
        t[7:9, 7:9] = hexc("#5fe0ff")                # faint rune glint
    return t


def stairs():
    t = np.tile(hexc("#8c887a"), (T, T, 1))
    for y in range(0, T, 4):
        t[y:y + 1] = hexc("#bdb9a9")
        t[y + 3:y + 4] = hexc("#5f5b50")
    return t


def grass_dark():
    return noise_tile("#36592a", [("#2c4b22", 0.6), ("#41682f", 0.4)], 0.4)


def build_tiles():
    tiles = [grass(0), grass(1), grass(2), dirt(), path(0), path(1), water(0), water(1), cliff(), ruin_wall(),
             bridge(), rune_floor(), stairs(), grass_dark()]
    sheet = np.concatenate(tiles, axis=1)
    os.makedirs(os.path.dirname(TILES_OUT), exist_ok=True)
    Image.fromarray(sheet, "RGB").save(TILES_OUT)
    return sheet


def build_props():
    os.makedirs(PROPS_OUT, exist_ok=True)
    for name, h in PROP_HEIGHT.items():
        src = os.path.join(PROPS_IN, name + ".png")
        if not os.path.exists(src):
            print("missing prop", name)
            continue
        im = Image.open(src).convert("RGBA")
        th = h * 2
        tw = max(1, round(im.width * th / im.height))
        im = im.resize((tw, th), Image.LANCZOS)
        a = np.array(im)
        a[..., 3] = np.where(a[..., 3] >= 110, 255, 0)  # hard edge, no grey halo
        Image.fromarray(a, "RGBA").save(os.path.join(PROPS_OUT, name + ".png"))


def main():
    sheet = build_tiles()
    build_props()
    if len(sys.argv) > 1:
        Image.fromarray(sheet, "RGB").resize((sheet.shape[1] * 6, sheet.shape[0] * 6), Image.NEAREST).save(sys.argv[1])
    print("tiles", len(ID), "props", len(PROP_HEIGHT))


if __name__ == "__main__":
    main()
