extends Node3D

@export var rock_seed : int = 9182

const DENSITY := {
	"plains":    5,
	"forest":    5,
	"foothills": 20,
	"mountain":  40,
}

const SCALE_MIN : float = 0.7
const SCALE_MAX : float = 1.4

const CHUNK_RANGE : int = 6  # slightly more than foliage, rocks are bigger

const BASE : String = "res://addons/Rocks/Fbx/"
const ROCK_TEXTURE : String = "res://addons/Rocks/Fbx/T_Stone.png"

const ROCK_MESHES := [
	BASE + "Stone_big_001.fbx",  # 0
	BASE + "Stone_big_002.fbx",  # 1
	BASE + "Stone_big_003.fbx",  # 2
	BASE + "Stone_big_004.fbx",  # 3
	BASE + "Stone_big_005.fbx",  # 4
	BASE + "Stone_big_006.fbx",  # 5
	BASE + "Stone_big_007.fbx",  # 6
	BASE + "Stone_big_008.fbx",  # 7
	BASE + "Stone_big_009.fbx",  # 8
	BASE + "Stone_big_010.fbx",  # 9
	BASE + "Stone_lit_001.fbx",  # 10
	BASE + "Stone_lit_002.fbx",  # 11
	BASE + "Stone_lit_003.fbx",  # 12
	BASE + "Stone_lit_004.fbx",  # 13
	BASE + "Stone_lit_005.fbx",  # 14
	BASE + "Stone_lit_006.fbx",  # 15
	BASE + "Stone_lit_007.fbx",  # 16
	BASE + "Stone_lit_008.fbx",  # 17
	BASE + "Stone_lit_009.fbx",  # 18
	BASE + "Stone_lit_010.fbx",  # 19
	BASE + "Stone_lit_011.fbx",  # 20
	BASE + "Stone_lit_012.fbx",  # 21
	BASE + "Stone_lit_013.fbx",  # 22
	BASE + "Stone_lit_014.fbx",  # 23
	BASE + "Stone_lit_015.fbx",  # 24
	BASE + "Stone_lit_016.fbx",  # 25
	BASE + "Stone_lit_017.fbx",  # 26
	BASE + "Stone_lit_018.fbx",  # 27
	BASE + "Stone_lit_019.fbx",  # 28
	BASE + "Stone_lit_020.fbx",  # 29
	BASE + "Stone_mid_001.fbx",  # 30
	BASE + "Stone_mid_002.fbx",  # 31
	BASE + "Stone_mid_003.fbx",  # 32
	BASE + "Stone_mid_004.fbx",  # 33
	BASE + "Stone_mid_005.fbx",  # 34
	BASE + "Stone_mid_006.fbx",  # 35
	BASE + "Stone_mid_007.fbx",  # 36
	BASE + "Stone_mid_008.fbx",  # 37
	BASE + "Stone_mid_009.fbx",  # 38
	BASE + "Stone_mid_010.fbx",  # 39
]

const BIOME_POOL := {
	"plains":    [10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39],
	"forest":    [10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39],
	"foothills": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39],
	"mountain":  [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19],
}

var _wg        : Node3D      = null
var _meshes    : Array[Mesh] = []
var _map_image : Image       = null
var _map_w     : int         = 0
var _map_h     : int         = 0
var _world_w   : float       = 0.0
var _world_h   : float       = 0.0

var _chunk_nodes    : Array = []
var _total_chunks_x : int   = 0
var _total_chunks_z : int   = 0

var _rock_material : StandardMaterial3D = null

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
	print("[RockSpawner] Initialising...")
	_wg = wg

	var tex := load(_wg.map_image_path) as Texture2D
	if not tex:
		push_error("[RockSpawner] Cannot load map: " + _wg.map_image_path)
		return
	_map_image = tex.get_image()
	_map_image.convert(Image.FORMAT_RGBA8)
	_map_w   = _map_image.get_width()
	_map_h   = _map_image.get_height()
	_world_w = float(_map_w) * 128.0
	_world_h = float(_map_h) * 128.0

	_load_meshes()
	_place_all_rocks()

