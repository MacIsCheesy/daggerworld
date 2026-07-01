extends Node3D

# ---------------------------------------------------------------------------
# Detection
# ---------------------------------------------------------------------------
const PROXIMITY_RADIUS : float = 3.0
const VISION_RANGE     : float = 100.0
const VISION_HALF_ANGLE: float = 90.0   # 180 degree cone

# ---------------------------------------------------------------------------
# Movement
# ---------------------------------------------------------------------------
const WANDER_SPEED : float = 1.8
const GROUP_RADIUS : float = 18.0   # how far from group center the wolf roams

# Wander / stop cycle timing
const WANDER_TIME_MIN : float = 2.0
const WANDER_TIME_MAX : float = 5.0
const STOP_TIME_MIN   : float = 1.0
const STOP_TIME_MAX   : float = 4.0

# Combat — slightly slower than dungeon wolves
const CHASE_SPEED     : float = 3.5
const ATTACK_RANGE    : float = 1.8
const ATTACK_COOLDOWN : float = 1.2
const ATTACK_DAMAGE   : float = 4.0
const LOSE_RANGE      : float = 30.0

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------
enum State { WANDER, STOP, CHASE, ATTACK }
var state : State = State.STOP

var group_center   : Vector3 = Vector3.ZERO
var _player        : Node3D  = null
var _wg            : Node3D  = null
var _wander_target : Vector3 = Vector3.ZERO
var _timer         : float   = 0.0
var _attack_timer  : float   = 0.0
var _rng           := RandomNumberGenerator.new()

const GROUND_OFFSET : float = 0.6  # increase this until wolves sit on ground

# Combat
const MAX_HP : float = 10.0
var _hp         : float = MAX_HP
var _health_bar : Node3D = null
var _dead       : bool   = false

func _ready() -> void:
	_rng.randomize()
	_timer = _rng.randf_range(STOP_TIME_MIN, STOP_TIME_MAX)
	add_to_group("animals")

	# Collision body so the sword raycast can hit this animal
	var body := StaticBody3D.new()
	var col  := CollisionShape3D.new()
	var cap  := CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 1.4
	col.shape = cap
	col.position = Vector3(0, 0.7, 0)
	body.add_child(col)
	add_child(body)

	# Health bar
	_health_bar = preload("res://health_bar.gd").new()
	add_child(_health_bar)
	_health_bar.setup(MAX_HP)

func take_damage(amount: float) -> void:
	if _dead: return
	_hp = max(0.0, _hp - amount)
	if _health_bar:
		_health_bar.take_damage_visual(_hp)
	if _hp <= 0.0:
		_dead = true
		_spawn_corpse()
		queue_free()

func _spawn_corpse() -> void:
	var mi := _find_child_mesh(self)
	if mi == null or mi.mesh == null:
		return
	var corpse_script := preload("res://corpse.gd")
	var corpse : StaticBody3D = corpse_script.new()
	get_parent().add_child(corpse)
	corpse.global_position = global_position
	corpse.rotation = rotation
	var tilt_right : bool = (randi() % 2) == 0
	var tex := load("res://addons/Animals/wild_animals_map.png") as Texture2D
	corpse.call_deferred("setup", mi.mesh, 0.0, tilt_right, tex)

func _find_child_mesh(node: Node) -> MeshInstance3D:
	# Only look at DIRECT children — the animal mesh is a direct child added by
	# the spawner. The health bar's quad meshes are nested deeper, so not
	# recursing avoids grabbing a flat health-bar quad by mistake.
	for c in node.get_children():
		if c is MeshInstance3D:
			return c as MeshInstance3D
	return null

func setup(gc: Vector3, wg: Node3D) -> void:
	group_center = gc
	_wg          = wg

func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return

	_snap_to_terrain()
	_timer -= delta
	_attack_timer = maxf(0.0, _attack_timer - delta)

	# Detection flips into CHASE (unless already attacking)
	if state != State.ATTACK and _can_detect_player():
		state = State.CHASE

	match state:
		State.STOP:   _do_stop()
		State.WANDER: _do_wander(delta)
		State.CHASE:  _do_chase(delta)
		State.ATTACK: _do_attack(delta)

