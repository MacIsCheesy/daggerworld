extends Node3D

# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------
@export var max_rooms       : int   = 20
@export var dead_end_chance : float = 0.10
@export var dungeon_seed    : int   = 0

const BASE := "res://addons/Dungeon/Rooms/"

const ROOM_SCENES := [
	BASE + "SmallRoom.tscn",
	BASE + "Large4WayRoom.tscn",
]

const CORRIDOR_SCENES := [
	BASE + "CorridorXaxis.tscn",
	BASE + "CorridorYaxis.tscn",
	BASE + "CorridorIntersection.tscn",
]

const WALL_SCENES := [
	BASE + "WallX.tscn",
	BASE + "WallY.tscn",
]

const PIECE_SIZES : Dictionary = {
	"SmallRoom.tscn":            Vector2(4.0, 4.0),
	"Large4WayRoom.tscn":        Vector2(8.0, 8.0),
	"CorridorXaxis.tscn":        Vector2(6.0, 2.0),
	"CorridorYaxis.tscn":        Vector2(2.0, 6.0),
	"CorridorIntersection.tscn": Vector2(6.0, 6.0),
}

# ---------------------------------------------------------------------------
# Internal
# ---------------------------------------------------------------------------
var _rng            := RandomNumberGenerator.new()
var _room_count     : int   = 0
var _placed         : Array = []
var _placed_rooms   : Array = []
var _placed_corrs   : Array = []
var _placed_boxes   : Array = []
var _pending_registrations : int = 0
var _first_corridor        : bool = false
var _enemy_spawner         : Node = null

func set_enemy_spawner(s: Node) -> void:
	_enemy_spawner = s

# Each entry: { "global_pos", "global_dir", "connected": bool }
var _door_registry  : Array = []  # ALL doors ever registered
var _open_doors     : Array = []  # queue of unprocessed doors (refs into _door_registry)

# ---------------------------------------------------------------------------
func _ready() -> void:
	if dungeon_seed == 0:
		_rng.randomize()
	else:
		_rng.seed = dungeon_seed
	generate()

func generate() -> void:
	_room_count = 0
	_open_doors.clear()
	_door_registry.clear()
	_placed.clear()
	_placed_rooms.clear()
	_placed_corrs.clear()
	_placed_boxes.clear()
	# Clear previous generation immediately
	for child in get_children():
		child.free()
	# Clear previously spawned enemies
	if _enemy_spawner != null:
		for child in _enemy_spawner.get_children():
			child.free()
	set_process(true)
	_place_scene(BASE + "SmallRoom.tscn", Transform3D.IDENTITY)
	_first_corridor = true
	_pending_registrations = 1  # for the start room
	print("[Dungeon] Started. Rooms placed: ", _room_count)

# ---------------------------------------------------------------------------
# Place start room — uses deferred door collection
# ---------------------------------------------------------------------------
func _place_scene(path: String, t: Transform3D) -> Node3D:
	var packed := load(path) as PackedScene
	if not packed:
		push_warning("[Dungeon] Could not load: " + path)
		return null
	var inst : Node3D = packed.instantiate()
	inst.transform = t
	add_child(inst)
	_placed.append(inst)
	_placed_rooms.append(inst)
	if not path.contains("Corridor") and not path.contains("Wall"):
		_room_count += 1
	var size : Vector2 = PIECE_SIZES.get(path.get_file(), Vector2(4.0, 4.0))
	_placed_boxes.append({ "pos": Vector2(t.origin.x, t.origin.z), "half": size * 0.5 })
	_pending_registrations += 1
	call_deferred("_register_doors", inst, Vector3.ZERO)
	return inst

# ---------------------------------------------------------------------------
# Register all doors of a piece into _door_registry and queue unconnected ones
# src_dir: the direction we came from — the entry door facing this way is marked connected
# ---------------------------------------------------------------------------
func _register_doors(node: Node3D, src_dir: Vector3) -> void:
	var doors := _find_doors(node)
	for door in doors:
		door.visible = false
		var door_dir : Vector3 = -door.global_transform.basis.z
		door_dir.y = 0.0
		door_dir = door_dir.normalized()

		# Entry door = faces back toward source — always connected
		var is_entry : bool = src_dir != Vector3.ZERO and \
							  door_dir.dot(src_dir.normalized()) < -0.7

		var entry := {
			"global_pos": door.global_position,
			"global_dir": door_dir,
			"connected":  is_entry,
		}
		_door_registry.append(entry)

		if not is_entry:
			_open_doors.append(entry)
	_pending_registrations -= 1

# ---------------------------------------------------------------------------
# Process queue each frame
# ---------------------------------------------------------------------------
func _process(_delta: float) -> void:
	if _open_doors.is_empty() and _pending_registrations <= 0:
		set_process(false)
		call_deferred("_seal_open_doors")
		return

	var batch : int = mini(4, _open_doors.size())
	for _i in batch:
		if _open_doors.is_empty():
			break
		_process_door(_open_doors.pop_front())

