extends CharacterBody3D

const WALK_SPEED         : float = 10.0
const SPRINT_SPEED       : float = 20.0
const JUMP_VELOCITY      : float = 6.0
const GRAVITY            : float = 20.0
const MOUSE_SENS         : float = 0.003
const FREECAM_LIFT       : float = 8.0
const FREECAM_LIFT_SPEED : float = 6.0
const FREECAM_SPEED      : float = 60.0
const FREECAM_SPRINT     : float = 4.0

const SWORD_MESH_PATH    : String = "res://addons/Weapons/fbx/_sword_7.fbx"
const SWORD_TEX_PATH     : String = "res://addons/Weapons/fbx/Texture_MAp_sword.png"

const SFX_UNSHEATHE : String = "res://addons/sounds/Weapon_Unsheathing.wav"
const SFX_SHEATHE   : String = "res://addons/sounds/Weapon_Sheathing.wav"
const SFX_SWING     : String = "res://addons/sounds/Weapon_Swing.wav"
const SFX_HIT       : String = "res://addons/sounds/Hit.wav"

# Sword rest position — moved further right
const SWORD_REST_POS     : Vector3 = Vector3(0.75, -0.55, -0.6)
const SWORD_REST_ROT     : Vector3 = Vector3(-10.0, 100.0, 0.0)

# Unsheathe: sword starts below screen and rises to rest
const SWORD_SHEATHE_POS  : Vector3 = Vector3(0.75, -1.8, -0.6)
const SWORD_SHEATHE_ROT  : Vector3 = Vector3(40.0, 100.0, 0.0)
const UNSHEATHE_DURATION : float   = 0.35

# Swing: deeper slash — comes from high right, sweeps down and across to low left
const SWORD_WINDUP_POS   : Vector3 = Vector3(0.9, -0.1, -0.55)
const SWORD_WINDUP_ROT   : Vector3 = Vector3(-40.0, 80.0, 30.0)
const SWORD_SWING_POS    : Vector3 = Vector3(-0.45, -0.85, -0.45)
const SWORD_SWING_ROT    : Vector3 = Vector3(55.0, 140.0, -70.0)
const WINDUP_DURATION    : float   = 0.10
const SWING_DURATION     : float   = 0.16
const RETURN_DURATION    : float   = 0.30

var camera    : Camera3D         = null
var col_shape : CollisionShape3D = null
var _wg           : Node             = null
var _hud          : Node             = null
var _stats        : Node             = null
var _stats_screen : Node             = null

var _last_pos      : Vector3 = Vector3.ZERO
var _dist_accum    : float   = 0.0
var _fall_start_y  : float   = 0.0
var _is_falling    : bool    = false
var _dead          : bool    = false
var _spawn_pos     : Vector3 = Vector3.ZERO
var _death_screen  : Node    = null
var _inventory       : Node    = null
var _inventory_screen: Node    = null
var _loot_screen     : Node    = null
var _map_screen      : Node    = null
var _loot_prompt     : Label   = null

const FALL_MIN_HEIGHT  : float = 6.0
const FALL_MIN_DAMAGE  : float = 20.0
const FALL_MAX_HEIGHT  : float = 25.0
const FALL_MAX_DAMAGE  : float = 100.0

# ── Hurt effect tuning ────────────────────────────────────────────────────
const HURT_ALPHA_PER_DAMAGE : float = 0.006
const HURT_ALPHA_MAX        : float = 0.55
const HURT_FADE_SPEED       : float = 2.5
const SHAKE_INTENSITY_PER_DAMAGE : float = 0.004
const SHAKE_MAX             : float = 0.06
const SHAKE_DECAY           : float = 8.0
# ─────────────────────────────────────────────────────────────────────────

