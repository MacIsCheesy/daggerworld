extends Node3D

@export var tower_count : int = 20  # how many towers to attempt to place

const TOWER_SCENE : String = "res://addons/Entrances/Tower.tscn"
const GROUND_OFFSET : float = 0.0   # adjust if tower floats or sinks

var _wg        : Node3D = null
var _map_image : Image  = null
var _map_w     : int    = 0
var _map_h     : int    = 0
var _world_w   : float  = 0.0
var _world_h   : float  = 0.0
var _rng       := RandomNumberGenerator.new()
var _towers    : Array  = []   # placed tower nodes for interaction checks

func set_wg(wg: Node3D) -> void:
	_wg = wg
	var tex := load(_wg.map_image_path) as Texture2D
	if not tex:
		push_error("[TowerSpawner] Cannot load map.")
		return
	_map_image = tex.get_image()
	_map_image.convert(Image.FORMAT_RGBA8)
	_map_w   = _map_image.get_width()
	_map_h   = _map_image.get_height()
	_world_w = float(_map_w) * 128.0
	_world_h = float(_map_h) * 128.0
	_place_towers()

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
func _place_towers() -> void:
	var packed := load(TOWER_SCENE) as PackedScene
	if not packed:
		push_error("[TowerSpawner] Could not load Tower.tscn")
		return

	_rng.seed = 778899  # fixed seed → same tower positions every session
	var placed : int = 0
	var attempts : int = 0

	while placed < tower_count and attempts < tower_count * 20:
		attempts += 1
		var wx : float = _rng.randf_range(0.0, _world_w)
		var wz : float = _rng.randf_range(0.0, _world_h)

		var biome : String = _sample_biome(wx, wz)
		# No mountains, no water
		if biome == "mountain" or biome == "water":
			continue

		var h : float = _wg.get_height_at(wx, wz)
		if h < 2.0:  # avoid shorelines / underwater
			continue

		var tower : Node3D = packed.instantiate()
		tower.position = Vector3(wx, h + GROUND_OFFSET, wz)
		tower.rotation_degrees.y = _rng.randf() * 360.0
		add_child(tower)

		# Deterministic seed from world position — same tower, same dungeon every session
		var seed : int = _seed_from_position(wx, wz)
		tower.set_meta("dungeon_seed", seed)

		_towers.append(tower)
		placed += 1

	print("[TowerSpawner] Placed %d towers." % placed)

func _seed_from_position(wx: float, wz: float) -> int:
	# Quantize to avoid float noise, then hash for a stable seed
	var key : String = "%d_%d" % [int(wx), int(wz)]
	return key.hash()

func get_towers() -> Array:
	return _towers

func get_world_size() -> Vector2:
	return Vector2(_world_w, _world_h)
