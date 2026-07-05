extends Control

# ─────────────────────────────────────────────────────────────────────────────
#  Item catalogue  (10 items in carousel order)
# ─────────────────────────────────────────────────────────────────────────────
const _ITEMS : Array = [
	{ "type": "bell",    "n": 0, "price": 100,
	  "title": "Customer Bell",
	  "desc":  "Plays a sound cue whenever a new customer enters the restaurant" },
	{ "type": "alarm",   "n": 1, "price": 100,
	  "title": "Oven Timer 1",
	  "desc":  "Alarm starts when the pizza is fully cooked" },
	{ "type": "alarm",   "n": 2, "price": 100,
	  "title": "Oven Timer 2",
	  "desc":  "Alarm starts when the pizza is fully cooked" },
	{ "type": "alarm",   "n": 3, "price": 100,
	  "title": "Oven Timer 3",
	  "desc":  "Alarm starts when the pizza is fully cooked" },
	{ "type": "alarm",   "n": 4, "price": 100,
	  "title": "Oven Timer 4",
	  "desc":  "Alarm starts when the pizza is fully cooked" },
	{ "type": "booster", "n": 1, "price": 150,
	  "title": "Oven Booster 1",
	  "desc":  "A button that allows you to speed up the cooking time while pressed" },
	{ "type": "booster", "n": 2, "price": 150,
	  "title": "Oven Booster 2",
	  "desc":  "A button that allows you to speed up the cooking time while pressed" },
	{ "type": "booster", "n": 3, "price": 150,
	  "title": "Oven Booster 3",
	  "desc":  "A button that allows you to speed up the cooking time while pressed" },
	{ "type": "booster", "n": 4, "price": 150,
	  "title": "Oven Booster 4",
	  "desc":  "A button that allows you to speed up the cooking time while pressed" },
	{ "type": "drink",   "n": 0, "price": 150,
	  "title": "Drink Pourer",
	  "desc":  "Pours the perfect drink every time" },
]
const _N := 10

# ─────────────────────────────────────────────────────────────────────────────
#  Layout
# ─────────────────────────────────────────────────────────────────────────────
# Focal point: screen position where the "current" item sits.
# Matches the static editor position of the template sprites (x=278, y=403.5).
const _FOCAL_X    := 278.0
const _FOCAL_Y    := 403.5
const _SPACING    := 220.0    # pixels between adjacent items
const _LERP_K     := 12.0     # scroll animation stiffness

# Distance from FOCAL_X at which the info panel appears/disappears.
const _SHOW_THRESH := 110.0

# Info-panel local-x offset from sprite x.
# Derived from the tscn: when sprite is at x=278 ($Items.x=0), each panel
# was positioned so its labels land at screen x ≈ 309–730.
#   BellBuy    at 100 → offset = 100-278 = -178
#   OvenBoosterBuy 309 → offset = 309-278 =  +31
#   OvenAlarmBuy  520  → offset = 520-278 = +242
#   PerfDrinkBuy  726  → offset = 726-278 = +448
const _INFO_OFF := { "bell": -178.0, "booster": 31.0, "alarm": 242.0, "drink": 448.0 }

# ─────────────────────────────────────────────────────────────────────────────
#  Scene refs
# ─────────────────────────────────────────────────────────────────────────────
@onready var _items_root    : Control  = $Items
@onready var _panel_bell    : Control  = $Items/BellBuy
@onready var _panel_alarm   : Control  = $Items/OvenAlarmBuy
@onready var _panel_booster : Control  = $Items/OvenBoosterBuy
@onready var _panel_drink   : Control  = $Items/PerfDrinkBuy
@onready var _funds_lbl     : Label    = $funds
@onready var _buy_lbl       : Label    = $Buy

# Template Sprite2Ds – used only as texture sources (hidden at runtime)
@onready var _tmpl_bell    : Sprite2D = $Items/BellBuy2
@onready var _tmpl_alarm   : Sprite2D = $Items/OvenAlarmBuy2
@onready var _tmpl_booster : Sprite2D = $Items/OvenBoosterBuy2
@onready var _tmpl_drink   : Sprite2D = $Items/PerfDrinkBuy2

