extends DraggableControl

# A single finished/in-progress drink. Draggable once finished.
# Drag/drop input is handled by DraggableControl; see the _on_* overrides below.
signal dropped(glass, drop_pos)

const GLASS_W := 157.0
const GLASS_H := 200.0
const JUICE_BOTTOM_LOCAL := 197.0
const JUICE_HEIGHT_LOCAL := 147.0
const STRAW_DROP := 60.0

var flavor := ""
var drink_size := "L"
var fill := 0.0
var draggable := false

var _juice_clip: Control
var _juice: TextureRect
var _straw: TextureRect

func _ready() -> void:
	size = Vector2(GLASS_W, GLASS_H)
	pivot_offset = Vector2(GLASS_W * 0.5, GLASS_H)   # scale toward the bottom-centre
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func build_shell(s: String) -> void:
	# Build the empty cup (no juice, no label) — call apply_flavor() afterwards.
	drink_size = s
	scale = Vector2(0.78, 0.78) if s == "S" else Vector2.ONE
	_add_layer("res://assets/glass/glass_back.png")
	_straw = _add_layer("res://assets/glass/straw.png")
	_straw.visible = false
	_juice_clip = Control.new()
	_juice_clip.clip_contents = true
	_juice_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_juice_clip)
	_juice = TextureRect.new()
	_juice.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_juice.size = Vector2(GLASS_W, GLASS_H)
	_juice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_juice_clip.add_child(_juice)
	_add_layer("res://assets/glass/glass_front.png")
	set_fill(0.0)

func apply_flavor(f: String) -> void:
	# Set juice texture and label once the flavor is chosen.
	flavor = f
	if _juice != null:
		_juice.texture = load("res://assets/glass/" + f + "_juice.png")
	_add_layer("res://assets/glass/" + f + "_label.png")

func build(f: String, s: String) -> void:
	build_shell(s)
	apply_flavor(f)

func _add_layer(path: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = Vector2(GLASS_W, GLASS_H)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)
	return t

func set_fill(v: float) -> void:
	fill = v
	var shown := clampf(v, 0.0, 1.0)
	var fill_h := JUICE_HEIGHT_LOCAL * shown
	var clip_top := JUICE_BOTTOM_LOCAL - fill_h
	if _juice_clip:
		_juice_clip.position = Vector2(0, clip_top)
		_juice_clip.size = Vector2(GLASS_W, fill_h)
		_juice.position = Vector2(0, -clip_top)
		_juice.modulate = Color(0.8, 0.3, 0.3) if v > 1.0 else Color(1, 1, 1)

func drop_straw() -> void:
	if _straw == null:
		return
	_straw.visible = true
	_straw.position = Vector2(0, -STRAW_DROP)
	var tw = create_tween()
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_BOUNCE)
	tw.tween_property(_straw, "position", Vector2.ZERO, 0.45)

func set_draggable(v: bool) -> void:
	draggable = v
	mouse_filter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE

# Place so the bottom-centre sits at bc (works for both S and L thanks to pivot).
func pos_for_bc(bc: Vector2) -> Vector2:
	return bc - Vector2(GLASS_W * 0.5, GLASS_H)

func place_bc(bc: Vector2) -> void:
	position = pos_for_bc(bc)

# Only draggable once the drink is finished (set via set_draggable).
func _can_drag() -> bool:
	return draggable

func _on_drop(drop_pos: Vector2) -> void:
	dropped.emit(self, drop_pos)
