extends CharacterBody3D

# ---------------------------------------------------------------------------
# Config
# ---------------------------------------------------------------------------
var enemy_type : String = "wolf"
var _mesh_node : MeshInstance3D = null

# Per-type stats: [max_hp, attack_damage]
const ENEMY_STATS : Dictionary = {
	"wolf": { "hp": 10.0, "damage": 4.0 },
	"boar": { "hp": 15.0, "damage": 6.0 },
}

# ---------------------------------------------------------------------------
# Movement / behavior tuning
# ---------------------------------------------------------------------------
const WANDER_SPEED    : float = 2.0
const CHASE_SPEED     : float = 4.5
const WANDER_DIST_MIN : float = 1.0
const WANDER_DIST_MAX : float = 5.0
const WANDER_TIME_MIN : float = 2.0
const WANDER_TIME_MAX : float = 5.0
const STOP_TIME_MIN   : float = 1.0
const STOP_TIME_MAX   : float = 4.0
const GRAVITY         : float = 20.0
const MESH_FACE_FIX   : float = 0.0

# Detection
const PROXIMITY_RADIUS : float = 3.0
const VISION_RANGE     : float = 18.0   # dungeons are tight, shorter than overworld
const VISION_HALF_ANGLE: float = 70.0
const LOSE_RANGE       : float = 25.0   # give up chasing past this

# Attack
const ATTACK_RANGE    : float = 1.6
const ATTACK_COOLDOWN : float = 1.0

const MESH_Y_OFFSETS : Dictionary = {
	"wolf": 0.5,
	"boar": 0.0,
}

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------
enum State { WANDER, STOP, CHASE, ATTACK }
var state          : State   = State.STOP
var _timer         : float   = 0.0
var _wander_target : Vector3 = Vector3.ZERO
var _spawn_origin  : Vector3 = Vector3.ZERO
var _rng           := RandomNumberGenerator.new()

# Combat
var _max_hp        : float = 10.0
var _hp            : float = 10.0
var _attack_damage : float = 4.0
var _attack_timer  : float = 0.0
var _health_bar    : Node3D = null
var _player        : Node3D = null
var _dead          : bool   = false

# ---------------------------------------------------------------------------
func _ready() -> void:
	_rng.randomize()
	_spawn_origin = global_position
	_timer        = _rng.randf_range(STOP_TIME_MIN, STOP_TIME_MAX)
	state         = State.STOP
	add_to_group("enemies")

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.2
	col.shape = cap
	col.position = Vector3(0, 0.6, 0)
	add_child(col)

func setup(mesh: Mesh, type: String) -> void:
	enemy_type = type
	var stats : Dictionary = ENEMY_STATS.get(type, { "hp": 10.0, "damage": 4.0 })
	_max_hp        = stats["hp"]
	_hp            = _max_hp
	_attack_damage = stats["damage"]

	_mesh_node = MeshInstance3D.new()
	_mesh_node.mesh = mesh
	var y_off : float = MESH_Y_OFFSETS.get(type, 0.0)
	_mesh_node.position = Vector3(0, y_off, 0)
	_mesh_node.rotation_degrees.y = 90.0 + MESH_FACE_FIX
	add_child(_mesh_node)

	# Health bar
	_health_bar = preload("res://health_bar.gd").new()
	add_child(_health_bar)
	_health_bar.setup(_max_hp)

# ---------------------------------------------------------------------------
# Called by the player's sword hit
# ---------------------------------------------------------------------------
func take_damage(amount: float) -> void:
	if _dead: return
	_hp = max(0.0, _hp - amount)
	if _health_bar:
		_health_bar.take_damage_visual(_hp)
	# Aggro on hit
	if _player != null:
		state = State.CHASE
	if _hp <= 0.0:
		_die()

func _die() -> void:
	_dead = true
	_spawn_corpse()
	queue_free()

func _spawn_corpse() -> void:
	if _mesh_node == null or _mesh_node.mesh == null:
		return
	var corpse_script := preload("res://corpse.gd")
	var corpse : StaticBody3D = corpse_script.new()
	get_parent().add_child(corpse)
	corpse.global_position = global_position
	corpse.rotation = rotation
	var y_off : float = MESH_Y_OFFSETS.get(enemy_type, 0.0)
	var tilt_right : bool = (randi() % 2) == 0
	var tex := load("res://addons/Animals/wild_animals_map.png") as Texture2D
	corpse.call_deferred("setup", _mesh_node.mesh, y_off, tilt_right, tex)

