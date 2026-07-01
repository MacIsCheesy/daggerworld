extends CanvasLayer

signal respawn_requested

var _respawn_pos : Vector3 = Vector3.ZERO

func _ready() -> void:
	layer        = 30
	visible      = false
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Full dark overlay
	var bg := ColorRect.new()
	bg.color         = Color(0.0, 0.0, 0.0, 0.85)
	bg.anchor_right  = 1.0
	bg.anchor_bottom = 1.0
	add_child(bg)

	# "YOU DIED" label
	var died := Label.new()
	died.text                   = "YOU DIED"
	died.horizontal_alignment   = HORIZONTAL_ALIGNMENT_CENTER
	died.anchor_left            = 0.0
	died.anchor_right           = 1.0
	died.anchor_top             = 0.5
	died.anchor_bottom          = 0.5
	died.offset_top             = -100.0
	died.offset_bottom          = -40.0
	died.add_theme_font_size_override("font_size", 48)
	died.add_theme_color_override("font_color", Color(0.80, 0.08, 0.08))
	add_child(died)

	# Respawn button
	var btn_respawn := _make_btn("Respawn", Color(0.15, 0.35, 0.15))
	btn_respawn.anchor_left   = 0.5
	btn_respawn.anchor_right  = 0.5
	btn_respawn.offset_left   = -120.0
	btn_respawn.offset_right  =  120.0
	btn_respawn.offset_top    = -10.0 + 400.0 * 0.5
	btn_respawn.offset_bottom =  40.0 + 400.0 * 0.5
	btn_respawn.anchor_top    = 0.0
	btn_respawn.anchor_bottom = 0.0
	btn_respawn.offset_top    = -10.0
	btn_respawn.offset_bottom =  46.0
	btn_respawn.anchor_top    = 0.5
	btn_respawn.anchor_bottom = 0.5
	btn_respawn.pressed.connect(_on_respawn)
	add_child(btn_respawn)

	# Quit button
	var btn_quit := _make_btn("Quit to Menu", Color(0.35, 0.10, 0.10))
	btn_quit.anchor_left   = 0.5
	btn_quit.anchor_right  = 0.5
	btn_quit.anchor_top    = 0.5
	btn_quit.anchor_bottom = 0.5
	btn_quit.offset_left   = -120.0
	btn_quit.offset_right  =  120.0
	btn_quit.offset_top    =  58.0
	btn_quit.offset_bottom = 104.0
	btn_quit.pressed.connect(_on_quit)
	add_child(btn_quit)

func _make_btn(text: String, color: Color) -> Button:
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
	btn.add_theme_font_size_override("font_size", 18)
	return btn

func show_death(respawn_pos: Vector3) -> void:
	_respawn_pos = respawn_pos
	visible      = true
	Engine.time_scale = 0.0
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _on_respawn() -> void:
	visible = false
	Engine.time_scale = 1.0
	emit_signal("respawn_requested")

func _on_quit() -> void:
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://main_menu.tscn")