# ---------------------------------------------------------------------------
func _classify_color(col: Color) -> String:
	if col.b > col.g and col.b > col.r and col.b > 0.5:
		return "water"
	var cmax := maxf(maxf(col.r, col.g), col.b)
	var cmin := minf(minf(col.r, col.g), col.b)
	if (cmax - cmin) < 0.15 and col.r > 0.35:
		return "mountain"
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
	var u  := (wx / _world_w) * float(_map_w)
	var v  := (wz / _world_h) * float(_map_h)
	var px := int(clamp(u, 0, _map_w - 1))
	var pz := int(clamp(v, 0, _map_h - 1))
	return _classify_color(_map_image.get_pixel(px, pz))

# ---------------------------------------------------------------------------
func _load_meshes() -> void:
	var tex := load(ROCK_TEXTURE) as Texture2D
	if tex:
		_rock_material = StandardMaterial3D.new()
		_rock_material.albedo_texture = tex
	else:
		push_warning("[RockSpawner] Could not load texture: " + ROCK_TEXTURE)

	_meshes.resize(ROCK_MESHES.size())
	for i in ROCK_MESHES.size():
		var packed := load(ROCK_MESHES[i]) as PackedScene
		if not packed:
			push_warning("[RockSpawner] Could not load: " + ROCK_MESHES[i])
			_meshes[i] = null
			continue
		var inst := packed.instantiate()
		var mi   := _find_mesh_instance(inst)
		if mi and mi.mesh:
			_meshes[i] = mi.mesh
			if _rock_material:
				for s in mi.mesh.get_surface_count():
					mi.mesh.surface_set_material(s, _rock_material)
		else:
			push_warning("[RockSpawner] No MeshInstance3D in: " + ROCK_MESHES[i])
			_meshes[i] = null
		inst.queue_free()
	print("[RockSpawner] Loaded %d meshes." % _meshes.size())

func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var r := _find_mesh_instance(child)
		if r:
			return r
	return null

# ---------------------------------------------------------------------------
func _place_all_rocks() -> void:
	if not _map_image:
		push_error("[RockSpawner] No map image.")
		return

	var total_chunks_x : int = _map_w
	var total_chunks_z : int = _map_h 
	_total_chunks_x = total_chunks_x
	_total_chunks_z = total_chunks_z
	_chunk_nodes.resize(total_chunks_x * total_chunks_z)
	print("[RockSpawner] Placing rocks across %dx%d chunks..." % [total_chunks_x, total_chunks_z])

	var rng   := RandomNumberGenerator.new()
	var total : int = 0
	for cz in total_chunks_z:
		for cx in total_chunks_x:
			total += _place_chunk(cx, cz, rng)
	print("[RockSpawner] Done. %d rocks placed." % total)

func _place_chunk(cx: int, cz: int, rng: RandomNumberGenerator) -> int:
	var ox  : float = cx * 128.0
	var oz  : float = cz * 128.0
	var ccx : float = ox + 64.0
	var ccz : float = oz + 64.0

	# Determine biome at chunk center
	var biome : String = _sample_biome_at(ccx, ccz)
	if biome == "water":
		return 0

	var density : int = DENSITY.get(biome, 0)
	if density == 0:
		return 0

	var pool : Array = BIOME_POOL.get(biome, [])
	if pool.is_empty():
		return 0

	rng.seed = rock_seed ^ (cx * 22695477) ^ (cz * 1013904223)

	var transforms : Dictionary = {}
	for _i in density:
		var lx     : float = rng.randf() * 128.0
		var lz     : float = rng.randf() * 128.0
		var wx     : float = ox + lx
		var wz     : float = oz + lz
		var height : float = _wg.get_height_at(wx, wz)
		if height < 3.0:
			continue

		var idx : int   = pool[rng.randi() % pool.size()]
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

	var placed : int = 0
	for idx in transforms:
		var arr : Array = transforms[idx]
		if arr.is_empty() or _meshes[idx] == null:
			continue
		placed += arr.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count   = arr.size()
		mm.mesh             = _meshes[idx]
		for i in arr.size():
			mm.set_instance_transform(i, arr[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh   = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		chunk_node.add_child(mmi)

	return placed
