extends CanvasLayer

# ---------------------------------------------------------------------------
# Nodes
# ---------------------------------------------------------------------------
var _stats        : Node      = null
var _is_open      : bool      = false

# Left panel — skill info
var _skill_label  : Label     = null

# Right panel — attribute allocation
var _attr_label   : Label     = null
var _pending      : Dictionary = { "health": 0, "stamina": 0, "magic": 0 }
var _btn_hp       : Button    = null
var _btn_st       : Button    = null
var _btn_mg       : Button    = null
var _btn_confirm  : Button    = null
var _btn_cancel   : Button    = null
var _attr_info    : Label     = null

# ---------------------------------------------------------------------------
func _ready() -> void:
	layer        = 20
	visible      = false
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Full-screen dim
	var dim := ColorRect.new()
	dim.color         = Color(0, 0, 0, 0.5)
	dim.anchor_right  = 1.0
	dim.anchor_bottom = 1.0
	add_child(dim)

	# ── Main panel ──────────────────────────────────────────────────────────
	var panel := ColorRect.new()
	panel.color         = Color(0.05, 0.05, 0.08, 0.96)
	panel.anchor_left   = 0.5
	panel.anchor_right  = 0.5
	panel.anchor_top    = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left   = -480.0
	panel.offset_right  =  480.0
	panel.offset_top    = -360.0
	panel.offset_bottom =  360.0
	add_child(panel)

	# Title
	var title := Label.new()
	title.text = "CHARACTER STATS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_left   = 0.0
	title.anchor_right  = 1.0
	title.offset_top    = 14.0
	title.offset_bottom = 46.0
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6))
	panel.add_child(title)

	# Divider line
	var div := ColorRect.new()
	div.color         = Color(0.4, 0.4, 0.4, 0.5)
	div.anchor_left   = 0.0
	div.anchor_right  = 1.0
	div.offset_left   = 10.0
	div.offset_right  = -10.0
	div.offset_top    = 48.0
	div.offset_bottom = 50.0
	panel.add_child(div)

	# ── Left column: skill info ──────────────────────────────────────────────
	_skill_label = Label.new()
	_skill_label.anchor_left   = 0.0
	_skill_label.anchor_right  = 0.5
	_skill_label.offset_left   = 16.0
	_skill_label.offset_right  = -8.0
	_skill_label.offset_top    = 56.0
	_skill_label.offset_bottom = -50.0
	_skill_label.add_theme_font_size_override("font_size", 13)
	_skill_label.add_theme_color_override("font_color", Color.WHITE)
	panel.add_child(_skill_label)

	# ── Vertical divider ────────────────────────────────────────────────────
	var vdiv := ColorRect.new()
	vdiv.color         = Color(0.4, 0.4, 0.4, 0.5)
	vdiv.anchor_left   = 0.5
	vdiv.anchor_right  = 0.5
	vdiv.anchor_top    = 0.0
	vdiv.anchor_bottom = 1.0
	vdiv.offset_left   = -1.0
	vdiv.offset_right  =  1.0
	vdiv.offset_top    =  50.0
	vdiv.offset_bottom = -50.0
	panel.add_child(vdiv)

	# ── Right column: attribute allocation ──────────────────────────────────
	var attr_title := Label.new()
	attr_title.text = "ATTRIBUTE POINTS"
	attr_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	attr_title.anchor_left   = 0.5
	attr_title.anchor_right  = 1.0
	attr_title.offset_top    = 56.0
	attr_title.offset_bottom = 82.0
	attr_title.add_theme_font_size_override("font_size", 14)
	attr_title.add_theme_color_override("font_color", Color(0.8, 0.9, 0.8))
	panel.add_child(attr_title)

	_attr_info = Label.new()
	_attr_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_attr_info.anchor_left   = 0.5
	_attr_info.anchor_right  = 1.0
	_attr_info.offset_top    = 84.0
	_attr_info.offset_bottom = 110.0
	_attr_info.add_theme_font_size_override("font_size", 13)
	_attr_info.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
	panel.add_child(_attr_info)

	# Allocation buttons
	var btn_y : float = 118.0
	_btn_hp = _make_attr_btn(panel, "+ Health  (+5)", Color(0.7,0.2,0.2), btn_y)
	_btn_hp.pressed.connect(func(): _allocate("health"))
	btn_y += 44.0
	_btn_st = _make_attr_btn(panel, "+ Stamina (+5)", Color(0.2,0.6,0.2), btn_y)
	_btn_st.pressed.connect(func(): _allocate("stamina"))
	btn_y += 44.0
	_btn_mg = _make_attr_btn(panel, "+ Magicka (+5)", Color(0.2,0.3,0.8), btn_y)
	_btn_mg.pressed.connect(func(): _allocate("magic"))

	# Pending summary label
	_attr_label = Label.new()
	_attr_label.anchor_left   = 0.5
	_attr_label.anchor_right  = 1.0
	_attr_label.offset_left   = 8.0
	_attr_label.offset_right  = -8.0
	_attr_label.offset_top    = 252.0
	_attr_label.offset_bottom = 330.0
	_attr_label.add_theme_font_size_override("font_size", 13)
	_attr_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	panel.add_child(_attr_label)

	# Confirm / Cancel buttons
	_btn_confirm = _make_btn(panel, "Confirm", Color(0.15,0.45,0.15), 334.0, -8.0)
	_btn_confirm.pressed.connect(_confirm_allocation)
	_btn_cancel  = _make_btn(panel, "Cancel",  Color(0.40,0.12,0.12), 334.0,  8.0, true)
	_btn_cancel.pressed.connect(_cancel_allocation)

	# Close hint
	var hint := Label.new()
	hint.text = "[I] Close"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.anchor_left   = 0.0
	hint.anchor_right  = 1.0
	hint.anchor_top    = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_top    = -42.0
	hint.offset_bottom = -16.0
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	panel.add_child(hint)

