"""An asset pack: a folder of painted sheets and the manifest that says what they are.

Changing the look of the maps, or adding drawings, is editing a folder of `packs/`, not
this code. `packs/ACTIVE` names the folder in use. Format: docs/map-painting.md.
"""
from __future__ import annotations

import json
from dataclasses import dataclass, field
from functools import cached_property
from pathlib import Path

import numpy as np
from PIL import Image

from .raster import smoothstep

FORMAT = 1

# Which role stands in for one the pack does not draw.
_GROUND_STAND_IN = {
    "sand": "dry", "dry": "grass", "scrub": "grass", "marsh": "grass", "tundra": "scrub",
    "lava": "rock", "ice": "snow", "snow": "rock", "rock": "grass", "pack_ice": "sea",
}
_SPRITE_STAND_IN = {
    "conifer_snow": "conifer", "conifer": "temperate", "tropical": "temperate",
    "mangrove": "temperate", "tundra_bush": "bush",
    "snow_range": "snow", "peak_range": "peak", "low_range": "low",
    "snow": "peak", "peak": "low",
}


@dataclass
class Ground:
    """A ground texture and the size it covers, in cells."""

    image: Image.Image
    span: float
    tint: tuple[float, float, float] = (1.0, 1.0, 1.0)


@dataclass
class Drawings:
    """The variants of one role, and how big they are on the map (in cells)."""

    images: list[Image.Image] = field(default_factory=list)
    width: float = 1.0
    tint: tuple[float, float, float] = (1.0, 1.0, 1.0)


class AssetPack:
    def __init__(self, folder: Path):
        self.folder = folder
        self.manifest = json.loads((folder / "manifest.json").read_text("utf-8"))
        if self.manifest["format"] != FORMAT:
            raise ValueError(f"asset pack {folder.name}: format {self.manifest['format']}, "
                             f"this version reads {FORMAT}")
        missing = {"grass", "sea"} - self._grounds.keys()
        if missing:
            raise ValueError(f"asset pack {folder.name}: no drawing for {sorted(missing)}")

    def ground(self, role: str) -> Ground:
        while role not in self._grounds:
            role = _GROUND_STAND_IN[role]
        return self._grounds[role]

    def drawings(self, role: str) -> Drawings | None:
        """None when neither the role nor its stand-ins are drawn in this pack."""
        while role and role not in self._sprites:
            role = _SPRITE_STAND_IN.get(role, "")
        return self._sprites.get(role)

    def _tiles(self, kind: str):
        """(role, tile) of every tile of the sheets of one kind."""
        for sheet in self.manifest["sheets"]:
            if sheet["kind"] != kind:
                continue
            image = Image.open(self.folder / sheet["file"]).convert("RGB")
            if kind == "sprites":
                image = _without_magenta(image)
            cols, rows = sheet["columns"], sheet["rows"]
            for i, role in enumerate(sheet["roles"]):
                c, r = i % cols, i // cols
                yield role, image.crop((c * image.width // cols, r * image.height // rows,
                                        (c + 1) * image.width // cols,
                                        (r + 1) * image.height // rows))

    @cached_property
    def _grounds(self) -> dict[str, Ground]:
        out = {}
        for role, tile in self._tiles("grounds"):
            m = max(1, tile.width // 64)  # the painted border between two swatches
            style = self.manifest["grounds"][role]
            out[role] = Ground(tile.crop((m, m, tile.width - m, tile.height - m)),
                               style["span"], tuple(style.get("tint", (1, 1, 1))))
        return out

    @cached_property
    def _sprites(self) -> dict[str, Drawings]:
        out: dict[str, Drawings] = {}
        for role, tile in self._tiles("sprites"):
            if role not in out:
                style = self.manifest["sprites"][role]
                out[role] = Drawings(width=style["width"], tint=tuple(style.get("tint", (1, 1, 1))))
            solid = tile.getchannel("A").point(lambda v: 255 if v > 60 else 0).getbbox()
            out[role].images.append(tile.crop(solid))
        return out


def _without_magenta(sheet: Image.Image) -> Image.Image:
    """The magenta backing becomes transparent, and its pink fringe is removed."""
    a = np.asarray(sheet, np.float32) / 255
    key = np.minimum(a[..., 0], a[..., 2]) - a[..., 1]  # 1 on pure magenta
    alpha = 1 - smoothstep(0.12, 0.55, key)
    spill = np.clip(key, 0, None) * (key > 0.04)
    a = np.dstack([a[..., 0] - spill, a[..., 1], a[..., 2] - spill, alpha])
    return Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
