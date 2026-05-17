extends Node3D

@export var foliage_seed : int = 2674

# ---------------------------------------------------------------------------
# Foliage per 128x128 chunk
# ---------------------------------------------------------------------------
const DENSITY := {
	"plains":    50,
	"forest":    90,
	"foothills": 60,
}

const SCALE_MIN := 0.9
const SCALE_MAX := 3

# 6 chunks * 128 = 768 units
const VISIBILITY_RANGE  : float = 768.0
const VISIBILITY_MARGIN : float = 96.0

# ---------------------------------------------------------------------------
# Asset paths
# ---------------------------------------------------------------------------
const BASE            : String = "res://addons/foliage/Fbx/"
const FOLIAGE_TEXTURE : String = "res://addons/foliage/Fbx/T_Bush_temp_climate.png"

const FOLIAGE_MESHES := [
	BASE + "Bush_temp_climate_001.fbx",  # 0
	BASE + "Bush_temp_climate_002.fbx",  # 1
	BASE + "Bush_temp_climate_003.fbx",  # 2
	BASE + "Bush_temp_climate_004.fbx",  # 3
	BASE + "Bush_temp_climate_005.fbx",  # 4
	BASE + "Bush_temp_climate_006.fbx",  # 5
	BASE + "Bush_temp_climate_007.fbx",  # 6
	BASE + "Bush_temp_climate_008.fbx",  # 7
	BASE + "Bush_temp_climate_009.fbx",  # 8
	BASE + "Bush_temp_climate_010.fbx",  # 9
	BASE + "Bush_temp_climate_011.fbx",  # 10
	BASE + "Bush_temp_climate_012.fbx",  # 11
	BASE + "Bush_temp_climate_013.fbx",  # 12
]

# All 13 bushes used in every biome
const BIOME_POOL := {
	"plains":    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
	"forest":    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
	"foothills": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
}

var _foliage_material : StandardMaterial3D = null

var _wg        : Node3D = null
var _meshes    : Array[Mesh] = []
var _map_image : Image = null
var _map_w     : int = 0
var _map_h     : int = 0
var _world_w   : float = 0.0
var _world_h   : float = 0.0

var _chunk_nodes    : Array = []
var _total_chunks_x : int   = 0
var _total_chunks_z : int   = 0

const CHUNK_RANGE : int = 2  # hide foliage beyond this many chunks

# ---------------------------------------------------------------------------
func _ready() -> void:
	pass

func _process(_delta: float) -> void:
	if _chunk_nodes.is_empty() or not _wg:
		return
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var cam_pos : Vector3 = cam.global_position
	var cam_cx  : int     = int(cam_pos.x / 128.0)
	var cam_cz  : int     = int(cam_pos.z / 128.0)

	for cz in _total_chunks_z:
		for cx in _total_chunks_x:
			var node : Node3D = _chunk_nodes[cz * _total_chunks_x + cx]
			if node == null:
				continue
			var dist : int = maxi(abs(cx - cam_cx), abs(cz - cam_cz))
			node.visible = dist <= CHUNK_RANGE

func set_wg(wg: Node3D) -> void:
	print("[FoliageSpawner] Initialising...")
	_wg = wg

	var tex := load(_wg.map_image_path) as Texture2D
	if not tex:
		push_error("[FoliageSpawner] Cannot load map: " + _wg.map_image_path)
		return
	_map_image = tex.get_image()
	_map_image.convert(Image.FORMAT_RGBA8)
	_map_w = _map_image.get_width()
	_map_h = _map_image.get_height()
	_world_w = float(_map_w) * 128.0
	_world_h = float(_map_h) * 128.0
	print("[FoliageSpawner] Map %dx%d, world %.0fx%.0f" % [_map_w, _map_h, _world_w, _world_h])

	_load_meshes()
	_place_all_foliage()

# ---------------------------------------------------------------------------
func _classify_color(col: Color) -> String:
	if col.b > col.g and col.b > col.r and col.b > 0.5:
		return ""
	var cmax := maxf(maxf(col.r, col.g), col.b)
	var cmin := minf(minf(col.r, col.g), col.b)
	if (cmax - cmin) < 0.15 and col.r > 0.35:
		return ""
	if col.g > 0.60 and col.r > 0.40 and col.b < 0.25:
		return "foothills"
	if col.g > col.r and col.g > col.b and col.g < 0.45:
		return "forest"
	return "plains"

func _sample_pixel(px: int, pz: int) -> Color:
	px = clampi(px, 0, _map_w - 1)
	pz = clampi(pz, 0, _map_h - 1)
	return _map_image.get_pixel(px, pz)

func _sample_biome_at(wx: float, wz: float) -> String:
	if not _map_image:
		return ""
	var u := (wx / _world_w) * float(_map_w)
	var v := (wz / _world_h) * float(_map_h)
	var px := int(clamp(u, 0, _map_w - 1))
	var pz := int(clamp(v, 0, _map_h - 1))
	return _classify_color(_map_image.get_pixel(px, pz))

# ---------------------------------------------------------------------------
func _load_meshes() -> void:
	var tex := load(FOLIAGE_TEXTURE) as Texture2D
	if tex:
		_foliage_material = StandardMaterial3D.new()
		_foliage_material.albedo_texture = tex
		_foliage_material.transparency   = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	else:
		push_warning("[FoliageSpawner] Could not load texture: " + FOLIAGE_TEXTURE)

	_meshes.resize(FOLIAGE_MESHES.size())
	for i in FOLIAGE_MESHES.size():
		var packed : PackedScene = load(FOLIAGE_MESHES[i])
		if not packed:
			push_warning("[FoliageSpawner] Could not load: " + FOLIAGE_MESHES[i])
			_meshes[i] = null
			continue
		var inst : Node = packed.instantiate()
		var mi : MeshInstance3D = _find_mesh_instance(inst)
		if mi and mi.mesh:
			_meshes[i] = mi.mesh
			if _foliage_material:
				for s in mi.mesh.get_surface_count():
					mi.mesh.surface_set_material(s, _foliage_material)
		else:
			push_warning("[FoliageSpawner] No MeshInstance3D in: " + FOLIAGE_MESHES[i])
			_meshes[i] = null
		inst.queue_free()
	print("[FoliageSpawner] Loaded %d meshes" % _meshes.size())

