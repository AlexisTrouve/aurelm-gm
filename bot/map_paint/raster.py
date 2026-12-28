"""Raster primitives of the painter: blur, blends and seeded noise.

Two properties of the whole painting rest on this file:
- determinism: every random draw comes from a generator named after its use;
- locality: a pixel depends only on nearby pixels, to the last bit, so changing one
  cell repaints its surroundings and nothing else.
"""
from __future__ import annotations

import math
import zlib

import numpy as np
from PIL import Image


def _box(a: np.ndarray, rad: int, axis: int) -> np.ndarray:
    """Mean over `rad` pixels each side along `axis`, edges repeated.

    A plain sum of neighbours, not a running sum: a running sum carries the rounding
    errors of the whole row, so a distant change would leak in. The radius stays small
    because wide blurs run on a reduced copy.
    """
    if rad < 1:
        return a
    n = a.shape[axis]
    pad = np.pad(a, [(rad, rad) if i == axis else (0, 0) for i in range(2)], mode="edge")
    total = np.zeros_like(a)
    for i in range(2 * rad + 1):
        total += pad[i:i + n] if axis == 0 else pad[:, i:i + n]
    total /= 2 * rad + 1
    return total


def blur(a: np.ndarray, sigma: float) -> np.ndarray:
    """Gaussian blur of a (H, W) field, as three box passes per axis.

    A wide blur only carries low frequencies: it runs on a reduced copy, for the same
    look at a fraction of the cost.
    """
    a = a.astype(np.float32)
    k = int(min(8, sigma // 2)) if sigma >= 4 else 1
    if k > 1:
        h, w = a.shape
        small = Image.fromarray(a).resize((max(1, w // k), max(1, h // k)), Image.BOX)
        small = blur(np.asarray(small, np.float32), sigma / k)
        return np.asarray(Image.fromarray(small).resize((w, h), Image.BICUBIC), np.float32)
    rad = int(round((math.sqrt(4.0 * sigma * sigma + 1.0) - 1.0) / 2.0))
    for _ in range(3):
        a = _box(_box(a, rad, 0), rad, 1)
    return a


def smoothstep(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def lerp(a: np.ndarray, b: np.ndarray, t: np.ndarray) -> np.ndarray:
    """Per-pixel colour mix: `t` is (H, W), colours are (H, W, 3) or (3,)."""
    return a + (b - a) * t[..., None]


class Noise:
    """Smooth noise fields of one image, all drawn from the map's seed.

    Every field has a NAME and its own generator. With one shared generator, a map that
    gains a river would shift every later draw and repaint the whole image.
    """

    def __init__(self, seed: int, h: int, w: int):
        self.seed, self.h, self.w = seed, h, w

    def rng(self, name: str, *key: int) -> np.random.Generator:
        return np.random.default_rng([self.seed, zlib.crc32(name.encode()), *key])

    def fbm(self, name: str, wavelength: float, octaves: int = 1) -> np.ndarray:
        """Sum of `octaves` layers with halving features, roughly in [-1, 1]."""
        rng = self.rng(name)
        total = np.zeros((self.h, self.w), np.float32)
        norm = 0.0
        for i in range(octaves):
            step = max(1.5, wavelength / 2 ** i)
            grid = (max(2, math.ceil(self.h / step) + 2), max(2, math.ceil(self.w / step) + 2))
            layer = Image.fromarray(rng.random(grid, dtype=np.float32))
            layer = np.asarray(layer.resize((self.w, self.h), Image.BICUBIC), np.float32)
            # Bicubic overshoots its lattice slightly.
            total += 0.5 ** i * np.clip(layer * 2.0 - 1.0, -1.0, 1.0)
            norm += 0.5 ** i
        return total / norm
