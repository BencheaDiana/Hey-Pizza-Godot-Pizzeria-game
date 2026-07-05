extends Control
@onready var dough_step = $DoughStep
@onready var sauce_step = $SauceStep
@onready var cheese_step = $CheeseStep
@onready var topping_step = $ToppingStep
@onready var topping_container = $"Pizza Plate/ToppingContainer"

var draggable_topping_scene = preload("res://draggable_topping.tscn")

@onready var full_normal_dough = $"Pizza Plate/NormalDough"
@onready var full_fluffy_dough = $"Pizza Plate/FluffyDough"
@onready var sauce_layer = $"Pizza Plate/Sauce"
@onready var pizza_plate = $"Pizza Plate"
@onready var paddle_img = $PaddleImg

var _sliding := false

@onready var normal_cheese = $"Pizza Plate/CheeseRaw"
@onready var vegan_cheese = $"Pizza Plate/CheeseVRaw"
@onready var slide_img = $"ToppingStep/SlideImg"

# Seasonal topping containers (shown only in their respective season)
@onready var _pepper_container    : Node = $"ToppingStep/PepperContainer"    # Spring  (0)
@onready var _pineapple_container : Node = $"ToppingStep/PineappleContainer" # Summer  (1)
@onready var _corn_container      : Node = $"ToppingStep/CornContainer"      # Autumn  (2)
@onready var _ham_container       : Node = $"ToppingStep/HamContainer"       # Winter  (3)

var selected_dough = ""
var selected_cheese = ""
var selected_sauce = ""

func _ready() -> void:
	full_normal_dough.texture = load("res://assets/raw_normal_dough.png")
	full_fluffy_dough.texture = load("res://assets/raw_fluffy_dough.png")
	normal_cheese.texture = load("res://assets/raw_normal_cheese.png")
	vegan_cheese.texture = load("res://assets/raw_vegan_cheese.png")

	# DoughStep shows by default; the rest reveal as the build progresses.
	sauce_step.hide()
	cheese_step.hide()
	topping_step.hide()
	full_normal_dough.hide()
	full_fluffy_dough.hide()
	sauce_layer.hide()
	normal_cheese.hide()
	vegan_cheese.hide()

	_update_seasonal_toppings()


# Show only the seasonal topping that matches the current season.
func _update_seasonal_toppings() -> void:
	var s := Global.get_season_index()   # 0=Spring 1=Summer 2=Fall 3=Winter
	_pepper_container.visible    = (s == 0)
	_pineapple_container.visible = (s == 1)
	_corn_container.visible      = (s == 2)
	_ham_container.visible       = (s == 3)

# --- CAN SELECTION BUTTONS ---
func _on_normal_dough_pressed() -> void: dough_selected("normal")
func _on_fluffy_dough_pressed() -> void: dough_selected("fluffy")
func _on_red_sauce_pressed() -> void: sauce_selected("sweet")
func _on_hot_sauce_pressed() -> void: sauce_selected("hot")
func _on_normal_cheese_pressed() -> void: cheese_selected("normal")
func _on_vegan_cheese_pressed() -> void: cheese_selected("vegan")

# --- MANAGER FUNCTIONS ---
func dough_selected(type: String):
	selected_dough = type
	if type == "normal":
		full_normal_dough.show()
	elif type == "fluffy":
		full_fluffy_dough.show()
	await _slide_step(dough_step, sauce_step)

func sauce_selected(sauce_type: String):
	selected_sauce = sauce_type
	# Sauce is now its own layer painted on top of the dough.
	sauce_layer.texture = load(Global.sauce_texture_path(sauce_type))
	sauce_layer.show()
	await _slide_step(sauce_step, cheese_step)

func cheese_selected(type: String):
	selected_cheese = type
	if type == "normal":
		normal_cheese.show()
	elif type == "vegan":
		vegan_cheese.show()
	_update_seasonal_toppings()
	# Keep the done button hidden during the slide so it just pops in afterwards
	slide_img.hide()
	await _slide_step(cheese_step, topping_step)
	slide_img.show()

func _slide_step(out_node: Control, in_node: Control) -> void:
	const ARC_X := 193.0   # tan(15°) × 720
	const ARC_Y := 720.0   # enough to clear the screen vertically

	# Incoming panel starts above, offset to the RIGHT (15° right of up)
	in_node.position = Vector2(ARC_X, -ARC_Y)
	in_node.show()

	var t = get_tree().create_tween()
	t.set_parallel(true)
	t.set_ease(Tween.EASE_IN_OUT)
	t.set_trans(Tween.TRANS_QUAD)
	# Outgoing slides down and to the LEFT (15° left of down)
	t.tween_property(out_node, "position", Vector2(-ARC_X, ARC_Y), 0.35)
	# Incoming slides from up-right to centre
	t.tween_property(in_node, "position", Vector2.ZERO, 0.35)
	await t.finished

	out_node.hide()
	out_node.position = Vector2.ZERO  # reset so cancel + restart works cleanly

