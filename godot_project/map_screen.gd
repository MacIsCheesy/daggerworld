extends CanvasLayer

# World map screen (M key). Shows the terrain map image (nearest-neighbor,
# no blur) with dots: blue per dungeon, red for discovered dungeons, white
# for the player.

const MAP_PATH : String = "res://assets/maps/world_map.png"

var _is_open       : bool = false
var _player        : Node3D = null
var _tower_spawner : Node = null
var _trader        : Node3D = null

var _map_rect   : TextureRect = null
var _dot_layer  : Control = null
var _world_w    : float = 1.0
var _world_h    : float = 1.0
var _tower_dots : Array = []   # { "tower": node, "node": ColorRect }

func _ready() -> void:
	layer        = 22
	visible      = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func setup(player: Node3D, tower_spawner: Node) -> void:
	_player        = player
	_tower_spawner = tower_spawner
	var ws : Vector2 = tower_spawner.get_world_size()
	_world_w = ws.x
	_world_h = ws.y

func set_trader(trader: Node3D) -> void:
	_trader = trader

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color         = Color(0, 0, 0, 0.7)
	dim.anchor_right  = 1.0
	dim.anchor_bottom = 1.0
	add_child(dim)

	# Title
	var title := Label.new()
	title.text                 = "MAP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_left          = 0.0
	title.anchor_right         = 1.0
	title.offset_top           = 10.0
	title.offset_bottom        = 40.0
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6))
	add_child(title)

	# Map image — square, centered, nearest-neighbor
	_map_rect = TextureRect.new()
	var tex := load(MAP_PATH) as Texture2D
	if tex:
		_map_rect.texture = tex
	_map_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_map_rect.expand_mode    = TextureRect.EXPAND_IGNORE_SIZE
	_map_rect.stretch_mode   = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_map_rect.anchor_left    = 0.1
	_map_rect.anchor_right   = 0.9
	_map_rect.anchor_top     = 0.08
	_map_rect.anchor_bottom  = 0.92
	add_child(_map_rect)

	# Overlay for dots, same rect as the map
	_dot_layer = Control.new()
	_dot_layer.anchor_left   = 0.1
	_dot_layer.anchor_right  = 0.9
	_dot_layer.anchor_top    = 0.08
	_dot_layer.anchor_bottom = 0.92
	_dot_layer.mouse_filter  = Control.MOUSE_FILTER_IGNORE
	add_child(_dot_layer)

	# Player dot (white) — created once, repositioned each open
	_player_dot = _make_dot(Color.WHITE, 10.0)
	_dot_layer.add_child(_player_dot)

	var hint := Label.new()
	hint.text                 = "[M] Close"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.anchor_left          = 0.0
	hint.anchor_right         = 1.0
	hint.anchor_top           = 1.0
	hint.anchor_bottom        = 1.0
	hint.offset_top           = -32.0
	hint.offset_bottom        = -8.0
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	add_child(hint)

var _player_dot : ColorRect = null

func _make_dot(color: Color, size: float) -> ColorRect:
	var d := ColorRect.new()
	d.color = color
	d.size  = Vector2(size, size)
	return d

# ---------------------------------------------------------------------------
func toggle() -> void:
	_is_open = !_is_open
	visible  = _is_open
	if _is_open:
		Engine.time_scale = 0.0
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_refresh_dots()
	else:
		Engine.time_scale = 1.0
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

# ---------------------------------------------------------------------------
# Convert a world position to a pixel position within the displayed map rect.
func _world_to_map(wx: float, wz: float) -> Vector2:
	var rect_size : Vector2 = _dot_layer.size
	# The image is shown KEEP_ASPECT_CENTERED, so figure out the actual drawn
	# area. We assume the map image is square (matches world aspect).
	var u : float = clampf(wx / _world_w, 0.0, 1.0)
	var v : float = clampf(wz / _world_h, 0.0, 1.0)

	# Fit a square inside the rect, centered
	var side : float = min(rect_size.x, rect_size.y)
	var ox   : float = (rect_size.x - side) * 0.5
	var oy   : float = (rect_size.y - side) * 0.5
	return Vector2(ox + u * side, oy + v * side)

func _refresh_dots() -> void:
	# Clear old tower dots
	for d in _tower_dots:
		if is_instance_valid(d):
			d.queue_free()
	_tower_dots.clear()

	if _tower_spawner == null:
		return

	# Tower dots — red if discovered, else a random-ish blue
	for tower in _tower_spawner.get_towers():
		if not is_instance_valid(tower):
			continue
		var pos : Vector3 = tower.global_position
		var p   : Vector2 = _world_to_map(pos.x, pos.z)

		var seed : int = tower.get_meta("dungeon_seed") if tower.has_meta("dungeon_seed") else 0
		var color : Color
		if GameState.is_discovered(seed):
			color = Color(0.85, 0.2, 0.2)   # reddish
		else:
			# varied blue per tower
			var rng := RandomNumberGenerator.new()
			rng.seed = seed
			var b : float = 0.6 + rng.randf() * 0.4
			var g : float = 0.3 + rng.randf() * 0.4
			color = Color(0.1, g, b)

		var dot := _make_dot(color, 9.0)
		dot.position = p - dot.size * 0.5
		_dot_layer.add_child(dot)
		_tower_dots.append(dot)

	# Merchant dot (purple) — read live so it follows if the trader moves
	if _trader != null and _trader.has_method("get_trader_position"):
		var tp : Vector3 = _trader.get_trader_position()
		var tp_pix : Vector2 = _world_to_map(tp.x, tp.z)
		var mdot := _make_dot(Color(0.7, 0.3, 0.9), 9.0)
		mdot.position = tp_pix - mdot.size * 0.5
		_dot_layer.add_child(mdot)
		_tower_dots.append(mdot)   # tracked so it's cleared on next refresh

	# Move player dot to top of draw order
	if _player_dot:
		_dot_layer.move_child(_player_dot, _dot_layer.get_child_count() - 1)

func _process(_delta: float) -> void:
	if not _is_open or _player == null or _player_dot == null:
		return
	var pos : Vector3 = _player.global_position
	var p   : Vector2 = _world_to_map(pos.x, pos.z)
	_player_dot.position = p - _player_dot.size * 0.5