const SFX_HURT_PATHS : Array[String] = [
	"res://addons/sounds/hurt1.wav",
	"res://addons/sounds/hurt2.wav",
	"res://addons/sounds/hurt3.wav",
	"res://addons/sounds/hurt4.wav",
	"res://addons/sounds/hurt5.wav",
]
const SFX_DEATH_PATH : String = "res://addons/sounds/Death.wav"

var _hurt_overlay    : ColorRect = null
var _hurt_alpha      : float     = 0.0
var _shake_intensity : float     = 0.0
var _shake_offset    : Vector3   = Vector3.ZERO
var _sfx_hurt        : AudioStreamPlayer = null

var pitch          : float   = 0.0
var yaw            : float   = 0.0
var freecam        : bool    = false
var freecam_pos    : Vector3 = Vector3.ZERO
var freecam_target : Vector3 = Vector3.ZERO

var sword_node     : MeshInstance3D  = null
var sword_sheathed : bool            = true
var sword_swinging : bool            = false
var sword_animating: bool            = false
var _sfx           : AudioStreamPlayer = null
var _sword_busy    : bool            = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("player")

	# Collide with every physics layer so dungeon and overworld floors both work
	collision_layer = 0xFFFFFFFF
	collision_mask  = 0xFFFFFFFF

	col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 2.0
	col_shape.shape = cap
	col_shape.position = Vector3(0, 1.0, 0)
	add_child(col_shape)

	camera = Camera3D.new()
	camera.position = Vector3(0, 1.7, 0)
	camera.far = 8000.0
	camera.make_current()
	add_child(camera)

	_setup_sword()

	_sfx = AudioStreamPlayer.new()
	add_child(_sfx)
	_last_pos  = global_position
	_spawn_pos = global_position

	_sfx_hurt = AudioStreamPlayer.new()
	add_child(_sfx_hurt)

	var hurt_layer := CanvasLayer.new()
	hurt_layer.layer = 8
	add_child(hurt_layer)
	_hurt_overlay               = ColorRect.new()
	_hurt_overlay.color         = Color(1.0, 0.0, 0.0, 0.0)
	_hurt_overlay.anchor_right  = 1.0
	_hurt_overlay.anchor_bottom = 1.0
	_hurt_overlay.mouse_filter  = Control.MOUSE_FILTER_IGNORE
	hurt_layer.add_child(_hurt_overlay)

	# Loot prompt label
	var prompt_layer := CanvasLayer.new()
	prompt_layer.layer = 9
	add_child(prompt_layer)
	_loot_prompt = Label.new()
	_loot_prompt.text                 = ""
	_loot_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loot_prompt.anchor_left          = 0.0
	_loot_prompt.anchor_right         = 1.0
	_loot_prompt.anchor_top           = 0.58
	_loot_prompt.anchor_bottom        = 0.58
	_loot_prompt.add_theme_font_size_override("font_size", 22)
	_loot_prompt.add_theme_color_override("font_color", Color.WHITE)
	_loot_prompt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_loot_prompt.add_theme_constant_override("shadow_offset_x", 2)
	_loot_prompt.add_theme_constant_override("shadow_offset_y", 2)
	prompt_layer.add_child(_loot_prompt)

	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _setup_sword() -> void:
	# Create the sword holder node empty — the actual blade mesh is loaded
	# from whatever weapon is equipped when the player draws it.
	sword_node = MeshInstance3D.new()
	sword_node.position = SWORD_REST_POS
	sword_node.rotation_degrees = SWORD_REST_ROT
	sword_node.visible = false
	camera.add_child(sword_node)

func _load_sword_mesh(mesh_path: String) -> void:
	# Swap the blade mesh to match the given weapon path.
	var packed := load(mesh_path) as PackedScene
	if not packed:
		push_warning("[Player] Could not load sword: " + mesh_path)
		return
	var inst := packed.instantiate()
	var mi   := _find_mesh_instance(inst)
	if mi == null or mi.mesh == null:
		push_warning("[Player] No mesh in sword FBX: " + mesh_path)
		inst.queue_free()
		return
	var tex := load(SWORD_TEX_PATH) as Texture2D
	if tex:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		for s in mi.mesh.get_surface_count():
			mi.mesh.surface_set_material(s, mat)
	sword_node.mesh = mi.mesh
	inst.queue_free()

