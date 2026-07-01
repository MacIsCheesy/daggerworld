extends Node

# Path to your game scene — adjust if yours is named differently
const GAME_SCENE : String = "res://node_3d.tscn"

func _ready() -> void:
	# Grey background
	var bg := ColorRect.new()
	bg.color               = Color(0.18, 0.18, 0.18, 1.0)
	bg.anchor_right        = 1.0
	bg.anchor_bottom       = 1.0
	bg.offset_left         = 0.0
	bg.offset_top          = 0.0
	bg.offset_right        = 0.0
	bg.offset_bottom       = 0.0
	add_child(bg)

	# Center container
	var center := CenterContainer.new()
	center.anchor_right    = 1.0
	center.anchor_bottom   = 1.0
	center.offset_left     = 0.0
	center.offset_top      = 0.0
	center.offset_right    = 0.0
	center.offset_bottom   = 0.0
	add_child(center)

	# Play button
	var btn         := Button.new()
	btn.text        = "PLAY"
	btn.custom_minimum_size = Vector2(200.0, 60.0)

	# Style — flat grey button, white text, no border
	var normal := StyleBoxFlat.new()
	normal.bg_color          = Color(0.25, 0.25, 0.25, 1.0)
	normal.corner_radius_top_left     = 4
	normal.corner_radius_top_right    = 4
	normal.corner_radius_bottom_left  = 4
	normal.corner_radius_bottom_right = 4
	var hover := StyleBoxFlat.new()
	hover.bg_color           = Color(0.35, 0.35, 0.35, 1.0)
	hover.corner_radius_top_left     = 4
	hover.corner_radius_top_right    = 4
	hover.corner_radius_bottom_left  = 4
	hover.corner_radius_bottom_right = 4
	var pressed := StyleBoxFlat.new()
	pressed.bg_color         = Color(0.20, 0.20, 0.20, 1.0)
	pressed.corner_radius_top_left     = 4
	pressed.corner_radius_top_right    = 4
	pressed.corner_radius_bottom_left  = 4
	pressed.corner_radius_bottom_right = 4

	btn.add_theme_stylebox_override("normal",   normal)
	btn.add_theme_stylebox_override("hover",    hover)
	btn.add_theme_stylebox_override("pressed",  pressed)
	btn.add_theme_color_override("font_color",          Color.WHITE)
	btn.add_theme_color_override("font_hover_color",    Color.WHITE)
	btn.add_theme_color_override("font_pressed_color",  Color.WHITE)
	btn.add_theme_font_size_override("font_size", 24)

	btn.pressed.connect(_on_play_pressed)
	center.add_child(btn)

func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)
