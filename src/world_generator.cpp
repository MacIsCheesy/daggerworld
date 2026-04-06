#include "world_generator.h"

#include <godot_cpp/classes/shader.hpp>
#include <godot_cpp/classes/shader_material.hpp>
#include <godot_cpp/classes/box_shape3d.hpp>
#include <godot_cpp/classes/collision_shape3d.hpp>
#include <godot_cpp/classes/resource_loader.hpp>
#include <godot_cpp/classes/texture2d.hpp>
#include <godot_cpp/classes/camera3d.hpp>
#include <godot_cpp/classes/viewport.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <cmath>
#include <vector>
#include <algorithm>
#include <cstdint>

namespace godot {

// ============================================================================
// Colors
// ============================================================================
const Color WorldGenerator::LAND_COLOR  = Color(0.28f, 0.65f, 0.22f, 1.0f);
const Color WorldGenerator::WATER_COLOR = Color(0.15f, 0.40f, 0.80f, 1.0f);

static const Color COLOR_WATER     = Color(0.15f, 0.40f, 0.80f, 1.0f);
static const Color COLOR_BEACH     = Color(0.85f, 0.75f, 0.40f, 1.0f);
static const Color COLOR_PLAINS    = Color(0.28f, 0.65f, 0.22f, 1.0f);
static const Color COLOR_FOREST    = Color(0.08f, 0.35f, 0.10f, 1.0f);
static const Color COLOR_FOOTHILLS = Color(0.55f, 0.72f, 0.20f, 1.0f);
static const Color COLOR_MOUNTAIN  = Color(0.50f, 0.53f, 0.58f, 1.0f);

// ============================================================================
// Height ranges
// ============================================================================
static constexpr float H_WATER      =   0.0f;
static constexpr float H_PLAINS_MIN =   1.0f;
static constexpr float H_PLAINS_MAX =  40.0f;
static constexpr float H_FOREST_MIN =   1.0f;
static constexpr float H_FOREST_MAX =  40.0f;
static constexpr float H_FOOT_MIN   =  40.0f;
static constexpr float H_FOOT_MAX   =  80.0f;
static constexpr float H_MTN_MIN    =  80.0f;
static constexpr float H_MTN_MAX    = 150.0f;

// ============================================================================
// Tuning
// ============================================================================
static constexpr float COAST_NOISE_BAND = 24.0f;
static constexpr float BEACH_MAX_BLEND  = 0.30f;
static constexpr float BEACH_MIN_BLEND  = 0.04f;
static constexpr float SKIRT_DEPTH      = 80.0f;

// How many chunks to rebuild per _process call when LOD changes
// Keep low to avoid frame spikes (1-2 per frame is smooth)
static constexpr int MAX_LOD_REBUILDS_PER_FRAME = 2;

// ============================================================================
// fBm parameters
// ============================================================================
struct FbmParams {
    int   octaves;
    float base_freq;
    float lacunarity;
    float persistence;
};

static constexpr FbmParams FBM_PLAINS = { 5, 0.00035f, 2.0f, 0.50f };
static constexpr FbmParams FBM_FOOT   = { 6, 0.00025f, 2.2f, 0.52f };
static constexpr FbmParams FBM_MTN    = { 8, 0.00020f, 2.3f, 0.55f };

// ============================================================================
// Simplex noise
// ============================================================================
namespace Simplex {
static const uint8_t P[256] = {
    151,160,137, 91, 90, 15,131, 13,201, 95, 96, 53,194,233,  7,225,
    140, 36,103, 30, 69,142,  8, 99, 37,240, 21, 10, 23,190,  6,148,
    247,120,234, 75,  0, 26,197, 62, 94,252,219,203,117, 35, 11, 32,
     57,177, 33, 88,237,149, 56, 87,174, 20,125,136,171,168, 68,175,
     74,165, 71,134,139, 48, 27,166, 77,146,158,231, 83,111,229,122,
     60,211,133,230,220,105, 92, 41, 55, 46,245, 40,244,102,143, 54,
     65, 25, 63,161,  1,216, 80, 73,209, 76,132,187,208, 89, 18,169,
    200,196,135,130,116,188,159, 86,164,100,109,198,173,186,  3, 64,
     52,217,226,250,124,123,  5,202, 38,121,118,114,253,219,  9, 83,
    205,198, 24,173,210,213,139,152, 62, 83,  8, 77,188, 65, 63, 98,
    193,237,150,116, 93, 33,157,175,248,246,217,173, 23,232,237,106,
    102,246, 85,131,106,196,153, 69,152, 72,155,119, 63, 77,220,165,
    104,146, 36,  8,212,139,127,249, 59, 38,111,215, 25, 72,  1,133,
     30,229,126,152,138,217,195, 63,116, 74, 81,148,159,210, 34, 22,
    119,  9,218,237,198,127,218, 82,148, 20, 64,220, 85,224,120, 43,
    160,196,143,153,232, 98, 11,140,182, 80,218,228, 83,176, 74,230
};
static inline float grad(int h,float x,float y){
    h&=7; float u=h<4?x:y,v=h<4?y:x;
    return ((h&1)?-u:u)+((h&2)?-v:v);
}
static float noise2(float xin,float yin){
    const float F2=0.5f*(sqrtf(3.0f)-1.0f),G2=(3.0f-sqrtf(3.0f))/6.0f;
    float s=(xin+yin)*F2;
    int i=(int)floorf(xin+s),j=(int)floorf(yin+s);
    float t=(float)(i+j)*G2,x0=xin-((float)i-t),y0=yin-((float)j-t);
    int i1=(x0>y0)?1:0,j1=(x0>y0)?0:1;
    float x1=x0-(float)i1+G2,y1=y0-(float)j1+G2;
    float x2=x0-1.0f+2.0f*G2,y2=y0-1.0f+2.0f*G2;
    int ii=i&255,jj=j&255;
    int gi0=P[(ii   +P[ jj      &255])&255]&7;
    int gi1=P[(ii+i1+P[(jj+j1)  &255])&255]&7;
    int gi2=P[(ii+1 +P[(jj+1)   &255])&255]&7;
    float n0=0,n1=0,n2=0;
    float t0=0.5f-x0*x0-y0*y0; if(t0>0){t0*=t0;n0=t0*t0*grad(gi0,x0,y0);}
    float t1=0.5f-x1*x1-y1*y1; if(t1>0){t1*=t1;n1=t1*t1*grad(gi1,x1,y1);}
    float t2=0.5f-x2*x2-y2*y2; if(t2>0){t2*=t2;n2=t2*t2*grad(gi2,x2,y2);}
    return 70.0f*(n0+n1+n2);
}
static float snoise(float x,float y,int seed){
    float ox=(float)((unsigned)seed*127u)*0.137f;
    float oy=(float)((unsigned)seed*311u)*0.117f;
    return noise2(x+ox,y+oy);
}
} // namespace Simplex

static inline float snoise(float wx,float wz,float freq,int seed){
    return Simplex::snoise(wx*freq,wz*freq,seed);
}
static float fbm(float wx,float wz,const FbmParams &p,int s){
    float val=0,amp=1,freq=p.base_freq,mv=0;
    for(int o=0;o<p.octaves;++o){
        val+=(snoise(wx,wz,freq,s+o*3571)*0.5f+0.5f)*amp;
        mv+=amp; amp*=p.persistence; freq*=p.lacunarity;
    }
    return mv>0?val/mv:0;
}
static float fbm_ridged(float wx,float wz,const FbmParams &p,int s){
    float val=0,amp=1,freq=p.base_freq,mv=0;
    for(int o=0;o<p.octaves;++o){
        val+=(1.0f-fabsf(snoise(wx,wz,freq,s+o*3571)))*amp;
        mv+=amp; amp*=p.persistence; freq*=p.lacunarity;
    }
    return mv>0?val/mv:0;
}
static float hash2(float x,float z){
    unsigned h=(unsigned)((int)(x*8.0f)*374761393+(int)(z*8.0f)*668265263);
    h=(h^(h>>13))*1274126177u; h^=(h>>16);
    return (float)h/4294967296.0f;
}
static float hash2b(float x,float z){
    unsigned h=(unsigned)((int)(x*3.0f)*198491317+(int)(z*3.0f)*438912631);
    h=(h^(h>>15))*2246822519u; h^=(h>>13);
    return (float)h/4294967296.0f;
}
static inline float smoothstep(float t){
    t=std::max(0.0f,std::min(1.0f,t));
    return t*t*(3.0f-2.0f*t);
}

// ============================================================================
// Lifecycle
// ============================================================================
WorldGenerator::WorldGenerator(){map_image_path="res://assets/maps/world_map.png";seed=1337;}
WorldGenerator::~WorldGenerator(){}

void WorldGenerator::_ready(){
    load_map_image();
    build_biome_map();
    setup_material();
    generate_all_chunks(); // generates entire world at LOD_LOW, then upgrades near camera
}

void WorldGenerator::_bind_methods(){
    ClassDB::bind_method(D_METHOD("set_map_image_path","path"),&WorldGenerator::set_map_image_path);
    ClassDB::bind_method(D_METHOD("get_map_image_path"),&WorldGenerator::get_map_image_path);
    ClassDB::bind_method(D_METHOD("set_seed","seed"),&WorldGenerator::set_seed);
    ClassDB::bind_method(D_METHOD("get_seed"),&WorldGenerator::get_seed);
    ADD_PROPERTY(PropertyInfo(Variant::STRING,"map_image_path",PROPERTY_HINT_FILE,"*.png"),
                 "set_map_image_path","get_map_image_path");
    ADD_PROPERTY(PropertyInfo(Variant::INT,"seed"),"set_seed","get_seed");
}
void WorldGenerator::set_map_image_path(const String &p){map_image_path=p;}
String WorldGenerator::get_map_image_path() const{return map_image_path;}
void WorldGenerator::set_seed(int s){seed=s;}
int  WorldGenerator::get_seed() const{return seed;}

// ============================================================================
// Map loading
// ============================================================================
void WorldGenerator::load_map_image(){
    Ref<Texture2D> tex=ResourceLoader::get_singleton()->load(map_image_path);
    if(tex.is_null()){UtilityFunctions::printerr("[WG] Cannot load map: ",map_image_path);return;}
    map_image=tex->get_image();
    if(map_image.is_null()){UtilityFunctions::printerr("[WG] No image data.");return;}
    map_image->convert(Image::FORMAT_RGBA8);
    map_w=map_image->get_width(); map_h=map_image->get_height();
    UtilityFunctions::print("[WG] Map: ",map_w,"x",map_h,
        "  World: ",(float)(map_w*CHUNKS_PER_PIXEL)*CHUNK_SIZE,
        "x",(float)(map_h*CHUNKS_PER_PIXEL)*CHUNK_SIZE," units");
}

BiomeType WorldGenerator::classify_pixel(const Color &c) const{
    if(c.b>c.g&&c.b>c.r&&c.b>0.5f) return BIOME_WATER;
    float cmax=std::max({c.r,c.g,c.b}),cmin=std::min({c.r,c.g,c.b});
    if((cmax-cmin)<0.15f&&c.r>0.35f) return BIOME_MOUNTAIN;
    if(c.g>0.60f&&c.r>0.40f&&c.b<0.25f) return BIOME_FOOTHILLS;
    if(c.g>c.r&&c.g>c.b&&c.g<0.45f) return BIOME_FOREST;
    return BIOME_PLAINS;
}

void WorldGenerator::build_biome_map(){
    if(map_image.is_null()) return;
    biome_map.resize(map_w*map_h);
    for(int pz=0;pz<map_h;++pz) for(int px=0;px<map_w;++px){
        Color raw=map_image->get_pixel(px,pz);
        BiomeSample &s=biome_map[pz*map_w+px];
        s.type=classify_pixel(raw);
        switch(s.type){
            case BIOME_WATER:     s.color=COLOR_WATER;     break;
            case BIOME_PLAINS:    s.color=COLOR_PLAINS;    break;
            case BIOME_FOREST:    s.color=COLOR_FOREST;    break;
            case BIOME_FOOTHILLS: s.color=COLOR_FOOTHILLS; break;
            case BIOME_MOUNTAIN:  s.color=COLOR_MOUNTAIN;  break;
        }
    }
}

void WorldGenerator::setup_material(){
    terrain_material=memnew(ShaderMaterial);
    Ref<Shader> shd=memnew(Shader);
    shd->set_code(R"(
shader_type spatial;
void fragment(){
    ALBEDO    = COLOR.rgb;
    ROUGHNESS = 0.85;
    METALLIC  = 0.0;
}
)");
    terrain_material->set_shader(shd);
}

BiomeSample WorldGenerator::get_biome(int px,int pz) const{
    px=std::max(0,std::min(px,map_w-1));
    pz=std::max(0,std::min(pz,map_h-1));
    return biome_map[pz*map_w+px];
}

float WorldGenerator::biome_weight(float u,float v,BiomeType t) const{
    int x0=(int)floorf(u-0.5f),z0=(int)floorf(v-0.5f);
    int x1=x0+1,z1=z0+1;
    float fx=(u-0.5f)-(float)x0,fz=(v-0.5f)-(float)z0;
    float w00=(1-fx)*(1-fz),w10=fx*(1-fz),w01=(1-fx)*fz,w11=fx*fz;
    return (get_biome(x0,z0).type==t?w00:0)+(get_biome(x1,z0).type==t?w10:0)
          +(get_biome(x0,z1).type==t?w01:0)+(get_biome(x1,z1).type==t?w11:0);
}

// ============================================================================
// Vertex classification
// ============================================================================
TerrainZone WorldGenerator::classify_vertex(float wx,float wz,float &out_sd) const{
    if(biome_map.empty()){out_sd=0;return ZONE_WATER;}
    const float ww=(float)(map_w*CHUNKS_PER_PIXEL)*CHUNK_SIZE;
    const float wh=(float)(map_h*CHUNKS_PER_PIXEL)*CHUNK_SIZE;
    const float pwu=ww/(float)map_w;
    float u=(wx/ww)*(float)map_w, v=(wz/wh)*(float)map_h;

    float w_water=biome_weight(u,v,BIOME_WATER);
    float w_land=1.0f-w_water;
    float coast_band=(COAST_NOISE_BAND/pwu)/(float)map_w;
    float bd=fabsf(w_land-0.5f);

    bool is_land;
    if(bd>coast_band*2.0f){
        is_land=(w_land>=0.5f);
    } else {
        float nt=bd/(coast_band*2.0f);
        float n=hash2(wx,wz);
        float thr=0.5f-(w_land-0.5f)*nt*2.0f;
        is_land=(n>std::max(0.05f,std::min(0.95f,thr)));
    }

    out_sd=(w_land-0.5f)*(float)map_w*pwu;
    if(!is_land) return ZONE_WATER;

    float beach_n=hash2b(wx*0.03f,wz*0.03f);
    float beach_bw=BEACH_MIN_BLEND+beach_n*(BEACH_MAX_BLEND-BEACH_MIN_BLEND);
    if((w_land-0.5f)<beach_bw) return ZONE_BEACH;

    float wm=biome_weight(u,v,BIOME_MOUNTAIN);
    float wf=biome_weight(u,v,BIOME_FOOTHILLS);
    float wo=biome_weight(u,v,BIOME_FOREST);
    float wp=biome_weight(u,v,BIOME_PLAINS);

    if(wm>=wf&&wm>=wo&&wm>=wp) return ZONE_MOUNTAIN;
    if(wf>=wo&&wf>=wp)         return ZONE_FOOTHILLS;
    if(wo>=wp)                 return ZONE_FOREST;
    return ZONE_PLAINS;
}

// ============================================================================
// Height computation
// ============================================================================
float WorldGenerator::compute_height(float wx,float wz,float u,float v) const{
    if(biome_map.empty()) return H_WATER;

    float w_mtn =biome_weight(u,v,BIOME_MOUNTAIN);
    float w_foot=biome_weight(u,v,BIOME_FOOTHILLS);
    float w_for =biome_weight(u,v,BIOME_FOREST);
    float w_pla =biome_weight(u,v,BIOME_PLAINS);
    float w_wat =biome_weight(u,v,BIOME_WATER);

    // Redistribute water weight to land biomes proportionally
    float wls=w_mtn+w_foot+w_for+w_pla;
    if(wls>0.001f){
        float sc=(wls+w_wat)/wls;
        w_mtn*=sc; w_foot*=sc; w_for*=sc; w_pla*=sc;
    }

    // Wide smoothstep on each weight
    auto sw=[](float w,float band)->float{
        float lo=0.5f-band*0.5f,hi=0.5f+band*0.5f;
        float t=std::max(0.0f,std::min(1.0f,(w-lo)/std::max(0.001f,hi-lo)));
        return t*t*(3.0f-2.0f*t);
    };
    float sw_mtn =sw(w_mtn, 0.8f);
    float sw_foot=sw(w_foot,0.6f);
    float sw_for =sw(w_for, 0.5f);
    float sw_pla =sw(w_pla, 0.5f);
    float ss=sw_mtn+sw_foot+sw_for+sw_pla;
    if(ss<0.001f) ss=1.0f;
    sw_mtn/=ss; sw_foot/=ss; sw_for/=ss; sw_pla/=ss;

    // Blended height range — continuous across all biome borders
    float h_min=H_PLAINS_MIN*sw_pla+H_FOREST_MIN*sw_for
               +H_FOOT_MIN  *sw_foot+H_MTN_MIN  *sw_mtn;
    float h_max=H_PLAINS_MAX*sw_pla+H_FOREST_MAX*sw_for
               +H_FOOT_MAX  *sw_foot+H_MTN_MAX  *sw_mtn;

    // Single unified noise evaluation per vertex
    float n_base  =fbm(wx,wz,FBM_PLAINS,seed);
    float n_foot  =fbm(wx,wz,FBM_FOOT,  seed+15731);
    float n_ridge =fbm_ridged(wx,wz,FBM_MTN,seed+24571);

    float noise=n_base*(sw_pla+sw_for)
               +(n_base*0.5f+n_foot*0.5f)*sw_foot
               +(n_base*0.3f+n_ridge*0.7f)*sw_mtn;
    noise=std::max(0.0f,std::min(1.0f,noise));

    float result=h_min+noise*(h_max-h_min);

    // Pull height toward water near coast — purely based on biome weight,
    // so it's identical from any chunk (no seams)
    float coast_t=smoothstep(1.0f-(w_wat/0.5f));
    result=result*coast_t+H_WATER*(1.0f-coast_t);

    return result;
}

// ============================================================================
// Chunk generation — all chunks at startup, LOD_LOW by default
// ============================================================================
void WorldGenerator::generate_all_chunks(){
    if(biome_map.empty()) return;

    total_chunks_x=map_w*CHUNKS_PER_PIXEL;
    total_chunks_z=map_h*CHUNKS_PER_PIXEL;
    int total=total_chunks_x*total_chunks_z;

    chunk_data.resize(total);

    UtilityFunctions::print("[WG] Generating ",total," chunks at LOD_LOW...");

    for(int cz=0;cz<total_chunks_z;++cz){
        for(int cx=0;cx<total_chunks_x;++cx){
            int idx=chunk_index(cx,cz);
            ChunkData &cd=chunk_data[idx];
            cd.cx=cx; cd.cz=cz; cd.lod=LOD_LOW;

            // Visual mesh
            cd.mi=memnew(MeshInstance3D);
            cd.mi->set_mesh(build_chunk_mesh(cx,cz,LOD_VERTS[LOD_LOW]));
            cd.mi->set_surface_override_material(0,terrain_material);
            cd.mi->set_position(Vector3((float)cx*CHUNK_SIZE,0,(float)cz*CHUNK_SIZE));
            add_child(cd.mi);

            // No collision at LOD_LOW — added when upgraded to LOD_HIGH
            cd.body=nullptr;
        }
    }

    UtilityFunctions::print("[WG] World generated. LOD will upgrade near camera.");
}

// ============================================================================
// LOD helper
// ============================================================================
LodLevel WorldGenerator::lod_for_dist(int dist) const{
    if(dist<=LOD_DIST[LOD_HIGH])   return LOD_HIGH;
    if(dist<=LOD_DIST[LOD_MEDIUM]) return LOD_MEDIUM;
    return LOD_LOW;
}

void WorldGenerator::rebuild_chunk_lod(ChunkData &cd, LodLevel new_lod){
    if(cd.lod==new_lod) return;

    int vps=LOD_VERTS[(int)new_lod];
    cd.mi->set_mesh(build_chunk_mesh(cd.cx,cd.cz,vps));

    // Add collision body when upgrading to LOD_HIGH, remove otherwise
    if(new_lod==LOD_HIGH && cd.body==nullptr){
        cd.body=memnew(StaticBody3D);
        Ref<BoxShape3D> box=memnew(BoxShape3D);
        box->set_size(Vector3(CHUNK_SIZE,1.0f,CHUNK_SIZE));
        CollisionShape3D *col=memnew(CollisionShape3D);
        col->set_shape(box);
        col->set_position(Vector3(CHUNK_SIZE*0.5f,-0.5f,CHUNK_SIZE*0.5f));
        cd.body->add_child(col);
        cd.body->set_position(Vector3((float)cd.cx*CHUNK_SIZE,0,(float)cd.cz*CHUNK_SIZE));
        add_child(cd.body);
    } else if(new_lod!=LOD_HIGH && cd.body!=nullptr){
        cd.body->queue_free();
        cd.body=nullptr;
    }

    cd.lod=new_lod;
}

// ============================================================================
// _process — LOD update, rate-limited to avoid frame spikes
// ============================================================================
void WorldGenerator::_process(double /*delta*/){
    if(chunk_data.empty()) return;

    Camera3D *cam=get_viewport()->get_camera_3d();
    if(!cam) return;

    Vector3 cam_pos=cam->get_global_position();
    Vector2i cam_chunk=Vector2i(
        (int)floorf(cam_pos.x/CHUNK_SIZE),
        (int)floorf(cam_pos.z/CHUNK_SIZE));

    if(cam_chunk==last_cam_chunk) return;
    last_cam_chunk=cam_chunk;

    // Find chunks whose LOD needs changing, process a few per frame
    int rebuilt=0;
    for(int cz=0;cz<total_chunks_z&&rebuilt<MAX_LOD_REBUILDS_PER_FRAME;++cz){
        for(int cx=0;cx<total_chunks_x&&rebuilt<MAX_LOD_REBUILDS_PER_FRAME;++cx){
            int dist=std::max(abs(cx-cam_chunk.x),abs(cz-cam_chunk.y));
            LodLevel wanted=lod_for_dist(dist);
            ChunkData &cd=chunk_data[chunk_index(cx,cz)];
            if(cd.lod!=wanted){
                rebuild_chunk_lod(cd,wanted);
                ++rebuilt;
            }
        }
    }
}

// ============================================================================
// Mesh building
// ============================================================================
Ref<ArrayMesh> WorldGenerator::build_chunk_mesh(int cx,int cz,int vps){
    const int   Q   =vps-1;
    const float STP =CHUNK_SIZE/(float)Q;
    const float ox  =(float)cx*CHUNK_SIZE;
    const float oz  =(float)cz*CHUNK_SIZE;
    const float ww  =(float)(map_w*CHUNKS_PER_PIXEL)*CHUNK_SIZE;
    const float wh  =(float)(map_h*CHUNKS_PER_PIXEL)*CHUNK_SIZE;

    const int SV =vps*vps, SI=Q*Q*6;
    const int SKV=4*vps*2, SKI=4*Q*6;

    PackedVector3Array verts; verts.resize(SV+SKV);
    PackedVector3Array norms; norms.resize(SV+SKV);
    PackedColorArray   cols;  cols.resize(SV+SKV);
    PackedInt32Array   idxs;  idxs.resize(SI+SKI);

    // Cache heights for normal computation
    std::vector<float> hgrid(vps*vps);

    for(int vz=0;vz<vps;++vz){
        for(int vx=0;vx<vps;++vx){
            float wx=ox+(float)vx*STP;
            float wz=oz+(float)vz*STP;
            float u=(wx/ww)*(float)map_w;
            float v=(wz/wh)*(float)map_h;

            float sd=0.0f;
            TerrainZone zone=classify_vertex(wx,wz,sd);
            float y=compute_height(wx,wz,u,v);
            hgrid[vz*vps+vx]=y;

            int i=vz*vps+vx;
            verts[i]=Vector3((float)vx*STP,y,(float)vz*STP);
            norms[i]=Vector3(0,1,0);

            switch(zone){
                case ZONE_WATER:     cols[i]=COLOR_WATER;     break;
                case ZONE_BEACH:     cols[i]=COLOR_BEACH;     break;
                case ZONE_PLAINS:    cols[i]=COLOR_PLAINS;    break;
                case ZONE_FOREST:    cols[i]=COLOR_FOREST;    break;
                case ZONE_FOOTHILLS: cols[i]=COLOR_FOOTHILLS; break;
                case ZONE_MOUNTAIN:  cols[i]=COLOR_MOUNTAIN;  break;
            }
        }
    }

    // Normals from cached height grid
    for(int vz=0;vz<vps;++vz){
        for(int vx=0;vx<vps;++vx){
            int i=vz*vps+vx;
            int vxl=std::max(vx-1,0),vxr=std::min(vx+1,vps-1);
            int vzu=std::max(vz-1,0),vzd=std::min(vz+1,vps-1);
            float hl=hgrid[vz *vps+vxl],hr=hgrid[vz *vps+vxr];
            float hu=hgrid[vzu*vps+vx ],hd=hgrid[vzd*vps+vx ];
            norms[i]=Vector3(hl-hr,2.0f*STP,hu-hd).normalized();
        }
    }

    // Surface indices
    int ii=0;
    for(int qz=0;qz<Q;++qz){
        for(int qx=0;qx<Q;++qx){
            int tl=qz*vps+qx,tr=tl+1,bl=tl+vps,br=bl+1;
            idxs[ii++]=tl;idxs[ii++]=tr;idxs[ii++]=bl;
            idxs[ii++]=tr;idxs[ii++]=br;idxs[ii++]=bl;
        }
    }

    // Skirt
    int sv=SV,si=SI;
    auto emit=[&](const int surf[],int count){
        int top=sv,bot=sv+count;
        for(int k=0;k<count;++k){
            int s=surf[k];
            verts[top+k]=verts[s]; norms[top+k]=Vector3(0,-1,0); cols[top+k]=cols[s];
            verts[bot+k]=Vector3(verts[s].x,verts[s].y-SKIRT_DEPTH,verts[s].z);
            norms[bot+k]=Vector3(0,-1,0); cols[bot+k]=cols[s];
        }
        for(int k=0;k<count-1;++k){
            int t0=top+k,t1=top+k+1,b0=bot+k,b1=bot+k+1;
            idxs[si++]=t0;idxs[si++]=b0;idxs[si++]=t1;
            idxs[si++]=t1;idxs[si++]=b0;idxs[si++]=b1;
        }
        sv+=count*2;
    };

    std::vector<int> e0(vps),e1(vps),e2(vps),e3(vps);
    for(int k=0;k<vps;++k){
        e0[k]=k; e1[k]=Q*vps+k; e2[k]=k*vps; e3[k]=k*vps+Q;
    }
    emit(e0.data(),vps); emit(e1.data(),vps);
    emit(e2.data(),vps); emit(e3.data(),vps);

    Array arrays; arrays.resize(Mesh::ARRAY_MAX);
    arrays[Mesh::ARRAY_VERTEX]=verts;
    arrays[Mesh::ARRAY_NORMAL]=norms;
    arrays[Mesh::ARRAY_COLOR] =cols;
    arrays[Mesh::ARRAY_INDEX] =idxs;

    Ref<ArrayMesh> mesh=memnew(ArrayMesh);
    mesh->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES,arrays);
    return mesh;
}

} // namespace godot