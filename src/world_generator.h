#pragma once

#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/mesh_instance3d.hpp>
#include <godot_cpp/classes/static_body3d.hpp>
#include <godot_cpp/classes/array_mesh.hpp>
#include <godot_cpp/classes/shader_material.hpp>
#include <godot_cpp/classes/thread.hpp>
#include <godot_cpp/classes/mutex.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <godot_cpp/variant/vector2i.hpp>
#include <godot_cpp/variant/callable.hpp>

#include <vector>
#include <queue>
#include <atomic>

namespace godot {

enum BiomeType : uint8_t {
    BIOME_WATER     = 0,
    BIOME_PLAINS    = 1,
    BIOME_FOREST    = 2,
    BIOME_FOOTHILLS = 3,
    BIOME_MOUNTAIN  = 4,
};

struct BiomeSample {
    BiomeType type  = BIOME_WATER;
    Color     color = Color(0,0,0,1);
};

enum TerrainZone : uint8_t {
    ZONE_WATER, ZONE_BEACH, ZONE_PLAINS,
    ZONE_FOREST, ZONE_FOOTHILLS, ZONE_MOUNTAIN,
};

// Single fixed quality — 129x129 vertices per chunk, no LOD
static constexpr int MESH_VPS = 129;

struct MeshWorkItem {
    int cx = 0;
    int cz = 0;
};

struct MeshResult {
    int                cx = 0;
    int                cz = 0;
    Ref<ArrayMesh>     mesh;
    PackedVector3Array collision_faces;
};

struct ChunkData {
    MeshInstance3D    *mi           = nullptr;
    StaticBody3D      *body         = nullptr;
    bool               built        = false;
    int                cx           = 0;
    int                cz           = 0;
};

class WorldGenerator : public Node3D {
    GDCLASS(WorldGenerator, Node3D)

public:
    static constexpr float CHUNK_SIZE       = 128.0f;
    static constexpr int   CHUNKS_PER_PIXEL = 1;

    static const Color LAND_COLOR;
    static const Color WATER_COLOR;

private:
    String map_image_path;
    int    seed = 1337;

    Ref<Image>               map_image;
    std::vector<BiomeSample> biome_map;
    int map_w = 0, map_h = 0;

    std::vector<ChunkData> chunk_data;
    int total_chunks_x = 0;
    int total_chunks_z = 0;

    Ref<ShaderMaterial> terrain_material;

    Ref<Thread> worker_thread;
    Ref<Mutex>  work_mutex;
    Ref<Mutex>  result_mutex;

    std::queue<MeshWorkItem> work_queue;
    std::queue<MeshResult>   result_queue;
    std::atomic<bool>        thread_running { false };

    void _thread_func();
    void _apply_results();

    void load_map_image();
    void build_biome_map();
    void setup_material();
    void generate_all_chunks();

    BiomeType   classify_pixel(const Color &c) const;
    BiomeSample get_biome(int px, int pz) const;
    float       biome_weight(float u, float v, BiomeType t) const;

    TerrainZone classify_vertex(float wx, float wz, float &out_shore_dist) const;
    float       compute_height(float wx, float wz, float u, float v) const;

    Ref<ArrayMesh> build_chunk_mesh(int cx, int cz);
    void           apply_chunk(ChunkData &cd, Ref<ArrayMesh> mesh,
                               const PackedVector3Array &faces);

    int chunk_index(int cx, int cz) const { return cz * total_chunks_x + cx; }

protected:
    static void _bind_methods();

public:
    WorldGenerator();
    ~WorldGenerator() override;
    void _ready()    override;
    void _process(double delta) override;
    void _exit_tree() override;

    float get_height_at(float wx, float wz) const;
    void  set_camera_position(float x, float y, float z, float fx, float fy, float fz);
    int   get_chunks_pending() const;
    int   get_chunks_total()   const;

    void   set_map_image_path(const String &p);
    String get_map_image_path() const;
    void   set_seed(int s);
    int    get_seed() const;
};

} // namespace godot