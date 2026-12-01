#!/usr/bin/env python3
"""Cut the Gemini pictures of the Night shop kit into game textures (task Д3, D106).

Gemini paints each piece of the kit as is (docs/art/gemini-kit.md): tiles fill
the whole picture, pieces stand on flat green, stains are white masks on black.
This script keys out the green, cuts the sheets into pieces, makes the tiles
repeat without a seam and scales everything to the size the game draws it,
`TEXEL` texture pixels per room pixel. Sizes of bricks and of the floor strip
come from `world` in game/data/look.json, so after a change there run it again.

    python3 tools/cut_kit.py              # every piece
    python3 tools/cut_kit.py brick lamp   # only these
    python3 tools/cut_kit.py --sheet      # also a contact sheet build/kit_sheet.png

Reads docs/art/gemini/raw/, writes game/assets/art/kit/. Needs Pillow and numpy.
Which picture each piece comes from and how it is cut: PIECES below.
"""

import argparse
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "docs", "art", "gemini", "raw")
OUT = os.path.join(ROOT, "game", "assets", "art", "kit")
LOOK = os.path.join(ROOT, "game", "data", "look.json")

# Texture pixels per room pixel: sharp at the start zoom x1.5, a little soft at x3.
TEXEL = 2


# N-14 v2 (D165): the source of the platform machines and its scale.
N14 = "n14_platforms_v2.jpg"
P09 = "p09_pieces_v1.jpg"
P09B = "p09_pieces_v2.jpg"
P03 = "p03_pieces_v1.jpg"
P03B = "p03_pieces_v2.jpg"
P04 = "p04_sheet_v2.jpg"  # level 04
N14_SCALE = 0.19


def world():
    with open(LOOK, encoding="utf-8") as f:
        return json.load(f)["world"]


# ---------------------------------------------------------------- loading

def load(raw, name):
    image = Image.open(os.path.join(raw, name)).convert("RGB")
    return np.asarray(image).astype(np.float32) / 255.0


