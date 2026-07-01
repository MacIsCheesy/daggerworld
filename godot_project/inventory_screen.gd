extends CanvasLayer

# ---------------------------------------------------------------------------
# External references
# ---------------------------------------------------------------------------
var _inventory    : Node = null
var _stats_screen : Node = null  # reuse existing stats screen for Skills tab
var _player       : Node = null
var _is_open      : bool = false

# ---------------------------------------------------------------------------
# UI nodes
# ---------------------------------------------------------------------------
var _panel          : ColorRect = null
var _equip_labels   : Dictionary = {}   # slot -> Label (equipped item name)
var _inv_items      : VBoxContainer = null
var _inv_scroll     : ScrollContainer = null
var _detail_label   : Label = null
var _selected_item  : Object = null   # currently selected inventory item
var _action_btn_equip  : Button = null
var _action_btn_drop   : Button = null
var _tab_bar        : HBoxContainer = null
var _coins_label    : Label = null

const SLOT_NAMES : Array[String] = ["head", "chest", "weapon", "shield"]
const SLOT_LABELS: Array[String] = ["Head", "Chest", "Weapon", "Shield"]

# ---------------------------------------------------------------------------
func _ready() -> void:
	layer        = 25
	visible      = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func set_inventory(inv: Node) -> void:
	_inventory = inv

func set_stats_screen(ss: Node) -> void:
	_stats_screen = ss

func set_player(p: Node) -> void:
	_player = p

# ---------------------------------------------------------------------------
func toggle() -> void:
	_is_open = !_is_open
	visible  = _is_open
	if _is_open:
		Engine.time_scale = 0.0
		_refresh()
	else:
		Engine.time_scale = 1.0
		_selected_item = null

