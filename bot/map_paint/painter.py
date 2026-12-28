"""Paint one map: ground, rivers, then the drawings from back to front."""
from __future__ import annotations

import numpy as np
from PIL import Image, ImageFilter

from .canvas import Canvas
from .cells import MapCells
from .ground import beach_mask, paint_ground
from .pack import AssetPack
from .placement import Placed, Placement
from .raster import lerp, smoothstep
from .rivers import river_mask

RIVER = np.array([.36, .68, .86], np.float32)
MIST = np.array([0.72, 0.75, 0.79], np.float32)


def paint(cells: MapCells, pack: AssetPack) -> Image.Image:
    """The background of a map, at the exact proportions of its grid in the app."""
    cv = Canvas(cells)
    beach = beach_mask(cv)
    river = river_mask(cells, cv.geo, cv.unit, cv.noise) * cv.land
    img = paint_ground(cv, pack, beach)
    drawings = _Drawings(cv, pack, Placement(cv, pack, beach, river).run())
    img *= (1 - .75 * drawings.shadow() * cv.land)[..., None]
    img = _flow(cv, img, river)
    canvas = _to_image(img)
    del img  # the largest array: gone before the next one is needed
    drawings.stand_on(canvas)
    return _to_image(_mist(cv, np.asarray(canvas, np.float32) / 255))


def _to_image(a: np.ndarray) -> Image.Image:
    return Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))


def _flow(cv: Canvas, img: np.ndarray, river: np.ndarray) -> np.ndarray:
    u = cv.style
    banks = Image.fromarray((river * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.05 * u))
    img *= (1 - .35 * np.clip(np.asarray(banks, np.float32) / 255 * 1.5, 0, 1))[..., None]
    wet = river > 0
    ripples = cv.noise.fbm("ripples", .12 * u)[wet]
    img[wet] = lerp(img[wet], RIVER * (1 + .12 * ripples)[:, None], river[wet])
    return img


def _mist(cv: Canvas, img: np.ndarray) -> np.ndarray:
    """The unknown beyond the edge of the map."""
    u, nz = cv.style, cv.noise
    ys, xs = np.mgrid[0:cv.h, 0:cv.w].astype(np.float32)
    edge = np.minimum(np.minimum(xs, cv.w - xs), np.minimum(ys, cv.h - ys)) / u
    veil = 1 - smoothstep(.25, .75, edge + nz.fbm("mist-edge", .5 * u, 4) * .45)
    return lerp(img, MIST * (1 + .10 * nz.fbm("mist", .7 * u, 4))[..., None], veil)


class _Drawings:
    """The placed drawings of the pack, resized and lit once per distinct look."""

    def __init__(self, cv: Canvas, pack: AssetPack, placed: list[Placed]):
        self.cv, self.pack, self.placed = cv, pack, placed
        self._ready: dict[tuple, Image.Image] = {}

    def _image(self, p: Placed) -> Image.Image:
        key = (p.role, p.variant, p.width, p.light)
        if key not in self._ready:
            source = self.pack.drawings(p.role)
            im = source.images[p.variant]
            im = im.resize((p.width, max(1, im.height * p.width // im.width)), Image.LANCZOS)
            a = np.asarray(im, np.float32).copy()
            a[..., :3] = np.clip(a[..., :3] * np.float32(source.tint) * (p.light / 100), 0, 255)
            self._ready[key] = Image.fromarray(a.astype(np.uint8), "RGBA")
        return self._ready[key]

    def shadow(self) -> np.ndarray:
        """One soft layer for all of them, the light coming from the upper left."""
        u = self.cv.style
        layer = Image.new("L", (self.cv.w, self.cv.h), 0)
        for p in self.placed:
            shape = self._image(p).getchannel("A")
            layer.paste(165, (int(p.x - shape.width / 2 + .10 * u),
                              int(p.y - shape.height + .10 * u)), shape)
        return np.asarray(layer.filter(ImageFilter.GaussianBlur(.09 * u)), np.float32) / 255

    def stand_on(self, canvas: Image.Image) -> None:
        for p in self.placed:
            im = self._image(p)
            canvas.paste(im, (int(p.x - im.width / 2), int(p.y - im.height)), im)