func _on_pep_pressed() -> void:
	spawn_topping("pepperoni")

func _on_mush_pressed() -> void:
	spawn_topping("mushrooms")

func _on_olive_pressed() -> void:
	spawn_topping("olives")

func spawn_topping(type: String):
	var new_topping = draggable_topping_scene.instantiate()
	
	# Spawn inside ontainer. 
	# guarantees "position" property is instantly relative to the center (0,0) of the pizza
	topping_container.add_child(new_topping) 
	
	new_topping.setup(type)
	
	# Snap to the mouse immediately so it drags smoothly out of the basket
	new_topping.global_position = get_global_mouse_position()
	
func _on_confirm_pressed() -> void:
	# Block during the slide animation and until the build is complete (cheese chosen)
	if _sliding or selected_cheese == "":
		return

	var game_manager = get_parent()

	var final_toppings = []
	# Grab the exact, absolute center of the collision zone you just made
	var pizza_center = $"Pizza Plate/PizzaDropZone".global_position

	for child in topping_container.get_children():
		if child.placed:
			final_toppings.append({
				"type": child.type,
				# Subtracting vectors gives us the pure mathematical offset from the center (0,0)
				"pos": child.global_position - pizza_center
			})

	if game_manager.has_method("submit_pizza"):
		# Add the pizza to memory, then run the paddle slide (clears the pizza itself).
		game_manager.submit_pizza(selected_dough, selected_sauce, selected_cheese, final_toppings)
		await _play_slide_animation()

func _play_slide_animation() -> void:
	_sliding = true
	var slide := 1200.0

	# 1. Slide the paddle + pizza out to the right, off-screen.
	# get_tree().create_tween() is used throughout so these tweens are SceneTree-
	# level and keep running even if the player switches scenes mid-animation
	# (which sets process_mode = DISABLED on this node, halting node-bound tweens).
	var t1 = get_tree().create_tween()
	t1.set_parallel(true)
	t1.set_ease(Tween.EASE_IN)
	t1.set_trans(Tween.TRANS_QUAD)
	t1.tween_property(pizza_plate, "position", Vector2(slide, 0), 0.4)
	t1.tween_property(paddle_img, "position", Vector2(slide, 0), 0.4)
	await t1.finished

	# 2. Teleport to the far right (off-screen) and clear the finished pizza,
	#    so the paddle comes back carrying a fresh empty plate.
	pizza_plate.position = Vector2(slide, 0)
	paddle_img.position = Vector2(slide, 0)
	reset_station()

	# 3. Slide back in from the left to the centre.
	var t2 = get_tree().create_tween()
	t2.set_parallel(true)
	t2.set_ease(Tween.EASE_OUT)
	t2.set_trans(Tween.TRANS_QUAD)
	t2.tween_property(pizza_plate, "position", Vector2.ZERO, 0.45)
	t2.tween_property(paddle_img, "position", Vector2.ZERO, 0.45)
	await t2.finished
	_sliding = false

func reset_station():
	selected_dough = ""
	selected_sauce = ""
	selected_cheese = ""
	
	full_normal_dough.texture = load("res://assets/raw_normal_dough.png")
	full_fluffy_dough.texture = load("res://assets/raw_fluffy_dough.png")

	full_normal_dough.hide()
	full_fluffy_dough.hide()
	sauce_layer.hide()
	normal_cheese.hide()
	vegan_cheese.hide()

	# Hide the topping step and clear out any leftover toppings
	topping_step.hide()
	for child in topping_container.get_children():
		child.queue_free()

	# Back to the first step (pick a dough).
	sauce_step.hide()
	cheese_step.hide()
	dough_step.show()


func _on_cancel_pressed() -> void:
	# Nothing built yet, or already animating. ignore.
	if _sliding or selected_dough == "":
		return
	_sliding = true

	# Slide pizza plate + paddle downward off-screen.
	var tw = get_tree().create_tween()
	tw.set_parallel(true)
	tw.set_ease(Tween.EASE_IN)
	tw.set_trans(Tween.TRANS_QUAD)
	tw.tween_property(pizza_plate, "position", Vector2(0, 720), 0.4)
	tw.tween_property(paddle_img,  "position", Vector2(0, 720), 0.4)
	await tw.finished

	# Clear the pizza, then slide the empty plate back up from below.
	reset_station()

	var tw2 = get_tree().create_tween()
	tw2.set_parallel(true)
	tw2.set_ease(Tween.EASE_OUT)
	tw2.set_trans(Tween.TRANS_QUAD)
	tw2.tween_property(pizza_plate, "position", Vector2.ZERO, 0.45)
	tw2.tween_property(paddle_img,  "position", Vector2.ZERO, 0.45)
	await tw2.finished
	_sliding = false


func _on_corn_btn_pressed() -> void:
	spawn_topping("corn")


func _on_ham_btn_pressed() -> void:
	spawn_topping("ham")


func _on_pineapple_btn_pressed() -> void:
	spawn_topping("pineapple")


func _on_pepper_btn_pressed() -> void:
	spawn_topping("pepper")
