"""The painted ground: textures of the land, sea, ice and beaches."""
from __future__ import annotations

import numpy as np
from PIL import Image

from .canvas import Canvas
from .pack import AssetPack, Ground
from .raster import blur, lerp, smoothstep

SAND = np.array([0.87, 0.75, 0.52], np.float32)
SHINGLE = np.array([0.66, 0.68, 0.70], np.float32)   # cold beaches
FOAM = np.array([0.93, 0.97, 0.95], np.float32)
TURQUOISE = np.array([0.20, 0.66, 0.66], np.float32)


def _tileable(ground: Ground, unit: float) -> np.ndarray:
    """The texture at its size on the map, borders cross-faded so it repeats seamlessly."""
    n = max(10, round(ground.span * unit))
    t = np.asarray(ground.image.resize((n, n), Image.LANCZOS), np.float32) / 255
    t = t * np.float32(ground.tint)
    for axis in (0, 1):
        t = np.moveaxis(t, axis, 0)
        o = n // 5
        ramp = np.linspace(0, 1, o, dtype=np.float32)[:, None, None]
        t = np.concatenate([t[:o] * ramp + t[n - o:] * (1 - ramp), t[o:n - o]])
        t = np.moveaxis(t, 0, axis)
    return t


class _Textures:
    """The ground textures of a pack, laid over the map.

    Only the pixels a texture shows on are computed: a map uses up to twelve of them,
    each on a small part of the image.
    """

    def __init__(self, cv: Canvas, pack: AssetPack):
        self.cv, self.pack = cv, pack
        self.mix = smoothstep(-.12, .12, cv.noise.fbm("texture-mix", 2.2 * cv.style, 2))

    def at(self, role: str, where: np.ndarray) -> np.ndarray:
        """The texture's colours on the pixels of a mask, as an (N, 3) array.

        Two shifted copies, mixed by a noise, hide the repeat.
        """
        t = _tileable(self.pack.ground(role), self.cv.style)
        p = len(t)
        y, x = np.nonzero(where)
        return lerp(t[y % p, x % p], t[(y + int(p * .41)) % p, (x + int(p * .57)) % p],
                    self.mix[where])


def paint_land(cv: Canvas, textures: _Textures) -> np.ndarray:
    """Every ground texture, with soft borders between them."""
    img = np.zeros((cv.h, cv.w, 3), np.float32)
    total = np.full((cv.h, cv.w), 1e-4, np.float32)
    for role in np.unique(cv.cells.ground[~cv.cells.water]).tolist():
        share = blur(cv.of(cv.cells.ground == role) * cv.on_land, .16 * cv.unit)
        shown = share > 0
        img[shown] += textures.at(role, shown) * share[shown][:, None]
        total += share
    img /= total[..., None]
    img *= (1 + .10 * cv.noise.fbm("land-tone", 2.5 * cv.style, 3))[..., None]
    return img


def paint_sea(cv: Canvas, textures: _Textures) -> np.ndarray:
    """The painted waves: turquoise along a warm coast, darker with depth, under ice
    where the year is cold enough, and foam where they break."""
    u, nz, m = cv.style, cv.noise, cv.cells
    on_water = 1 - cv.on_land
    weight = blur(on_water, .8 * u) + 1e-4

    def over_water(field: np.ndarray) -> np.ndarray:
        # Averaged over water only: the land next to it has no depth and no ice.
        return blur(cv.of(field).astype(np.float32) * on_water, .8 * u) / weight

    mean = _tileable(textures.pack.ground("sea"), u).mean((0, 1))
    sea = np.broadcast_to(mean, (cv.h, cv.w, 3)).copy()
    shown = cv.land < 1
    # Quieter waves than the drawing: they are a background.
    sea[shown] += (textures.at("sea", shown) - mean) * .7
    depth = np.clip(over_water(m.depth) / 3500, 0, 1) ** .6
    sea *= (1.15 - .50 * depth + .10 * nz.fbm("sea-tone", 3 * u, 2))[..., None]
    near = np.clip(blur(cv.land, 1.5 * u) * 2.1 + nz.fbm("shallows", .9 * u, 3) * .10, 0, 1)
    waves = np.clip(sea.mean(-1, keepdims=True) / .33, 0, None)
    sea = lerp(sea, TURQUOISE * waves ** .7, near * (.25 + .65 * over_water(m.warmth)))
    if m.frozen.any():
        edge = over_water(m.frozen) + nz.fbm("ice-edge", 1.2 * u, 3) * .30
        ice = smoothstep(.42, .58, edge)
        shown = ice > 0
        sea[shown] = lerp(sea[shown], textures.at("pack_ice", shown), ice[shown])
    foam = blur(cv.land, .13 * u) + nz.fbm("foam", .35 * u, 3) * .07
    sea = lerp(sea, FOAM, smoothstep(.20, .42, foam) * .85)
    # Broken surf offshore: the ring only shows where a noise lets it.
    ring = blur(cv.land, .38 * u) + nz.fbm("ring", .5 * u, 3) * .10
    surf = smoothstep(-.05, .35, nz.fbm("surf", .6 * u, 2))
    return lerp(sea, FOAM, np.exp(-((ring - .15) / .035) ** 2) * .5 * surf)


def beach_mask(cv: Canvas) -> np.ndarray:
    """The strip of land along the water, 0-1."""
    u = cv.style
    inland = blur(cv.land, .17 * u) + cv.noise.fbm("beach", .5 * u, 2) * .10
    return 1 - smoothstep(.74, .90, inland)


def paint_ground(cv: Canvas, pack: AssetPack, beach: np.ndarray) -> np.ndarray:
    """Land, sea and the beach between them."""
    u = cv.style
    textures = _Textures(cv, pack)
    land = paint_land(cv, textures)
    warm = blur(cv.of(cv.cells.warmth), .8 * u)
    sand = lerp(np.broadcast_to(SHINGLE, land.shape), SAND, np.clip(warm * 2, 0, 1))
    land = lerp(land, sand * (1 + .10 * cv.noise.fbm("sand", .06 * u))[..., None], beach)
    return lerp(paint_sea(cv, textures), land, cv.land)
