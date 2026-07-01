extends Node

# ---------------------------------------------------------------------------
# Persistent state carried between the overworld and dungeon scenes
# Registered as an autoload singleton named "GameState"
# ---------------------------------------------------------------------------

# Seed of the dungeon to generate when entering one
var dungeon_seed : int = 0

# Where to place the player when returning to the overworld
var return_position : Vector3 = Vector3.ZERO
var has_return_position : bool = false

# Seeds of dungeons the player has entered and exited (discovered)
var discovered_dungeons : Dictionary = {}

func mark_discovered(seed: int) -> void:
	discovered_dungeons[seed] = true

func is_discovered(seed: int) -> bool:
	return discovered_dungeons.get(seed, false)

# Scene paths
const OVERWORLD_SCENE : String = "res://node_3d.tscn"
const DUNGEON_SCENE   : String = "res://dungeon.tscn"

func enter_dungeon(seed: int, from_position: Vector3) -> void:
	dungeon_seed        = seed
	return_position     = from_position
	has_return_position = true
	mark_discovered(seed)   # entering counts as discovering it
	get_tree().change_scene_to_file(DUNGEON_SCENE)

func exit_dungeon() -> void:
	get_tree().change_scene_to_file(OVERWORLD_SCENE)
