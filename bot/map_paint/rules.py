"""From a biome to its drawings: keyword rules, never one world's list of names.

A biome is matched first; the terrain type only answers when the biome says nothing
(maps drawn by hand have no biome). A name no rule knows is plain grass, which is a
correct map, only a less detailed one.

Roles returned here are the ones an asset pack gives its drawings (see `pack.py`).
Temperatures are yearly means in °C, None when unknown (then only the names speak).
"""
from __future__ import annotations

import re


def _words(pattern: str) -> re.Pattern:
    # Names come as snake_case; "ice" must not match inside "rice" nor "price".
    return re.compile(rf"(?<![a-z])(?:{pattern})")


# "coast" must end the name: a coastal plain is a region, a sandy coast is a line.
_SHORE = _words(r"shore|cliff|beach|coast(?![a-z_ ])")

# First match wins, so the particular comes before the general (cold desert, desert).
_GROUNDS = [(_words(p), role) for p, role in (
    (r"badland|volcan|lava", "lava"),
    (r"ice|icy|glaci", "ice"),
    (r"snow|polar|arctic", "snow"),
    (r"tundra|permafrost", "tundra"),
    (r"mangrove|swamp|marsh|wetland|bog|fen(?![a-z])|mire", "marsh"),
    (r"mediterr|scrub|shrub|heath|maquis", "scrub"),
    (r"(?:cold|semi)[ _](?:semi[ _])?desert|semidesert|savanna|steppe|prairie|arid", "dry"),
    (r"desert|dune|sand|beach|coast(?![a-z_ ])", "sand"),
    (r"alpine|barren|rock|plateau|cliff|mountain", "rock"),
    (r"[a-z_ ]*(?:grass|forest|jungle|taiga|plain|meadow|hill|valley|woodland)", "grass"),
)]

_PLANTS = [(_words(p), role, cover) for p, role, cover in (
    (r"mangrove|swamp", "mangrove", 1.0),
    (r"[a-z_ ]*savanna", "bush", 0.12),
    (r"temperate[a-z_ ]*forest", "temperate", 1.0),
    (r"tropical|jungle|rainforest", "tropical", 1.0),
    (r"taiga|boreal|conifer", "conifer", 1.0),
    (r"[a-z_ ]*forest|woodland", "temperate", 1.0),
    (r"mediterr|maquis", "bush", 0.35),
    (r"wetland|marsh|bog|mire", "bush", 0.25),
    (r"scrub|shrub|heath", "bush", 0.12),
)]

# Below these the land is under snow, or too cold for grass.
_SNOW_BELOW = -8.0
_TUNDRA_BELOW = -3.0
_OPEN_GROUNDS = ("grass", "dry", "scrub", "sand")


def _first(table, biome: str, terrain: str):
    for name in (biome, terrain):
        for pattern, *result in table:
            if name and pattern.search(name):
                return result
    return None


def is_shore(biome: str, terrain: str) -> bool:
    return bool(_SHORE.search(biome or terrain))


def is_frozen(temperature: float | None, sea: bool) -> bool:
    """Salt water needs a colder year than a lake to stay under ice."""
    return temperature is not None and temperature < (-6.0 if sea else -3.0)


def ground_of(biome: str, terrain: str, temperature: float | None) -> str:
    found = _first(_GROUNDS, biome, terrain)
    ground = found[0] if found else "grass"
    if temperature is None:
        return ground
    if ground == "tundra":
        return "snow" if temperature < _SNOW_BELOW - 6.0 else "tundra"
    if ground == "marsh":
        return "ice" if temperature < _SNOW_BELOW else ground
    if ground in _OPEN_GROUNDS:
        if temperature < _SNOW_BELOW:
            return "snow"
        if temperature < _TUNDRA_BELOW:
            return "tundra"
    return ground


def plants_of(biome: str, terrain: str, ground: str,
              temperature: float | None) -> tuple[str, float]:
    """(role, cover 0-1) of what grows on a cell, given the ground it got."""
    found = _first(_PLANTS, biome, terrain)
    role, cover = found if found else ("", 0.0)
    cold = temperature if temperature is not None else 10.0
    if role in ("temperate", "tropical") and cold < 3.0:
        role = "conifer"
    if role == "mangrove" and cold < 3.0:
        role, cover = "bush", 0.25
    if role == "conifer" and (cold < -6.0 or ground in ("snow", "ice")):
        return "conifer_snow", cover
    if role in ("conifer", "temperate", "tropical"):
        return role, cover
    if ground == "tundra":
        return "tundra_bush", 0.16
    if ground in ("snow", "ice"):
        return "ice_block", 0.05
    return role, cover


def mountain_of(altitude: float, temperature: float | None) -> str:
    if altitude > 3000 or (temperature is not None and temperature < -5.0):
        return "snow"
    return "peak" if altitude > 1900 else "low"


def mountain_ground(temperature: float | None) -> str:
    return "snow" if temperature is not None and temperature < _SNOW_BELOW else "rock"
