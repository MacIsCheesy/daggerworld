extends Node3D

@export var animal_seed : int = 5471

const CHUNK_RANGE : int = 5

const BASE        : String = "res://addons/animals/"
const TEXTURE_PATH: String = BASE + "wild_animals_map.png"

const ANIMAL_MESHES := {
	"bear": BASE + "bear.fbx",
	"boar": BASE + "boar.fbx",
	"deer_1": BASE + "deer_1.fbx",
	"deer_2": BASE + "deer_2.fbx",
	"wolf": BASE + "wolf.fbx",
}

# [biome, count_min, count_max, types]
const SPAWN_RULES : Array = [
	# Bears — solo in mountains and forests
	{ "biomes": ["mountain", "forest"], "min": 1, "max": 1, "types": ["bear"],         "density": 1 },
	# Wolves — clusters in forests and plains
	{ "biomes": ["forest", "plains"],   "min": 3, "max": 5, "types": ["wolf"],         "density": 2 },
	# Deer — pairs in forests and plains
	{ "biomes": ["forest", "plains"],   "min": 2, "max": 2, "types": ["deer_1","deer_2"],"density": 2 },
	# Boars — packs in forests
	{ "biomes": ["forest"],             "min": 3, "max": 6, "types": ["boar"],         "density": 2 },
]

var _wg            : Node3D      = null
var _meshes        : Dictionary  = {}   # type -> Mesh
var _mat           : StandardMaterial3D = null
var _map_image     : Image       = null
var _map_w         : int         = 0
var _map_h         : int         = 0
var _world_w       : float       = 0.0
var _world_h       : float       = 0.0
var _chunk_nodes   : Array       = []
var _total_chunks_x: int         = 0
var _total_chunks_z: int         = 0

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
	_wg = wg
	var tex := load(_wg.map_image_path) as Texture2D
	if not tex:
		push_error("[AnimalSpawner] Cannot load map.")
		return
	_map_image = tex.get_image()
	_map_image.convert(Image.FORMAT_RGBA8)
	_map_w    = _map_image.get_width()
	_map_h    = _map_image.get_height()
	_world_w  = float(_map_w) * 128.0
	_world_h  = float(_map_h) * 128.0
	_total_chunks_x = _map_w
	_total_chunks_z = _map_h
	_load_meshes()
	_place_all()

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

func _sample_biome(wx: float, wz: float) -> String:
	var px := int(clamp((wx / _world_w) * float(_map_w), 0, _map_w - 1))
	var pz := int(clamp((wz / _world_h) * float(_map_h), 0, _map_h - 1))
	return _classify_color(_map_image.get_pixel(px, pz))

# ---------------------------------------------------------------------------
func _load_meshes() -> void:
	var tex := load(TEXTURE_PATH) as Texture2D
	if tex:
		_mat = StandardMaterial3D.new()
		_mat.albedo_texture = tex
	else:
		push_warning("[AnimalSpawner] Could not load texture.")

	for anim_type in ANIMAL_MESHES:
		var path   : String     = ANIMAL_MESHES[anim_type]
		var packed : PackedScene = load(path)
		if not packed:
			push_warning("[AnimalSpawner] Could not load: " + path)
			_meshes[anim_type] = null
			continue
		var inst := packed.instantiate()
		var mi   := _find_mesh_instance(inst)
		if mi and mi.mesh:
			if _mat:
				for s in mi.mesh.get_surface_count():
					mi.mesh.surface_set_material(s, _mat)
			_meshes[anim_type] = mi.mesh
		else:
			push_warning("[AnimalSpawner] No mesh in: " + path)
			_meshes[anim_type] = null
		inst.queue_free()
	print("[AnimalSpawner] Loaded %d meshes." % _meshes.size())

func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var r := _find_mesh_instance(child)
		if r: return r
	return null

# ---------------------------------------------------------------------------
func _place_all() -> void:
	_chunk_nodes.resize(_total_chunks_x * _total_chunks_z)
	var total : int = 0
	for cz in _total_chunks_z:
		for cx in _total_chunks_x:
			total += _place_chunk(cx, cz)
	print("[AnimalSpawner] Placed %d animals." % total)

func _place_chunk(cx: int, cz: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	var ox  : float = cx * 128.0
	var oz  : float = cz * 128.0
	var ccx : float = ox + 64.0
	var ccz : float = oz + 64.0

	var biome : String = _sample_biome(ccx, ccz)
	if biome == "water" or biome == "foothills":
		return 0

	var chunk_node := Node3D.new()
	chunk_node.position = Vector3(ox, 0.0, oz)
	chunk_node.visible  = false
	add_child(chunk_node)
	_chunk_nodes[cz * _total_chunks_x + cx] = chunk_node

	var placed : int = 0
	for rule in SPAWN_RULES:
		var rule_biomes : Array = rule["biomes"]
		if not biome in rule_biomes:
			continue

		# Each rule has a density — roll once per density to decide if this
		# chunk gets a group from this rule at all
		if rng.randi() % (10 / rule["density"]) != 0:
			continue

		var count : int = rng.randi_range(rule["min"], rule["max"])
		var types : Array = rule["types"]

		# Place the group near a random point in the chunk
		var group_cx : float = rng.randf_range(10.0, 118.0)
		var group_cz : float = rng.randf_range(10.0, 118.0)

		for _i in count:
			# Scatter individuals within 8 units of the group center
			var lx : float = clampf(group_cx + rng.randf_range(-8.0, 8.0), 2.0, 126.0)
			var lz : float = clampf(group_cz + rng.randf_range(-8.0, 8.0), 2.0, 126.0)
			var h  : float = _wg.get_height_at(ox + lx, oz + lz)
			if h < 3.0:
				continue

			var anim_type : String = types[rng.randi() % types.size()]
			var mesh : Mesh = _meshes.get(anim_type, null)
			if mesh == null:
				continue

			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.position = Vector3(lx, h, lz)
			mi.rotation_degrees.y = rng.randf() * 360.0
			chunk_node.add_child(mi)
			placed += 1

	if placed == 0:
		chunk_node.queue_free()
		_chunk_nodes[cz * _total_chunks_x + cx] = null

	return placed