func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var r := _find_mesh_instance(child)
		if r:
			return r
	return null

func set_wg(wg : Node) -> void:
	_wg = wg

func set_hud(hud : Node) -> void:
	_hud = hud

func set_stats(stats : Node) -> void:
	_stats = stats

func set_stats_screen(ss : Node) -> void:
	_stats_screen = ss

func set_death_screen(ds : Node) -> void:
	_death_screen = ds
	_death_screen.respawn_requested.connect(_on_respawn)

func set_inventory(inv : Node) -> void:
	_inventory = inv

func set_inventory_screen(inv_screen : Node) -> void:
	_inventory_screen = inv_screen

func set_loot_screen(ls : Node) -> void:
	_loot_screen = ls

func set_map_screen(ms : Node) -> void:
	_map_screen = ms

# True when any full-screen menu is open — used to block sword swings
func _any_menu_open() -> bool:
	if _stats_screen and _stats_screen._is_open: return true
	if _inventory_screen and _inventory_screen._is_open: return true
	if _map_screen and _map_screen._is_open: return true
	if _loot_screen and _loot_screen._is_open: return true
	return false

func _weapon_equipped() -> bool:
	# If no inventory wired, default to allowing the sword (back-compat)
	if _inventory == null:
		return true
	if "equipped" in _inventory:
		return _inventory.equipped.get("weapon", null) != null
	return true

func _input(event: InputEvent) -> void:
	var stats_open : bool = _stats_screen != null and _stats_screen._is_open

	if not stats_open and event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		yaw   -= event.relative.x * MOUSE_SENS * (180.0 / PI)
		pitch -= event.relative.y * MOUSE_SENS * (180.0 / PI)
		pitch  = clamp(pitch, -89.0, 89.0)
		if freecam:
			camera.rotation_degrees = Vector3(pitch, yaw, 0.0)
		else:
			rotation_degrees.y = yaw
			camera.rotation_degrees.x = pitch

	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_K:
			_toggle_freecam()
		elif event.keycode == KEY_R and not freecam and not _sword_busy:
			# Only allow unsheathing if a weapon is equipped (or already drawn, to sheathe)
			if not sword_sheathed or _weapon_equipped():
				_toggle_sheathe()
		elif event.keycode == KEY_I:
			if _stats_screen:
				_stats_screen.toggle()
				if _stats_screen._is_open:
					Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
				else:
					Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		elif event.keycode == KEY_TAB:
			if _inventory_screen:
				_inventory_screen.toggle()
				if _inventory_screen._is_open:
					Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
				else:
					Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		elif event.keycode == KEY_M:
			if _map_screen:
				_map_screen.toggle()
				if _map_screen._is_open:
					Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
				else:
					Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		elif event.keycode == KEY_ESCAPE:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		elif event.keycode == KEY_E and not freecam:
			_try_loot_corpse()

	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and not freecam and not sword_sheathed and not _sword_busy \
			and not _any_menu_open():
		if _hud == null or _hud.on_swing():
			_swing_sword()

func _play_sfx(path: String) -> void:
	var stream := load(path) as AudioStream
	if stream:
		_sfx.stream = stream
		_sfx.play()

func _check_busy_done() -> void:
	if not sword_animating and not sword_swinging:
		_sword_busy = false