# ─────────────────────────────────────────────────────────────────────────────
#  State
# ─────────────────────────────────────────────────────────────────────────────
var _sprites    : Array = []   # Sprite2D per item (created at runtime)
var _focal_idx  : int   = 0    # which item is targeted at FOCAL_X

var _alarm_tex   : Array = []  # index 0-3 → alarm 1-4
var _booster_tex : Array = []  # index 0-3 → booster 1-4

# ─────────────────────────────────────────────────────────────────────────────
func _ready() -> void:
	# ── Load numbered badge textures (generated PNGs) ─────────────────────────
	for i in range(1, 5):
		var at : Texture2D = load("res://assets/oven_alarm_buy_%d.png" % i)
		_alarm_tex.append(at if at != null else _tmpl_alarm.texture)

		var bt : Texture2D = load("res://assets/oven_booster_buy_%d.png" % i)
		_booster_tex.append(bt if bt != null else _tmpl_booster.texture)

	# ── Spawn item sprites ────────────────────────────────────────────────────
	for i in range(_N):
		var sp := Sprite2D.new()
		sp.scale    = Vector2(0.5, 0.5)
		sp.position = Vector2(_FOCAL_X + float(i) * _SPACING, _FOCAL_Y)
		sp.texture  = _item_texture(i)
		if _is_owned(i):
			sp.modulate = Color(0.50, 0.50, 0.50, 0.85)
		_items_root.add_child(sp)
		_sprites.append(sp)

	# ── Hide templates ────────────────────────────────────────────────────────
	_tmpl_bell.visible    = false
	_tmpl_alarm.visible   = false
	_tmpl_booster.visible = false
	_tmpl_drink.visible   = false

	# ── Hide info panels ──────────────────────────────────────────────────────
	for p : Control in [_panel_bell, _panel_alarm, _panel_booster, _panel_drink]:
		p.visible = false

	# Make the Buy label receive mouse clicks
	_buy_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	_buy_lbl.gui_input.connect(_on_buy_gui_input)

	_update_funds()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree():
		_update_funds()
		_refresh_owned_sprites()


# ─────────────────────────────────────────────────────────────────────────────
#  Helpers
# ─────────────────────────────────────────────────────────────────────────────
func _item_texture(i: int) -> Texture2D:
	var def : Dictionary = _ITEMS[i]
	match str(def["type"]):
		"bell":    return _tmpl_bell.texture
		"drink":   return _tmpl_drink.texture
		"alarm":   return _alarm_tex[int(def["n"]) - 1]
		"booster": return _booster_tex[int(def["n"]) - 1]
	return null


func _is_owned(i: int) -> bool:
	var def : Dictionary = _ITEMS[i]
	match str(def["type"]):
		"bell":    return Global.has_arrival_bell
		"drink":   return Global.has_auto_drink
		"alarm":   return Global.oven_alarm_owned[int(def["n"]) - 1]
		"booster": return Global.oven_booster_owned[int(def["n"]) - 1]
	return false


func _panel_for(typ: String) -> Control:
	match typ:
		"bell":    return _panel_bell
		"alarm":   return _panel_alarm
		"booster": return _panel_booster
		"drink":   return _panel_drink
	return null


# ─────────────────────────────────────────────────────────────────────────────
#  Input
# ─────────────────────────────────────────────────────────────────────────────
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT:          _move(-1)
			KEY_RIGHT:         _move(1)
			KEY_SPACE, KEY_ENTER: _try_buy()
			KEY_ESCAPE:        get_parent().switch_to_scene("day_results")

	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:   _move(-1)
			MOUSE_BUTTON_WHEEL_DOWN: _move(1)
			MOUSE_BUTTON_LEFT:
				# Buy when clicking on/near the focused item
				if not _sprites.is_empty():
					var mp     := get_global_mouse_position()
					var sp_pos : Vector2 = _sprites[_focal_idx].position
					if mp.distance_to(sp_pos) < 130.0:
						_try_buy()


func _move(dir: int) -> void:
	_focal_idx = (_focal_idx + dir + _N) % _N


# ─────────────────────────────────────────────────────────────────────────────
#  Process
# ─────────────────────────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_animate(delta)
	_refresh_panels()