# ---------------------------------------------------------------------------
func _build_ui() -> void:
	# Dim background
	var dim := ColorRect.new()
	dim.color         = Color(0, 0, 0, 0.55)
	dim.anchor_right  = 1.0
	dim.anchor_bottom = 1.0
	add_child(dim)

	# Main panel
	_panel = ColorRect.new()
	_panel.color         = Color(0.05, 0.05, 0.08, 0.97)
	_panel.anchor_left   = 0.1
	_panel.anchor_right  = 0.9
	_panel.anchor_top    = 0.05
	_panel.anchor_bottom = 0.95
	add_child(_panel)

	# Title
	var title := Label.new()
	title.text                   = "INVENTORY"
	title.horizontal_alignment   = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_left            = 0.0
	title.anchor_right           = 1.0
	title.offset_top             = 12.0
	title.offset_bottom          = 44.0
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6))
	_panel.add_child(title)

	# Coins display (top-right of panel)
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

	# Divider
	var div := _make_divider(0.0, 1.0, 46.0, 48.0)
	_panel.add_child(div)

	# ── LEFT: Equipment ─────────────────────────────────────────────────────
	var equip_title := Label.new()
	equip_title.text             = "EQUIPMENT"
	equip_title.anchor_left      = 0.0
	equip_title.anchor_right     = 0.42
	equip_title.offset_top       = 56.0
	equip_title.offset_bottom    = 80.0
	equip_title.offset_left      = 16.0
	equip_title.add_theme_font_size_override("font_size", 14)
	equip_title.add_theme_color_override("font_color", Color(0.7, 0.85, 0.7))
	_panel.add_child(equip_title)

	var slot_y : float = 88.0
	for i in SLOT_NAMES.size():
		var slot : String = SLOT_NAMES[i]
		var label_name : String = SLOT_LABELS[i]

		var slot_bg := ColorRect.new()
		slot_bg.color         = Color(0.10, 0.10, 0.14, 1.0)
		slot_bg.anchor_left   = 0.0
		slot_bg.anchor_right  = 0.42
		slot_bg.offset_left   = 16.0
		slot_bg.offset_right  = -8.0
		slot_bg.offset_top    = slot_y
		slot_bg.offset_bottom = slot_y + 48.0
		_panel.add_child(slot_bg)

		var slot_title := Label.new()
		slot_title.text          = label_name
		slot_title.offset_left   = 8.0
		slot_title.offset_top    = 4.0
		slot_title.offset_right  = slot_bg.offset_right
		slot_title.offset_bottom = 22.0
		slot_title.add_theme_font_size_override("font_size", 11)
		slot_title.add_theme_color_override("font_color", Color(0.55, 0.55, 0.55))
		slot_bg.add_child(slot_title)

		var slot_item := Label.new()
		slot_item.text          = "— empty —"
		slot_item.offset_left   = 8.0
		slot_item.offset_top    = 22.0
		slot_item.offset_right  = slot_bg.offset_right
		slot_item.offset_bottom = 46.0
		slot_item.add_theme_font_size_override("font_size", 13)
		slot_item.add_theme_color_override("font_color", Color.WHITE)
		slot_bg.add_child(slot_item)

		# Unequip button
		var ubtn := _make_small_btn("x", Color(0.4, 0.12, 0.12))
		ubtn.anchor_right  = 1.0
		ubtn.anchor_left   = 1.0
		ubtn.offset_left   = -36.0
		ubtn.offset_right  = -4.0
		ubtn.offset_top    = 8.0
		ubtn.offset_bottom = 40.0
		ubtn.pressed.connect(func(): _on_unequip(slot))
		slot_bg.add_child(ubtn)

		_equip_labels[slot] = slot_item
		slot_y += 56.0

	# ── Vertical divider ───────────────────────────────────────────────────
	var vdiv := ColorRect.new()
	vdiv.color         = Color(0.3, 0.3, 0.3, 0.5)
	vdiv.anchor_left   = 0.42
	vdiv.anchor_right  = 0.42
	vdiv.anchor_top    = 0.0
	vdiv.anchor_bottom = 1.0
	vdiv.offset_left   = -1.0
	vdiv.offset_right  =  1.0
	vdiv.offset_top    =  48.0
	vdiv.offset_bottom = -48.0
	_panel.add_child(vdiv)

	# ── RIGHT: Inventory list ───────────────────────────────────────────────
	var inv_title := Label.new()
	inv_title.text          = "ITEMS"
	inv_title.anchor_left   = 0.42
	inv_title.anchor_right  = 1.0
	inv_title.offset_left   = 16.0
	inv_title.offset_top    = 56.0
	inv_title.offset_bottom = 80.0
	inv_title.add_theme_font_size_override("font_size", 14)
	inv_title.add_theme_color_override("font_color", Color(0.7, 0.85, 0.7))
	_panel.add_child(inv_title)

	_inv_scroll = ScrollContainer.new()
	_inv_scroll.anchor_left   = 0.42
	_inv_scroll.anchor_right  = 1.0
	_inv_scroll.anchor_top    = 0.0
	_inv_scroll.anchor_bottom = 1.0
	_inv_scroll.offset_left   = 8.0
	_inv_scroll.offset_right  = -8.0
	_inv_scroll.offset_top    = 88.0
	_inv_scroll.offset_bottom = -160.0
	_panel.add_child(_inv_scroll)

	_inv_items = VBoxContainer.new()
	_inv_items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_scroll.add_child(_inv_items)

	# ── Detail + action area ───────────────────────────────────────────────
	_detail_label = Label.new()
	_detail_label.anchor_left   = 0.42
	_detail_label.anchor_right  = 1.0
	_detail_label.anchor_top    = 1.0
	_detail_label.anchor_bottom = 1.0
	_detail_label.offset_left   = 16.0
	_detail_label.offset_right  = -8.0
	_detail_label.offset_top    = -155.0
	_detail_label.offset_bottom = -90.0
	_detail_label.add_theme_font_size_override("font_size", 13)
	_detail_label.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75))
	_detail_label.text = "Select an item to see details."
	_panel.add_child(_detail_label)

	_action_btn_equip = _make_action_btn("Equip", Color(0.15, 0.35, 0.15))
	_action_btn_equip.anchor_left   = 0.42
	_action_btn_equip.anchor_right  = 0.71
	_action_btn_equip.anchor_top    = 1.0
	_action_btn_equip.anchor_bottom = 1.0
	_action_btn_equip.offset_left   = 16.0
	_action_btn_equip.offset_right  = -4.0
	_action_btn_equip.offset_top    = -84.0
	_action_btn_equip.offset_bottom = -52.0
	_action_btn_equip.pressed.connect(_on_equip)
	_action_btn_equip.visible = false
	_panel.add_child(_action_btn_equip)

	_action_btn_drop = _make_action_btn("Drop", Color(0.35, 0.15, 0.10))
	_action_btn_drop.anchor_left   = 0.71
	_action_btn_drop.anchor_right  = 1.0
	_action_btn_drop.anchor_top    = 1.0
	_action_btn_drop.anchor_bottom = 1.0
	_action_btn_drop.offset_left   = 4.0
	_action_btn_drop.offset_right  = -8.0
	_action_btn_drop.offset_top    = -84.0
	_action_btn_drop.offset_bottom = -52.0
	_action_btn_drop.pressed.connect(_on_drop)
	_action_btn_drop.visible = false
	_panel.add_child(_action_btn_drop)

	# ── Tab bar at bottom ──────────────────────────────────────────────────
	var tab_bg := ColorRect.new()
	tab_bg.color         = Color(0.03, 0.03, 0.05, 1.0)
	tab_bg.anchor_left   = 0.0
	tab_bg.anchor_right  = 1.0
	tab_bg.anchor_top    = 1.0
	tab_bg.anchor_bottom = 1.0
	tab_bg.offset_top    = -44.0
	tab_bg.offset_bottom = 0.0
	_panel.add_child(tab_bg)

	_tab_bar = HBoxContainer.new()
	_tab_bar.anchor_right  = 1.0
	_tab_bar.anchor_top    = 0.0
	_tab_bar.anchor_bottom = 1.0
	_tab_bar.offset_left   = 8.0
	_tab_bar.offset_right  = -8.0
	_tab_bar.offset_top    = 4.0
	_tab_bar.offset_bottom = -4.0
	tab_bg.add_child(_tab_bar)

	_add_tab_btn("[Tab] Inventory", true)
	_add_tab_btn("[I] Skills",       false)

