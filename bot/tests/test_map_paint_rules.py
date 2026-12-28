"""Biome -> drawing: by keyword, whatever the world calls its biomes."""
import pytest

from bot.map_paint import rules


@pytest.mark.parametrize("biome,terrain,temperature,ground,plant", [
    ("hot_desert", "desert", 30, "sand", ""),
    ("coastal_desert", "desert", 25, "sand", ""),
    ("cold_semi_desert", "desert", 15, "dry", ""),
    ("cold_desert", "desert", -10, "snow", "ice_block"),
    ("savanna", "hills", 21, "dry", "bush"),
    ("tropical_savanna", "", 25, "dry", "bush"),
    ("storm_prairie", "mountain", 15, "dry", ""),
    ("coastal_plain", "coast", 20, "grass", ""),
    ("mediterranean", "grassland", 17, "scrub", "bush"),
    ("badlands", "barren", 12, "lava", ""),
    ("rocky_plateau", "plateau", 12, "rock", ""),
    ("wetlands", "wetland", 30, "marsh", "bush"),
    ("wetlands", "wetland", -10, "ice", "ice_block"),
    ("mangrove", "wetland", 27, "marsh", "mangrove"),
    ("temperate_forest", "forest", 12, "grass", "temperate"),
    ("temperate_rainforest", "forest", 12, "grass", "temperate"),
    ("tropical_rainforest", "jungle", 26, "grass", "tropical"),
    ("taiga", "forest", -2, "grass", "conifer"),
    ("taiga", "forest", -7, "tundra", "conifer_snow"),
    ("tundra", "hills", -10, "tundra", "tundra_bush"),
    ("ice_sheet", "ice", -30, "ice", "ice_block"),
    # No temperature, no biome: a map drawn by hand in the app.
    ("", "plain", None, "grass", ""),
    ("", "forest", None, "grass", "temperate"),
    ("", "swamp", None, "marsh", "mangrove"),
    ("", "tundra", None, "tundra", "tundra_bush"),
    ("", "glacier", None, "ice", "ice_block"),
    ("", "desert", None, "sand", ""),
    # Unknown to every rule: the terrain answers, else plain grass.
    ("zorblax", "desert", None, "sand", ""),
    ("zorblax", "zorblax", None, "grass", ""),
    ("price_fields", "", None, "grass", ""),  # not "ice"
])
def test_ground_and_plants(biome, terrain, temperature, ground, plant):
    assert rules.ground_of(biome, terrain, temperature) == ground
    assert rules.plants_of(biome, terrain, ground, temperature)[0] == plant


@pytest.mark.parametrize("name,shore", [
    ("sandy_coast", True), ("rocky_shore", True), ("cliffs", True),
    ("coastal_plain", False), ("coastal_desert", False)])
def test_shore_names(name, shore):
    assert rules.is_shore(name, "coast") is shore


def test_water_freezes_with_the_cold_only():
    assert rules.is_frozen(-8, sea=True) and not rules.is_frozen(-4, sea=True)
    assert rules.is_frozen(-4, sea=False)  # a lake freezes sooner
    assert not rules.is_frozen(None, sea=True)