func _process_door(door: Dictionary) -> void:
	# Already connected by a previous step (e.g. intersection placed here)
	if door["connected"]:
		return

	if _rng.randf() < dead_end_chance or _room_count >= max_rooms:
		# Dead end — leave door unconnected, seal will handle it
		return

	_place_corridor_and_room(door["global_pos"], door["global_dir"], door)

# ---------------------------------------------------------------------------
# Corridor + room placement
# ---------------------------------------------------------------------------
func _place_corridor_and_room(src_pos: Vector3, src_dir: Vector3, src_door: Dictionary) -> void:
	var candidates : Array = _corridors_for_dir(src_dir)
	if candidates.is_empty():
		return
	candidates.shuffle()

	for corridor_path in candidates:
		var packed := load(corridor_path) as PackedScene
		if not packed: continue
		var probe      : Node3D = packed.instantiate()
		var probe_doors: Array  = _find_doors(probe)
		var entry_door : Node3D = _find_entry_door(probe_doors, src_dir)
		if entry_door == null:
			probe.queue_free()
			continue

		var t := _align_door(probe, entry_door, src_pos, src_dir)
		probe.queue_free()

		if _would_overlap(t, corridor_path):
			continue

		# Mark the source door as connected
		src_door["connected"] = true

		var corr_node := _place_piece(corridor_path, t, src_dir)
		if corr_node == null: continue

		var all_doors  : Array = _find_doors(corr_node)
		var exit_doors : Array = _get_exit_doors_by_dir(all_doors, src_dir)
		for exit_door in exit_doors:
			var exit_pos : Vector3 = exit_door.global_position
			var exit_dir : Vector3 = -exit_door.global_transform.basis.z
			exit_dir.y = 0.0
			exit_dir = exit_dir.normalized()

			# Register exit door immediately so we can track its connection state
			var reg_entry := {
				"global_pos": exit_pos,
				"global_dir": exit_dir,
				"connected":  false,
			}
			_door_registry.append(reg_entry)

			if _room_count < max_rooms:
				var placed := _place_room_at(exit_pos, exit_dir)
				if placed:
					reg_entry["connected"] = true
			# If not placed, reg_entry stays false and gets sealed later
		return

func _place_room_at(src_pos: Vector3, src_dir: Vector3) -> bool:
	var room_path : String = ROOM_SCENES[_rng.randi() % ROOM_SCENES.size()]
	var packed := load(room_path) as PackedScene
	if not packed: return false
	var probe      : Node3D = packed.instantiate()
	var probe_doors: Array  = _find_doors(probe)
	var entry_door : Node3D = _find_entry_door(probe_doors, src_dir)
	if entry_door == null:
		probe.queue_free()
		return false
	var t := _align_door(probe, entry_door, src_pos, src_dir)
	probe.queue_free()

	if _would_overlap(t, room_path):
		return false

	_place_piece(room_path, t, src_dir)
	return true

# ---------------------------------------------------------------------------
# Place a piece, register its AABB and doors
# ---------------------------------------------------------------------------
func _place_piece(path: String, t: Transform3D, src_dir: Vector3) -> Node3D:
	var packed := load(path) as PackedScene
	if not packed:
		push_warning("[Dungeon] Could not load: " + path)
		return null
	var inst : Node3D = packed.instantiate()
	inst.transform = t
	add_child(inst)
	_placed.append(inst)

	var filename : String = path.get_file()
	if not path.contains("Corridor") and not path.contains("Wall"):
		_room_count += 1
		_placed_rooms.append(inst)
	elif path.contains("Corridor"):
		_placed_corrs.append(inst)

	var size     : Vector2 = PIECE_SIZES.get(filename, Vector2(4.0, 4.0))
	var basis_x  := t.basis.x
	if abs(basis_x.z) > abs(basis_x.x):
		size = Vector2(size.y, size.x)
	_placed_boxes.append({ "pos": Vector2(t.origin.x, t.origin.z), "half": size * 0.5 })

	# Corridors handle their own exit door registration in _place_corridor_and_room
	# Only register doors for rooms and walls
	if not path.contains("Corridor"):
		_pending_registrations += 1
		call_deferred("_register_doors", inst, src_dir)
	return inst

# ---------------------------------------------------------------------------
# Seal: wall off every door in registry that is still unconnected
# ---------------------------------------------------------------------------
func _seal_open_doors() -> void:
	print("[Dungeon] Sealing. Total registered doors: ", _door_registry.size())
	var sealed := 0
	for door in _door_registry:
		if not door["connected"]:
			if _rng.randf() < 0.5:
				_place_wall(door["global_pos"], door["global_dir"])
			else:
				_place_end_room(door["global_pos"], door["global_dir"])
			sealed += 1
	print("[Dungeon] Sealed %d doorways. Done." % sealed)
	# Notify spawner
	if _enemy_spawner != null:
		_enemy_spawner.spawn_in(_placed)