def smoothstep(lo, hi, x):
    t = np.clip((x - lo) / (hi - lo), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def key_green(rgb):
    """Alpha from the flat green background; green spill taken off the edges."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    excess = g - np.maximum(r, b)
    alpha = 1.0 - smoothstep(0.12, 0.38, excess)
    out = rgb.copy()
    out[..., 1] = np.where(excess > 0.0, np.maximum(r, b), g)
    return out, alpha


def key_green_deep(rgb):
    """Like key_green, and green in shadow goes too: the dark green seen
    through a window of a piece (the lift frame of N-14) is green by its hue,
    not by how far green outshines red and blue."""
    out, alpha = key_green(rgb)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    other = np.maximum(r, b)
    ratio = g / np.maximum(other, 0.02)
    deep = smoothstep(1.4, 2.0, ratio) * smoothstep(0.04, 0.10, g - other)
    return out, alpha * (1.0 - deep)


def key_black(rgb):
    """A white mask on black (stains, N-11): the brightness is the alpha."""
    alpha = smoothstep(0.03, 0.97, rgb.mean(axis=2))
    return np.ones_like(rgb), alpha


def key_plaster(rgb):
    """The grey plaster patches of N-1b: low saturation, light; brick is red."""
    hi = rgb.max(axis=2)
    sat = (hi - rgb.min(axis=2)) / np.maximum(hi, 1e-3)
    alpha = (1.0 - smoothstep(0.20, 0.34, sat)) * smoothstep(0.40, 0.52, hi)
    return rgb, alpha


# ---------------------------------------------------------------- cutting

def box_px(box, shape):
    h, w = shape[:2]
    return int(box[0] * w), int(box[1] * h), int(round(box[2] * w)), int(round(box[3] * h))


def select(alpha, seed, grow):
    """The piece under `seed` (fractions): solid pixels connected to it, gaps
    of up to `grow` pixels bridged (loose bricks of a heap, glass shards)."""
    h, w = alpha.shape
    k = 4
    small = Image.fromarray(((alpha > 0.5) * 255).astype(np.uint8)).resize((w // k, h // k), Image.BOX)
    small = small.point(lambda v: 255 if v > 60 else 0)
    if grow:
        small = small.filter(ImageFilter.MaxFilter(2 * max(1, grow // k) + 1))
    sx, sy = int(seed[0] * (w // k)), int(seed[1] * (h // k))
    m = np.asarray(small)
    if m[sy, sx] == 0:
        ys, xs = np.nonzero(m)
        i = int(np.argmin((xs - sx) ** 2 + (ys - sy) ** 2))
        sx, sy = int(xs[i]), int(ys[i])
    ImageDraw.floodfill(small, (sx, sy), 128)
    sel = Image.fromarray(((np.asarray(small) == 128) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))
    sel = np.asarray(sel.resize((w, h), Image.NEAREST)) > 0
    return alpha * sel


def erase(alpha, spec):
    """Holes where code draws a turning part over the painted one (N-14: the
    trolley's wheels, the lift frame's gears). `erase`: rings (cx, cy, r_in,
    r_out) in pixels of the source picture, r_in 0 for a disc; `keep`: rects
    (x0, y0, x1, y1) in the same pixels that stay (the axle boxes in front of
    the wheels). The edge is soft over a pixel and a half."""
    x0, y0 = spec["px_box"][:2]
    h, w = alpha.shape
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    xs += x0
    ys += y0
    hole = np.zeros_like(alpha)
    for cx, cy, r_in, r_out in spec["erase"]:
        d = np.hypot(xs - cx, ys - cy)
        ring = smoothstep(r_in - 1.5, r_in, d) if r_in > 0 else 1.0
        hole = np.maximum(hole, ring * (1.0 - smoothstep(r_out, r_out + 1.5, d)))
    for kx0, ky0, kx1, ky1 in spec.get("keep", ()):
        hole[(xs >= kx0) & (xs < kx1) & (ys >= ky0) & (ys < ky1)] = 0.0
    return alpha * (1.0 - hole)


def crop(rgb, alpha, pad=2):
    ys, xs = np.nonzero(alpha > 0.02)
    if len(xs) == 0:
        raise SystemExit("cut_kit: an empty piece")
    y0, y1 = max(0, ys.min() - pad), min(alpha.shape[0], ys.max() + 1 + pad)
    x0, x1 = max(0, xs.min() - pad), min(alpha.shape[1], xs.max() + 1 + pad)
    return rgb[y0:y1, x0:x1], alpha[y0:y1, x0:x1]


# ---------------------------------------------------------------- tiles

def best_period(rgb, axis, lo, hi, band):
    """The shift along `axis` (pixels in [lo, hi]) at which the picture best
    repeats itself: the start of the picture matches the stretch after it."""
    lum = rgb.mean(axis=2)
    if axis == 1:
        lum = lum.T
    lum = Image.fromarray(np.ascontiguousarray(np.clip(lum, 0.0, 1.0) * 255.0).astype(np.uint8))
    lum = np.asarray(lum.filter(ImageFilter.GaussianBlur(2))).astype(np.float32)
    n = lum.shape[0]
    hi = min(hi, n - band)
    best, best_p = None, lo
    head = lum[:band]
    for p in range(lo, hi + 1):
        d = float(np.abs(head - lum[p:p + band]).mean())
        if best is None or d < best:
            best, best_p = d, p
    return best_p


def wrap(rgb, axis, period, band):
    """A tile `period` long that continues itself: its first `band` pixels
    fade from the stretch just after the period into the picture's own start,
    so the last pixel of the tile runs straight on into the first."""
    band = min(band, rgb.shape[axis] - period)
    tile = np.take(rgb, range(period), axis=axis).copy()
    if band <= 0:
        return tile
    t = smoothstep(0.0, 1.0, (np.arange(band, dtype=np.float32) + 0.5) / band)
    shape = [1, 1, 1]
    shape[axis] = band
    t = t.reshape(shape)
    head = np.take(rgb, range(band), axis=axis)
    after = np.take(rgb, range(period, period + band), axis=axis)
    index = [slice(None)] * 3
    index[axis] = slice(0, band)
    tile[tuple(index)] = after * (1.0 - t) + head * t
    return tile


def seamless(rgb, axes, ranges, band):
    """`ranges[axis]` = (lo, hi) of the period as fractions of the length."""
    for axis in axes:
        n = rgb.shape[axis]
        lo, hi = ranges[axis]
        b = max(8, int(band * n))
        p = best_period(rgb, axis, int(lo * n), int(hi * n), b)
        rgb = wrap(rgb, axis, p, b)
    return rgb


def resize(rgb, alpha, size, wrap_axes=()):
    """Scale to `size` (w, h). Along a wrapped axis the picture is scaled with
    its neighbours on both sides, so the filter sees across the seam."""
    a = np.dstack([rgb, alpha if alpha is not None else np.ones(rgb.shape[:2], np.float32)])
    reps = [1, 1, 1]
    for axis in wrap_axes:
        reps[axis] = 3
    big = np.tile(a, reps)
    out_size = (size[0] * (3 if 1 in wrap_axes else 1), size[1] * (3 if 0 in wrap_axes else 1))
    image = Image.fromarray((np.clip(big, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "RGBA")
    image = image.convert("RGBa").resize(out_size, Image.LANCZOS).convert("RGBA")
    if wrap_axes:
        x0 = size[0] if 1 in wrap_axes else 0
        y0 = size[1] if 0 in wrap_axes else 0
        image = image.crop((x0, y0, x0 + size[0], y0 + size[1]))
    return image


def calm_highlights(rgb, knee, keep):
    """Painted light (bright patches on the floor plates) pulled down: the
    game makes the light (D106)."""
    lum = rgb.mean(axis=2, keepdims=True)
    new = np.where(lum > knee, knee + (lum - knee) * keep, lum)
    return np.clip(rgb * new / np.maximum(lum, 1e-3), 0.0, 1.0)


# ---------------------------------------------------------------- pieces

def fit(size, width=None, height=None, longest=None):
    w, h = size
    if longest is not None:
        s = longest / max(w, h)
    elif width is not None:
        s = width / w
    else:
        s = height / h
    return max(1, int(round(w * s))), max(1, int(round(h * s)))


def piece_from(raw, spec):
    rgb = load(raw, spec["src"])
    if "box" in spec:
        x0, y0, x1, y1 = box_px(spec["box"], rgb.shape)
        rgb = rgb[y0:y1, x0:x1]
    elif "px_box" in spec:
        x0, y0, x1, y1 = spec["px_box"]
        rgb = rgb[y0:y1, x0:x1]
    keyer = {"green": key_green, "green_deep": key_green_deep, "black": key_black,
             "plaster": key_plaster}[spec.get("key", "green")]
    rgb, alpha = keyer(rgb)
    if "seed" in spec:
        alpha = select(alpha, spec["seed"], spec.get("grow", 0))
    if "erase" in spec:
        alpha = erase(alpha, spec)
    if "clear_black" in spec:
        # A see-through opening (the furnace's firebox, 1.12): near-black
        # pixels inside this rect of source pixels let the code's fire show.
        bx0, by0, bx1, by1 = spec["clear_black"]
        ox, oy = spec["px_box"][:2]
        sub = rgb[by0 - oy:by1 - oy, bx0 - ox:bx1 - ox].astype(np.float32)
        dark = sub.max(axis=2) < 40
        alpha[by0 - oy:by1 - oy, bx0 - ox:bx1 - ox][dark] = 0
    if spec.get("crop", True):
        rgb, alpha = crop(rgb, alpha)
    if spec.get("rotate"):
        rgb = np.rot90(rgb, spec["rotate"]).copy()
        alpha = np.rot90(alpha, spec["rotate"]).copy()
    return rgb, alpha


def make(name, spec, raw, w):
    kind = spec["make"]
    if kind == "tile":
        rgb = load(raw, spec["src"])
        if "box" in spec:
            x0, y0, x1, y1 = box_px(spec["box"], rgb.shape)
            rgb = rgb[y0:y1, x0:x1]
        if "calm" in spec:
            rgb = calm_highlights(rgb, *spec["calm"])
        # Light concrete would outshine the dark hall: mass stays quiet.
        rgb = rgb * spec.get("shade", 1.0)
        axes = spec["axes"]
        rgb = seamless(rgb, axes, spec["period"], spec.get("band", 0.08))
        size = spec["size"](w, rgb.shape) if callable(spec["size"]) else spec["size"]
        return resize(rgb, None, size, wrap_axes=tuple(axes))
    rgb, alpha = piece_from(raw, spec)
    if kind == "strip":
        # A piece that repeats along one axis (column, truss, chain, pipe).
        axis = spec["axis"]
        # No clear margin at the ends: the pieces meet end to end.
        solid = np.nonzero(alpha.max(axis=1 - axis) > 0.5)[0]
        keep = range(int(solid.min()), int(solid.max()) + 1)
        rgb, alpha = np.take(rgb, keep, axis=axis), np.take(alpha, keep, axis=axis)
        if "trim" in spec:
            n = rgb.shape[axis]
            keep = range(int(spec["trim"][0] * n), int(spec["trim"][1] * n))
            rgb, alpha = np.take(rgb, keep, axis=axis), np.take(alpha, keep, axis=axis)
        if spec.get("blend", True):
            n = rgb.shape[axis]
            b = max(4, int(spec.get("band", 0.1) * n))
            lo, hi = spec.get("period", (0.8, 0.95))
            p = best_period(np.dstack([rgb * alpha[..., None]]), axis, int(lo * n), int(hi * n), b)
            both = wrap(np.dstack([rgb, alpha]), axis, p, b)
            rgb, alpha = both[..., :3], both[..., 3]
        cross = spec["cross"] * TEXEL
        size = fit((rgb.shape[1], rgb.shape[0]), height=cross) if axis == 1 else fit((rgb.shape[1], rgb.shape[0]), width=cross)
        return resize(rgb, alpha, size, wrap_axes=(axis,))
    if "scale" in spec:
        # Room pixels per pixel of the source: the parts of one machine keep
        # their sizes to each other (N-14).
        k = spec["scale"] * TEXEL
        size = max(1, int(round(rgb.shape[1] * k))), max(1, int(round(rgb.shape[0] * k)))
    else:
        size = fit((rgb.shape[1], rgb.shape[0]), **{k: v * TEXEL for k, v in spec["fit"].items()})
    return resize(rgb, alpha, size)


def brick_size(w, shape):
    bx, by = w["brick_px"]
    # 3 bricks across, 12 courses (PIECES: the period ranges pick them).
    return 3 * int(bx) * TEXEL, 12 * int(by) * TEXEL


def strip_size(height_key, width_room):
    def size(w, shape):
        return width_room * TEXEL, int(w[height_key]) * TEXEL
    return size


def edge_size(w, shape):
    h = (int(w["edge_px"]) + 4) * TEXEL
    return int(round(shape[1] * h / shape[0])), h


# What each texture is cut from. Boxes and seeds are fractions of the source
# picture; `fit` and `cross` are room pixels.
PIECES = {
    # --- tiles of the hall (Д3)
    "brick": {"make": "tile", "src": "n1_brick.jpg", "axes": [1, 0],
              "period": {1: (0.72, 0.78), 0: (0.90, 0.95)}, "band": 0.05, "size": brick_size},
    "masonry": {"make": "tile", "src": "n2c_ground.jpg", "axes": [1, 0],
                "period": {1: (0.82, 0.92), 0: (0.82, 0.92)}, "size": (256 * TEXEL, 256 * TEXEL)},
    "floor_top": {"make": "tile", "src": "n2a_floor_top.jpg", "axes": [1], "calm": (0.42, 0.35),
                  "period": {1: (0.86, 0.94)}, "size": strip_size("top_face_px", 192)},
    "floor_edge": {"make": "tile", "src": "n2b_floor_edge.jpg", "axes": [1],
                   "period": {1: (0.86, 0.94)}, "size": edge_size},
    "concrete": {"shade": 0.55, "make": "tile", "src": "n2e_concrete_top.jpg", "box": (0, 0, 1, 0.86), "axes": [1, 0],
                 "calm": (0.4, 0.4), "period": {1: (0.86, 0.94), 0: (0.86, 0.94)}, "size": (256 * TEXEL, 220 * TEXEL)},
    "concrete_top": {"shade": 0.55, "make": "tile", "src": "n2e_concrete_top.jpg", "box": (0, 0, 1, 0.86), "axes": [1],
                     "calm": (0.5, 0.5), "period": {1: (0.86, 0.94)}, "size": strip_size("top_face_px", 192)},
    "concrete_edge": {"shade": 0.55, "make": "tile", "src": "n2e_concrete_edge_v2.jpg", "axes": [1],
                      "period": {1: (0.86, 0.94)}, "size": edge_size},
    "ledge_side": {"make": "tile", "src": "n2d_ledge_side.jpg", "box": (0.33, 0, 0.52, 1), "axes": [0],
                   "period": {0: (0.86, 0.94)}, "size": lambda w, s: (int(w["edge_px"]) * TEXEL, int(round(s[0] * int(w["edge_px"]) * TEXEL / s[1])))},
    # --- pieces on the back wall (Д3)
    "window": {"make": "piece", "src": "n3_window.jpg", "fit": {"width": 80}},
    "plaster": {"make": "piece", "src": "n1b_plaster.jpg", "key": "plaster", "seed": (0.75, 0.2), "grow": 4, "fit": {"longest": 96}},
    "column": {"make": "strip", "src": "n4_iron_fixed.png", "box": (0.10, 0.05, 0.215, 0.96), "axis": 0,
               "trim": (0.12, 0.45), "cross": 20},
    "truss": {"make": "strip", "src": "n4_iron_fixed.png", "box": (0.41, 0.11, 0.96, 0.36), "axis": 1,
              "trim": (0.02, 0.47), "cross": 32},
    "crane_beam": {"make": "strip", "src": "n4_iron_fixed.png", "box": (0.41, 0.53, 0.96, 0.66), "axis": 1,
                   "trim": (0.04, 0.40), "cross": 14},
    "crane": {"make": "piece", "src": "n4_iron_fixed.png", "box": (0.60, 0.64, 0.80, 0.97), "seed": (0.5, 0.2), "grow": 6, "fit": {"width": 20}},
    "soot": {"make": "piece", "src": "n11_stains.jpg", "key": "black", "box": (0, 0, 0.5, 0.5), "fit": {"longest": 128}},
    "rust": {"make": "piece", "src": "n11_stains.jpg", "key": "black", "box": (0.5, 0, 1, 0.5), "fit": {"longest": 128}},
    "cracks": {"make": "piece", "src": "n11_stains.jpg", "key": "black", "box": (0, 0.5, 0.5, 1), "fit": {"longest": 128}},
    "stain": {"make": "piece", "src": "n11_stains.jpg", "key": "black", "box": (0.5, 0.5, 1, 1), "fit": {"longest": 128}},
    "tank": {"make": "piece", "src": "n9_machines.jpg", "seed": (0.13, 0.4), "fit": {"width": 96}},
    "hopper": {"make": "piece", "src": "n9_machines.jpg", "box": (0.26, 0.02, 0.48, 0.62), "seed": (0.5, 0.3), "fit": {"width": 80}},
    "catwalk": {"make": "piece", "src": "n9_machines.jpg", "box": (0.48, 0.02, 0.98, 0.72), "seed": (0.5, 0.4), "grow": 6, "fit": {"width": 192}},
    "conveyor": {"make": "piece", "src": "n9_machines.jpg", "box": (0.26, 0.45, 0.76, 0.84), "seed": (0.5, 0.5), "grow": 6, "fit": {"width": 160}},
    "pipe": {"make": "strip", "src": "n9_machines.jpg", "box": (0.26, 0.76, 0.57, 0.99), "axis": 0, "rotate": 1,
             "blend": False, "cross": 12},
    "pipe_elbow": {"make": "piece", "src": "n9_machines.jpg", "box": (0.58, 0.72, 0.76, 0.99), "fit": {"width": 32}},
    "pipe_tee": {"make": "piece", "src": "n9_machines.jpg", "box": (0.76, 0.72, 0.99, 0.99), "fit": {"width": 40}},
    "lamp": {"make": "piece", "src": "n8_lamps_clock_fixed.png", "box": (0.02, 0.42, 0.19, 0.87), "fit": {"width": 24}},
    "lamp_chain": {"make": "strip", "src": "n8_lamps_clock.jpg", "box": (0.08, 0.0, 0.13, 0.27), "axis": 0,
                   "period": (0.6, 0.9), "cross": 6},
    # --- pieces on the floor (Д3)
    "bricks": {"make": "piece", "src": "n10_rubble.jpg", "box": (0.01, 0.10, 0.69, 0.50), "seed": (0.5, 0.5), "grow": 40, "fit": {"width": 96}},
    "lump": {"make": "piece", "src": "n10_rubble.jpg", "box": (0.70, 0.10, 0.96, 0.43), "seed": (0.5, 0.5), "grow": 30, "fit": {"width": 32}},
    "beam": {"make": "piece", "src": "n10_rubble_fixed.png", "box": (0.02, 0.56, 0.67, 0.92), "fit": {"width": 120}},
    "glass": {"make": "piece", "src": "n10_rubble_fixed.png", "box": (0.71, 0.66, 0.96, 0.85), "fit": {"width": 60}},
    # --- objects of Д4: cut and kept, the objects still draw themselves
    "shutter_slab": {"make": "piece", "src": "n5_shutter.jpg", "box": (0.02, 0.02, 0.36, 0.98), "fit": {"longest": 256}},
    "shutter_wheel": {"make": "piece", "src": "n5_shutter.jpg", "box": (0.52, 0.02, 0.73, 0.36), "fit": {"longest": 96}},
    "shutter_gear_big": {"make": "piece", "src": "n5_shutter.jpg", "box": (0.37, 0.37, 0.70, 0.97), "fit": {"longest": 128}},
    "shutter_gear_small": {"make": "piece", "src": "n5_shutter.jpg", "box": (0.76, 0.39, 0.94, 0.69), "fit": {"longest": 64}},
    "shutter_bolt": {"make": "piece", "src": "n5_shutter.jpg", "box": (0.70, 0.74, 0.99, 0.95), "fit": {"longest": 96}},
    "exit_frame": {"make": "piece", "src": "n6a_exit_door.jpg", "box": (0.0, 0.0, 0.40, 1.0), "fit": {"longest": 256}},
    "exit_leaf": {"make": "piece", "src": "n6a_exit_door.jpg", "box": (0.41, 0.07, 0.71, 0.93), "fit": {"longest": 256}},
    "exit_wheel": {"make": "piece", "src": "n6a_exit_door.jpg", "box": (0.75, 0.04, 0.96, 0.40), "fit": {"longest": 96}},
    "exit_rail": {"make": "piece", "src": "n6a_exit_door.jpg", "box": (0.71, 0.42, 0.99, 0.61), "fit": {"longest": 192}},
    "beacon": {"make": "piece", "src": "n6a_exit_door.jpg", "box": (0.78, 0.63, 0.93, 0.93), "fit": {"longest": 48}},
    "exit_stairs": {"make": "tile", "src": "n6b_stairs.jpg", "axes": [], "period": {}, "size": (128 * TEXEL, 166 * TEXEL)},
    "platform": {"make": "piece", "src": "n7_platforms_fixed.png", "box": (0.06, 0.08, 0.94, 0.37), "fit": {"width": 128}},
    "platform_rack": {"make": "strip", "src": "n7_platforms_fixed.png", "box": (0.12, 0.38, 0.24, 0.96), "axis": 0,
                      "trim": (0.05, 0.95), "cross": 24},
    "platform_chain": {"make": "strip", "src": "n7_platforms_fixed.png", "box": (0.37, 0.61, 0.95, 0.74), "axis": 1,
                       "trim": (0.02, 0.98), "period": (0.6, 0.9), "cross": 10},
    # N-14 v2, variant 1 (D165): the platform machines of a painted room. All
    # parts at N14_SCALE room px per source px, so the deck is 40 px high and
    # the lift frame as wide as the painted column; boxes in source pixels.
    # Where they go on the platform: kit_objects.platform in look.json.
    "platform_deck_a": {"make": "piece", "src": N14, "key": "green_deep", "px_box": (93, 315, 853, 525),
                        "crop": False, "scale": N14_SCALE},
    "platform_deck_b": {"make": "piece", "src": N14, "key": "green_deep", "px_box": (957, 315, 1637, 525),
                        "crop": False, "scale": N14_SCALE},
    "platform_trolley": {"make": "piece", "src": N14, "key": "green_deep", "px_box": (272, 520, 676, 712),
                         "crop": False, "scale": N14_SCALE,
                         "erase": [(354, 636, 0, 74), (593, 636, 0, 74)],
                         "keep": [(322, 605, 420, 661), (527, 605, 625, 661), (418, 540, 530, 712)]},
    "platform_lift_frame": {"make": "piece", "src": N14, "key": "green_deep", "px_box": (1168, 160, 1442, 826),
                            "crop": False, "scale": N14_SCALE,
                            "erase": [(1394, 251, 17, 36), (1394, 716, 17, 36)]},
    "platform_wheel": {"make": "piece", "src": N14, "key": "green_deep", "px_box": (1700, 277, 1925, 506),
                       "fit": {"longest": 28}},
    "platform_gear": {"make": "piece", "src": N14, "key": "green_deep", "px_box": (1700, 590, 1925, 819),
                      "fit": {"longest": 16}},
    "wall_lamp": {"make": "piece", "src": "n8_lamps_clock_fixed.png", "box": (0.19, 0.21, 0.40, 0.73), "fit": {"longest": 48}},
    "clock": {"make": "piece", "src": "n8_lamps_clock_fixed.png", "box": (0.41, 0.13, 0.82, 0.86), "fit": {"longest": 96}},
    "clock_hand_hour": {"make": "piece", "src": "n8_lamps_clock.jpg", "box": (0.84, 0.36, 0.90, 0.71), "fit": {"longest": 48}},
    "clock_hand_minute": {"make": "piece", "src": "n8_lamps_clock.jpg", "box": (0.91, 0.25, 0.97, 0.71), "fit": {"longest": 64}},
    "lever_base": {"make": "piece", "src": "n12_yellow_fixed.png", "box": (0.01, 0.15, 0.28, 0.88), "fit": {"longest": 96}},
    "lever_handle": {"make": "piece", "src": "n12_yellow_fixed.png", "box": (0.28, 0.16, 0.36, 0.76), "fit": {"longest": 64}},
    "button_base": {"make": "piece", "src": "n12_yellow_fixed.png", "box": (0.36, 0.16, 0.60, 0.42), "fit": {"longest": 64}},
    "button_cap": {"make": "piece", "src": "n12_yellow_fixed.png", "box": (0.37, 0.58, 0.59, 0.83), "fit": {"longest": 48}},
    "crate": {"make": "piece", "src": "n12_yellow_fixed.png", "box": (0.60, 0.12, 0.99, 0.88), "fit": {"longest": 128}},
    # Level 02 Dive (task C6, sheet P-09): pumps, pipes, the valve wheel, flow arrows.
    "pump_casing": {"make": "piece", "src": P09, "px_box": (35, 24, 449, 406), "crop": False, "fit": {"longest": 80}},
    "pump_impeller": {"make": "piece", "src": P09, "px_box": (495, 64, 780, 348), "fit": {"longest": 32}},
    "pump_pipe": {"make": "strip", "src": P09, "px_box": (860, 62, 1195, 170), "axis": 1, "cross": 16,
                  "period": (0.8, 0.95)},
    "pump_elbow": {"make": "piece", "src": P09, "px_box": (1695, 42, 1968, 335), "crop": False, "fit": {"width": 52}},
    "valve_wheel": {"make": "piece", "src": P09, "px_box": (838, 430, 1166, 757), "fit": {"longest": 48}},
    "flow_arrow": {"make": "piece", "src": P09, "px_box": (1742, 544, 1936, 634), "fit": {"longest": 36}},
    # The second P-09 sheet: flat floats, the pipe end at a wall (its concrete is on the backdrop).
    "float_bridge": {"make": "piece", "src": P09B, "px_box": (98, 545, 1487, 706), "fit": {"width": 264}},
    "float_lift": {"make": "piece", "src": P09B, "px_box": (98, 852, 1189, 1013), "fit": {"width": 200}},
    "pipe_wall": {"make": "piece", "src": P09B, "px_box": (1598, 268, 1652, 430), "crop": False, "fit": {"width": 13}},
    # Level 03 Thread (sheet P-03, D258): the winch, the lifts, the ropes' cleats,
    # the burner and torch, the fire detector and its pipes. Boxes in source px.
    "winch_body": {"make": "piece", "src": P03, "px_box": (76, 56, 596, 504), "fit": {"longest": 128}},
    "winch_drum": {"make": "piece", "src": P03, "px_box": (644, 72, 1052, 496), "fit": {"longest": 48}},
    "pulley_wheel": {"make": "piece", "src": P03, "px_box": (1108, 132, 1408, 436), "fit": {"longest": 32}},
    "pulley_fork": {"make": "piece", "src": P03, "px_box": (1484, 144, 1624, 424), "fit": {"height": 36}},
    "cage": {"make": "piece", "src": P03, "px_box": (1788, 56, 2372, 828), "seed": (0.5, 0.93), "fit": {"width": 128}},
    "counterweight": {"make": "piece", "src": P03, "px_box": (2420, 108, 2572, 496), "seed": (0.5, 0.6), "fit": {"height": 84}},
    "sprinkler_riser": {"make": "strip", "src": P03, "px_box": (2600, 140, 2700, 1260), "axis": 0, "cross": 12,
                        "period": (0.4, 0.6)},
    "sprinkler_elbow": {"make": "piece", "src": P03, "px_box": (2530, 1300, 2704, 1492), "fit": {"height": 42}},
    "gas_burner": {"make": "piece", "src": P03, "px_box": (48, 808, 496, 1492), "fit": {"height": 90}},
    "rope_cleat": {"make": "piece", "src": P03, "px_box": (544, 800, 916, 1492), "fit": {"height": 80}},
    "torch": {"make": "piece", "src": P03, "px_box": (1072, 952, 1584, 1108), "rotate": 1, "fit": {"height": 46}},
    "fire_detector": {"make": "piece", "src": P03, "px_box": (1924, 888, 2224, 1272), "fit": {"width": 34}},
    "sprinkler_pipe": {"make": "strip", "src": P03, "px_box": (940, 1336, 2436, 1488), "axis": 1, "cross": 35,
                       "trim": (0.02, 0.98), "period": (0.22, 0.3)},
    # The second P-03 sheet: the bridge board as thin as its body (373 x 14 px).
    "ramp_board": {"make": "piece", "src": P03B, "px_box": (50, 680, 2702, 886), "fit": {"width": 402}},
    # Level 04 Plates (sheet P-04, its second version: the first had the room
    # behind the pieces). Boxes in source px; the buffer stop (three-quarter
    # view), the thick post and the ladder are not used.
    "time_plate": {"make": "piece", "src": P04, "px_box": (75, 156, 827, 228), "fit": {"width": 196}},
    "rail_girder": {"make": "strip", "src": P04, "px_box": (1627, 89, 2684, 255), "axis": 1, "cross": 18,
                    "trim": (0.02, 0.98), "period": (0.45, 0.55)},
    "trestle_post": {"make": "strip", "src": P04, "px_box": (757, 333, 827, 831), "axis": 0, "cross": 12,
                     "trim": (0.08, 0.92), "period": (0.4, 0.6)},
    "hoist_beam": {"make": "strip", "src": P04, "px_box": (1342, 334, 2684, 499), "axis": 1, "cross": 14,
                   "trim": (0.02, 0.98), "period": (0.45, 0.55)},
    "barrier_bar": {"make": "piece", "src": P04, "px_box": (411, 338, 500, 1212), "fit": {"height": 160}},
    "cart_step": {"make": "piece", "src": P04, "px_box": (1362, 578, 1786, 760), "fit": {"width": 48}},
    "switch_box": {"make": "piece", "src": P04, "px_box": (1885, 562, 2094, 773), "fit": {"longest": 28}},
    "switch_blade": {"make": "piece", "src": P04, "px_box": (2152, 623, 2678, 710), "fit": {"width": 88}},
    # Level 05 (1.12): the furnace with its open firebox and the crane's cab.
    "furnace": {"make": "piece", "src": "p12_sheet_v1.jpg", "px_box": (95, 80, 895, 1025),
                "clear_black": (360, 630, 620, 820), "fit": {"width": 205}},
    "crane_cab": {"make": "piece", "src": "p12_sheet_v1.jpg", "px_box": (965, 150, 1925, 970), "fit": {"width": 230}},
    "cart_tub": {"make": "piece", "src": P04, "px_box": (1338, 842, 1807, 1105), "fit": {"width": 100}},
    "cart_wheel": {"make": "piece", "src": P04, "px_box": (1860, 881, 2095, 1116), "fit": {"longest": 22}},
    # The hoist: trolley on the beam (its rollers turn over the painted ones),
    # the chain from its lug and the hook block that holds the tub's slings.
    "hoist_trolley": {"make": "piece", "src": P04, "px_box": (2195, 820, 2423, 1008), "fit": {"width": 40}},
    "hoist_roller": {"make": "piece", "src": P04, "px_box": (2160, 1025, 2290, 1155), "fit": {"longest": 14}},
    "hoist_chain": {"make": "strip", "src": P04, "px_box": (606, 340, 656, 1022), "axis": 0, "cross": 7,
                    "trim": (0.02, 0.98), "period": (0.45, 0.55)},
    "hoist_hook": {"make": "piece", "src": P04, "px_box": (2522, 814, 2660, 1157), "fit": {"height": 44}},
}


def contact_sheet(names, path):
    cells = []
    for name in names:
        image = Image.open(os.path.join(OUT, name + ".png")).convert("RGBA")
        s = min(4.0, 200.0 / max(image.size))
        image = image.resize((max(1, int(image.width * s)), max(1, int(image.height * s))), Image.NEAREST)
        cells.append((name, image))
    cols = 6
    rows = (len(cells) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * 220, rows * 240), (70, 90, 110, 255))
    draw = ImageDraw.Draw(sheet)
    for i, (name, image) in enumerate(cells):
        x, y = (i % cols) * 220 + 10, (i // cols) * 240 + 20
        sheet.alpha_composite(image, (x, y))
        draw.text((x, y - 16), name, fill=(255, 255, 0, 255))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sheet.save(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("names", nargs="*", help="pieces to cut (default: all)")
    parser.add_argument("--raw", default=RAW, help="folder with the Gemini pictures")
    parser.add_argument("--sheet", action="store_true", help="write build/kit_sheet.png")
    args = parser.parse_args()
    names = args.names or list(PIECES)
    unknown = [n for n in names if n not in PIECES]
    if unknown:
        sys.exit("cut_kit: no such piece: " + ", ".join(unknown))
    w = world()
    os.makedirs(OUT, exist_ok=True)
    for name in names:
        image = make(name, PIECES[name], args.raw, w)
        image.save(os.path.join(OUT, name + ".png"), optimize=True)
        print("%-20s %4d x %-4d" % (name, image.width, image.height))
    if args.sheet:
        contact_sheet(names, os.path.join(ROOT, "build", "kit_sheet.png"))


if __name__ == "__main__":
    main()
