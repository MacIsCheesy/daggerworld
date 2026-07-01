extends Camera3D

const SPEED  : float = 20.0
const SPRINT : float = 4.0
const SENS   : float = 0.003

var pitch : float = -45.0
var yaw   : float = 0.0

func _ready() -> void:
	position = Vector3(0, 1.5, 0)
	rotation_degrees = Vector3(0, 0, 0)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		yaw   -= event.relative.x * SENS * (180.0 / PI)
		pitch -= event.relative.y * SENS * (180.0 / PI)
		pitch  = clamp(pitch, -89.0, 89.0)
		rotation_degrees = Vector3(pitch, yaw, 0.0)
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _process(delta: float) -> void:
	var speed : float = SPEED * (SPRINT if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	var dir   := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): dir -= global_transform.basis.z
	if Input.is_key_pressed(KEY_S): dir += global_transform.basis.z
	if Input.is_key_pressed(KEY_A): dir -= global_transform.basis.x
	if Input.is_key_pressed(KEY_D): dir += global_transform.basis.x
	if Input.is_key_pressed(KEY_E): dir += Vector3.UP
	if Input.is_key_pressed(KEY_Q): dir -= Vector3.UP
	if dir.length_squared() > 0.0:
		position += dir.normalized() * speed * delta