func _animate(delta: float) -> void:
	for i in range(_N):
		# Signed slot-offset from focal, wrapped to nearest neighbour
		var d := float(i - _focal_idx)
		if d >  float(_N) * 0.5: d -= float(_N)
		elif d < -float(_N) * 0.5: d += float(_N)

		var target_x : float = _FOCAL_X + d * _SPACING
		var cur_x    : float = _sprites[i].position.x
		# Snap items that are wrapping (far off-screen) so the teleport is invisible.
		# Lerp only items that are already nearby.
		if absf(target_x - cur_x) > _SPACING * 4.0:
			_sprites[i].position.x = target_x
		else:
			_sprites[i].position.x = lerpf(cur_x, target_x, _LERP_K * delta)


func _refresh_panels() -> void:
	if _sprites.is_empty():
		return

	var sp_x : float  = _sprites[_focal_idx].position.x
	var dist : float  = absf(sp_x - _FOCAL_X)
	var def  : Dictionary = _ITEMS[_focal_idx]
	var typ  : String     = str(def["type"])

	# Hide all panels, then show the right one if item is near focal
	for p : Control in [_panel_bell, _panel_alarm, _panel_booster, _panel_drink]:
		p.visible = false

	if dist < _SHOW_THRESH:
		var panel := _panel_for(typ)
		if panel:
			panel.visible    = true
			panel.position.x = sp_x + float(_INFO_OFF.get(typ, 0.0))

			# Update numbered title text
			var title_lbl : Label = panel.get_node("Title")
			match typ:
				"alarm":   title_lbl.text = "Oven Timer %d"   % int(def["n"])
				"booster": title_lbl.text = "Oven Booster %d" % int(def["n"])

	# Update Buy label text and colour
	if _is_owned(_focal_idx):
		_buy_lbl.text     = "Owned"
		_buy_lbl.modulate = Color(0.7, 0.7, 0.7, 1.0)
	elif Global.total_cash < float(def["price"]):
		_buy_lbl.text     = "Buy"
		_buy_lbl.modulate = Color(0.45, 0.45, 0.45, 1.0)
	else:
		_buy_lbl.text     = "Buy"
		_buy_lbl.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _on_buy_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed:
		_try_buy()


func _refresh_owned_sprites() -> void:
	for i in range(_sprites.size()):
		if _is_owned(i):
			_sprites[i].modulate = Color(0.50, 0.50, 0.50, 0.85)
		else:
			_sprites[i].modulate = Color(1.0, 1.0, 1.0, 1.0)


# ─────────────────────────────────────────────────────────────────────────────
#  Purchase
# ─────────────────────────────────────────────────────────────────────────────
func _try_buy() -> void:
	if _sprites.is_empty():
		return
	if absf(_sprites[_focal_idx].position.x - _FOCAL_X) >= _SHOW_THRESH:
		return
	if _is_owned(_focal_idx):
		return

	var def   : Dictionary = _ITEMS[_focal_idx]
	var price : float      = float(def["price"])
	if Global.total_cash < price:
		_flash_msg("Not enough cash!")
		return

	Global.total_cash -= price
	_apply_purchase(_focal_idx)
	_sprites[_focal_idx].modulate = Color(0.50, 0.50, 0.50, 0.85)
	_update_funds()


func _apply_purchase(i: int) -> void:
	var def : Dictionary = _ITEMS[i]
	match str(def["type"]):
		"bell":    Global.has_arrival_bell                       = true
		"drink":   Global.has_auto_drink                         = true
		"alarm":   Global.oven_alarm_owned[int(def["n"]) - 1]   = true
		"booster": Global.oven_booster_owned[int(def["n"]) - 1] = true


# ─────────────────────────────────────────────────────────────────────────────
#  UI helpers
# ─────────────────────────────────────────────────────────────────────────────
func _update_funds() -> void:
	if not is_instance_valid(_funds_lbl):
		return
	_funds_lbl.text = "Total funds: $%d" % int(Global.total_cash)


func _flash_msg(msg: String) -> void:
	var orig := _funds_lbl.text
	_funds_lbl.text = msg
	await get_tree().create_timer(1.5).timeout
	if is_instance_valid(_funds_lbl):
		_funds_lbl.text = orig


# Kept for compatibility with any old signal wiring
func _on_back_btn_pressed() -> void:
	get_parent().switch_to_scene("day_results")


func _on_resume_btn_pressed() -> void:
	get_parent().toggle_pause()