# ---------------------------------------------------------------------------
func _make_attr_btn(parent: Control, text: String, color: Color, top: float) -> Button:
	var sty := StyleBoxFlat.new()
	sty.bg_color = color
	sty.corner_radius_top_left     = 4
	sty.corner_radius_top_right    = 4
	sty.corner_radius_bottom_left  = 4
	sty.corner_radius_bottom_right = 4

	var btn := Button.new()
	btn.text = text
	btn.anchor_left   = 0.5
	btn.anchor_right  = 1.0
	btn.offset_left   = 20.0
	btn.offset_right  = -20.0
	btn.offset_top    = top
	btn.offset_bottom = top + 36.0
	btn.add_theme_stylebox_override("normal",  sty)
	btn.add_theme_stylebox_override("hover",   sty)
	btn.add_theme_stylebox_override("pressed", sty)
	btn.add_theme_color_override("font_color",         Color.WHITE)
	btn.add_theme_color_override("font_hover_color",   Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	parent.add_child(btn)
	return btn

func _make_btn(parent: Control, text: String, color: Color,
			   top: float, x_off: float, right_side: bool = false) -> Button:
	var sty := StyleBoxFlat.new()
	sty.bg_color = color
	sty.corner_radius_top_left     = 4
	sty.corner_radius_top_right    = 4
	sty.corner_radius_bottom_left  = 4
	sty.corner_radius_bottom_right = 4

	var btn := Button.new()
	btn.text = text
	if right_side:
		btn.anchor_left   = 0.75
		btn.anchor_right  = 1.0
		btn.offset_left   = x_off
		btn.offset_right  = -16.0
	else:
		btn.anchor_left   = 0.5
		btn.anchor_right  = 0.75
		btn.offset_left   = 16.0
		btn.offset_right  = x_off
	btn.offset_top    = top
	btn.offset_bottom = top + 34.0
	btn.add_theme_stylebox_override("normal",  sty)
	btn.add_theme_stylebox_override("hover",   sty)
	btn.add_theme_stylebox_override("pressed", sty)
	btn.add_theme_color_override("font_color",         Color.WHITE)
	btn.add_theme_color_override("font_hover_color",   Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	parent.add_child(btn)
	return btn

# ---------------------------------------------------------------------------
func set_stats(stats: Node) -> void:
	_stats = stats

func toggle() -> void:
	_is_open = !_is_open
	visible  = _is_open
	if _is_open:
		Engine.time_scale  = 0.0   # freeze everything including physics
		_cancel_allocation()
		_refresh()
	else:
		Engine.time_scale  = 1.0

# ---------------------------------------------------------------------------
func _allocate(stat: String) -> void:
	if _stats == null or _stats.attribute_points <= _pending_total():
		return
	_pending[stat] += 1
	_refresh_attr_panel()

func _pending_total() -> int:
	return _pending["health"] + _pending["stamina"] + _pending["magic"]

func _confirm_allocation() -> void:
	if _stats == null or _pending_total() == 0:
		return
	_stats.spend_attribute("health",  _pending["health"])
	_stats.spend_attribute("stamina", _pending["stamina"])
	_stats.spend_attribute("magic",   _pending["magic"])
	_pending = { "health": 0, "stamina": 0, "magic": 0 }
	_refresh()

func _cancel_allocation() -> void:
	_pending = { "health": 0, "stamina": 0, "magic": 0 }
	_refresh_attr_panel()

# ---------------------------------------------------------------------------
func _xp_bar(xp: float, threshold: int, width: int = 16) -> String:
	var filled : int = clampi(int((xp / float(threshold)) * width), 0, width)
	var bar := "["
	for i in width:
		bar += "█" if i < filled else "░"
	return bar + "]"

func _refresh() -> void:
	_refresh_skill_panel()
	_refresh_attr_panel()

func _refresh_skill_panel() -> void:
	if _stats == null:
		return
	var s := _stats
	var end_thr : int = s.xp_threshold(s.endurance_level)
	var spd_thr : int = s.xp_threshold(s.speed_level)
	var swing_note : String = " (per 2 swings)" if s.swings_per_cost == 2 else ""

	_skill_label.text = (
		"── COMBAT ──────────────────────\n"            +
		"  Strength      Lv %d  (combat XP)\n"         +
		"  Constitution  Lv %d  (combat XP)\n"         +
		"\n"                                            +
		"── MOVEMENT ────────────────────\n"            +
		"  Speed         Lv %d\n"                       +
		"  %s  %.1f / %d XP\n"                         +
		"  Walk: %.1f u/s  Sprint: %.1f u/s\n"         +
		"\n"                                            +
		"  Endurance     Lv %d\n"                       +
		"  %s  %.1f / %d XP\n"                         +
		"  Sprint cost: %.1f / %.1fs\n"                 +
		"  Swing cost:  %.1f%s\n"                       +
		"\n"                                            +
		"── PHYSICAL ────────────────────\n"            +
		"  Athletic      Lv %d  (jump XP)\n"            +
		"\n"                                            +
		"── BASE STATS ──────────────────\n"            +
		"  HP:  %.0f / %.0f\n"                          +
		"  ST:  %.0f / %.0f\n"                          +
		"  MP:  %.0f / %.0f"
	) % [
		s.strength_level,
		s.constitution_level,
		s.speed_level,
		_xp_bar(s.speed_xp, spd_thr), s.speed_xp, spd_thr,
		s.walk_speed, s.sprint_speed,
		s.endurance_level,
		_xp_bar(s.endurance_xp, end_thr), s.endurance_xp, end_thr,
		s.sprint_drain, s.sprint_interval,
		s.swing_drain, swing_note,
		s.athletic_level,
		100.0 + s.bonus_health,  100.0 + s.bonus_health,
		100.0 + s.bonus_stamina, 100.0 + s.bonus_stamina,
		100.0 + s.bonus_magic,   100.0 + s.bonus_magic,
	]

func _refresh_attr_panel() -> void:
	if _stats == null:
		return
	var available : int = _stats.attribute_points - _pending_total()

	_attr_info.text = "Available: %d   Pending: %d" % [available, _pending_total()]

	_btn_hp.disabled = available <= 0
	_btn_st.disabled = available <= 0
	_btn_mg.disabled = available <= 0
	_btn_confirm.disabled = _pending_total() == 0

	var pending_text : String = ""
	if _pending["health"]  > 0:
		pending_text += "+ Health  +%d\n" % (_pending["health"]  * 5)
	if _pending["stamina"] > 0:
		pending_text += "+ Stamina +%d\n" % (_pending["stamina"] * 5)
	if _pending["magic"]   > 0:
		pending_text += "+ Magicka +%d\n" % (_pending["magic"]   * 5)
	if pending_text == "":
		pending_text = "(no pending allocation)"
	_attr_label.text = "Pending:\n" + pending_text
