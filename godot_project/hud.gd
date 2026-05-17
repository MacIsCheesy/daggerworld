extends CanvasLayer

# ---------------------------------------------------------------------------
# Stats
# ---------------------------------------------------------------------------
const STAT_MAX     : float = 100.0
const REGEN_DELAY  : float = 3.0
const REGEN_RATE   : float = 2.0

var health  : float = STAT_MAX
var stamina : float = STAT_MAX
var magic   : float = STAT_MAX

var _stamina_regen_timer : float = 0.0
var _sprint_tick_timer   : float = 0.0
var _stamina_depleted    : bool  = false
var _swing_counter       : int   = 0  # tracks swings for swings_per_cost

var _label       : Label     = null
var _player      : Node      = null
var _stats       : Node      = null

var _bar_hp_fill : ColorRect = null
var _bar_st_fill : ColorRect = null
var _bar_mg_fill : ColorRect = null

const BAR_W   : float = 200.0
const BAR_H   : float = 16.0
const BAR_GAP : float = 6.0
const BAR_PAD : float = 16.0

# ---------------------------------------------------------------------------
func _ready() -> void:
	layer = 5
	_build_debug_label()
	_build_bars()

func _build_debug_label() -> void:
	_label = Label.new()
	_label.anchor_left   = 0.0
	_label.anchor_right  = 0.0
	_label.anchor_top    = 0.0
	_label.anchor_bottom = 0.0
	_label.offset_left   = 10.0
	_label.offset_top    = 10.0
	_label.offset_right  = 400.0
	_label.offset_bottom = 220.0
	_label.add_theme_color_override("font_color",        Color.WHITE)
	_label.add_theme_font_size_override("font_size",     14)
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_label)

func _make_bar(color: Color, bottom_offset: float) -> ColorRect:
	var bg := ColorRect.new()
	bg.color         = Color(0.12, 0.12, 0.12, 0.80)
	bg.anchor_left   = 0.0
	bg.anchor_right  = 0.0
	bg.anchor_top    = 1.0
	bg.anchor_bottom = 1.0
	bg.offset_left   = BAR_PAD
	bg.offset_right  = BAR_PAD + BAR_W
	bg.offset_top    = -bottom_offset - BAR_H
	bg.offset_bottom = -bottom_offset
	add_child(bg)

	var fill := ColorRect.new()
	fill.color         = color
	fill.anchor_left   = 0.0
	fill.anchor_right  = 0.0
	fill.anchor_top    = 0.0
	fill.anchor_bottom = 1.0
	fill.offset_left   = 0.0
	fill.offset_top    = 0.0
	fill.offset_bottom = 0.0
	fill.offset_right  = BAR_W
	bg.add_child(fill)

	return fill  # return just the fill so we can resize it

func _build_bars() -> void:
	_bar_hp_fill = _make_bar(Color(0.85, 0.15, 0.15), BAR_PAD)
	_bar_st_fill = _make_bar(Color(0.20, 0.75, 0.20), BAR_PAD + BAR_H + BAR_GAP)
	_bar_mg_fill = _make_bar(Color(0.20, 0.40, 0.90), BAR_PAD + (BAR_H + BAR_GAP) * 2.0)

func set_player(player: Node) -> void:
	_player = player

func set_stats(stats: Node) -> void:
	_stats = stats

# ---------------------------------------------------------------------------
# Called from player.gd before a swing — returns false if not enough stamina
# ---------------------------------------------------------------------------
func on_swing() -> bool:
	var drain  : float = _stats.swing_drain   if _stats else 5.0
	var per    : int   = _stats.swings_per_cost if _stats else 1
	if _stamina_depleted or stamina < drain:
		return false
	_swing_counter += 1
	if _swing_counter >= per:
		_swing_counter = 0
		stamina = max(0.0, stamina - drain)
		_stamina_regen_timer = 0.0
		if stamina == 0.0:
			_stamina_depleted = true
	return true

# Returns whether the player is allowed to sprint right now
func can_sprint() -> bool:
	return not _stamina_depleted and stamina > 0.0

# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	_update_stamina(delta)
	_update_label()
	_update_bars()

func _update_stamina(delta: float) -> void:
	if _player == null:
		return

	var s_drain    : float = _stats.sprint_drain    if _stats else 2.0
	var s_interval : float = _stats.sprint_interval if _stats else 0.5

	var moving : bool = Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_S) \
		or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_D)
	var is_sprinting : bool = Input.is_key_pressed(KEY_SHIFT) \
		and moving and not _player.freecam and can_sprint()

	if is_sprinting:
		_stamina_regen_timer = 0.0
		_sprint_tick_timer  += delta
		if _sprint_tick_timer >= s_interval:
			_sprint_tick_timer = 0.0
			stamina = max(0.0, stamina - s_drain)
			if stamina == 0.0:
				_stamina_depleted = true
	else:
		_sprint_tick_timer    = 0.0
		_stamina_regen_timer += delta
		var max_st : float = STAT_MAX + (_stats.bonus_stamina if _stats else 0.0)
		if _stamina_regen_timer >= REGEN_DELAY and stamina < max_st:
			stamina = min(max_st, stamina + REGEN_RATE * delta)
			if _stamina_depleted and stamina > 0.0:
				_stamina_depleted = false

func _update_label() -> void:
	var fps : int = int(Engine.get_frames_per_second())
	if _player == null:
		_label.text = "FPS: %d" % fps
		return

	var pos : Vector3 = _player.global_position
	var rot : Vector3 = _player.rotation_degrees

	var spd_xp_str : String = ""
	var end_xp_str : String = ""
	if _stats:
		var spd_thr : int = _stats.xp_threshold(_stats.speed_level)
		var end_thr : int = _stats.xp_threshold(_stats.endurance_level)
		spd_xp_str = "Speed     Lv %d  %.1f/%d XP\n" % [_stats.speed_level,     _stats.speed_xp,     spd_thr]
		end_xp_str = "Endurance Lv %d  %.1f/%d XP\n" % [_stats.endurance_level, _stats.endurance_xp, end_thr]

	var max_hp : float = STAT_MAX + (_stats.bonus_health  if _stats else 0.0)
	var max_st : float = STAT_MAX + (_stats.bonus_stamina if _stats else 0.0)
	var max_mg : float = STAT_MAX + (_stats.bonus_magic   if _stats else 0.0)

	_label.text = (
		"FPS: %d\n"             +
		"X: %.1f\n"             +
		"Y: %.1f\n"             +
		"Z: %.1f\n"             +
		"Pitch: %.1f°\n"        +
		"Yaw:   %.1f°\n"        +
		"\n"                    +
		"HP: %.0f/%.0f\n"       +
		"ST: %.0f/%.0f\n"       +
		"MP: %.0f/%.0f\n"       +
		"\n"                    +
		"%s%s"                  +
		"[I] Stats"
	) % [fps, pos.x, pos.y, pos.z, rot.x, rot.y,
		 health, max_hp, stamina, max_st, magic, max_mg,
		 spd_xp_str, end_xp_str]

func _update_bars() -> void:
	var max_hp : float = STAT_MAX + (_stats.bonus_health  if _stats else 0.0)
	var max_st : float = STAT_MAX + (_stats.bonus_stamina if _stats else 0.0)
	var max_mg : float = STAT_MAX + (_stats.bonus_magic   if _stats else 0.0)
	_bar_hp_fill.offset_right = BAR_W * (health  / max_hp)
	_bar_st_fill.offset_right = BAR_W * (stamina / max_st)
	_bar_mg_fill.offset_right = BAR_W * (magic   / max_mg)
