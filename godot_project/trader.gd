extends Node3D

# Trader NPC. Spawns the city_dweller model at a fixed overworld spot, applies
# its texture, and opens the trade screen when the player looks at it and
# presses E.

const NPC_SCENE  : String = "res://addons/NPCs/city_dwellers_1.tscn"
const NPC_TEX    : String = "res://addons/NPCs/people_texture_map.png"
const SPAWN_POS  : Vector3 = Vector3(920, 35, 920)
const INTERACT_RANGE : float = 4.0

var _player       : Node3D = null
var _wg           : Node3D = null
var _trade_screen : Node = null
var _npc          : Node3D = null
var _prompt       : Label = null
var _can_trade    : bool = false

func setup(player: Node3D, wg: Node3D, trade_screen: Node) -> void:
	_player       = player
	_wg           = wg
	_trade_screen = trade_screen

func _ready() -> void:
	_spawn_npc()
	_build_prompt()

func _spawn_npc() -> void:
	var packed := load(NPC_SCENE) as PackedScene
	if not packed:
		push_warning("[Trader] Could not load NPC: " + NPC_SCENE)
		return
	_npc = packed.instantiate()
	add_child(_npc)

	# Place on the terrain at the fixed spot
	var y : float = SPAWN_POS.y
	if _wg and _wg.has_method("get_height_at"):
		y = _wg.get_height_at(SPAWN_POS.x, SPAWN_POS.z) + 0.0
	_npc.global_position = Vector3(SPAWN_POS.x, y, SPAWN_POS.z)

	# Apply texture so the model isn't grey
	var tex := load(NPC_TEX) as Texture2D
	if tex:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		_apply_material(_npc, mat)

	# Collision so the interaction raycast can hit the trader
	var body := StaticBody3D.new()
	body.set_meta("is_trader", true)
	var col  := CollisionShape3D.new()
	var cap  := CapsuleShape3D.new()
	cap.radius = 0.6
	cap.height = 2.0
	col.shape = cap
	col.position = Vector3(0, 1.0, 0)
	body.add_child(col)
	_npc.add_child(body)

func _apply_material(node: Node, mat: StandardMaterial3D) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
	for c in node.get_children():
		_apply_material(c, mat)

func _build_prompt() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	_prompt = Label.new()
	_prompt.text                 = ""
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.anchor_left          = 0.0
	_prompt.anchor_right         = 1.0
	_prompt.anchor_top           = 0.55
	_prompt.anchor_bottom        = 0.55
	_prompt.add_theme_font_size_override("font_size", 22)
	_prompt.add_theme_color_override("font_color", Color.WHITE)
	_prompt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_prompt.add_theme_constant_override("shadow_offset_x", 2)
	_prompt.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(_prompt)

func _process(_delta: float) -> void:
	if _player == null or _npc == null or _prompt == null:
		return
	if _player.get("freecam") == true:
		_prompt.text = ""
		_can_trade = false
		return
	_can_trade = _looking_at_trader()
	_prompt.text = "[E] Trade" if _can_trade else ""

func _looking_at_trader() -> bool:
	var cam : Camera3D = _player.camera
	if cam == null: return false
	var space := _player.get_world_3d().direct_space_state
	var from  : Vector3 = cam.global_position
	var to    : Vector3 = from - cam.global_transform.basis.z * INTERACT_RANGE
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [_player.get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false
	var node : Node = hit["collider"]
	while node != null:
		if node.has_meta("is_trader"):
			return true
		node = node.get_parent()
	return false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_E:
		if _can_trade and _trade_screen:
			_trade_screen.open_trade()

# Live world position of the merchant (for the map dot)
func get_trader_position() -> Vector3:
	if _npc != null:
		return _npc.global_position
	return SPAWN_POS