func _place_end_room(src_pos: Vector3, src_dir: Vector3) -> void:
	var packed := load(BASE + "SmallRoom.tscn") as PackedScene
	if not packed:
		_place_wall(src_pos, src_dir)
		return
	var probe      : Node3D = packed.instantiate()
	var probe_doors: Array  = _find_doors(probe)
	var entry_door : Node3D = _find_entry_door(probe_doors, src_dir)
	if entry_door == null:
		probe.queue_free()
		_place_wall(src_pos, src_dir)
		return
	var t := _align_door(probe, entry_door, src_pos, src_dir)
	probe.queue_free()
	if _would_overlap(t, BASE + "SmallRoom.tscn"):
		_place_wall(src_pos, src_dir)
		return
	var inst : Node3D = (load(BASE + "SmallRoom.tscn") as PackedScene).instantiate()
	inst.transform = t
	add_child(inst)
	_placed.append(inst)
	var size : Vector2 = PIECE_SIZES.get("SmallRoom.tscn", Vector2(4.0, 4.0))
	_placed_boxes.append({ "pos": Vector2(t.origin.x, t.origin.z), "half": size * 0.5 })

func _place_wall(pos: Vector3, dir: Vector3) -> void:
	# Pick wall model based on which axis the door faces
	# WallX closes doors on the X axis, WallY closes doors on the Z axis
	var d    := dir.normalized()
	var path : String
	if abs(d.x) > abs(d.z):
		path = BASE + "WallX.tscn"
	else:
		path = BASE + "WallY.tscn"
	var packed := load(path) as PackedScene
	if not packed: return
	var inst : Node3D = packed.instantiate()
	inst.position = pos
	add_child(inst)

func _align_wall(pos: Vector3, dir: Vector3) -> Transform3D:
	# Snap to nearest cardinal direction to avoid floating point rotation errors
	var d := dir.normalized()
	var cardinals := [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]
	var best_card : Vector3 = cardinals[0]
	var best_dot  : float = -2.0
	for c in cardinals:
		var dot : float = d.dot(c)
		if dot > best_dot:
			best_dot  = dot
			best_card = c
	var forward : Vector3 = best_card
	var up      : Vector3 = Vector3.UP
	var right   : Vector3 = up.cross(forward).normalized()
	up                    = forward.cross(right).normalized()
	return Transform3D(Basis(right, up, -forward), pos)

# ---------------------------------------------------------------------------
# Door helpers
# ---------------------------------------------------------------------------
func _find_doors(node: Node) -> Array:
	var result : Array = []
	if node is Node3D and node.name.begins_with("Door"):
		result.append(node)
	for child in node.get_children():
		result.append_array(_find_doors(child))
	return result

func _find_entry_door(doors: Array, src_dir: Vector3) -> Node3D:
	var best     : Node3D = null
	var best_dot : float  = -0.5
	for door in doors:
		var door_out : Vector3 = -door.transform.basis.z
		door_out.y = 0.0
		if door_out.length_squared() < 0.01: continue
		door_out = door_out.normalized()
		var dot : float = door_out.dot(-src_dir.normalized())
		if dot > best_dot:
			best_dot = dot
			best     = door
	return best

func _get_exit_doors_by_dir(doors: Array, src_dir: Vector3) -> Array:
	if doors.is_empty(): return []
	var entry : Node3D = _find_entry_door(doors, src_dir)
	var exits  : Array = []
	for d in doors:
		if d != entry:
			exits.append(d)
	return exits

# ---------------------------------------------------------------------------
# Overlap check — AABB rectangle intersection
# ---------------------------------------------------------------------------
func _would_overlap(t: Transform3D, path: String) -> bool:
	var filename : String  = path.get_file()
	var size     : Vector2 = PIECE_SIZES.get(filename, Vector2(4.0, 4.0))
	var basis_x  := t.basis.x
	if abs(basis_x.z) > abs(basis_x.x):
		size = Vector2(size.y, size.x)
	var new_pos  : Vector2 = Vector2(t.origin.x, t.origin.z)
	var new_half : Vector2 = size * 0.5
	var margin   : float   = 0.2
	for box in _placed_boxes:
		if abs(new_pos.x - box["pos"].x) < (new_half.x + box["half"].x - margin) and \
		   abs(new_pos.y - box["pos"].y) < (new_half.y + box["half"].y - margin):
			return true
	return false

# ---------------------------------------------------------------------------
# Transform helpers
# ---------------------------------------------------------------------------
func _align_door(scene_root: Node3D, entry_door: Node3D,
				  src_pos: Vector3, src_dir: Vector3) -> Transform3D:
	var door_local_dir : Vector3 = -entry_door.transform.basis.z
	door_local_dir.y = 0.0
	door_local_dir = door_local_dir.normalized()
	var target_dir : Vector3 = -src_dir
	target_dir.y = 0.0
	target_dir = target_dir.normalized()
	var angle : float = atan2(target_dir.x, target_dir.z) - atan2(door_local_dir.x, door_local_dir.z)
	var rot   := Basis(Vector3.UP, angle)
	var rotated_door_pos : Vector3 = rot * entry_door.transform.origin
	return Transform3D(rot, src_pos - rotated_door_pos)

func _corridors_for_dir(_dir: Vector3) -> Array:
	if _first_corridor and _rng.randf() < 0.70:
		_first_corridor = false
		return [BASE + "CorridorIntersection.tscn"]
	_first_corridor = false
	return CORRIDOR_SCENES.duplicate()
