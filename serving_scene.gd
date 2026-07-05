extends Control

@onready var tray_front = $TrayFront

var draggable_pizza_scene = preload("res://draggable_pizza.tscn")
var drink_glass_scene = preload("res://drink_glass.tscn")

# ---------- LAYOUT (design-resolution pixels; easy to nudge) ----------
const GLASS_W := 157.0
const GLASS_H := 200.0
const POUR_BC := Vector2(396.0, 375.0)          # glass bottom-centre while pouring (under dispenser)
const LINE_BC_START := Vector2(745.0, 300.0)    # first finished-drink slot (bottom-centre)
const LINE_DX := 150.0

# Tray transform: tray art + plate + slots are shifted right and enlarged.
# These MUST match the offset/scale baked into serving_scene.tscn (40,-78 / 1.15).
const TRAY_SCALE := 1.15
const TRAY_OFFSET := Vector2(60.0, -78.0)
const PIZZA_SCALE := Vector2(0.6, 0.44)         # smaller pizza on the plate
# Pre-transform design anchors; _tray_T() maps them onto the moved tray.
const PLATE_DESIGN := Vector2(580.0, 465.0)         # pizza centre
const DRINK_SLOT_BC_DESIGN := Vector2(782.0, 470.0) # drink bottom-centre on its slot
const DRINK_DROP_DESIGN := Rect2(690, 405, 165, 150)
const SERVE_SLOT_DESIGN := Rect2(335, 313, 111, 200)

func _tray_T(d: Vector2) -> Vector2:
	return TRAY_OFFSET + TRAY_SCALE * d

func _tray_rect(r: Rect2) -> Rect2:
	return Rect2(_tray_T(r.position), r.size * TRAY_SCALE)

func is_on_serve_slot(p: Vector2) -> bool:
	return _tray_rect(SERVE_SLOT_DESIGN).has_point(p)

func get_serve_slot_center() -> Vector2:
	return _tray_rect(SERVE_SLOT_DESIGN).get_center()

# dispenser controls
const POUR_BTN_RECT := Rect2(370.0, 116.0, 52.0, 52.0)   # green arrow
const MET_X := 320.0
const MET_W := 170.0
const MET_Y := 92.0
const MET_H := 13.0
# size + flavour buttons
const BTN_SIZE := 58.0
const SIZE_S_POS := Vector2(231.0, 106.0)
const SIZE_L_POS := Vector2(503.0, 106.0)
const FLAVOR_POS := [Vector2(205.0, 66.0), Vector2(205.0, 150.0), Vector2(520.0, 106.0)]  # cherry, peach, lime

# ---------- POUR TUNING ----------
const POUR_RATE := 0.35
const POUR_OVERFLOW := 1.15
const POUR_PERFECT_MIN := 0.85
const POUR_PERFECT_MAX := 0.90

# ---------- STATE ----------
var current_drink := ""            # reflects the glass on the tray slot (what gets served)
var current_drink_size := ""
var current_fill := 0.0
var current_serving_index := 0
var is_spawn_plate_empty := true
var served_pizza_node = null

var _step := "size"                # size | flavor | pour
var _pouring := false
var _pour_fill := 0.0
var _making_size := "L"
var _making_glass = null           # in-progress drink under the dispenser
var _line_glasses: Array = []      # finished drinks queued right of the machine
var _plated_glass = null           # the drink sitting on the tray slot

var _meter_zone: ColorRect
var _meter_fill: ColorRect
var _pour_btn: Button
var _step_buttons: Array = []

# Trash bin (left side): drag a pizza or drink onto it to bin it.
const BIN_RECT := Rect2(99, 391, 240, 125)
var _bin: TextureRect
var _bin_back: TextureRect
var _bin_front: TextureRect

func _ready() -> void:
	_build_meter_and_pour_button()
	_build_bin()
	_reset_making()

# ---------- TRASH BIN ----------
func _build_bin() -> void:
	_bin_back = _make_full_overlay("res://assets/serve_bin_back.png")
	_bin_back.visible = false
	_bin = _make_full_overlay("res://assets/serve_bin.png")
	_bin_front = _make_full_overlay("res://assets/serve_bin_front.png")
	_bin_front.visible = false

