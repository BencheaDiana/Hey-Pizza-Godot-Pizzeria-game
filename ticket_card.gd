extends DraggableControl

# An order ticket: tap to serve, or drag between the focus slot and the line.
# Drag/drop/tap input is handled by DraggableControl; see the _on_* overrides below.
signal serve_pressed
signal drag_started(card)
signal dropped(card, drop_pos)

@onready var card_bg = $CardBg
@onready var number_icon = $NumberIcon
@onready var drink_icon = $DrinkIcon
@onready var size_icon = $SizeIcon
@onready var dough_icon = $DoughIcon
@onready var cheese_icon = $CheeseIcon
@onready var sauce_icon = $SauceIcon
@onready var topping_icons = [$ToppingIcon1, $ToppingIcon2, $ToppingIcon3]
@onready var amount_icons = [$AmountIcon1, $AmountIcon2, $AmountIcon3]

var order_id := -1

var _drag_base_scale := Vector2.ONE
var _snap_pos := Vector2(-99999.0, -99999.0)

func set_snap_target(pos: Vector2) -> void:
	_snap_pos = pos

func clear_snap_target() -> void:
	_snap_pos = Vector2(-99999.0, -99999.0)

func _ready() -> void:
	card_bg.texture = load("res://assets/ticket/card.png")
	# Handle drag + tap on the card root; the ServeBtn just stays out of the way.
	mouse_filter = Control.MOUSE_FILTER_STOP
	$ServeBtn.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _on_drag_start() -> void:
	_drag_base_scale = scale
	move_to_front()
	drag_started.emit(self)

func _on_drag_move(mouse_pos: Vector2) -> void:
	_update_snap_scale(mouse_pos)

func _on_drop(drop_pos: Vector2) -> void:
	dropped.emit(self, drop_pos)

func _on_tap() -> void:
	serve_pressed.emit()

func setup(order: Dictionary) -> void:
	order_id = int(order.get("id", -1))
	# Order number as a digit sprite (1-6 available).
	var num := int(order.get("num", 0))
	if num >= 1 and num <= 6:
		number_icon.texture = load("res://assets/ticket/num" + str(num) + ".png")
		number_icon.visible = true
	else:
		number_icon.visible = false
	# Top row: drink flavour + size
	var drink := str(order.get("drink", ""))
	if drink != "":
		drink_icon.texture = load("res://assets/ticket/drink_" + drink + ".png")
		size_icon.texture = load("res://assets/ticket/" + str(order.get("size", "S")) + ".png")
		drink_icon.visible = true
		size_icon.visible = true
	else:
		drink_icon.visible = false
		size_icon.visible = false

	# Middle rows: up to 3 toppings + amounts
	var toppings: Array = order.get("toppings", [])
	for i in range(3):
		if i < toppings.size():
			var t = toppings[i]
			topping_icons[i].texture = load(Global.topping_texture_path(t["type"]))
			var amt := clampi(int(t["amount"]), 1, 6)
			amount_icons[i].texture = load("res://assets/ticket/x" + str(amt) + ".png")
			topping_icons[i].visible = true
			amount_icons[i].visible = true
		else:
			topping_icons[i].visible = false
			amount_icons[i].visible = false

	# Bottom row: dough · sauce · cheese
	dough_icon.texture = load("res://assets/ticket/dough_" + str(order.get("dough", "normal")) + ".png")
	cheese_icon.texture = load("res://assets/ticket/cheese_" + str(order.get("cheese", "normal")) + ".png")
	var sauce := str(order.get("sauce", "sweet"))
	sauce_icon.texture = load("res://assets/ticket/sauce_" + ("red" if sauce == "sweet" else "hot") + ".png")

func _update_snap_scale(mouse_pos: Vector2) -> void:
	if _snap_pos.x < -9000.0:
		return
	const FAR := 150.0
	const NEAR := 20.0
	var dist := mouse_pos.distance_to(_snap_pos)
	var t := clampf((dist - NEAR) / (FAR - NEAR), 0.0, 1.0)
	var s := lerpf(0.75, _drag_base_scale.x, t)
	scale = Vector2(s, s)

func _on_serve_btn_pressed() -> void:
	serve_pressed.emit()
