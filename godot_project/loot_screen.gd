extends CanvasLayer

# Loot screen for corpses. Shows potions inside a corpse with individual
# "Take" buttons and a "Take All" button. Closing or emptying it can free
# the corpse.

var _inventory : Node = null
var _is_open   : bool = false
var _corpse    : Node = null   # the corpse being looted
var _panel     : ColorRect = null
var _list      : VBoxContainer = null

func _ready() -> void:
	layer        = 26
	visible      = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func set_inventory(inv: Node) -> void:
	_inventory = inv

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color         = Color(0, 0, 0, 0.55)
	dim.anchor_right  = 1.0
	dim.anchor_bottom = 1.0
	add_child(dim)

	_panel = ColorRect.new()
	_panel.color         = Color(0.05, 0.05, 0.08, 0.97)
	_panel.anchor_left   = 0.3
	_panel.anchor_right  = 0.7
	_panel.anchor_top    = 0.25
	_panel.anchor_bottom = 0.75
	add_child(_panel)

	var title := Label.new()
	title.text                 = "LOOT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_left          = 0.0
	title.anchor_right         = 1.0
	title.offset_top           = 12.0
	title.offset_bottom        = 44.0
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6))
	_panel.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.anchor_left   = 0.0
	scroll.anchor_right  = 1.0
	scroll.anchor_top    = 0.0
	scroll.anchor_bottom = 1.0
	scroll.offset_left   = 16.0
	scroll.offset_right  = -16.0
	scroll.offset_top    = 52.0
	scroll.offset_bottom = -100.0
	_panel.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var take_all := _make_btn("Take All", Color(0.15, 0.35, 0.15))
	take_all.anchor_left   = 0.0
	take_all.anchor_right  = 0.5
	take_all.anchor_top    = 1.0
	take_all.anchor_bottom = 1.0
	take_all.offset_left   = 16.0
	take_all.offset_right  = -4.0
	take_all.offset_top    = -84.0
	take_all.offset_bottom = -52.0
	take_all.pressed.connect(_on_take_all)
	_panel.add_child(take_all)

	var close := _make_btn("Close", Color(0.3, 0.15, 0.10))
	close.anchor_left   = 0.5
	close.anchor_right  = 1.0
	close.anchor_top    = 1.0
	close.anchor_bottom = 1.0
	close.offset_left   = 4.0
	close.offset_right  = -16.0
	close.offset_top    = -84.0
	close.offset_bottom = -52.0
	close.pressed.connect(close_loot)
	_panel.add_child(close)

func _make_btn(text: String, color: Color) -> Button:
	var sty := StyleBoxFlat.new()
	sty.bg_color = color
	sty.corner_radius_top_left = 4
	sty.corner_radius_top_right = 4
	sty.corner_radius_bottom_left = 4
	sty.corner_radius_bottom_right = 4
	var btn := Button.new()
	btn.text = text
	btn.add_theme_stylebox_override("normal",  sty)
	btn.add_theme_stylebox_override("hover",   sty)
	btn.add_theme_stylebox_override("pressed", sty)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", 14)
	return btn

# ---------------------------------------------------------------------------
func open_loot(corpse: Node) -> void:
	_corpse  = corpse
	_is_open = true
	visible  = true
	Engine.time_scale = 0.0
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_refresh()

func close_loot() -> void:
	_is_open = false
	visible  = false
	_corpse  = null
	Engine.time_scale = 1.0
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()

	if _corpse == null:
		return

	var loot : Dictionary = _corpse.get_loot()   # { "potion_health": n, "potion_stamina": n }
	var any : bool = false

	# Coins row
	var coins : int = _corpse.get_coins()
	if coins > 0:
		any = true
		_add_coin_row(coins)

	for id in loot.keys():
		var amount : int = loot[id]
		if amount <= 0: continue
		any = true
		_add_loot_row(id, amount)

	if not any:
		# Nothing left — remove the corpse and close
		if _corpse.has_method("consume"):
			_corpse.consume()
		close_loot()

func _add_coin_row(amount: int) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var lbl := Label.new()
	lbl.text = "Coins  x%d" % amount
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	row.add_child(lbl)

	var take := _make_btn("Take", Color(0.35, 0.30, 0.10))
	take.custom_minimum_size = Vector2(80, 32)
	take.pressed.connect(_on_take_coins)
	row.add_child(take)

	_list.add_child(row)

func _on_take_coins() -> void:
	if _corpse == null or _inventory == null: return
	var c : int = _corpse.take_coins()
	if c > 0:
		_inventory.add_coins(c)
	_refresh()

func _add_loot_row(id: String, amount: int) -> void:
	var pretty : String = "Health Potion" if id == "potion_health" else "Stamina Potion"

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var lbl := Label.new()
	lbl.text = "%s  x%d" % [pretty, amount]
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(lbl)

	var take := _make_btn("Take", Color(0.15, 0.30, 0.18))
	take.custom_minimum_size = Vector2(80, 32)
	take.pressed.connect(func(): _on_take_one(id))
	row.add_child(take)

	_list.add_child(row)

func _on_take_one(id: String) -> void:
	if _corpse == null or _inventory == null: return
	var taken : int = _corpse.take_loot(id, 1)
	if taken > 0:
		_inventory.add_potion(id, taken)
	_refresh()

func _on_take_all() -> void:
	if _corpse == null or _inventory == null: return
	# Coins
	var c : int = _corpse.take_coins()
	if c > 0:
		_inventory.add_coins(c)
	# Potions
	var loot : Dictionary = _corpse.get_loot()
	for id in loot.keys():
		var amount : int = loot[id]
		if amount > 0:
			var taken : int = _corpse.take_loot(id, amount)
			if taken > 0:
				_inventory.add_potion(id, taken)
	_refresh()
