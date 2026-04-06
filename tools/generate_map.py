"""
generate_map.py
Generates a world map PNG for daggerworld.

Pixel color → biome:
  W = Water      (30,  80, 200)
  P = Plains     (0,  180,  60)
  F = Forest     (0,  100,  30)
  H = Foothills  (150,200,  50)
  M = Mountain   (150,150, 150)

Run from the daggerworld/ root:
  python tools/generate_map.py [--size 32] [--out path/to/map.png]

The map can be any size — each pixel becomes a 4×4 chunk area (512×512 world units).
"""

import os
import argparse

try:
    from PIL import Image
except ImportError:
    raise SystemExit("Pillow required: pip install Pillow")

LEGEND = {
    'W': (30,   80, 200, 255),  # Water
    'P': (0,   180,  60, 255),  # Plains
    'F': (0,   100,  30, 255),  # Forest
    'H': (150, 200,  50, 255),  # Foothills
    'M': (150, 150, 150, 255),  # Mountain
}

# ---------------------------------------------------------------------------
# Default 32×32 test map — edit freely
# W=Water  P=Plains  F=Forest  H=Foothills  M=Mountain
# ---------------------------------------------------------------------------
DEFAULT_MAP = [
    "WWWWWWWW",
    "WWPPPPWW",
    "WPPPFFPW",
    "WPPFFHPW",
    "WPHHMMPW",
    "WPPPFFPW",
    "WWPPPPWW",
    "WWWWWWWW",
]

def generate(grid, out_path):
    h = len(grid)
    w = len(grid[0])
    assert all(len(r) == w for r in grid), "All rows must be the same length"
    for y, row in enumerate(grid):
        for x, ch in enumerate(row):
            assert ch in LEGEND, f"Unknown char '{ch}' at ({x},{y})"

    img = Image.new("RGBA", (w, h))
    for y, row in enumerate(grid):
        for x, ch in enumerate(row):
            img.putpixel((x, y), LEGEND[ch])

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    img.save(out_path)
    print(f"Saved {w}×{h} map → {os.path.abspath(out_path)}")
    print(f"World size: {w*4*128}×{h*4*128} world units")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default=os.path.join(
        os.path.dirname(__file__), "..", "godot_project", "assets", "maps", "world_map.png"))
    args = parser.parse_args()
    generate(DEFAULT_MAP, args.out)