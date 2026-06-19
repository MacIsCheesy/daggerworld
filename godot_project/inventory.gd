extends Node

# ---------------------------------------------------------------------------
# Item definition
# ---------------------------------------------------------------------------
class Item:
	var id       : String = ""
	var name     : String = ""
	var type     : String = ""   # "weapon", "shield", "head", "chest", "legs", "hands", "feet", "misc"
	var mesh_path: String = ""
	var tex_path : String = ""
	var description: String = ""

	func _init(p_id: String, p_name: String, p_type: String,
			   p_desc: String = "", p_mesh: String = "", p_tex: String = "") -> void:
		id          = p_id
		name        = p_name
		type        = p_type
		description = p_desc
		mesh_path   = p_mesh
		tex_path    = p_tex

# ---------------------------------------------------------------------------
# Equipment slots
# ---------------------------------------------------------------------------
var equipped : Dictionary = {
	"head":    null,
	"chest":   null,
	"weapon":  null,
	"shield":  null,
}

# ---------------------------------------------------------------------------
# Inventory list
# ---------------------------------------------------------------------------
var items : Array[Item] = []

# ---------------------------------------------------------------------------
func _ready() -> void:
	# Add the sword as the starting item
	var sword := Item.new(
		"sword_7",
		"Iron Sword",
		"weapon",
		"A simple iron sword. Reliable if not elegant.",
		"res://addons/Weapons/fbx/_sword_7.fbx",
		"res://addons/Weapons/fbx/Texture_MAp_sword.png"
	)
	items.append(sword)

# ---------------------------------------------------------------------------
func equip(item: Item) -> bool:
	if not item.type in equipped:
		return false
	# Put currently equipped item back in inventory
	var current = equipped[item.type]
	if current != null:
		items.append(current)
	equipped[item.type] = item
	items.erase(item)
	return true

func unequip(slot: String) -> bool:
	if equipped[slot] == null:
		return false
	items.append(equipped[slot])
	equipped[slot] = null
	return true

func has_item(id: String) -> bool:
	for item in items:
		if item.id == id:
			return true
	return false

func get_equipped(slot: String) -> Item:
	return equipped.get(slot, null)