func _toggle_sheathe() -> void:
	if sword_node == null:
		return
	sword_sheathed  = !sword_sheathed
	_sword_busy     = true
	sword_animating = true

	if not sword_sheathed:
		# Load the currently equipped weapon's mesh before drawing
		var weapon = null
		if _inventory and "equipped" in _inventory:
			weapon = _inventory.equipped.get("weapon", null)
		if weapon != null and weapon.mesh_path != "":
			_load_sword_mesh(weapon.mesh_path)

		_play_sfx(SFX_UNSHEATHE)
		sword_node.position       = SWORD_SHEATHE_POS
		sword_node.rotation_degrees = SWORD_SHEATHE_ROT
		sword_node.visible        = true

		var tween := create_tween()
		tween.set_trans(Tween.TRANS_QUINT)
		tween.set_ease(Tween.EASE_OUT)
		tween.tween_property(sword_node, "position",
			SWORD_REST_POS, UNSHEATHE_DURATION)
		tween.parallel().tween_property(sword_node, "rotation_degrees",
			SWORD_REST_ROT, UNSHEATHE_DURATION)
		tween.finished.connect(func():
			sword_animating = false
			_check_busy_done())
	else:
		_play_sfx(SFX_SHEATHE)
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_QUINT)
		tween.set_ease(Tween.EASE_IN)
		tween.tween_property(sword_node, "position",
			SWORD_SHEATHE_POS, UNSHEATHE_DURATION)
		tween.parallel().tween_property(sword_node, "rotation_degrees",
			SWORD_SHEATHE_ROT, UNSHEATHE_DURATION)
		tween.finished.connect(func():
			sword_node.visible = false
			sword_animating    = false
			_check_busy_done())

func _swing_sword() -> void:
	if sword_node == null or _sword_busy:
		return
	sword_swinging = true
	_sword_busy    = true

	_play_sfx(SFX_SWING)

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)

	tween.tween_property(sword_node, "position",
		SWORD_WINDUP_POS, WINDUP_DURATION)
	tween.parallel().tween_property(sword_node, "rotation_degrees",
		SWORD_WINDUP_ROT, WINDUP_DURATION)

	# Register the hit right as the slash begins (after windup)
	tween.tween_callback(_do_sword_hit)

	tween.tween_property(sword_node, "position",
		SWORD_SWING_POS, SWING_DURATION) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(sword_node, "rotation_degrees",
		SWORD_SWING_ROT, SWING_DURATION) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)

	tween.tween_property(sword_node, "position",
		SWORD_REST_POS, RETURN_DURATION) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(sword_node, "rotation_degrees",
		SWORD_REST_ROT, RETURN_DURATION) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	tween.finished.connect(func():
		sword_swinging = false
		_check_busy_done())

const SWORD_RANGE      : float = 2.5   # how far the sword reaches
const SWORD_BASE_DAMAGE : float = 2.0  # base added to the equipped sword's damage

func _do_sword_hit() -> void:
	# Raycast forward from camera; damage the first enemy within range
	var space := get_world_3d().direct_space_state
	var from  : Vector3 = camera.global_position
	var to    : Vector3 = from - camera.global_transform.basis.z * SWORD_RANGE
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	query.collide_with_bodies = true
	query.collide_with_areas  = true
	query.collision_mask      = 0xFFFFFFFF
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return

	# Walk up from the collider to find an enemy/animal with take_damage
	var node : Node = hit["collider"]
	while node != null:
		if node.has_method("take_damage"):
			node.take_damage(_sword_damage())
			_play_sfx(SFX_HIT)
			return
		node = node.get_parent()

func _sword_damage() -> float:
	# Base damage comes from the equipped sword; strength adds on top.
	var weapon_dmg : float = 0.0
	if _inventory and "equipped" in _inventory:
		var weapon = _inventory.equipped.get("weapon", null)
		if weapon != null:
			weapon_dmg = float(weapon.damage)
	var str_level : int = 1
	if _stats and "strength_level" in _stats:
		str_level = _stats.strength_level
	# base 2 + the sword's own damage + strength scaling
	return SWORD_BASE_DAMAGE + weapon_dmg + float(str_level - 1) * 2.0

# Called by enemies when they attack the player
func enemy_attack(amount: float) -> void:
	_take_damage(amount)