func _make_full_overlay(path: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.anchor_right = 1.0
	t.anchor_bottom = 1.0
	t.offset_right = 0
	t.offset_bottom = 0
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)
	return t

func is_on_bin(p: Vector2) -> bool:
	return BIN_RECT.has_point(p)

# Called by a dragged pizza (draggable_pizza) dropped on the bin.
func trash_served_item(node) -> void:
	served_pizza_node = null
	is_spawn_plate_empty = true
	await _trash_item(node)
	spawn_next_pizza()

# Slide an item down into the bin: back appears, item descends behind the front.
func _trash_item(node) -> void:
	_bin.visible = false
	_bin_back.visible = true
	_bin_front.visible = true
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.move_to_front()
	_bin_front.move_to_front()
	var start: Vector2 = node.global_position
	var tw = create_tween()
	tw.set_ease(Tween.EASE_IN)
	tw.set_trans(Tween.TRANS_QUAD)
	tw.tween_property(node, "global_position", start + Vector2(0, 240), 0.45)
	await tw.finished
	if is_instance_valid(node):
		node.queue_free()
	_bin.visible = true
	_bin_back.visible = false
	_bin_front.visible = false

func load_serving_station():
	if is_spawn_plate_empty:
		spawn_next_pizza()
	if _step == "size" and _step_buttons.is_empty():
		_show_size_buttons()

# ---------- PIZZA ON THE PLATE ----------
func spawn_next_pizza():
	if current_serving_index < Global.baked_pizzas.size():
		var pizza_data = Global.baked_pizzas[current_serving_index]
		served_pizza_node = draggable_pizza_scene.instantiate()
		add_child(served_pizza_node)
		served_pizza_node.global_position = _tray_T(PLATE_DESIGN)
		served_pizza_node.setup(pizza_data)
		served_pizza_node.scale = PIZZA_SCALE
		served_pizza_node.station_type = "serving"
		is_spawn_plate_empty = false
		current_serving_index += 1
		tray_front.move_to_front()
	else:
		served_pizza_node = null
		is_spawn_plate_empty = true

# ---------- DISPENSER: METER + POUR BUTTON ----------
func _build_meter_and_pour_button() -> void:
	_meter_zone = ColorRect.new()
	_meter_zone.color = Color(0.4, 0.75, 0.4, 0.95)
	_meter_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter_zone.position = Vector2(MET_X + POUR_PERFECT_MIN * MET_W, MET_Y)
	_meter_zone.size = Vector2((POUR_PERFECT_MAX - POUR_PERFECT_MIN) * MET_W, MET_H)
	add_child(_meter_zone)

	_meter_fill = ColorRect.new()
	_meter_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter_fill.position = Vector2(MET_X, MET_Y)
	_meter_fill.size = Vector2(0, MET_H)
	add_child(_meter_fill)

	_pour_btn = Button.new()
	_pour_btn.flat = true
	_pour_btn.modulate = Color(1, 1, 1, 0)
	_pour_btn.position = POUR_BTN_RECT.position
	_pour_btn.size = POUR_BTN_RECT.size
	_pour_btn.custom_minimum_size = POUR_BTN_RECT.size
	_pour_btn.pressed.connect(_on_pour_pressed)
	add_child(_pour_btn)

# ---------- STEP 1: SIZE ----------
func _show_size_buttons() -> void:
	_clear_step_buttons()
	_step = "size"
	_step_buttons.append(_make_circle_button(SIZE_S_POS, "S", "", _on_size_picked.bind("S")))
	_step_buttons.append(_make_circle_button(SIZE_L_POS, "L", "", _on_size_picked.bind("L")))

func _on_size_picked(s: String) -> void:
	_making_size = s
	# Spawn the empty cup shell and animate it dropping in before flavor is chosen
	if _making_glass != null and is_instance_valid(_making_glass):
		_making_glass.queue_free()
	_making_glass = drink_glass_scene.instantiate()
	add_child(_making_glass)
	_making_glass.build_shell(s)
	_making_glass.place_bc(POUR_BC + Vector2(0, -38))
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_BACK)
	tw.tween_property(_making_glass, "position", _making_glass.pos_for_bc(POUR_BC), 0.18)
	_show_flavor_buttons()

