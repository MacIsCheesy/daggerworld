extends StaticBody3D

# A lootable corpse. Created when an enemy dies. Holds a small amount of
# potion loot and can be looted via raycast + E.

var _loot : Dictionary = {
	"potion_health":  0,
	"potion_stamina": 0,
}
var _coins : int = 0

func setup(mesh: Mesh, mesh_y_offset: float, tilt_right: bool, tex: Texture2D = null) -> void:
	# Visual mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = Vector3(0, mesh_y_offset, 0)
	mi.rotation_degrees.y = 90.0
	# Re-apply the animal texture so the corpse isn't an untextured grey shape
	if tex != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mi.material_override = mat
	add_child(mi)

	# Collision so the loot raycast can hit it
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 1.4
	col.shape = cap
	col.position = Vector3(0, 0.5, 0)
	add_child(col)

	set_meta("is_corpse", true)
	add_to_group("corpses")

	# Random potion loot: 0-3 of each
	_loot["potion_health"]  = randi_range(0, 3)
	_loot["potion_stamina"] = randi_range(0, 3)
	# Coins: 5-20
	_coins = randi_range(5, 20)

	# Tilt onto its side with a short visible animation
	var dir : float = 90.0 if tilt_right else -90.0
	var tween := create_tween()
	tween.tween_property(mi, "rotation_degrees:x", dir, 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func get_loot() -> Dictionary:
	return _loot

func get_coins() -> int:
	return _coins

func take_coins() -> int:
	var c : int = _coins
	_coins = 0
	return c

func take_loot(id: String, amount: int) -> int:
	if not _loot.has(id): return 0
	var available : int = _loot[id]
	var taken : int = min(available, amount)
	_loot[id] -= taken
	return taken

func consume() -> void:
	# Called when fully looted — remove the corpse
	queue_free()
