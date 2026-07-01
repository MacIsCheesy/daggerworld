extends CanvasLayer

# Trade screen. Left: player's sellable items (unequipped swords 20c,
# potions 5c each). Right: trader's wares (health/stamina potions 20c each,
# unlimited stock).

const SWORD_SELL    : int = 20
const POTION_SELL   : int = 5
const POTION_BUY    : int = 20

var _inventory : Node = null
var _is_open   : bool = false

var _panel       : ColorRect = null
var _sell_list   : VBoxContainer = null
var _buy_list    : VBoxContainer = null
var _coins_label : Label = null

func _ready() -> void:
	layer        = 27
	visible      = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func set_inventory(inv: Node) -> void:
	_inventory = inv

# ---------------------------------------------------------------------------
func open_trade() -> void:
	_is_open = true
	visible  = true
	Engine.time_scale = 0.0
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_refresh()

func close_trade() -> void:
	_is_open = false
	visible  = false
	Engine.time_scale = 1.0
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

# ---------------------------------------------------------------------------
func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color         = Color(0, 0, 0, 0.6)
	dim.anchor_right  = 1.0
	dim.anchor_bottom = 1.0
	add_child(dim)

	_panel = ColorRect.new()
	_panel.color         = Color(0.05, 0.05, 0.08, 0.97)
	_panel.anchor_left   = 0.1
	_panel.anchor_right  = 0.9
	_panel.anchor_top    = 0.08
	_panel.anchor_bottom = 0.92
	add_child(_panel)

	var title := Label.new()
	title.text                 = "TRADE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_left          = 0.0
	title.anchor_right         = 1.0
	title.offset_top           = 12.0
	title.offset_bottom        = 44.0
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6))
	_panel.add_child(title)

	_coins_label = Label.new()
	_coins_label.text                 = "Coins: 0"
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_coins_label.anchor_left          = 0.5
	_coins_label.anchor_right         = 1.0
	_coins_label.offset_top           = 14.0
	_coins_label.offset_bottom        = 40.0
	_coins_label.offset_right         = -16.0
	_coins_label.add_theme_font_size_override("font_size", 16)
	_coins_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	_panel.add_child(_coins_label)

	# ── LEFT: Sell ──────────────────────────────────────────────────────────
	var sell_title := Label.new()
	sell_title.text          = "SELL"
	sell_title.anchor_left   = 0.0
	sell_title.offset_left   = 16.0
	sell_title.offset_top    = 52.0
	sell_title.offset_bottom = 76.0
	sell_title.add_theme_font_size_override("font_size", 14)
	sell_title.add_theme_color_override("font_color", Color(0.7, 0.85, 0.7))
	_panel.add_child(sell_title)

	var sell_scroll := ScrollContainer.new()
	sell_scroll.anchor_left   = 0.0
	sell_scroll.anchor_right  = 0.5
	sell_scroll.anchor_top    = 0.0
	sell_scroll.anchor_bottom = 1.0
	sell_scroll.offset_left   = 16.0
	sell_scroll.offset_right  = -8.0
	sell_scroll.offset_top    = 82.0
	sell_scroll.offset_bottom = -70.0
	_panel.add_child(sell_scroll)

	_sell_list = VBoxContainer.new()
	_sell_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_scroll.add_child(_sell_list)

	# ── Vertical divider ────────────────────────────────────────────────────
	var vdiv := ColorRect.new()
	vdiv.color         = Color(0.3, 0.3, 0.3, 0.5)
	vdiv.anchor_left   = 0.5
	vdiv.anchor_right  = 0.5
	vdiv.anchor_top    = 0.0
	vdiv.anchor_bottom = 1.0
	vdiv.offset_left   = -1.0
	vdiv.offset_right  =  1.0
	vdiv.offset_top    =  52.0
	vdiv.offset_bottom = -60.0
	_panel.add_child(vdiv)

	# ── RIGHT: Buy ──────────────────────────────────────────────────────────
	var buy_title := Label.new()
	buy_title.text          = "BUY"
	buy_title.anchor_left   = 0.5
	buy_title.offset_left   = 16.0
	buy_title.offset_top    = 52.0
	buy_title.offset_bottom = 76.0
	buy_title.add_theme_font_size_override("font_size", 14)
	buy_title.add_theme_color_override("font_color", Color(0.7, 0.85, 0.7))
	_panel.add_child(buy_title)

	var buy_scroll := ScrollContainer.new()
	buy_scroll.anchor_left   = 0.5
	buy_scroll.anchor_right  = 1.0
	buy_scroll.anchor_top    = 0.0
	buy_scroll.anchor_bottom = 1.0
	buy_scroll.offset_left   = 16.0
	buy_scroll.offset_right  = -16.0
	buy_scroll.offset_top    = 82.0
	buy_scroll.offset_bottom = -70.0
	_panel.add_child(buy_scroll)

	_buy_list = VBoxContainer.new()
	_buy_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_scroll.add_child(_buy_list)

	# ── Close button ────────────────────────────────────────────────────────
	var close := _make_btn("Close", Color(0.3, 0.15, 0.10))
	close.anchor_left   = 0.35
	close.anchor_right  = 0.65
	close.anchor_top    = 1.0
	close.anchor_bottom = 1.0
	close.offset_top    = -56.0
	close.offset_bottom = -16.0
	close.pressed.connect(close_trade)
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