# ---------- STEP 2: FLAVOUR ----------
func _show_flavor_buttons() -> void:
	_clear_step_buttons()
	_step = "flavor"
	var flavors := ["cherry", "peach", "lime"]
	for i in range(3):
		var icon = "res://assets/ticket/drink_" + flavors[i] + ".png"
		_step_buttons.append(_make_circle_button(FLAVOR_POS[i], "", icon, _on_flavor_picked.bind(flavors[i])))

func _on_flavor_picked(flavor: String) -> void:
	_clear_step_buttons()
	_step = "pour"
	# Cup shell was already spawned in _on_size_picked; just apply the flavor now
	if _making_glass != null and is_instance_valid(_making_glass):
		_making_glass.apply_flavor(flavor)
	_pour_fill = 0.0
	_meter_fill.size = Vector2(0, MET_H)
	# Auto Drink cheat: pour a perfect glass automatically.
	if Global.has_auto_drink:
		_pour_fill = (POUR_PERFECT_MIN + POUR_PERFECT_MAX) * 0.5
		_making_glass.set_fill(_pour_fill)
		_update_meter()
		_finish_pour()

# ---------- STEP 3: POUR ----------
func _on_pour_pressed() -> void:
	if _step != "pour" or _making_glass == null:
		return
	if not _pouring:
		_pouring = true
	else:
		_pouring = false
		_finish_pour()

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if _pouring and _making_glass != null:
		_pour_fill += POUR_RATE * delta
		if _pour_fill >= POUR_OVERFLOW:
			_pour_fill = POUR_OVERFLOW
			_pouring = false
			_making_glass.set_fill(_pour_fill)
			_update_meter()
			_finish_pour()
			return
		_making_glass.set_fill(_pour_fill)
		_update_meter()

func _finish_pour() -> void:
	var g = _making_glass
	_making_glass = null
	_pouring = false
	_meter_fill.size = Vector2(0, MET_H)
	_reset_making()
	if g != null:
		g.drop_straw()
		# Wait half a second so the straw has time to fall in before the cup slides
		await get_tree().create_timer(0.5).timeout
		if not is_instance_valid(g):
			return
		g.set_draggable(true)
		g.dropped.connect(_on_glass_dropped)
		_line_glasses.append(g)
		_relayout_line()

func _update_meter() -> void:
	var met := clampf(_pour_fill, 0.0, 1.05)
	_meter_fill.size = Vector2(met * MET_W, MET_H)
	if _pour_fill > 1.0:
		_meter_fill.color = Color(0.85, 0.25, 0.25)
	elif _pour_fill >= POUR_PERFECT_MIN and _pour_fill <= POUR_PERFECT_MAX:
		_meter_fill.color = Color(0.4, 0.75, 0.4)
	else:
		_meter_fill.color = Color(0.95, 0.78, 0.35)

# ---------- DRINK DRAGGING: LINE <-> TRAY SLOT ----------
func _relayout_line() -> void:
	for i in range(_line_glasses.size()):
		var g = _line_glasses[i]
		if not is_instance_valid(g):
			continue
		var bc := LINE_BC_START + Vector2(LINE_DX * i, 0)
		var tw = create_tween()
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(g, "position", g.pos_for_bc(bc), 0.25)

func _on_glass_dropped(glass, drop_pos: Vector2) -> void:
	# Dropped on the bin -> trash the drink.
	if is_on_bin(drop_pos):
		_line_glasses.erase(glass)
		if glass == _plated_glass:
			_plated_glass = null
			_update_plated_data()
		_relayout_line()
		_trash_item(glass)
		return
	if _tray_rect(DRINK_DROP_DESIGN).has_point(drop_pos):
		_plate_glass(glass)
		return
	# Not dropped on the tray slot: send it (back) to the line.
	if glass == _plated_glass:
		_plated_glass = null
		_update_plated_data()
	if not _line_glasses.has(glass):
		_line_glasses.append(glass)
	_relayout_line()

func _plate_glass(glass) -> void:
	if _plated_glass != null and _plated_glass != glass:
		# Bump the previous drink back to the line
		if not _line_glasses.has(_plated_glass):
			_line_glasses.append(_plated_glass)
	_line_glasses.erase(glass)
	_plated_glass = glass
	var tw = create_tween()
	tw.tween_property(glass, "position", glass.pos_for_bc(_tray_T(DRINK_SLOT_BC_DESIGN)), 0.25)
	_update_plated_data()
	_relayout_line()
	tray_front.move_to_front()