func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var result := _find_mesh_instance(child)
		if result:
			return result
	return null

# ---------------------------------------------------------------------------
func _place_all_foliage() -> void:
	if not _map_image:
		push_error("[FoliageSpawner] No map image.")
		return

	var chunk_size : float = 128.0
	var total_chunks_x : int = _map_w
	var total_chunks_z : int = _map_h
	_total_chunks_x = total_chunks_x
	_total_chunks_z = total_chunks_z
	_chunk_nodes.resize(total_chunks_x * total_chunks_z)
	print("[FoliageSpawner] Placing foliage across %dx%d chunks..." % [total_chunks_x, total_chunks_z])

	var rng := RandomNumberGenerator.new()
	var total := 0

	for cz in total_chunks_z:
		for cx in total_chunks_x:
			total += _place_chunk_foliage(cx, cz, chunk_size, rng)

	print("[FoliageSpawner] Done. %d foliage instances placed." % total)

# ---------------------------------------------------------------------------
func _place_chunk_foliage(cx: int, cz: int, chunk_size: float,
						   rng: RandomNumberGenerator) -> int:
	var ox : float = cx * chunk_size
	var oz : float = cz * chunk_size
	var ccx : float = ox + chunk_size * 0.5
	var ccz : float = oz + chunk_size * 0.5

	# Skip coastal/low chunks
	var center_h : float = _wg.get_height_at(ccx, ccz)
	if center_h < 3.0:
		return 0

	# Bilinear blend for smooth density transitions
	var u := (ccx / _world_w) * float(_map_w)
	var v := (ccz / _world_h) * float(_map_h)
	var x0 := int(floor(u - 0.5))
	var z0 := int(floor(v - 0.5))
	var fx := (u - 0.5) - float(x0)
	var fz := (v - 0.5) - float(z0)
	var w00 := (1.0 - fx) * (1.0 - fz)
	var w10 := fx * (1.0 - fz)
	var w01 := (1.0 - fx) * fz
	var w11 := fx * fz

	var corners := [
		[_classify_color(_sample_pixel(x0,     z0    )), w00],
		[_classify_color(_sample_pixel(x0 + 1, z0    )), w10],
		[_classify_color(_sample_pixel(x0,     z0 + 1)), w01],
		[_classify_color(_sample_pixel(x0 + 1, z0 + 1)), w11],
	]

	var blended_density : float = 0.0
	var total_land_w : float = 0.0
	var dominant_biome : String = ""
	var dominant_w : float = 0.0

	for corner in corners:
		var b : String = corner[0]
		var w : float = corner[1]
		if b == "":
			continue
		blended_density += float(DENSITY.get(b, 0)) * w
		total_land_w += w
		if w > dominant_w:
			dominant_w = w
			dominant_biome = b

	if total_land_w < 0.05 or dominant_biome == "":
		return 0

	blended_density /= total_land_w
	var density : int = int(round(blended_density))
	if density == 0:
		return 0

	var pool : Array = BIOME_POOL.get(dominant_biome, [])
	if pool.is_empty():
		return 0

	# Use a different seed from the tree spawner so foliage doesn't overlap
	var chunk_seed : int = foliage_seed ^ (cx * 48271) ^ (cz * 69621)
	rng.seed = chunk_seed

	var transforms : Dictionary = {}

	for _i in density:
		var lx : float = rng.randf() * chunk_size
		var lz : float = rng.randf() * chunk_size
		var wx : float = ox + lx
		var wz : float = oz + lz

		if _sample_biome_at(wx, wz) == "":
			continue

		var height : float = _wg.get_height_at(wx, wz)
		if height < 3.0:
			continue

		var idx : int = pool[rng.randi() % pool.size()]
		var sc  : float = rng.randf_range(SCALE_MIN, SCALE_MAX)
		var rot : float = rng.randf() * TAU

		var t := Transform3D()
		t = t.rotated(Vector3.UP, rot)
		t = t.scaled(Vector3(sc, sc, sc))
		t.origin = Vector3(lx, height, lz)
		
		if not transforms.has(idx):
			transforms[idx] = []
		transforms[idx].append(t)

	if transforms.is_empty():
		return 0

	var chunk_node := Node3D.new()
	chunk_node.position = Vector3(ox, 0.0, oz)
	add_child(chunk_node)
	_chunk_nodes[cz * _total_chunks_x + cx] = chunk_node

	var count : int = 0
	for idx in transforms:
		var arr : Array = transforms[idx]
		if arr.is_empty() or _meshes[idx] == null:
			continue
		count += arr.size()
		_build_multimesh(chunk_node, idx, arr)

	return count

# ---------------------------------------------------------------------------
func _build_multimesh(parent: Node3D, idx: int, instance_transforms: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = instance_transforms.size()
	mm.mesh = _meshes[idx]
	for i in instance_transforms.size():
		mm.set_instance_transform(i, instance_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # small plants, no shadows
	mmi.visibility_range_end = VISIBILITY_RANGE
	mmi.visibility_range_end_margin = VISIBILITY_MARGIN
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(mmi)
