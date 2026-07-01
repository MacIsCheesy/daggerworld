extends CanvasLayer

var _generator  : Node    = null
var _is_open    : bool    = false
var _seed_label : Label   = null
var _panel      : ColorRect = null

# Word lists for readable seed generation
const ADJECTIVES := ["IRON", "DARK", "GRIM", "LOST", "COLD", "DEAD", "ANCIENT",
					  "FORGOTTEN", "CURSED", "HOLLOW", "STONE", "BLEAK", "DREAD",
					  "SILENT", "ASHEN", "BONE", "SHADOW", "RUINED", "SUNKEN"]
const NOUNS      := ["KEEP", "TOMB", "CRYPT", "VAULT", "HALL", "LAIR", "DEPTHS",
					  "MAZE", "RUIN", "ABYSS", "GRAVE", "FORGE", "PIT", "SHRINE",
					  "DUNGEON", "CAVERN", "PASSAGE", "CHAMBER", "DEN", "GATE"]

var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	layer        = 15
	visible      = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func set_generator(gen: Node) -> void:
	_generator = gen

func _build_ui() -> void:
	# Small panel — top right corner
	_panel = ColorRect.new()
	_panel.color         = Color(0.05, 0.05, 0.08, 0.92)
	_panel.anchor_left   = 1.0
	_panel.anchor_right  = 1.0
	_panel.anchor_top    = 0.0
	_panel.anchor_bottom = 0.0
	_panel.offset_left   = -280.0
	_panel.offset_right  = -10.0
	_panel.offset_top    =  10.0
	_panel.offset_bottom = 130.0
	_panel.visible       = false
	add_child(_panel)

	var title := Label.new()
	title.text                 = "DUNGEON SEED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_left          = 0.0
	title.anchor_right         = 1.0
	title.offset_top           = 10.0
	title.offset_bottom        = 34.0
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6))
	_panel.add_child(title)

	_seed_label = Label.new()
	_seed_label.text                 = "—"
	_seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed_label.anchor_left          = 0.0
	_seed_label.anchor_right         = 1.0
	_seed_label.offset_top           = 38.0
	_seed_label.offset_bottom        = 62.0
	_seed_label.add_theme_font_size_override("font_size", 13)
	_seed_label.add_theme_color_override("font_color", Color.WHITE)
	_panel.add_child(_seed_label)

	var btn := _make_btn("Randomize & Regenerate")
	btn.anchor_left   = 0.0
	btn.anchor_right  = 1.0
	btn.anchor_top    = 0.0
	btn.anchor_bottom = 0.0
	btn.offset_left   = 10.0
	btn.offset_right  = -10.0
	btn.offset_top    = 70.0
	btn.offset_bottom = 106.0
	btn.pressed.connect(_on_randomize)
	_panel.add_child(btn)

	# R key hint — always visible
	var hint := Label.new()
	hint.text          = "[R] Seed"
	hint.anchor_right  = 1.0
	hint.anchor_left   = 1.0
	hint.anchor_top    = 0.0
	hint.offset_left   = -90.0
	hint.offset_right  = -10.0
	hint.offset_top    = 10.0
	hint.offset_bottom = 30.0
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	add_child(hint)

func _make_btn(text: String) -> Button:
	var sty := StyleBoxFlat.new()
	sty.bg_color                   = Color(0.15, 0.30, 0.20)
	sty.corner_radius_top_left     = 4
	sty.corner_radius_top_right    = 4
	sty.corner_radius_bottom_left  = 4
	sty.corner_radius_bottom_right = 4
	var btn := Button.new()
	btn.text = text
	btn.add_theme_stylebox_override("normal",  sty)
	btn.add_theme_stylebox_override("hover",   sty)
	btn.add_theme_stylebox_override("pressed", sty)
	btn.add_theme_color_override("font_color",         Color.WHITE)
	btn.add_theme_color_override("font_hover_color",   Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", 13)
	return btn

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		_is_open = !_is_open
		_panel.visible = _is_open
		if _is_open:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _on_randomize() -> void:
	if _generator == null:
		return
	_rng.randomize()
	var seed_str : String = _generate_seed_string()
	_seed_label.text = seed_str
	# Convert string to number by hashing
	var seed_num : int = seed_str.hash()
	_generator.dungeon_seed = seed_num
	_generator.generate()

func _generate_seed_string() -> String:
	var adj  : String = ADJECTIVES[_rng.randi() % ADJECTIVES.size()]
	var noun : String = NOUNS[_rng.randi() % NOUNS.size()]
	var num  : int    = _rng.randi_range(100, 9999)
	return "%s-%s-%d" % [adj, noun, num]
