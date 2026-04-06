# Daggerworld — GDExtension Terrain System

A Daggerfall-inspired procedural world generator for **Godot 4.x**.  
A 32×32 PNG map image drives a fully deterministic, blended terrain:
- 🟩 **Green pixels** → flat land
- 🟦 **Blue pixels** → water (passable flat plane)
- Bilinear vertex-color blending at biome borders — no hard edges

---

## World dimensions

| Setting | Value |
|---|---|
| Map image | 32 × 32 px |
| Chunks per pixel (per axis) | 2 (= 4 chunks / pixel) |
| Chunk size | 64 × 64 world units |
| Vertices per chunk (per axis) | 65 (= 64 quads) |
| **Total world size** | **4 096 × 4 096 units** |
| Total chunks | 4 096 |

---

## Directory layout

```
daggerworld/
├── src/
│   ├── register_types.h / .cpp   ← GDExtension init
│   ├── world_generator.h         ← class declaration
│   └── world_generator.cpp       ← all terrain logic
├── tools/
│   └── generate_map.py           ← paint a test 32x32 PNG
├── godot_project/
│   ├── assets/maps/world_map.png ← your map image (generate or draw)
│   ├── addons/daggerworld/
│   │   ├── daggerworld.gdextension
│   │   └── bin/                  ← compiled .dll / .so goes here
│   └── world.gd                  ← example scene script
└── SConstruct                    ← build file
```

---

## Prerequisites

| Tool | Notes |
|---|---|
| Godot 4.2+ | Any recent 4.x stable |
| godot-cpp | Clone alongside this repo (see below) |
| SCons | `pip install scons` |
| C++17 compiler | MSVC 2019+, GCC 10+, or Clang 12+ |
| Python + Pillow | Only for `generate_map.py` |

---

## Build steps

### 1. Clone godot-cpp

```bash
# From the directory that CONTAINS daggerworld/
git clone -b 4.x https://github.com/godotengine/godot-cpp.git
```

Your folder structure should look like:
```
parent/
├── daggerworld/
└── godot-cpp/
```

### 2. Generate the test map

```bash
cd daggerworld
pip install Pillow
python tools/generate_map.py
```

### 3. Compile the extension

```bash
# debug (default)
scons

# release
scons target=template_release

# Windows cross-compile from Linux
scons platform=windows
```

The compiled library lands in:
```
godot_project/addons/daggerworld/bin/
```

### 4. Open in Godot

1. Open `godot_project/` as a Godot 4 project.
2. Godot will automatically detect `addons/daggerworld/daggerworld.gdextension`.
3. Create a new scene with a `Node3D` root.
4. Attach `world.gd` to it, or manually add a `WorldGenerator` node.
5. Set the `map_image_path` property in the Inspector (default: `res://assets/maps/world_map.png`).
6. Press **Play** — the world generates on `_ready()`.

---

## How it works

### Biome classification (`build_biome_map`)
Each pixel is read from the PNG. If **blue > green && blue > red**, it's water; otherwise land.

### Bilinear blending (`sample_biome_color_world`)
For every vertex, its world position is converted to a floating-point UV in pixel-space. The four surrounding map pixels are sampled and their biome colors are bilinearly interpolated — producing smooth gradient transitions at biome borders with zero extra cost.

### Chunk mesh (`build_chunk_mesh`)
Each chunk is a `65×65` vertex grid (64×64 quads) at `Y=0`.  
Normals all point up (`0,1,0`). Indices are wound counter-clockwise.  
A `BoxShape3D` slab provides flat collision for all biomes.

---

## Customising the map

Open `tools/generate_map.py` and edit `MAP_GRID`:
- `L` = land pixel
- `W` = water pixel

Or paint your own 32×32 PNG in any image editor — pure green pixels become land, pure blue pixels become water.

---

## Extending the system

| Feature | Where to add |
|---|---|
| Height variation (mountains, valleys) | `build_chunk_mesh` — vary `Y` per vertex using noise, keyed to biome |
| New biomes (forest, desert…) | `classify_pixel` + new `BiomeType` entries + colors |
| Chunk streaming / LOD | `generate_all_chunks` — only spawn chunks near the camera |
| Shader-based water animation | Replace `StandardMaterial3D` with a `ShaderMaterial` on water chunks |
| Save/load world state | Serialise `biome_map[]` to a `PackedByteArray` resource |
