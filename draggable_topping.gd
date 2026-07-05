extends Area2D

var type: String = ""
var is_dragging: bool = true
var placed: bool = false

@onready var sprite = $Sprite2D

func setup(topping_type: String):
	type = topping_type
	sprite.texture = load(Global.topping_texture_path(type))

func _process(delta: float) -> void:
	if is_dragging:
		global_position = get_global_mouse_position()

# 1. GLOBAL INPUT FOR DROPPING (Highly Reliable)
func _input(event: InputEvent) -> void:
	# If we are holding the item, ANY left-click release on the screen will drop it
	if is_dragging and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			is_dragging = false
			_check_placement()

# 2. LOCAL INPUT FOR PICKING IT BACK UP
func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	# If it is resting on the pizza, a left-click picks it back up
	if not is_dragging and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			is_dragging = true
			placed = false

func _check_placement():
	# Force Godot to sync the physics engine so the collision boxes catch up to the mouse
	await get_tree().physics_frame
	
	var overlapping_areas = get_overlapping_areas()
	var on_pizza = false

	for area in overlapping_areas:
		if "PizzaDropZone" in area.name:
			on_pizza = true
			break

	if on_pizza:
		placed = true
	else:
		# Didn't land on the pizza — discard it.
		queue_free()