func _make_row(text: String, btn_label: String, btn_color: Color, cb: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var lbl := Label.new()
	lbl.text = text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(lbl)

	var btn := _make_btn(btn_label, btn_color)
	btn.custom_minimum_size = Vector2(90, 30)
	btn.pressed.connect(cb)
	row.add_child(btn)

	_row_added = row
	return row

var _row_added : HBoxContainer = null

# ---------------------------------------------------------------------------
func _refresh() -> void:
	if _inventory == null:
		return
	_coins_label.text = "Coins: %d" % _inventory.coins

	# ── SELL side: unequipped swords + potions ──────────────────────────────
	for child in _sell_list.get_children():
		child.queue_free()

	var equipped_weapon = _inventory.get_equipped("weapon")
	for item in _inventory.items:
		if item == equipped_weapon:
			continue
		if item.type == "weapon":
			var row := _make_row(
				"%s  [Dmg %d]" % [item.name, item.damage],
				"Sell %dc" % SWORD_SELL,
				Color(0.15, 0.30, 0.18),
				func(): _sell_sword(item))
			_sell_list.add_child(row)
		elif item.type == "potion":
			var row := _make_row(
				"%s  x%d" % [item.name, item.count],
				"Sell %dc" % POTION_SELL,
				Color(0.15, 0.30, 0.18),
				func(): _sell_potion(item))
			_sell_list.add_child(row)

	if _sell_list.get_child_count() == 0:
		var empty := Label.new()
		empty.text = "(nothing to sell)"
		empty.add_theme_color_override("font_color", Color(0.45, 0.45, 0.45))
		empty.add_theme_font_size_override("font_size", 13)
		_sell_list.add_child(empty)

	# ── BUY side: trader's potions (unlimited) ──────────────────────────────
	for child in _buy_list.get_children():
		child.queue_free()

	var hp_row := _make_row(
		"Health Potion  (+20 HP)",
		"Buy %dc" % POTION_BUY,
		Color(0.30, 0.20, 0.10),
		func(): _buy_potion("potion_health"))
	_buy_list.add_child(hp_row)

	var sp_row := _make_row(
		"Stamina Potion  (+20 ST)",
		"Buy %dc" % POTION_BUY,
		Color(0.30, 0.20, 0.10),
		func(): _buy_potion("potion_stamina"))
	_buy_list.add_child(sp_row)

# ---------------------------------------------------------------------------
func _sell_sword(item) -> void:
	if _inventory.get_equipped("weapon") == item:
		return  # safety: never sell equipped
	_inventory.items.erase(item)
	_inventory.add_coins(SWORD_SELL)
	_refresh()

func _sell_potion(item) -> void:
	if item.count <= 0:
		return
	item.count -= 1
	if item.count <= 0:
		_inventory.items.erase(item)
	_inventory.add_coins(POTION_SELL)
	_refresh()

func _buy_potion(id: String) -> void:
	if not _inventory.spend_coins(POTION_BUY):
		return  # not enough money
	_inventory.add_potion(id, 1)
	_refresh()