# Potion healing
func heal_health(amount: float) -> void:
	if _hud == null: return
	var max_hp : float = 100.0 + (_stats.bonus_health if _stats else 0.0)
	_hud.health = min(max_hp, _hud.health + amount)

func heal_stamina(amount: float) -> void:
	if _hud == null: return
	var max_st : float = 100.0 + (_stats.bonus_stamina if _stats else 0.0)
	_hud.stamina = min(max_st, _hud.stamina + amount)

const LOOT_RANGE : float = 3.0

func _corpse_in_view() -> Node:
	var space := get_world_3d().direct_space_state
	var from  : Vector3 = camera.global_position
	var to    : Vector3 = from - camera.global_transform.basis.z * LOOT_RANGE
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	query.collision_mask = 0xFFFFFFFF
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return null
	var node : Node = hit["collider"]
	while node != null:
		if node.has_meta("is_corpse"):
			return node
		node = node.get_parent()
	return null

func _update_loot_prompt() -> void:
	if _loot_prompt == null: return
	if freecam or _any_menu_open():
		_loot_prompt.text = ""
		return
	var corpse := _corpse_in_view()
	_loot_prompt.text = "[E] Loot Corpse" if corpse != null else ""

func _try_loot_corpse() -> void:
	if _loot_screen == null:
		return
	var corpse := _corpse_in_view()
	if corpse != null:
		_loot_screen.open_loot(corpse)

func _toggle_freecam() -> void:
	freecam = !freecam
	if freecam:
		freecam_pos    = camera.global_position
		freecam_target = freecam_pos + Vector3(0, FREECAM_LIFT, 0)
		camera.rotation_degrees = Vector3(pitch, yaw, 0.0)
		var root           := get_parent()
		var saved          := camera.global_transform
		remove_child(camera)
		root.add_child(camera)
		camera.global_transform = saved
	else:
		global_position = Vector3(freecam_pos.x, freecam_pos.y - 1.7, freecam_pos.z)
		var root := get_parent()
		root.remove_child(camera)
		add_child(camera)
		camera.position         = Vector3(0, 1.7, 0)
		camera.rotation_degrees = Vector3(pitch, 0.0, 0.0)
		rotation_degrees.y      = yaw

func _physics_process(delta: float) -> void:
	if _wg:
		var gp  : Vector3 = global_position
		var fwd : Vector3 = -camera.global_transform.basis.z
		_wg.set_camera_position(gp.x, gp.y, gp.z, fwd.x, fwd.y, fwd.z)

	if _hurt_alpha > 0.0:
		_hurt_alpha = maxf(0.0, _hurt_alpha - HURT_FADE_SPEED * delta)
		_hurt_overlay.color = Color(1.0, 0.0, 0.0, _hurt_alpha)

	if _shake_intensity > 0.0:
		_shake_intensity = maxf(0.0, _shake_intensity - SHAKE_DECAY * delta * _shake_intensity)
		_shake_offset = Vector3(
			randf_range(-_shake_intensity, _shake_intensity),
			randf_range(-_shake_intensity, _shake_intensity),
			0.0)
		camera.position = Vector3(0, 1.7, 0) + _shake_offset
	elif camera.position != Vector3(0, 1.7, 0):
		camera.position = Vector3(0, 1.7, 0)

	if freecam:
		_process_freecam(delta)
	else:
		_process_player(delta)

	_update_loot_prompt()

