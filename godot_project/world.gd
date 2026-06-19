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

	# If returning from a dungeon, place the player back next to the tower
	if GameState.has_return_position:
		player.global_position = GameState.return_position + Vector3(0, 2, 3)
		player._spawn_pos      = player.global_position
		GameState.has_return_position = false

	# Tower spawner — dungeon entrances
	var towers := preload("res://tower_spawner.gd").new()
	towers.name = "TowerSpawner"
	add_child(towers)
	towers.set_wg(gen)

	# Tower interaction — door prompt + entering
	var interaction := preload("res://tower_interaction.gd").new()
	player.add_child(interaction)
	interaction.setup(player, player.camera, towers)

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

	# Inventory + inventory screen (Tab key)
	var inventory := preload("res://inventory.gd").new()
	add_child(inventory)
	player.set_inventory(inventory)

	var inventory_screen := preload("res://inventory_screen.gd").new()
	add_child(inventory_screen)
	inventory_screen.set_inventory(inventory)
	inventory_screen.set_stats_screen(stats_screen)
	player.set_inventory_screen(inventory_screen)

	# Death screen
	var death_screen := preload("res://death_screen.gd").new()
	add_child(death_screen)
	player.set_death_screen(death_screen)

func _setup_environment() -> void:
	# Load the HDRI panorama as the sky
	var hdri := load("res://addons/Skybox/autumn_field_puresky_4k.exr") as Texture2D

	var sky_mat := PanoramaSkyMaterial.new()
	if hdri:
		sky_mat.panorama = hdri

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode      = Environment.BG_SKY
	env.sky                  = sky
	# Use the sky itself for ambient lighting and reflections
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Tonemapping for a more natural look
	env.tonemap_mode         = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure     = 0.1

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func _setup_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -55.0, 0.0)
	sun.light_color      = Color(0.997, 0.913, 0.571, 1.0)
	sun.light_energy     = 1.0
	sun.shadow_enabled   = true
	add_child(sun)
