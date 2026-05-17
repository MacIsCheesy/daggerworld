extends Node

# ---------------------------------------------------------------------------
# XP thresholds per level (index 0 = XP needed to go from lvl 1 to 2, etc.)
# ---------------------------------------------------------------------------
const XP_THRESHOLDS : Array[int] = [10, 20, 25, 30, 35, 40, 45, 50, 100]

# ---------------------------------------------------------------------------
# Skill data tables indexed by level (1-10, use level-1 as index)
# ---------------------------------------------------------------------------

# Endurance skill table
# [sprint_drain, sprint_interval, swing_drain, swings_per_cost]
const ENDURANCE_TABLE : Array = [
	[2.0, 0.5,  5.0, 1],  # lvl 1
	[2.0, 0.5,  4.0, 1],  # lvl 2
	[2.0, 1.0,  4.0, 1],  # lvl 3
	[2.0, 1.0,  3.0, 1],  # lvl 4
	[2.0, 1.5,  3.0, 1],  # lvl 5
	[2.0, 1.5,  2.0, 1],  # lvl 6
	[1.0, 1.0,  2.0, 1],  # lvl 7
	[1.0, 1.0,  1.0, 1],  # lvl 8
	[1.0, 1.5,  1.0, 1],  # lvl 9
	[1.0, 2.0,  1.0, 2],  # lvl 10 — 1 point per 2 swings
]

# Speed skill table [walk_speed, sprint_speed]
const SPEED_TABLE : Array = [
	[3.0,  5.0],   # lvl 1
	[3.0,  6.0],   # lvl 2
	[4.0,  6.0],   # lvl 3
	[4.0,  7.0],   # lvl 4
	[5.0,  8.0],   # lvl 5
	[6.0,  8.0],   # lvl 6
	[7.0,  9.0],   # lvl 7
	[8.0, 11.0],   # lvl 8
	[9.0, 13.0],   # lvl 9
	[10.0,15.0],   # lvl 10
]

# ---------------------------------------------------------------------------
# Skill levels and XP
# ---------------------------------------------------------------------------
var endurance_level : int   = 1
var endurance_xp    : float = 0.0

var speed_level     : int   = 1
var speed_xp        : float = 0.0

# Strength and Constitution — levelled by combat (not yet implemented)
var strength_level  : int   = 1
var strength_xp     : float = 0.0

var constitution_level : int   = 1
var constitution_xp    : float = 0.0

# Athletic — levelled by jumping (not yet implemented)
var athletic_level  : int   = 1
var athletic_xp     : float = 0.0

# ---------------------------------------------------------------------------
# Derived stats (recomputed when a skill levels up)
# ---------------------------------------------------------------------------
var walk_speed    : float = 3.0
var sprint_speed  : float = 5.0
var sprint_drain  : float = 2.0
var sprint_interval: float = 0.5   # seconds between sprint drain ticks
var swing_drain   : float = 5.0
var swings_per_cost: int  = 1      # how many swings before stamina is taken

var jump_velocity : float = 6.0

# ---------------------------------------------------------------------------
func _ready() -> void:
	_apply_endurance()
	_apply_speed()

# ---------------------------------------------------------------------------
func add_distance(meters: float) -> void:
	# Speed: 1 XP per 20 meters
	_add_xp("speed", meters / 20.0)
	# Endurance: 1 XP per 10 meters
	_add_xp("endurance", meters / 10.0)

func _add_xp(skill: String, amount: float) -> void:
	match skill:
		"speed":
			if speed_level >= 10: return
			speed_xp += amount
			var threshold : int = XP_THRESHOLDS[speed_level - 1]
			if speed_xp >= threshold:
				speed_xp -= threshold
				speed_level = min(speed_level + 1, 10)
				_apply_speed()
				add_attribute_point()
		"endurance":
			if endurance_level >= 10: return
			endurance_xp += amount
			var threshold : int = XP_THRESHOLDS[endurance_level - 1]
			if endurance_xp >= threshold:
				endurance_xp -= threshold
				endurance_level = min(endurance_level + 1, 10)
				_apply_endurance()
				add_attribute_point()

func _apply_endurance() -> void:
	var row : Array = ENDURANCE_TABLE[endurance_level - 1]
	sprint_drain    = float(row[0])
	sprint_interval = float(row[1])
	swing_drain     = float(row[2])
	swings_per_cost = int(row[3])

func _apply_speed() -> void:
	var row : Array = SPEED_TABLE[speed_level - 1]
	walk_speed   = float(row[0])
	sprint_speed = float(row[1])

# ---------------------------------------------------------------------------
# Attribute points — earned on every skill level-up, spent on base stats
# ---------------------------------------------------------------------------
var attribute_points : int = 0

# Base stat bonuses from attribute allocation (each point = +5 to that stat)
var bonus_health  : float = 0.0
var bonus_stamina : float = 0.0
var bonus_magic   : float = 0.0

func add_attribute_point() -> void:
	attribute_points += 1

func spend_attribute(stat: String, amount: int) -> void:
	# amount is number of attribute points to spend
	if attribute_points < amount:
		return
	attribute_points -= amount
	match stat:
		"health":  bonus_health  += float(amount) * 5.0
		"stamina": bonus_stamina += float(amount) * 5.0
		"magic":   bonus_magic   += float(amount) * 5.0

# ---------------------------------------------------------------------------
func xp_threshold(level: int) -> int:
	if level >= 10: return 100
	return XP_THRESHOLDS[level - 1]