# ---------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if _dead: return
	_timer -= delta
	_attack_timer = maxf(0.0, _attack_timer - delta)

	if _player == null:
		_player = get_tree().get_first_node_in_group("player")

	# Gravity
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	# Detection — can flip into CHASE from any non-attack state
	if _player != null and state != State.ATTACK:
		if _can_detect_player():
			if state != State.CHASE:
				print("[DungeonEnemy] %s detected player, chasing!" % enemy_type)
			state = State.CHASE

	match state:
		State.STOP:   _do_stop()
		State.WANDER: _do_wander(delta)
		State.CHASE:  _do_chase(delta)
		State.ATTACK: _do_attack(delta)

	move_and_slide()

# ---------------------------------------------------------------------------
func _do_stop() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if _timer <= 0.0:
		_pick_wander_target()
		state  = State.WANDER
		_timer = _rng.randf_range(WANDER_TIME_MIN, WANDER_TIME_MAX)

func _do_wander(delta: float) -> void:
	var diff : Vector3 = _wander_target - global_position
	diff.y = 0.0
	if diff.length() < 0.3 or _timer <= 0.0:
		state  = State.STOP
		_timer = _rng.randf_range(STOP_TIME_MIN, STOP_TIME_MAX)
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		var dir := diff.normalized()
		velocity.x = dir.x * WANDER_SPEED
		velocity.z = dir.z * WANDER_SPEED
		_face_dir(dir, delta)

func _do_chase(delta: float) -> void:
	if _player == null:
		state = State.STOP
		return
	var to_player : Vector3 = _player.global_position - global_position
	var dist      : float   = to_player.length()

	# Lost the player
	if dist > LOSE_RANGE:
		state  = State.STOP
		_timer = _rng.randf_range(STOP_TIME_MIN, STOP_TIME_MAX)
		return

	# Close enough to attack
	if dist <= ATTACK_RANGE:
		state = State.ATTACK
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var dir : Vector3 = Vector3(to_player.x, 0, to_player.z).normalized()
	velocity.x = dir.x * CHASE_SPEED
	velocity.z = dir.z * CHASE_SPEED
	_face_dir(dir, delta)

func _do_attack(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if _player == null:
		state = State.STOP
		return
	var to_player : Vector3 = _player.global_position - global_position
	var dist      : float   = to_player.length()

	# Player moved away — resume chase
	if dist > ATTACK_RANGE * 1.3:
		state = State.CHASE
		return

	# Face the player
	var dir : Vector3 = Vector3(to_player.x, 0, to_player.z).normalized()
	_face_dir(dir, delta)

	# Bite on cooldown
	if _attack_timer <= 0.0:
		_attack_timer = ATTACK_COOLDOWN
		if _player.has_method("enemy_attack"):
			_player.enemy_attack(_attack_damage)

# ---------------------------------------------------------------------------
func _can_detect_player() -> bool:
	if _player == null: return false
	var to_player : Vector3 = _player.global_position - global_position
	var dist      : float   = to_player.length()
	if dist <= PROXIMITY_RADIUS: return true
	if dist > VISION_RANGE: return false
	var fwd_xz : Vector3 = Vector3(sin(rotation.y), 0, cos(rotation.y))
	var dir_xz : Vector3 = Vector3(to_player.x, 0, to_player.z).normalized()
	return rad_to_deg(acos(clamp(fwd_xz.dot(dir_xz), -1.0, 1.0))) <= VISION_HALF_ANGLE

func _pick_wander_target() -> void:
	var angle : float = _rng.randf() * TAU
	var dist  : float = _rng.randf_range(WANDER_DIST_MIN, WANDER_DIST_MAX)
	_wander_target = _spawn_origin + Vector3(cos(angle) * dist, 0, sin(angle) * dist)

func _face_dir(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.001: return
	var target_yaw : float = atan2(dir.x, dir.z)
	var diff       : float = fmod(target_yaw - rotation.y + PI, TAU) - PI
	rotation.y += diff * min(1.0, 10.0 * delta)
