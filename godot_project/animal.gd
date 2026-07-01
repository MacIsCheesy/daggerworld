extends Node3D

# ---------------------------------------------------------------------------
# Detection tuning
# ---------------------------------------------------------------------------
const PROXIMITY_RADIUS : float = 3.0    # always triggers regardless of facing
const VISION_RANGE     : float = 100.0  # max distance for cone detection

# Overridden per type
var vision_angle_deg   : float = 180.0  # half-angle in degrees (so 180 = full 360 cone)
var group_radius       : float = 5.0    # max wander distance from group center
var flee_speed         : float = 6.0    # units per second when fleeing
var wander_speed       : float = 1.5    # units per second when wandering

# ---------------------------------------------------------------------------
# State machine
# ---------------------------------------------------------------------------
enum State { WANDER, ALERT, FLEE }
var state : State = State.WANDER

# ---------------------------------------------------------------------------
# References set by spawner
# ---------------------------------------------------------------------------
var group_center : Vector3 = Vector3.ZERO  # shared reference point for the pack
var _player      : Node3D  = null
var _wg          : Node3D  = null          # for get_height_at

# ---------------------------------------------------------------------------
# Internal
# ---------------------------------------------------------------------------
var _wander_target : Vector3 = Vector3.ZERO
var _wander_timer  : float   = 0.0
var _rng           := RandomNumberGenerator.new()
var _terrain_normal: Vector3 = Vector3.UP

func _ready() -> void:
	_rng.randomize()
	_pick_wander_target()
	# Find player by group name — spawner sets this up
	_player = get_tree().get_first_node_in_group("player")

func setup(gc: Vector3, wg: Node3D) -> void:
	group_center = gc
	_wg          = wg

# ---------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return

	_update_terrain_align()
	_update_state()

	match state:
		State.WANDER: _do_wander(delta)
		State.ALERT:  _do_alert(delta)
		State.FLEE:   _do_flee(delta)

# ---------------------------------------------------------------------------
# Terrain alignment — rotate mesh to match slope normal
# ---------------------------------------------------------------------------
func _update_terrain_align() -> void:
	if _wg == null:
		return
	var wx : float = global_position.x
	var wz : float = global_position.z
	var step : float = 0.5
	var hl   : float = _wg.get_height_at(wx - step, wz)
	var hr   : float = _wg.get_height_at(wx + step, wz)
	var hf   : float = _wg.get_height_at(wx, wz - step)
	var hb   : float = _wg.get_height_at(wx, wz + step)
	_terrain_normal = Vector3(hl - hr, 2.0 * step, hb - hf).normalized()

	# Align the UP direction of this mesh to the terrain normal
	# while keeping the forward direction as close as possible
	var forward : Vector3 = -global_transform.basis.z
	forward = (forward - _terrain_normal * forward.dot(_terrain_normal)).normalized()
	if forward.length_squared() < 0.001:
		forward = Vector3(1, 0, 0)
	var new_basis := Basis(_terrain_normal.cross(forward).normalized(),
						   _terrain_normal,
						   -forward)
	global_transform.basis = new_basis

	# Snap Y to terrain height
	var h : float = _wg.get_height_at(wx, wz)
	global_position.y = h

# ---------------------------------------------------------------------------
# Detection
# ---------------------------------------------------------------------------
func _can_detect_player() -> bool:
	if _player == null:
		return false
	var to_player : Vector3 = _player.global_position - global_position
	var dist      : float   = to_player.length()

	# Proximity — always triggers
	if dist <= PROXIMITY_RADIUS:
		return true

	# Vision cone
	if dist > VISION_RANGE:
		return false
	var forward   : Vector3 = -global_transform.basis.z
	var dir_xz    : Vector3 = Vector3(to_player.x, 0, to_player.z).normalized()
	var fwd_xz    : Vector3 = Vector3(forward.x, 0, forward.z).normalized()
	var dot       : float   = fwd_xz.dot(dir_xz)
	var angle_deg : float   = rad_to_deg(acos(clamp(dot, -1.0, 1.0)))
	return angle_deg <= vision_angle_deg

# ---------------------------------------------------------------------------
# State transitions — overridden by subclasses for custom behaviour
# ---------------------------------------------------------------------------
func _update_state() -> void:
	pass  # implemented per type

func _do_wander(delta: float) -> void:
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_pick_wander_target()

	var diff : Vector3 = _wander_target - global_position
	diff.y = 0.0
	if diff.length() < 0.5:
		_pick_wander_target()
		return

	var dir : Vector3 = diff.normalized()
	global_position += dir * wander_speed * delta
	_face_direction(dir, delta)

func _do_alert(_delta: float) -> void:
	# Default: face player
	var to_player : Vector3 = _player.global_position - global_position
	to_player.y = 0.0
	if to_player.length_squared() > 0.01:
		_face_direction(to_player.normalized(), _delta)

func _do_flee(delta: float) -> void:
	var away : Vector3 = global_position - _player.global_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3(_rng.randf_range(-1,1), 0, _rng.randf_range(-1,1))
	away = away.normalized()

	# Stay within a loose boundary from group center (flee outward, not away forever)
	var new_pos : Vector3 = global_position + away * flee_speed * delta
	global_position = new_pos
	_face_direction(away, delta)

# ---------------------------------------------------------------------------
func _pick_wander_target() -> void:
	_wander_timer = _rng.randf_range(2.0, 5.0)
	var angle : float = _rng.randf() * TAU
	var dist  : float = _rng.randf_range(0.5, group_radius * 0.8)
	_wander_target = group_center + Vector3(cos(angle) * dist, 0, sin(angle) * dist)

func _face_direction(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.001:
		return
	var target_yaw : float = atan2(-dir.x, -dir.z)
	var current_yaw: float = rotation.y
	var diff       : float = fmod(target_yaw - current_yaw + PI, TAU) - PI
	rotation.y += diff * min(1.0, 10.0 * delta)
