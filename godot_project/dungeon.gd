extends Node3D

var _player : CharacterBody3D = null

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

func _input(event: InputEvent) -> void:
	# K returns to the overworld at the tower we entered from
	if event is InputEventKey and event.pressed and event.keycode == KEY_O:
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
