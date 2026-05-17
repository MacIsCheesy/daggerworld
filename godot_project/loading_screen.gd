extends CanvasLayer

signal world_loaded

# Sits on top of the game scene as a CanvasLayer (layer 10)
# Polls WorldGenerator.get_chunks_pending() each frame
# Hides itself when all chunks are built

var _wg       : Node       = null
var _bg       : ColorRect  = null
var _label    : Label      = null
var _bar_bg   : ColorRect  = null
var _bar_fill : ColorRect  = null
var _total    : int        = 0

func _ready() -> void:
	layer = 10

	# Dark overlay
	_bg               = ColorRect.new()
	_bg.color         = Color(0.10, 0.10, 0.10, 1.0)
	_bg.anchor_right  = 1.0
	_bg.anchor_bottom = 1.0
	_bg.offset_right  = 0.0
	_bg.offset_bottom = 0.0
	add_child(_bg)

	# Status label
	_label                          = Label.new()
	_label.text                     = "Loading world..."
	_label.anchor_left              = 0.5
	_label.anchor_right             = 0.5
	_label.anchor_top               = 0.5
	_label.anchor_bottom            = 0.5
	_label.offset_left              = -200.0
	_label.offset_right             =  200.0
	_label.offset_top               = -60.0
	_label.offset_bottom            = -20.0
	_label.horizontal_alignment     = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_font_size_override("font_size", 22)
	add_child(_label)

	# Progress bar background
	_bar_bg               = ColorRect.new()
	_bar_bg.color         = Color(0.25, 0.25, 0.25, 1.0)
	_bar_bg.anchor_left   = 0.5
	_bar_bg.anchor_right  = 0.5
	_bar_bg.anchor_top    = 0.5
	_bar_bg.anchor_bottom = 0.5
	_bar_bg.offset_left   = -200.0
	_bar_bg.offset_right  =  200.0
	_bar_bg.offset_top    =  -8.0
	_bar_bg.offset_bottom =   8.0
	add_child(_bar_bg)

	# Progress bar fill
	_bar_fill               = ColorRect.new()
	_bar_fill.color         = Color(0.55, 0.75, 0.55, 1.0)
	_bar_fill.anchor_top    = 0.0
	_bar_fill.anchor_bottom = 1.0
	_bar_fill.offset_top    = 0.0
	_bar_fill.offset_bottom = 0.0
	_bar_fill.offset_left   = 0.0
	_bar_fill.offset_right  = 0.0
	_bar_bg.add_child(_bar_fill)

func set_wg(wg: Node) -> void:
	_wg    = wg
	_total = wg.get_chunks_total()

func _process(_delta: float) -> void:
	if _wg == null:
		return

	var pending : int = _wg.get_chunks_pending()
	var done    : int = _total - pending
	var frac    : float = float(done) / float(max(_total, 1))

	_bar_fill.offset_right = _bar_bg.size.x * frac
	_label.text = "Loading world... %d / %d chunks" % [done, _total]

	if pending <= 0:
		visible = false
		set_process(false)
		emit_signal("world_loaded")
