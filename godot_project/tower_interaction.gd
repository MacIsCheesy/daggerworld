extends Node

# ---------------------------------------------------------------------------
# Attached as a child of the player. Watches for the player looking at a
# tower door and handles entering the dungeon.
# ---------------------------------------------------------------------------

const INTERACT_RANGE : float = 5.0   # how close to look at the door

var _player        : Node3D = null   # the player (parent)
var _camera        : Camera3D = null
var _tower_spawner : Node   = null
var _prompt_label  : Label  = null
var _load_overlay  : ColorRect = null
var _current_tower : Node3D = null
var _entering      : bool   = false

func setup(player: Node3D, camera: Camera3D, tower_spawner: Node) -> void:
	_player        = player
	_camera        = camera
	_tower_spawner = tower_spawner
	_build_ui()

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	# Interaction prompt — centered, slightly below middle
	_prompt_label = Label.new()
	_prompt_label.text                 = ""
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.anchor_left          = 0.0
	_prompt_label.anchor_right         = 1.0
	_prompt_label.anchor_top           = 0.6
	_prompt_label.anchor_bottom        = 0.6
	_prompt_label.add_theme_font_size_override("font_size", 22)
	_prompt_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_prompt_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_prompt_label.add_theme_constant_override("shadow_offset_x", 2)
	_prompt_label.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(_prompt_label)

	# Load overlay — black screen for the 2s transition
	_load_overlay = ColorRect.new()
	_load_overlay.color         = Color(0, 0, 0, 0.0)
	_load_overlay.anchor_right  = 1.0
	_load_overlay.anchor_bottom = 1.0
	_load_overlay.mouse_filter  = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_load_overlay)

func _process(_delta: float) -> void:
	if _entering or _player == null or _camera == null:
		return

	# Don't allow interaction in freecam
	if _player.get("freecam") == true:
		_prompt_label.text = ""
		return

	_current_tower = _raycast_for_tower()
	if _current_tower != null:
		_prompt_label.text = "[E] Enter Dungeon"
	else:
		_prompt_label.text = ""

func _raycast_for_tower() -> Node3D:
	var space := _player.get_world_3d().direct_space_state
	var from  : Vector3 = _camera.global_position
	var to    : Vector3 = from - _camera.global_transform.basis.z * INTERACT_RANGE
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return null

	# Walk up from the hit collider to find a tower node (has dungeon_seed meta)
	var node : Node = hit["collider"]
	while node != null:
		if node.has_meta("dungeon_seed"):
			return node as Node3D
		node = node.get_parent()
	return null

func _input(event: InputEvent) -> void:
	if _entering:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_E:
		if _current_tower != null and _player.get("freecam") != true:
			_enter_dungeon(_current_tower)

func _enter_dungeon(tower: Node3D) -> void:
	_entering = true
	var seed : int = tower.get_meta("dungeon_seed")
	var pos  : Vector3 = _player.global_position

	# Fade to black over the load, pause gameplay
	Engine.time_scale = 0.0
	var tween := create_tween()
	tween.set_ignore_time_scale(true)
	tween.tween_property(_load_overlay, "color", Color(0, 0, 0, 1.0), 0.5)
	tween.tween_interval(1.5)
	tween.finished.connect(func():
		Engine.time_scale = 1.0
		GameState.enter_dungeon(seed, pos))
