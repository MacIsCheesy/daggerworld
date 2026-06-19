extends Node3D

const BASE          : String = "res://addons/animals/"
const TEXTURE_PATH  : String = BASE + "wild_animals_map.png"
const SPAWN_Y       : float  = 0.2
const PLAYER_SAFE_RADIUS : float = 10.0

const ENEMY_MESHES := {
	"wolf": BASE + "wolf.fbx",
	"boar": BASE + "boar.fbx",
}

# Eligible piece names for spawning — rooms and intersections only
const ELIGIBLE_PIECES := [
	"SmallRoom.tscn",
	"Large4WayRoom.tscn",
	"Large4wayroom.tscn",
	"CorridorIntersection.tscn",
]

var _mat  : StandardMaterial3D = null
var _meshes : Dictionary = {}
var _rng  := RandomNumberGenerator.new()
var _player_pos : Vector3 = Vector3.ZERO

func _ready() -> void:
	_rng.randomize()
	_load_meshes()

func set_player_pos(pos: Vector3) -> void:
	_player_pos = pos

func _load_meshes() -> void:
	var tex := load(TEXTURE_PATH) as Texture2D
	if tex:
		_mat = StandardMaterial3D.new()
		_mat.albedo_texture = tex

	for type in ENEMY_MESHES:
		var packed := load(ENEMY_MESHES[type]) as PackedScene
		if not packed:
			push_warning("[DungeonEnemySpawner] Could not load: " + ENEMY_MESHES[type])
			_meshes[type] = null
			continue
		var inst := packed.instantiate()
		var mi   := _find_mesh_instance(inst)
		if mi and mi.mesh:
			if _mat:
				for s in mi.mesh.get_surface_count():
					mi.mesh.surface_set_material(s, _mat)
			_meshes[type] = mi.mesh
		else:
			_meshes[type] = null
		inst.queue_free()
	print("[DungeonEnemySpawner] Loaded %d enemy meshes." % _meshes.size())

func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D: return node as MeshInstance3D
	for child in node.get_children():
		var r := _find_mesh_instance(child)
		if r: return r
	return null

# ---------------------------------------------------------------------------
# Called by dungeon_generator after sealing is complete
# ---------------------------------------------------------------------------
func spawn_in(placed_pieces: Array) -> void:
	print("[DungeonEnemySpawner] spawn_in called with %d pieces" % placed_pieces.size())
	print("[DungeonEnemySpawner] meshes loaded: ", _meshes)
	var spawned : int = 0
	for piece in placed_pieces:
		if not is_instance_valid(piece): continue
		print("  piece: ", piece.name, " scene: ", piece.scene_file_path)

		var eligible : bool = false
		var scene_path : String = piece.scene_file_path
		for name_part in ELIGIBLE_PIECES:
			if scene_path.contains(name_part):
				eligible = true
				break
		if not eligible: continue

		# 50% chance a room has no enemies at all
		if _rng.randf() < 0.6:
			continue

		# 1-2 enemies in rooms that do spawn them
		var count : int = _rng.randi_range(1, 2)
		for _i in count:
			if _try_spawn_in_piece(piece):
				spawned += 1

	print("[DungeonEnemySpawner] Spawned %d enemies." % spawned)

func _try_spawn_in_piece(piece: Node3D) -> bool:
	# Spawn near the exact center to stay on solid floor
	var cx  : float = piece.global_position.x + _rng.randf_range(-1.0, 1.0)
	var cz  : float = piece.global_position.z + _rng.randf_range(-1.0, 1.0)
	var pos : Vector3 = Vector3(cx, SPAWN_Y, cz)

	if pos.distance_to(_player_pos) < PLAYER_SAFE_RADIUS:
		return false

	# Raycast downward to confirm there's floor beneath this point
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		pos + Vector3(0, 2.0, 0),
		pos + Vector3(0, -2.0, 0))
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false  # no floor here — would fall into void

	var types : Array  = ENEMY_MESHES.keys()
	var type  : String = types[_rng.randi() % types.size()]
	var mesh  : Mesh   = _meshes.get(type, null)
	if mesh == null: return false

	var enemy_script := preload("res://dungeon_enemy.gd")
	var enemy : Node3D = enemy_script.new()
	enemy.position           = pos
	enemy.rotation_degrees.y = _rng.randf() * 360.0
	add_child(enemy)
	enemy.call_deferred("setup", mesh, type)
	return true
