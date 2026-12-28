"""Where every drawing goes: mountains, hills and vegetation, from the cells."""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np

from .canvas import Canvas
from .pack import AssetPack


@dataclass(frozen=True)
class Placed:
    """One drawing, standing on its foot (x, y)."""

    y: float
    x: float
    role: str
    variant: int
    width: int
    light: int  # percent


def _spots(cv: Canvas, name: str, step: float) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Candidate feet on a jittered brick grid: x, y and four draws each.

    Every spot owns its draws, used or not: changing one cell of the world must not
    reshuffle the trees of the rest of the map.
    """
    ys = np.arange(0, cv.h + step, step * .72)
    xs = np.arange(0, cv.w + step, step)
    y, x = np.meshgrid(ys, xs, indexing="ij")
    x = x + (np.arange(len(ys)) % 2)[:, None] * step / 2
    d = cv.noise.rng(name).random((x.size, 6))
    return x.ravel() + (d[:, 0] - .5) * .76 * step, y.ravel() + (d[:, 1] - .5) * .68 * step, d[:, 2:]


class Placement:
    """Collects the drawings of one painting."""

    def __init__(self, cv: Canvas, pack: AssetPack, beach: np.ndarray, river: np.ndarray):
        self.cv, self.pack, self.beach, self.river = cv, pack, beach, river
        self.tone = cv.noise.fbm("drawing-tone", 3 * cv.style, 2)
        self.placed: list[Placed] = []

    def run(self) -> list[Placed]:
        self._mountains()
        self._hills()
        self._plants()
        # Back to front, so what stands lower on the map covers what is behind it.
        self.placed.sort(key=lambda p: (p.y, p.x))
        return self.placed

    # -- helpers --------------------------------------------------------------

    def _inside(self, x, y) -> np.ndarray:
        return (x >= 0) & (x < self.cv.w) & (y >= 0) & (y < self.cv.h)

    def _add(self, x: float, y: float, role: str, scale: float, d: np.ndarray) -> None:
        drawings = self.pack.drawings(role)
        if drawings is None:
            return
        cv = self.cv
        tone = self.tone[min(cv.h - 1, max(0, int(y))), min(cv.w - 1, max(0, int(x)))]
        # Width and light in coarse steps: few distinct images to prepare.
        light = round((100 + 22 * tone + (d[0] - .5) * 10) / 4) * 4
        width = max(4, int(cv.style * drawings.width * scale / 4) * 4)
        self.placed.append(Placed(float(y), float(x), role,
                                  int(d[1] * len(drawings.images)), width, light))

    def _on_land(self, x, y, above: float) -> np.ndarray:
        ok = self._inside(x, y)
        ok[ok] = self.cv.land[y[ok].astype(int), x[ok].astype(int)] > above
        return ok

    def _cell(self, x: float, y: float) -> tuple[int, int]:
        return self.cv.r[int(y), int(x)], self.cv.q[int(y), int(x)]

    def _river_near(self, x: float, y: float) -> bool:
        """A drawing stands over what is behind its foot: keep the river in sight."""
        u = self.cv.style
        box = self.river[max(0, int(y - .75 * u)):int(y + .30 * u),
                         max(0, int(x - .42 * u)):int(x + .42 * u)]
        return bool(box.max(initial=0) > .3)

    # -- relief ---------------------------------------------------------------

    def _mountains(self) -> None:
        cv, m, u = self.cv, self.cv.cells, self.cv.style
        high = cv.of(m.mountain != "") & (cv.land > .5)

        def all_high(x, y):
            ok = np.ones(len(x), bool)
            for i, j in ((0, 0), (-2.2, 0), (2.2, 0), (0, -1.2), (0, .8)):
                a, b = x + i * u, y + j * u
                here = self._inside(a, b)
                here[here] = high[b[here].astype(int), a[here].astype(int)]
                ok &= here
            return ok

        # Inside a large massif: wide ranges. Single peaks only finish its edges.
        x, y, d = _spots(cv, "range", 3.6 * u)
        keep = all_high(x, y)
        ranges = np.stack([x[keep], y[keep]], 1)
        for x0, y0, d0 in zip(x[keep], y[keep], d[keep]):
            role = m.mountain[self._cell(x0, y0)]
            self._add(x0, y0 + .9 * u, f"{role}_range", .89 + .22 * d0[2], d0)

        x, y, d = _spots(cv, "peak", 1.75 * u)
        for x0, y0, d0 in zip(*(v[self._on_land(x, y, .5)] for v in (x, y, d))):
            cell = self._cell(x0, y0)
            covered = (np.abs(ranges - (x0, y0)) < (2.7 * u, 1.3 * u)).all(1).any()
            if m.mountain[cell] and not covered:
                size = (1 + .3 * min(1, m.altitude[cell] / 4000)) * (.85 + .3 * d0[2])
                self._add(x0, y0 + .7 * u, str(m.mountain[cell]), size, d0)

    def _hills(self) -> None:
        cv, m, u = self.cv, self.cv.cells, self.cv.style
        # The drawing is a green hill: only on grass, and never through a forest.
        bare = m.hills & (m.mountain == "") & (m.ground == "grass") & (m.cover < .5)
        if not bare.any():
            return
        x, y, d = _spots(cv, "hill", 1.9 * u)
        for x0, y0, d0 in zip(*(v[self._on_land(x, y, .9)] for v in (x, y, d))):
            if bare[self._cell(x0, y0)] and not self._river_near(x0, y0):
                self._add(x0, y0 + .5 * u, "hill", .85 + .3 * d0[2], d0)

    # -- vegetation -----------------------------------------------------------

    def _plants(self) -> None:
        cv, m, u = self.cv, self.cv.cells, self.cv.style
        clump = cv.noise.fbm("clump", u, 2) * .5 + .5
        x, y, d = _spots(cv, "plant", .66 * u)
        for x0, y0, d0 in zip(*(v[self._on_land(x, y, .9)] for v in (x, y, d))):
            cell = self._cell(x0, y0)
            cover = m.cover[cell]
            if cover < 1:  # sparse plants gather in clumps
                cover = cover * 2 * clump[int(y0), int(x0)]
            if d0[3] >= cover or self.beach[int(y0), int(x0)] > .5 or self._river_near(x0, y0):
                continue
            self._add(x0, y0 + .28 * u, str(m.plants[cell]), .85 + .3 * d0[2], d0)
