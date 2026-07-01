extends Node3D

const EXIT_DOOR_SCENE : String = "res://addons/Dungeon/Rooms/Exitdoor.fbx"
const EXIT_DOOR_POS   : Vector3 = Vector3(0, 0, -1.3)
const INTERACT_RANGE  : float = 2.0

var _player       : CharacterBody3D = null
var _exit_door    : Node3D = null
var _prompt_label : Label  = null
var _can_exit     : bool   = false

func _ready() -> void:
	_setup_environment()
	_setup_sun()

	var gen := $DungeonGenerator
	if GameState.dungeon_seed != 0:
		gen.dungeon_seed = GameState.dungeon_seed

	var spawner := $EnemySpawner
	# Player spawns at the dungeon origin (start room)
	spawner.set_player_pos(Vector3.ZERO)
	gen.set_enemy_spawner(spawner)

	# Spawn the real player (with sword, HUD, stats, sounds) in the dungeon
	_spawn_player()
	_spawn_exit_door()
	_build_prompt()

func _spawn_exit_door() -> void:
	var packed := load(EXIT_DOOR_SCENE) as PackedScene
	if not packed:
		push_warning("[Dungeon] Could not load exit door: " + EXIT_DOOR_SCENE)
		return
	_exit_door = packed.instantiate()
	add_child(_exit_door)
	_exit_door.global_position = EXIT_DOOR_POS
	_exit_door.set_meta("is_exit_door", true)

	# Invisible collision box so the interaction raycast can hit the door
	var body := StaticBody3D.new()
	body.set_meta("is_exit_door", true)
	var col  := CollisionShape3D.new()
	var box  := BoxShape3D.new()
	box.size = Vector3(2.0, 3.0, 0.6)   # width, height, depth — adjust to door
	col.shape = box
	col.position = Vector3(0, 1.5, 0)   # raise so it covers the doorway
	body.add_child(col)
	_exit_door.add_child(body)

func _build_prompt() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_prompt_label = Label.new()
	_prompt_label.text                 = ""
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.anchor_left          = 0.0
	_prompt_label.anchor_right         = 1.0
	_prompt_label.anchor_top           = 0.6
	_prompt_label.anchor_bottom        = 0.6
	_prompt_label.add_theme_font_size_override("font_size", 22)
	_prompt_label.add_theme_color_override("font_color", Color.WHITE)
	_prompt_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_prompt_label.add_theme_constant_override("shadow_offset_x", 2)
	_prompt_label.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(_prompt_label)

func _spawn_player() -> void:
	var player_script := preload("res://player.gd")
	_player = player_script.new()
	_player.name = "Player"
	add_child(_player)
	# Start room is at origin — place player slightly above floor
	_player.global_position = Vector3(0, 1.0, 0)
	_player._spawn_pos      = Vector3(0, 1.0, 0)

	# Freeze physics until the dungeon floor collision is ready
	_player.set_physics_process(false)
	var timer := get_tree().create_timer(1.0)
	timer.timeout.connect(func(): _player.set_physics_process(true))

	# Stats so HUD and movement work
	var stats := preload("res://stats.gd").new()
	add_child(stats)
	_player.set_stats(stats)

	# HUD
	var hud := preload("res://hud.gd").new()
	add_child(hud)
	hud.set_player(_player)
	hud.set_stats(stats)
	_player.set_hud(hud)

	# Stats screen (I key)
	var stats_screen := preload("res://stats_screen.gd").new()
	add_child(stats_screen)
	stats_screen.set_stats(stats)
	_player.set_stats_screen(stats_screen)

	# Inventory + screens
	var inventory := preload("res://inventory.gd").new()
	add_child(inventory)
	_player.set_inventory(inventory)

	var inventory_screen := preload("res://inventory_screen.gd").new()
	add_child(inventory_screen)
	inventory_screen.set_inventory(inventory)
	inventory_screen.set_stats_screen(stats_screen)
	inventory_screen.set_player(_player)
	_player.set_inventory_screen(inventory_screen)

	var loot_screen := preload("res://loot_screen.gd").new()
	add_child(loot_screen)
	loot_screen.set_inventory(inventory)
	_player.set_loot_screen(loot_screen)

	# Death screen — in the dungeon, dying sends you back to the overworld
	var death_screen := preload("res://death_screen.gd").new()
	add_child(death_screen)
	_player.set_death_screen(death_screen)
	# Override: respawn request exits to the overworld at last known position
	death_screen.respawn_requested.connect(_on_dungeon_respawn)

func _on_dungeon_respawn() -> void:
	GameState.exit_dungeon()

func _process(_delta: float) -> void:
	if _player == null or _exit_door == null:
		return
	# Don't allow interaction in freecam
	if _player.get("freecam") == true:
		_prompt_label.text = ""
		_can_exit = false
		return
	_can_exit = _looking_at_exit()
	_prompt_label.text = "[E] Exit" if _can_exit else ""

func _looking_at_exit() -> bool:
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
		if node.has_meta("is_exit_door"):
			return true
		node = node.get_parent()
	return false

func _input(event: InputEvent) -> void:
	# Exit only by looking at the door and pressing E
	if event is InputEventKey and event.pressed and event.keycode == KEY_E:
		if _can_exit:
			GameState.exit_dungeon()

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode      = Environment.BG_COLOR
	env.background_color     = Color(0.05, 0.05, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color  = Color(0.3, 0.3, 0.4)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func _setup_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	sun.light_energy     = 1.2
	sun.shadow_enabled   = true
	add_child(sun)
