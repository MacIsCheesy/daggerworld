extends Node3D

const PROXIMITY_RADIUS : float = 3.0
const VISION_RANGE     : float = 100.0
const VISION_HALF_ANGLE: float = 135.0  # 270 degree cone

const WANDER_SPEED : float = 1.2
const FLEE_SPEED   : float = 9.0
const GROUP_RADIUS : float = 10.0
const FLEE_DURATION: float = 8.0

enum State { WANDER, FLEE }
var state : State = State.WANDER

var group_center   : Vector3 = Vector3.ZERO
var _player        : Node3D  = null
var _wg            : Node3D  = null
var _wander_target : Vector3 = Vector3.ZERO
var _wander_timer  : float   = 0.0
var _flee_timer    : float   = 0.0
var _rng           := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_pick_wander_target()

func setup(gc: Vector3, wg: Node3D) -> void:
	group_center = gc
	_wg          = wg

func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return

	_snap_to_terrain()

	if _can_detect_player():
		state       = State.FLEE
		_flee_timer = FLEE_DURATION
	elif _flee_timer > 0.0:
		_flee_timer -= delta
		state = State.FLEE
	else:
		state = State.WANDER

	match state:
		State.WANDER: _do_wander(delta)
		State.FLEE:   _do_flee(delta)

const GROUND_OFFSET : float = 0.0  # increase if deer floats, decrease if buried

func _snap_to_terrain() -> void:
	if _wg == null: return
	var wx   : float = global_position.x
	var wz   : float = global_position.z
	var step : float = 1.0

	global_position.y = _wg.get_height_at(wx, wz) + GROUND_OFFSET

	# Sample neighbouring heights to get slope
	var hl : float = _wg.get_height_at(wx - step, wz)
	var hr : float = _wg.get_height_at(wx + step, wz)
	var hf : float = _wg.get_height_at(wx, wz - step)
	var hb : float = _wg.get_height_at(wx, wz + step)

	# Slope angles — tilt forward/back and left/right independently
	# rotation.y is preserved because we only set x and z here
	var pitch : float = atan2(hb - hf, 2.0 * step)  # tilt forward/back
	var roll  : float = atan2(hl - hr, 2.0 * step)  # tilt left/right
	rotation.x = -pitch
	rotation.z = -roll
		
func _can_detect_player() -> bool:
	if _player == null: return false
	var to_player : Vector3 = _player.global_position - global_position
	var dist      : float   = to_player.length()
	if dist <= PROXIMITY_RADIUS: return true
	if dist > VISION_RANGE: return false
	var fwd_xz : Vector3 = Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	var dir_xz : Vector3 = Vector3(to_player.x, 0, to_player.z).normalized()
	return rad_to_deg(acos(clamp(fwd_xz.dot(dir_xz), -1.0, 1.0))) <= VISION_HALF_ANGLE

func _do_wander(delta: float) -> void:
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_pick_wander_target()
	var diff : Vector3 = _wander_target - global_position
	diff.y = 0.0
	if diff.length() < 0.5:
		_pick_wander_target()
		return
	var dir := diff.normalized()
	global_position += dir * WANDER_SPEED * delta
	_face_dir(dir, delta)

func _do_flee(delta: float) -> void:
	var away : Vector3 = global_position - _player.global_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
	away = away.normalized()
	global_position += away * FLEE_SPEED * delta
	_face_dir(away, delta)

func _pick_wander_target() -> void:
	_wander_timer = _rng.randf_range(2.0, 6.0)
	var angle := _rng.randf() * TAU
	var dist  := _rng.randf_range(0.5, GROUP_RADIUS * 0.8)
	_wander_target = group_center + Vector3(cos(angle) * dist, 0, sin(angle) * dist)

func _face_dir(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.001: return
	var target_yaw : float = atan2(dir.x, dir.z)
	var diff       : float = fmod(target_yaw - rotation.y + PI, TAU) - PI
	rotation.y += diff * min(1.0, 10.0 * delta)