# ---------------------------------------------------------------------------
func _add_tab_btn(text: String, active: bool) -> void:
	var btn := Button.new()
	btn.text = text
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sty := StyleBoxFlat.new()
	sty.bg_color = Color(0.15, 0.25, 0.15) if active else Color(0.08, 0.08, 0.12)
	sty.corner_radius_top_left    = 4
	sty.corner_radius_top_right   = 4
	sty.corner_radius_bottom_left = 4
	sty.corner_radius_bottom_right= 4
	btn.add_theme_stylebox_override("normal",  sty)
	btn.add_theme_stylebox_override("hover",   sty)
	btn.add_theme_stylebox_override("pressed", sty)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", 13)
	if not active:
		btn.pressed.connect(_switch_to_skills)
	_tab_bar.add_child(btn)

func _switch_to_skills() -> void:
	# Close inventory, open stats screen
	toggle()
	if _stats_screen:
		_stats_screen.toggle()

# ---------------------------------------------------------------------------
func _make_divider(al: float, ar: float, ot: float, ob: float) -> ColorRect:
	var d := ColorRect.new()
	d.color         = Color(0.3, 0.3, 0.3, 0.5)
	d.anchor_left   = al
	d.anchor_right  = ar
	d.offset_top    = ot
	d.offset_bottom = ob
	return d

func _make_small_btn(text: String, color: Color) -> Button:
	var sty := StyleBoxFlat.new()
	sty.bg_color = color
	var btn := Button.new()
	btn.text = text
	btn.add_theme_stylebox_override("normal",  sty)
	btn.add_theme_stylebox_override("hover",   sty)
	btn.add_theme_stylebox_override("pressed", sty)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", 11)
	return btn