func _update_plated_data() -> void:
	if _plated_glass != null and is_instance_valid(_plated_glass):
		current_drink = _plated_glass.flavor
		current_drink_size = _plated_glass.drink_size
		current_fill = _plated_glass.fill
	else:
		current_drink = ""
		current_drink_size = ""
		current_fill = 0.0

# ---------- BUTTON HELPER ----------
func _make_circle_button(pos: Vector2, txt: String, icon_path: String, cb: Callable) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = load("res://assets/btn_circle.png")
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.position = pos
	b.size = Vector2(BTN_SIZE, BTN_SIZE)
	b.custom_minimum_size = Vector2(BTN_SIZE, BTN_SIZE)
	b.pressed.connect(cb)
	add_child(b)
	if icon_path != "":
		var ic := TextureRect.new()
		ic.texture = load(icon_path)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.position = Vector2(BTN_SIZE * 0.18, BTN_SIZE * 0.18)
		ic.size = Vector2(BTN_SIZE * 0.64, BTN_SIZE * 0.64)
		b.add_child(ic)
	else:
		var lb := Label.new()
		lb.text = txt
		lb.add_theme_font_override("font", UiTheme.get_font())
		lb.add_theme_font_size_override("font_size", 26)
		lb.add_theme_color_override("font_color", UiTheme.FONT_DARK)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.position = Vector2.ZERO
		lb.size = Vector2(BTN_SIZE, BTN_SIZE)
		b.add_child(lb)
	return b

func _clear_step_buttons() -> void:
	for b in _step_buttons:
		if is_instance_valid(b):
			b.queue_free()
	_step_buttons.clear()

# ---------- RESET ----------
func _reset_making() -> void:
	_pouring = false
	_pour_fill = 0.0
	_making_size = "L"
	_step = "size"
	if _making_glass != null and is_instance_valid(_making_glass):
		_making_glass.queue_free()
	_making_glass = null
	if _meter_fill:
		_meter_fill.size = Vector2(0, MET_H)
	_clear_step_buttons()
	_show_size_buttons()

func reset_pour() -> void:
	# Called after an order is served: consume the plated drink, keep the line
	if _plated_glass != null and is_instance_valid(_plated_glass):
		_plated_glass.queue_free()
	_plated_glass = null
	_update_plated_data()
	_reset_making()

func slide_tray_out(pizza = null) -> void:
	const SLIDE_X     := 1300.0
	const DUR         := 0.45
	const TRAY_ORIGIN := Vector2(60.0, -78.0)
	# pizza is passed explicitly — served_pizza_node is already nulled by main.gd.
	if is_instance_valid(pizza):
		pizza.is_dragging = false
	var tw = create_tween()
	tw.set_parallel(true)
	tw.set_ease(Tween.EASE_IN)
	tw.set_trans(Tween.TRANS_QUAD)
	for part in [$TrayBack, $TicketSlotImg, $PlateImg, $DrinkSlotImg, $TrayFront]:
		tw.tween_property(part, "position", part.position + Vector2(SLIDE_X, 0), DUR)
	if is_instance_valid(pizza):
		tw.tween_property(pizza, "global_position",
				pizza.global_position + Vector2(SLIDE_X, 0), DUR)
	if _plated_glass != null and is_instance_valid(_plated_glass):
		tw.tween_property(_plated_glass, "position",
				_plated_glass.position + Vector2(SLIDE_X, 0), DUR)
	await tw.finished
	for part in [$TrayBack, $TicketSlotImg, $PlateImg, $DrinkSlotImg, $TrayFront]:
		part.position = TRAY_ORIGIN

func reset_scene(loaded_index: int = 0):
	if served_pizza_node != null:
		served_pizza_node.queue_free()
		served_pizza_node = null
	for g in _line_glasses:
		if is_instance_valid(g):
			g.queue_free()
	_line_glasses.clear()
	if _plated_glass != null and is_instance_valid(_plated_glass):
		_plated_glass.queue_free()
	_plated_glass = null
	_update_plated_data()
	_reset_making()
	current_serving_index = loaded_index
	is_spawn_plate_empty = true
