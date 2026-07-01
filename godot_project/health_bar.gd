extends Node3D

# Floating health bar shown above an animal when damaged.
# Uses a MeshInstance3D quad pair (background + fill) with unshaded material.

const BAR_WIDTH    : float = 1.2
const BAR_HEIGHT   : float = 0.18
const FADE_DELAY   : float = 3.0
const FADE_SPEED   : float = 2.0
const Y_OFFSET     : float = 2.5

var _bg_mesh   : MeshInstance3D = null
var _fill_mesh : MeshInstance3D = null
var _bg_mat    : StandardMaterial3D = null
var _fill_mat  : StandardMaterial3D = null
var _max_hp    : float = 10.0
var _cur_hp    : float = 10.0
var _alpha     : float = 0.0
var _fade_timer: float = 0.0

func setup(max_hp: float) -> void:
	_max_hp = max_hp
	_cur_hp = max_hp
	position = Vector3(0, Y_OFFSET, 0)

	_bg_mesh   = _make_quad(Color(0.1, 0.0, 0.0), BAR_WIDTH, BAR_HEIGHT)
	_bg_mat    = _bg_mesh.get_surface_override_material(0)
	add_child(_bg_mesh)

	_fill_mesh = _make_quad(Color(0.95, 0.15, 0.15), BAR_WIDTH, BAR_HEIGHT)
	_fill_mat  = _fill_mesh.get_surface_override_material(0)
	_fill_mesh.position = Vector3(0, 0, 0.01)
	add_child(_fill_mesh)

	_set_alpha(0.0)

func _make_quad(color: Color, w: float, h: float) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(w, h)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh

	var mat := StandardMaterial3D.new()
	mat.albedo_color           = color
	mat.shading_mode           = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency           = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode         = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale   = true
	mat.no_depth_test          = true
	mat.cull_mode              = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.set_surface_override_material(0, mat)
	return mi

func take_damage_visual(cur_hp: float) -> void:
	_cur_hp     = cur_hp
	_alpha      = 1.0
	_fade_timer = FADE_DELAY
	_update_fill()
	_set_alpha(1.0)

func _update_fill() -> void:
	if _fill_mesh == null: return
	var ratio : float = clampf(_cur_hp / _max_hp, 0.0, 1.0)
	_fill_mesh.scale.x = ratio
	_fill_mesh.position.x = -(1.0 - ratio) * (BAR_WIDTH * 0.5)

func _set_alpha(a: float) -> void:
	if _bg_mat:
		var c := _bg_mat.albedo_color
		c.a = a
		_bg_mat.albedo_color = c
	if _fill_mat:
		var c := _fill_mat.albedo_color
		c.a = a
		_fill_mat.albedo_color = c

func _process(delta: float) -> void:
	if _alpha <= 0.0:
		return
	_fade_timer -= delta
	if _fade_timer <= 0.0:
		_alpha = maxf(0.0, _alpha - FADE_SPEED * delta)
	_set_alpha(_alpha)
