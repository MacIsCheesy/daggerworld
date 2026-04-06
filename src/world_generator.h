#pragma once

#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/mesh_instance3d.hpp>
#include <godot_cpp/classes/static_body3d.hpp>
#include <godot_cpp/classes/array_mesh.hpp>
#include <godot_cpp/classes/shader_material.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <godot_cpp/variant/vector2i.hpp>

#include <vector>

namespace godot {

// ---------------------------------------------------------------------------
// Biome types
// ---------------------------------------------------------------------------
enum BiomeType : uint8_t {
    BIOME_WATER      = 0,
    BIOME_PLAINS     = 1,
    BIOME_FOREST     = 2,
    BIOME_FOOTHILLS  = 3,
    BIOME_MOUNTAIN   = 4,
};

struct BiomeSample {
    BiomeType type  = BIOME_WATER;
    Color     color = Color(0,0,0,1);
};

enum TerrainZone : uint8_t {
    ZONE_WATER, ZONE_BEACH, ZONE_PLAINS,
    ZONE_FOREST, ZONE_FOOTHILLS, ZONE_MOUNTAIN,
};

// ---------------------------------------------------------------------------
// LOD levels
// ---------------------------------------------------------------------------
enum LodLevel : uint8_t {
    LOD_HIGH   = 0,  // 129×129 — 0 to 5 chunks from camera
    LOD_MEDIUM = 1,  // 65×65  — 6 to 10 chunks from camera
    LOD_LOW    = 2,  // 33×33  — 11+ chunks from camera
};

static constexpr int LOD_VERTS[3]  = { 129, 65, 33 };
// Chebyshev distance thresholds (inclusive)
static constexpr int LOD_DIST[3]   = { 5, 10, 999999 };

// ---------------------------------------------------------------------------
// Per-chunk data
// ---------------------------------------------------------------------------
struct ChunkData {
    MeshInstance3D *mi  = nullptr;  // visual mesh
    StaticBody3D   *body= nullptr;  // collision (LOD 0 only)
    LodLevel        lod = LOD_LOW;
    int             cx  = 0;
    int             cz  = 0;
};

// ---------------------------------------------------------------------------
// WorldGenerator
// ---------------------------------------------------------------------------
class WorldGenerator : public Node3D {
    GDCLASS(WorldGenerator, Node3D)

public:
    static constexpr float CHUNK_SIZE       = 128.0f;
    static constexpr int   CHUNKS_PER_PIXEL = 4;

    static const Color LAND_COLOR;
    static const Color WATER_COLOR;

private:
    String map_image_path;
    int    seed = 1337;

    Ref<Image>               map_image;
    std::vector<BiomeSample> biome_map;
    int map_w = 0, map_h = 0;

    // Flat array of all chunks — index = cz * total_chunks_x + cx
    std::vector<ChunkData> chunk_data;
    int total_chunks_x = 0;
    int total_chunks_z = 0;

    // Tracks last camera chunk to avoid redundant LOD updates
    Vector2i last_cam_chunk = Vector2i(-999999, -999999);

    // Shared material
    Ref<ShaderMaterial> terrain_material;

    // ── Internal ──────────────────────────────────────────────────────────
    void load_map_image();
    void build_biome_map();
    void setup_material();
    void generate_all_chunks();

    BiomeType   classify_pixel(const Color &c) const;
    BiomeSample get_biome(int px, int pz) const;
    float       biome_weight(float u, float v, BiomeType t) const;

    TerrainZone classify_vertex(float wx, float wz, float &out_shore_dist) const;
    float       compute_height(float wx, float wz, float u, float v) const;

    LodLevel       lod_for_dist(int chebyshev_dist) const;
    Ref<ArrayMesh> build_chunk_mesh(int cx, int cz, int vps);
    void           rebuild_chunk_lod(ChunkData &cd, LodLevel new_lod);

    int chunk_index(int cx, int cz) const { return cz * total_chunks_x + cx; }

protected:
    static void _bind_methods();

public:
    WorldGenerator();
    ~WorldGenerator() override;
    void _ready()   override;
    void _process(double delta) override;

    void   set_map_image_path(const String &p);
    String get_map_image_path() const;
    void   set_seed(int s);
    int    get_seed() const;
};

} // namespace godot