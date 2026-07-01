extends Node

# ---------------------------------------------------------------------------
# Item definition
# ---------------------------------------------------------------------------
class Item:
	var id       : String = ""
	var name     : String = ""
	var type     : String = ""   # "weapon", "shield", "head", "chest", "potion", "misc"
	var mesh_path: String = ""
	var tex_path : String = ""
	var description: String = ""
	var damage   : int    = 0    # weapon damage (0 for non-weapons)
	var heal_health  : int = 0   # potion: health restored
	var heal_stamina : int = 0   # potion: stamina restored
	var count    : int    = 1    # stack size (potions stack)

	func _init(p_id: String, p_name: String, p_type: String,
			   p_desc: String = "", p_mesh: String = "", p_tex: String = "",
			   p_damage: int = 0, p_heal_h: int = 0, p_heal_s: int = 0,
			   p_count: int = 1) -> void:
		id          = p_id
		name        = p_name
		type        = p_type
		description = p_desc
		mesh_path   = p_mesh
		tex_path    = p_tex
		damage      = p_damage
		heal_health  = p_heal_h
		heal_stamina = p_heal_s
		count        = p_count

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

# Player money
var coins : int = 1000

func add_coins(amount: int) -> void:
	coins += amount

func spend_coins(amount: int) -> bool:
	if coins < amount:
		return false
	coins -= amount
	return true

# ---------------------------------------------------------------------------
func _ready() -> void:
	# All swords, each with a fixed damage value (assigned once, not random per launch).
	# sword number : damage (1-20)
	var sword_damage : Dictionary = {
		2: 7,   3: 14,  4: 3,   5: 19,  6: 11,
		7: 6,   8: 20,  9: 2,   10: 15, 11: 9,
		12: 17, 13: 5,  14: 12, 15: 1,  16: 18,
		17: 8,  18: 13, 19: 4,  20: 16, 21: 10,
		22: 19, 23: 6,  24: 11,
	}

	const TEX := "res://addons/Weapons/fbx/Texture_MAp_sword.png"
	for n in range(2, 25):
		var dmg : int = sword_damage.get(n, 5)
		var sword := Item.new(
			"sword_%d" % n,
			"Sword %d" % n,
			"weapon",
			"A blade of unknown make. Damage: %d." % dmg,
			"res://addons/Weapons/fbx/_sword_%d.fbx" % n,
			TEX,
			dmg
		)
		items.append(sword)

	# Starting potions — 10 of each, stacked
	var hp_potion := Item.new(
		"potion_health", "Health Potion", "potion",
		"Restores 20 health.", "", "", 0, 20, 0, 10)
	items.append(hp_potion)

	var sp_potion := Item.new(
		"potion_stamina", "Stamina Potion", "potion",
		"Restores 20 stamina.", "", "", 0, 0, 20, 10)
	items.append(sp_potion)

# ---------------------------------------------------------------------------
# Add potions to a stack (used for looting). Merges into existing stack if present.
func add_potion(id: String, amount: int) -> void:
	for it in items:
		if it.id == id:
			it.count += amount
			return
	# Not present — create a fresh stack from a template
	if id == "potion_health":
		items.append(Item.new("potion_health", "Health Potion", "potion",
			"Restores 20 health.", "", "", 0, 20, 0, amount))
	elif id == "potion_stamina":
		items.append(Item.new("potion_stamina", "Stamina Potion", "potion",
			"Restores 20 stamina.", "", "", 0, 0, 20, amount))

# Consume one potion from a stack; returns the Item (for its heal values) or null
func use_potion(item) -> bool:
	if item == null or item.type != "potion" or item.count <= 0:
		return false
	item.count -= 1
	if item.count <= 0:
		items.erase(item)
	return true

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