func _process_player(delta: float) -> void:
	if _dead:
		return

	var was_on_floor : bool = is_on_floor()

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
		if not _is_falling:
			_is_falling   = true
			_fall_start_y = global_position.y
	else:
		if _is_falling:
			_is_falling        = false
			var fall_dist : float = _fall_start_y - global_position.y
			if fall_dist >= FALL_MIN_HEIGHT:
				var t      : float = clampf((fall_dist - FALL_MIN_HEIGHT) / (FALL_MAX_HEIGHT - FALL_MIN_HEIGHT), 0.0, 1.0)
				var damage : float = FALL_MIN_DAMAGE + t * (FALL_MAX_DAMAGE - FALL_MIN_DAMAGE)
				_take_damage(damage)
		velocity.y = 0.0

	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var walk   : float = _stats.walk_speed   if _stats else WALK_SPEED
	var sprint : float = _stats.sprint_speed if _stats else SPRINT_SPEED
	var can_run : bool = (_hud == null or _hud.can_sprint())
	var speed  : float = sprint if (Input.is_key_pressed(KEY_SHIFT) and can_run) else walk

	var forward : Vector3 = -global_transform.basis.z
	var right   : Vector3 =  global_transform.basis.x
	forward.y = 0.0
	right.y   = 0.0
	forward   = forward.normalized()
	right     = right.normalized()

	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): dir += forward
	if Input.is_key_pressed(KEY_S): dir -= forward
	if Input.is_key_pressed(KEY_A): dir -= right
	if Input.is_key_pressed(KEY_D): dir += right

	if dir.length_squared() > 0.0:
		velocity.x = dir.normalized().x * speed
		velocity.z = dir.normalized().z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 8.0 * delta)

	move_and_slide()

	if _stats and is_on_floor():
		var moved : float = global_position.distance_to(_last_pos)
		if moved > 0.0:
			_stats.add_distance(moved)
	_last_pos = global_position

func _take_damage(amount: float) -> void:
	if _hud == null: return
	_hud.health = max(0.0, _hud.health - amount)

	_hurt_alpha = minf(_hurt_alpha + amount * HURT_ALPHA_PER_DAMAGE, HURT_ALPHA_MAX)
	_shake_intensity = minf(_shake_intensity + amount * SHAKE_INTENSITY_PER_DAMAGE, SHAKE_MAX)

	var path : String = SFX_HURT_PATHS[randi() % SFX_HURT_PATHS.size()]
	var stream := load(path) as AudioStream
	if stream:
		_sfx_hurt.stream = stream
		_sfx_hurt.play()

	if _hud.health <= 0.0:
		_die()

func _die() -> void:
	_dead = true
	var stream := load(SFX_DEATH_PATH) as AudioStream
	if stream:
		_sfx_hurt.stream = stream
		_sfx_hurt.play()
	if _death_screen:
		_death_screen.show_death(_spawn_pos)

func _on_respawn() -> void:
	_dead            = false
	_is_falling      = false
	_hurt_alpha      = 0.0
	_shake_intensity = 0.0
	_hurt_overlay.color = Color(1.0, 0.0, 0.0, 0.0)
	camera.position  = Vector3(0, 1.7, 0)
	global_position  = _spawn_pos
	velocity         = Vector3.ZERO
	if _hud:
		var max_hp : float = 100.0 + (_stats.bonus_health  if _stats else 0.0)
		_hud.health  = max_hp
		_hud.stamina = 100.0 + (_stats.bonus_stamina if _stats else 0.0)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _process_freecam(delta: float) -> void:
	freecam_pos = freecam_pos.lerp(freecam_target, FREECAM_LIFT_SPEED * delta)
	camera.global_position = freecam_pos

	var speed : float  = FREECAM_SPEED * (FREECAM_SPRINT if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	var dir   := Vector3.ZERO
	var basis := camera.global_transform.basis

	if Input.is_key_pressed(KEY_W): dir -= basis.z
	if Input.is_key_pressed(KEY_S): dir += basis.z
	if Input.is_key_pressed(KEY_A): dir -= basis.x
	if Input.is_key_pressed(KEY_D): dir += basis.x
	if Input.is_key_pressed(KEY_E): dir += Vector3.UP
	if Input.is_key_pressed(KEY_Q): dir -= Vector3.UP

	if dir.length_squared() > 0.0:
		freecam_pos    += dir.normalized() * speed * delta
		freecam_target  = freecam_pos
