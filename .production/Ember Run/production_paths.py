"""Locate authoring inputs and generated game assets in a Dora-Demo checkout."""
from pathlib import Path

PRODUCTION_DIR = Path(__file__).resolve().parent
GAME_DIR = PRODUCTION_DIR.parents[1] / "Ember Run"
ART_DIR = GAME_DIR / "Art"
MATERIALS_DIR = PRODUCTION_DIR / "Materials"
