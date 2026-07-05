class_name UiTheme

# --- SOFT PASTEL PALETTE ---
const BTN_NORMAL    := Color(0.97, 0.78, 0.88, 1.0)  # soft rose
const BTN_HIGHLIGHT := Color(0.97, 0.68, 0.80, 1.0)  # deeper rose (oldest order ticket)
const BTN_DISABLED  := Color(0.88, 0.85, 0.88, 1.0)  # muted grey-pink
const FONT_DARK     := Color(0.42, 0.16, 0.36, 1.0)  # deep plum
const CORNER        : int = 10

static func get_font() -> Font:
	return load("res://Cairopixel-G3DeP.ttf") as Font

# Recursively apply Cairopixel font + pastel button style to all Labels and Buttons under root.
# font_size is ignored for nodes that already have a font_size override (e.g. NavBar buttons at 64).
static func apply_all(root: Node, font_size: int = 22) -> void:
	_walk(root, get_font(), font_size)

static func _walk(node: Node, font: Font, font_size: int) -> void:
	if node is Button:
		_style_btn(node, BTN_NORMAL, font, font_size)
		return  # don't descend into Button internals
	if node is Label:
		node.add_theme_font_override("font", font)
		if not node.has_theme_font_size_override("font_size"):
			node.add_theme_font_size_override("font_size", font_size)
		node.add_theme_color_override("font_color", FONT_DARK)
		return
	for child in node.get_children():
		_walk(child, font, font_size)

# Style a single dynamically-created button with the standard pastel rose style.
static func style_dynamic_btn(btn: Button, font_size: int = 22) -> void:
	_style_btn(btn, BTN_NORMAL, get_font(), font_size)

# Style a single button with the deeper rose highlight (used for the oldest order ticket).
static func style_highlight_btn(btn: Button, font_size: int = 22) -> void:
	_style_btn(btn, BTN_HIGHLIGHT, get_font(), font_size)

static func _style_btn(btn: Button, base: Color, font: Font, font_size: int) -> void:
	if not btn.has_theme_font_size_override("font_size"):
		btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_font_override("font", font)
	btn.add_theme_color_override("font_color",         FONT_DARK)
	btn.add_theme_color_override("font_hover_color",   FONT_DARK)
	btn.add_theme_color_override("font_pressed_color", FONT_DARK)
	btn.add_theme_color_override("font_focus_color",   FONT_DARK)
	for pair in [
		["normal",   base],
		["hover",    base.darkened(0.10)],
		["pressed",  base.darkened(0.22)],
		["disabled", BTN_DISABLED],
		["focus",    base.lightened(0.08)],
	]:
		var s := StyleBoxFlat.new()
		s.bg_color = pair[1]
		s.corner_radius_top_left     = CORNER
		s.corner_radius_top_right    = CORNER
		s.corner_radius_bottom_right = CORNER
		s.corner_radius_bottom_left  = CORNER
		s.content_margin_left   = 14.0
		s.content_margin_right  = 14.0
		s.content_margin_top    = 8.0
		s.content_margin_bottom = 8.0
		btn.add_theme_stylebox_override(pair[0], s)