func _make_action_btn(text: String, color: Color) -> Button:
	var sty := StyleBoxFlat.new()
	sty.bg_color                  = color
	sty.corner_radius_top_left    = 4
	sty.corner_radius_top_right   = 4
	sty.corner_radius_bottom_left = 4
	sty.corner_radius_bottom_right= 4
	var btn := Button.new()
	btn.text = text
	btn.add_theme_stylebox_override("normal",  sty)
	btn.add_theme_stylebox_override("hover",   sty)
	btn.add_theme_stylebox_override("pressed", sty)
	btn.add_theme_color_override("font_color",         Color.WHITE)
	btn.add_theme_color_override("font_hover_color",   Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", 14)
	return btn

# ---------------------------------------------------------------------------
func _refresh() -> void:
	if _inventory == null:
		return

	# Coin balance
	if _coins_label:
		_coins_label.text = "Coins: %d" % _inventory.coins

	# Refresh equipment slots
	for slot in SLOT_NAMES:
		var item = _inventory.get_equipped(slot)
		var lbl : Label = _equip_labels[slot]
		lbl.text = item.name if item != null else "— empty —"
		lbl.add_theme_color_override("font_color",
			Color(1.0, 0.85, 0.4) if item != null else Color(0.45, 0.45, 0.45))

	# Rebuild inventory list
	for child in _inv_items.get_children():
		child.queue_free()

	if _inventory.items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "(no items)"
		empty_lbl.add_theme_color_override("font_color", Color(0.45, 0.45, 0.45))
		empty_lbl.add_theme_font_size_override("font_size", 13)
		_inv_items.add_child(empty_lbl)
		return

	for item in _inventory.items:
		var row := _make_item_row(item)
		_inv_items.add_child(row)

func _make_item_row(item) -> Button:
	var sty_normal := StyleBoxFlat.new()
	sty_normal.bg_color = Color(0.08, 0.08, 0.12)
	sty_normal.set_content_margin_all(6.0)
	var sty_hover := StyleBoxFlat.new()
	sty_hover.bg_color = Color(0.15, 0.20, 0.25)
	sty_hover.set_content_margin_all(6.0)
	var sty_pressed := StyleBoxFlat.new()
	sty_pressed.bg_color = Color(0.10, 0.25, 0.18)
	sty_pressed.set_content_margin_all(6.0)

	var btn := Button.new()
	var label_text : String = ""
	if item.type == "weapon":
		label_text = "%s  [Dmg %d]" % [item.name, item.damage]
	elif item.type == "potion":
		label_text = "%s  x%d" % [item.name, item.count]
	else:
		label_text = "%s  [%s]" % [item.name, item.type.capitalize()]
	btn.text                  = label_text
	btn.alignment             = HORIZONTAL_ALIGNMENT_LEFT
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_stylebox_override("normal",  sty_normal)
	btn.add_theme_stylebox_override("hover",   sty_hover)
	btn.add_theme_stylebox_override("pressed", sty_pressed)
	btn.add_theme_color_override("font_color",         Color.WHITE)
	btn.add_theme_color_override("font_hover_color",   Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", 13)
	btn.pressed.connect(func(): _on_item_selected(item))
	return btn

# ---------------------------------------------------------------------------
func _on_item_selected(item) -> void:
	_selected_item = item
	var detail : String = "%s\n%s" % [item.name, item.description]
	if item.type == "weapon":
		detail += "\nDamage: %d" % item.damage
	elif item.type == "potion":
		detail += "\nCount: %d" % item.count
	_detail_label.text = detail

	if item.type == "potion":
		_action_btn_equip.text = "Use"
		_action_btn_equip.visible = true
	elif item.type in SLOT_NAMES:
		_action_btn_equip.text = "Equip"
		_action_btn_equip.visible = true
	else:
		_action_btn_equip.visible = false
	_action_btn_drop.visible  = true

func _on_equip() -> void:
	if _selected_item == null or _inventory == null:
		return
	if _selected_item.type == "potion":
		_use_selected_potion()
		return
	_inventory.equip(_selected_item)
	_selected_item = null
	_action_btn_equip.visible = false
	_action_btn_drop.visible  = false
	_detail_label.text = "Select an item to see details."
	_refresh()

func _use_selected_potion() -> void:
	var item = _selected_item
	# Apply heal through the player
	if _player != null:
		if item.heal_health > 0 and _player.has_method("heal_health"):
			_player.heal_health(item.heal_health)
		if item.heal_stamina > 0 and _player.has_method("heal_stamina"):
			_player.heal_stamina(item.heal_stamina)
	_inventory.use_potion(item)
	if item.count <= 0:
		_selected_item = null
		_action_btn_equip.visible = false
		_action_btn_drop.visible  = false
		_detail_label.text = "Select an item to see details."
	_refresh()

func _on_unequip(slot: String) -> void:
	if _inventory == null:
		return
	_inventory.unequip(slot)
	_refresh()

func _on_drop() -> void:
	if _selected_item == null or _inventory == null:
		return
	_inventory.items.erase(_selected_item)
	_selected_item = null
	_action_btn_equip.visible = false
	_action_btn_drop.visible  = false
	_detail_label.text = "Select an item to see details."
	_refresh()
