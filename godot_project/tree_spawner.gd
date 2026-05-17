extends Node3D

@export var tree_seed : int = 1337

# ---------------------------------------------------------------------------
# Trees per 128x128 chunk
# ---------------------------------------------------------------------------
const DENSITY := {
	"plains":    2,
	"forest":    80,
	"foothills": 20,
}

const SCALE_MIN := 2
const SCALE_MAX := 8

const TREE_VISIBILITY_RANGE  : float = 1024.0
const TREE_VISIBILITY_MARGIN : float = 128.0

const TREE_MESHES := [
	"res://addons/trees/FBX/Tree_temp_climate_001.fbx",  # 0
	"res://addons/trees/FBX/Tree_temp_climate_002.fbx",  # 1
	"res://addons/trees/FBX/Tree_temp_climate_003.fbx",  # 2
	"res://addons/trees/FBX/Tree_temp_climate_004.fbx",  # 3
	"res://addons/trees/FBX/Tree_temp_climate_005.fbx",  # 4
	"res://addons/trees/FBX/Tree_temp_climate_006.fbx",  # 5
	"res://addons/trees/FBX/Tree_temp_climate_007.fbx",  # 6
	"res://addons/trees/FBX/Tree_temp_climate_008.fbx",  # 7
	"res://addons/trees/FBX/Tree_temp_climate_009.fbx",  # 8
	"res://addons/trees/FBX/Tree_temp_climate_010.fbx",  # 9
	"res://addons/trees/FBX/Tree_temp_climate_011.fbx",  # 10
	"res://addons/trees/FBX/Tree_temp_climate_012.fbx",  # 11
	"res://addons/trees/FBX/Tree_temp_climate_013.fbx",  # 12
	"res://addons/trees/FBX/Tree_temp_climate_014.fbx",  # 13
	"res://addons/trees/FBX/Tree_temp_climate_015.fbx",  # 14
	"res://addons/trees/FBX/Tree_temp_climate_016.fbx",  # 15
	"res://addons/trees/FBX/Tree_temp_climate_017.fbx",  # 16
	"res://addons/trees/FBX/Tree_temp_climate_018.fbx",  # 17
	"res://addons/trees/FBX/Tree_temp_climate_019.fbx",  # 18
	"res://addons/trees/FBX/Tree_temp_climate_020.fbx",  # 19
	"res://addons/trees/FBX/Tree_temp_climate_021.fbx",  # 20
]

const BIOME_TREE_POOL := {
	"plains":    [0, 1, 2, 3, 4, 5],
	"forest":    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20],
	"foothills": [6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
}

var _wg        : Node3D = null
var _meshes    : Array[Mesh] = []
var _map_image : Image = null
var _map_w     : int = 0
var _map_h     : int = 0
var _world_w   : float = 0.0
var _world_h   : float = 0.0

# chunk_nodes[cz * total_chunks_x + cx] = Node3D
var _chunk_nodes    : Array    = []
var _total_chunks_x : int      = 0
var _total_chunks_z : int      = 0

const CHUNK_RANGE : int = 5  # hide trees beyond this many chunks

# ---------------------------------------------------------------------------
func _ready() -> void:
	pass

func _process(_delta: float) -> void:
	if _chunk_nodes.is_empty() or not _wg:
		return
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var cam_pos   : Vector3 = cam.global_position
	var cam_cx    : int     = int(cam_pos.x / 128.0)
	var cam_cz    : int     = int(cam_pos.z / 128.0)

	for cz in _total_chunks_z:
		for cx in _total_chunks_x:
			var node : Node3D = _chunk_nodes[cz * _total_chunks_x + cx]
			if node == null:
				continue
			var dist : int = maxi(abs(cx - cam_cx), abs(cz - cam_cz))
			node.visible = dist <= CHUNK_RANGE

func set_wg(wg : Node3D) -> void:
	print("[TreeSpawner] Initialising...")
	_wg = wg

	var tex := load(_wg.map_image_path) as Texture2D
	if not tex:
		push_error("[TreeSpawner] Cannot load map: " + _wg.map_image_path)
		return
	_map_image = tex.get_image()
	_map_image.convert(Image.FORMAT_RGBA8)
	_map_w = _map_image.get_width()
	_map_h = _map_image.get_height()
	_world_w = float(_map_w) * 128.0
	_world_h = float(_map_h) * 128.0
	print("[TreeSpawner] Map %dx%d, world %.0fx%.0f" % [_map_w, _map_h, _world_w, _world_h])

	_load_meshes()
	_place_all_trees()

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

func _approximate_height_at(wx: float, wz: float) -> float:
	return _wg.get_height_at(wx, wz)

const TREE_TEXTURE : String = "res://addons/trees/FBX/T_Trees_temp_climate.png"

# Shared material applied to all tree meshes
var _tree_material : StandardMaterial3D = null