func _do_chase(delta: float) -> void:
	if _player == null:
		state = State.STOP
		return
	var to_player : Vector3 = _player.global_position - global_position
	var dist      : float   = Vector2(to_player.x, to_player.z).length()
	if dist > LOSE_RANGE:
		state  = State.STOP
		_timer = _rng.randf_range(STOP_TIME_MIN, STOP_TIME_MAX)
		return
	if dist <= ATTACK_RANGE:
		state = State.ATTACK
		return
	var dir : Vector3 = Vector3(to_player.x, 0, to_player.z).normalized()
	global_position += dir * CHASE_SPEED * delta
	_apply_separation(delta)
	_face_dir(dir, delta)

const SEP_RADIUS    : float = 2.2
const SEP_STRENGTH  : float = 4.0

func _apply_separation(delta: float) -> void:
	# Hard positional push so animals never settle inside one another.
	var push : Vector3 = Vector3.ZERO
	for other in get_tree().get_nodes_in_group("animals"):
		if other == self or not is_instance_valid(other):
			continue
		var off : Vector3 = global_position - other.global_position
		off.y = 0.0
		var d : float = off.length()
		if d > 0.001 and d < SEP_RADIUS:
			push += off.normalized() * (1.0 - d / SEP_RADIUS)
	if push != Vector3.ZERO:
		global_position += push * SEP_STRENGTH * delta

func _do_attack(delta: float) -> void:
	if _player == null:
		state = State.STOP
		return
	var to_player : Vector3 = _player.global_position - global_position
	var dist      : float   = Vector2(to_player.x, to_player.z).length()
	if dist > ATTACK_RANGE * 1.3:
		state = State.CHASE
		return
	var dir : Vector3 = Vector3(to_player.x, 0, to_player.z).normalized()
	_apply_separation(delta)
	_face_dir(dir, delta)
	if _attack_timer <= 0.0:
		_attack_timer = ATTACK_COOLDOWN
		if _player.has_method("enemy_attack"):
			_player.enemy_attack(ATTACK_DAMAGE)

func _snap_to_terrain() -> void:
	if _wg == null: return
	global_position.y = _wg.get_height_at(global_position.x, global_position.z) + GROUND_OFFSET

func _can_detect_player() -> bool:
	if _player == null: return false
	var to_player : Vector3 = _player.global_position - global_position
	var dist      : float   = to_player.length()
	if dist <= PROXIMITY_RADIUS: return true
	if dist > VISION_RANGE: return false
	var fwd_xz : Vector3 = Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	var dir_xz : Vector3 = Vector3(to_player.x, 0, to_player.z).normalized()
	return rad_to_deg(acos(clamp(fwd_xz.dot(dir_xz), -1.0, 1.0))) <= VISION_HALF_ANGLE

func _do_stop() -> void:
	if _timer <= 0.0:
		_pick_wander_target()
		state  = State.WANDER
		_timer = _rng.randf_range(WANDER_TIME_MIN, WANDER_TIME_MAX)

func _do_wander(delta: float) -> void:
	var diff : Vector3 = _wander_target - global_position
	diff.y = 0.0
	if diff.length() < 0.5 or _timer <= 0.0:
		state  = State.STOP
		_timer = _rng.randf_range(STOP_TIME_MIN, STOP_TIME_MAX)
		return
	var dir := diff.normalized()
	global_position += dir * WANDER_SPEED * delta
	_face_dir(dir, delta)

func _pick_wander_target() -> void:
	var angle := _rng.randf() * TAU
	var dist  := _rng.randf_range(2.0, GROUP_RADIUS)
	_wander_target = group_center + Vector3(cos(angle) * dist, 0, sin(angle) * dist)

func _face_dir(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.001: return
	var target_yaw : float = atan2(dir.x, dir.z)
	var diff       : float = fmod(target_yaw - rotation.y + PI, TAU) - PI
	rotation.y += diff * min(1.0, 10.0 * delta)
