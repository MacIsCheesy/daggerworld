extends Node3D

const MOVE_SPEED   : float = 300.0
const SPRINT_MULT  : float = 0.05
const SENSITIVITY  : float = 0.003

var cam   : Camera3D
var pitch : float = -25.0
var yaw   : float = 0.0

func _ready() -> void:
	_setup_environment()
	_setup_sun()
	_setup_camera()
	
	var gen := WorldGenerator.new()
	gen.name = "WorldGenerator"
	gen.map_image_path = "res://assets/maps/world_map.png"
	gen.seed = 1337
	add_child(gen)
	
	# Pass reference directly to TreeSpawner
	var spawner := $TreeSpawner
	if spawner:
		spawner.set_wg(gen)
	
	var foliage := $FoliageSpawner
	if foliage:
		foliage.set_wg(gen)
	
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
func _setup_world() -> void:
	var gen := WorldGenerator.new()
	gen.map_image_path = "res://assets/maps/world_map.png"
	gen.seed = 1337  # change this for different terrain elevation
	add_child(gen)

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode    = Environment.BG_COLOR
	env.background_color   = Color(0.52, 0.70, 0.88)   # sky blue
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color  = Color(0.42, 0.50, 0.62) # cool blue-grey fill
	env.ambient_light_energy = 0.35

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func _setup_sun() -> void:
	var sun := DirectionalLight3D.new()
	# Late afternoon: low from the southwest, warm golden tone
	sun.rotation_degrees = Vector3(-38.0, -55.0, 0.0)
	sun.light_color      = Color(0.997, 0.913, 0.571, 1.0)
	sun.light_energy     = 1.5
	sun.shadow_enabled   = true
	add_child(sun)

func _setup_camera() -> void:
	cam = Camera3D.new()
	cam.far = 8000.0
	cam.look_at_from_position(
		Vector3(200.0, 120.0, 200.0),
		Vector3(400.0,   0.0, 400.0),
		Vector3.UP)
	add_child(cam)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		yaw   -= event.relative.x * SENSITIVITY * (180.0 / PI)
		pitch -= event.relative.y * SENSITIVITY * (180.0 / PI)
		pitch  = clamp(pitch, -89.0, 89.0)
		cam.rotation_degrees = Vector3(pitch, yaw, 0.0)
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _process(delta: float) -> void:
	var speed := MOVE_SPEED * (SPRINT_MULT if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	var dir   := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): dir -= cam.global_transform.basis.z
	if Input.is_key_pressed(KEY_S): dir += cam.global_transform.basis.z
	if Input.is_key_pressed(KEY_A): dir -= cam.global_transform.basis.x
	if Input.is_key_pressed(KEY_D): dir += cam.global_transform.basis.x
	if Input.is_key_pressed(KEY_E): dir += Vector3.UP
	if Input.is_key_pressed(KEY_Q): dir -= Vector3.UP
	if dir.length_squared() > 0.0:
		cam.position += dir.normalized() * speed * delta