# ---------------------------------------------------------------------------
func _load_meshes() -> void:
	# Build shared material from the texture atlas
	var tex := load(TREE_TEXTURE) as Texture2D
	if tex:
		_tree_material = StandardMaterial3D.new()
		_tree_material.albedo_texture = tex
		_tree_material.transparency   = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	else:
		push_warning("[TreeSpawner] Could not load tree texture: " + TREE_TEXTURE)

	_meshes.resize(TREE_MESHES.size())
	for i in TREE_MESHES.size():
		var packed : PackedScene = load(TREE_MESHES[i])
		if not packed:
			push_warning("[TreeSpawner] Could not load: " + TREE_MESHES[i])
			_meshes[i] = null
			continue
		var inst : Node = packed.instantiate()
		var mi : MeshInstance3D = _find_mesh_instance(inst)
		if mi and mi.mesh:
			_meshes[i] = mi.mesh
			# Apply our material to all surfaces
			if _tree_material:
				for s in mi.mesh.get_surface_count():
					mi.mesh.surface_set_material(s, _tree_material)
		else:
			push_warning("[TreeSpawner] No MeshInstance3D in: " + TREE_MESHES[i])
			_meshes[i] = null
		inst.queue_free()
	print("[TreeSpawner] Loaded %d meshes" % _meshes.size())

func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var result := _find_mesh_instance(child)
		if result:
			return result
	return null

# ---------------------------------------------------------------------------
func _place_all_trees() -> void:
	if not _map_image:
		push_error("[TreeSpawner] No map image.")
		return

	var chunk_size : float = 128.0
	var total_chunks_x : int = _map_w
	var total_chunks_z : int = _map_h 
	_total_chunks_x = total_chunks_x
	_total_chunks_z = total_chunks_z
	_chunk_nodes.resize(total_chunks_x * total_chunks_z)
	print("[TreeSpawner] Placing trees across %dx%d chunks..." % [total_chunks_x, total_chunks_z])

	var rng := RandomNumberGenerator.new()
	var total_trees : int = 0

	for cz in total_chunks_z:
		for cx in total_chunks_x:
			total_trees += _place_chunk_trees(cx, cz, chunk_size, rng)

	print("[TreeSpawner] Done. %d trees placed." % total_trees)

# ---------------------------------------------------------------------------
func _place_chunk_trees(cx: int, cz: int, chunk_size: float,
						rng: RandomNumberGenerator) -> int:
	var ox : float = cx * chunk_size
	var oz : float = cz * chunk_size
	var chunk_center_x : float = ox + chunk_size * 0.5
	var chunk_center_z : float = oz + chunk_size * 0.5

	# Skip chunks that are mostly coastal
	var center_height := _approximate_height_at(chunk_center_x, chunk_center_z)
	if center_height < 3.0:
		return 0

	# Sample bilinear weights at chunk center for smooth density blending
	var u := (chunk_center_x / _world_w) * float(_map_w)
	var v := (chunk_center_z / _world_h) * float(_map_h)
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

	# Blend density across all corner biomes weighted by pixel proximity
	var blended_density : float = 0.0
	var total_land_weight : float = 0.0
	var dominant_biome : String = ""
	var dominant_w : float = 0.0

	for corner in corners:
		var b : String = corner[0]
		var w : float = corner[1]
		if b == "":
			continue  # water/mountain — no trees
		blended_density += float(DENSITY.get(b, 0)) * w
		total_land_weight += w
		if w > dominant_w:
			dominant_w = w
			dominant_biome = b

	if total_land_weight < 0.05 or dominant_biome == "":
		return 0

	blended_density /= total_land_weight
	var density : int = int(round(blended_density))
	if density == 0:
		return 0

	var pool : Array = BIOME_TREE_POOL.get(dominant_biome, [])
	if pool.is_empty():
		return 0

	var chunk_seed : int = tree_seed ^ (cx * 73856093) ^ (cz * 19349663)
	rng.seed = chunk_seed

	var transforms : Dictionary = {}

	for _i in density:
		var lx : float = rng.randf() * chunk_size
		var lz : float = rng.randf() * chunk_size
		var wx : float = ox + lx
		var wz : float = oz + lz

		var tree_biome := _sample_biome_at(wx, wz)
		if tree_biome == "":
			continue

		var height : float = _approximate_height_at(wx, wz)
		if height < 3.0:
			continue

		var tree_idx : int = pool[rng.randi() % pool.size()]
		var sc : float = rng.randf_range(SCALE_MIN, SCALE_MAX)
		var rot_y : float = rng.randf() * TAU

		var t := Transform3D()
		t = t.rotated(Vector3.RIGHT, -PI / 2.0)
		t = t.rotated(Vector3.UP, rot_y)
		t = t.scaled(Vector3(sc, sc, sc))
		t.origin = Vector3(lx, height, lz)

		if not transforms.has(tree_idx):
			transforms[tree_idx] = []
		transforms[tree_idx].append(t)

	if transforms.is_empty():
		return 0

	var chunk_node := Node3D.new()
	chunk_node.position = Vector3(ox, 0.0, oz)
	add_child(chunk_node)
	_chunk_nodes[cz * _total_chunks_x + cx] = chunk_node

	var tree_count : int = 0
	for tree_idx in transforms:
		var arr : Array = transforms[tree_idx]
		if arr.is_empty() or _meshes[tree_idx] == null:
			continue
		tree_count += arr.size()
		_build_chunk_multimesh(chunk_node, tree_idx, arr)

	return tree_count

# ---------------------------------------------------------------------------
func _build_chunk_multimesh(parent: Node3D, tree_idx: int,
							instance_transforms: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = instance_transforms.size()
	mm.mesh = _meshes[tree_idx]
	for i in instance_transforms.size():
		mm.set_instance_transform(i, instance_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mmi.visibility_range_end = TREE_VISIBILITY_RANGE
	mmi.visibility_range_end_margin = TREE_VISIBILITY_MARGIN
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

	parent.add_child(mmi)
