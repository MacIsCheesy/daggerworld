extends Node3D

func _ready() -> void:
	_setup_environment()
	_setup_sun()

	var gen := WorldGenerator.new()
	gen.name           = "WorldGenerator"
	gen.map_image_path = "res://assets/maps/world_map.png"
	gen.seed           = 1337
	add_child(gen)

	# Loading screen first so signal exists before we connect
	var loading := preload("res://loading_screen.gd").new()
	add_child(loading)
	loading.set_wg(gen)

	# Stats system
	var stats := preload("res://stats.gd").new()
	add_child(stats)

	# Spawners
	var spawner := $TreeSpawner
	if spawner:
		spawner.set_wg(gen)

	var foliage := $FoliageSpawner
	if foliage:
		foliage.set_wg(gen)

	var rocks := $RockSpawner
	if rocks:
		rocks.set_wg(gen)

	var animals := $AnimalSpawner
	if animals:
		animals.set_wg(gen)

	# Player
	var player := $Player
	player.global_position = Vector3(900.0, 30.0, 900.0)
	player._spawn_pos      = Vector3(900.0, 30.0, 900.0)
	player.set_wg(gen)
	player.set_stats(stats)
	player.set_physics_process(false)
	loading.world_loaded.connect(func(): player.set_physics_process(true))

	# HUD
	var hud := preload("res://hud.gd").new()
	add_child(hud)
	hud.set_player(player)
	hud.set_stats(stats)
	player.set_hud(hud)

	# Stats screen (I key)
	var stats_screen := preload("res://stats_screen.gd").new()
	add_child(stats_screen)
	stats_screen.set_stats(stats)
	player.set_stats_screen(stats_screen)

	# Death screen
	var death_screen := preload("res://death_screen.gd").new()
	add_child(death_screen)
	player.set_death_screen(death_screen)

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode      = Environment.BG_COLOR
	env.background_color     = Color(0.52, 0.70, 0.88)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color  = Color(0.42, 0.50, 0.62)
	env.ambient_light_energy = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func _setup_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -55.0, 0.0)
	sun.light_color      = Color(0.997, 0.913, 0.571, 1.0)
	sun.light_energy     = 1.5
	sun.shadow_enabled   = true
	add_child(sun)
