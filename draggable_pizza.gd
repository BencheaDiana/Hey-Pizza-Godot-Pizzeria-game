extends Area2D

@onready var dough_sprite = $Dough
@onready var sauce_sprite = $Sauce
@onready var cheese_sprite = $Cheese

var is_dragging = false
var pizza_data = {}
var has_left_spawn: bool = false
var cooked_time: float = 0.0
var is_in_oven: bool = false
var current_timer_bar: ProgressBar = null
var station_type: String = "baking" # daefaults to baking, but Serving Scene overrides it
var current_cook_state: String = "raw"
var start_drag_position: Vector2 = Vector2.ZERO

# Clock-based cooking: each frame we add (game_clock advance since last update) ×
# the current cook rate. game_clock only ticks while unpaused, so cooking continues
# while the baking scene is hidden (caught up on return) but freezes during pause.
# The cook rate is normally slow but rises while the Oven Booster button is held.
var _last_cook_clock: float = 0.0

# Saved oven state so snap-back can restore cooking without re-dropping.
var _snap_back_in_oven: bool = false
var _snap_back_timer_bar: ProgressBar = null

@onready var toppings_pivot = $ToppingsPivot

func setup(data: Dictionary):
	pizza_data = data
	scale = Vector2(0.30, 0.30)
	
	if not pizza_data.has("cooked_time"):
		pizza_data["cooked_time"] = 0.0
	else:
		cooked_time = pizza_data["cooked_time"]
		
	var saved_toppings = pizza_data.get("toppings", [])
	for t in saved_toppings:
		var t_sprite = Sprite2D.new()
		t_sprite.texture = load(Global.topping_texture_path(t["type"]))
		t_sprite.position = t["pos"] # Restores the exact layout
		toppings_pivot.add_child(t_sprite)
	# Restore the cook state that was saved when the pizza was baked
	current_cook_state = pizza_data.get("cook_state", "raw")
	update_visuals()
	
func update_visuals():
	# Cooked + overcooked share the "cooked" textures, overcooked adds a char tint
	var state = "raw"
	if current_cook_state == "cooked" or current_cook_state == "overcooked":
		state = "cooked"

	var dough_type = pizza_data.get("dough", "normal")
	var sauce_type = pizza_data.get("sauce", "sweet")
	var cheese_type = pizza_data.get("cheese", "normal")

	dough_sprite.texture = load("res://assets/" + state + "_" + dough_type + "_dough.png")
	sauce_sprite.texture = load(Global.sauce_texture_path(sauce_type))
	cheese_sprite.texture = load("res://assets/" + state + "_" + cheese_type + "_cheese.png")
	sauce_sprite.show()
	cheese_sprite.show()

	# --- THE MODULATE TRICK ---
	if current_cook_state == "overcooked":
		# Turn the whole pizza dark gray/charred
		dough_sprite.modulate = Color(0.3, 0.3, 0.3)
		sauce_sprite.modulate = Color(0.3, 0.3, 0.3)
		cheese_sprite.modulate = Color(0.3, 0.3, 0.3)
		toppings_pivot.modulate = Color(0.3, 0.3, 0.3)
	else:
		# Reset to normal, healthy colors
		dough_sprite.modulate = Color(1, 1, 1)
		sauce_sprite.modulate = Color(1, 1, 1)
		cheese_sprite.modulate = Color(1, 1, 1)

		# Give cooked toppings that slight bake shadow
		if current_cook_state == "cooked":
			toppings_pivot.modulate = Color(0.8, 0.8, 0.8)
		else:
			toppings_pivot.modulate = Color(1, 1, 1)
							
func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
		
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			is_dragging = true
			start_drag_position = global_position

			# Save oven state in case the player drops the pizza and misses — snap-back
			# needs to restore cooking without the pizza having to be re-dropped.
			_snap_back_in_oven = is_in_oven
			_snap_back_timer_bar = current_timer_bar

			is_in_oven = false
			if current_timer_bar:
				current_timer_bar.value = 0.0
			current_timer_bar = null
			
		else:
			is_dragging = false
			_handle_pizza_drop()

func _handle_pizza_drop():
	# Force Godot to sync the physics engine
	await get_tree().physics_frame

	# Serving station: dropping on the bin trashes the pizza (slides into the table)
	var my_parent = get_parent()
	if station_type == "serving" and my_parent.has_method("is_on_bin") and my_parent.is_on_bin(global_position):
		my_parent.trash_served_item(self)
		return

	var overlapping_areas = get_overlapping_areas()
	var landed_safely = false
	var thrown_in_trash = false # Track if it went in the bin

	var my_scene = get_parent()

	for area in overlapping_areas:
		# area.owner is the scene root the area was saved with; skip foreign scenes
		if area.owner != my_scene:
			continue

		if "Oven" in area.name and station_type != "serving":
			global_position = area.global_position
			is_in_oven = true
			landed_safely = true

			# Start counting cook time from now (continues from current cooked_time)
			_last_cook_clock = Global.game_clock

			var oven_parent = area.get_parent()
			if oven_parent.has_node("TimerBar"):
				current_timer_bar = oven_parent.get_node("TimerBar")
			break
			
		elif "Bin" in area.name:
			thrown_in_trash = true
			landed_safely = true
			break # FIX: Do NOT 'return' here. Let the code continue
			
		elif "Plate" in area.name or "Finished" in area.name:
			global_position = area.global_position
			landed_safely = true
			
			if "Finished" in area.name:
				# Add to the baked queue immediately so serving can pick it up
				Global.baked_pizzas.append(pizza_data)
				# Slide the pizza off to the right, then free it
				input_pickable = false
				is_dragging = false
				var tw = create_tween()
				tw.set_ease(Tween.EASE_IN)
				tw.set_trans(Tween.TRANS_CUBIC)
				tw.tween_property(self, "global_position",
						global_position + Vector2(400.0, 0.0), 0.3)
				await tw.finished
				queue_free()
				return
				
			break
			
	# Handle Snap-Back if it missed everything
	if not landed_safely:
		var tween = create_tween()
		tween.tween_property(self, "global_position", start_drag_position, 0.2)
		await tween.finished

		# Restore oven cooking state. We re-stamp the entry time so the time
		# spent dragging doesn't count against the pizza.
		is_in_oven = _snap_back_in_oven
		current_timer_bar = _snap_back_timer_bar
		if is_in_oven:
			_last_cook_clock = Global.game_clock
		# Nothing changed position-wise, so skip all spawn logic
		return
		
	# Check Spawn Plate Logic (before deleting the pizza)
	if not has_left_spawn and get_parent().has_method("spawn_next_pizza"):
		var spawn_pos = get_parent().spawn_point.global_position
		
		if station_type == "serving":
			# spawn next if the current one goes in the trash
			if thrown_in_trash:
				has_left_spawn = true
				get_parent().is_spawn_plate_empty = true 
				get_parent().spawn_next_pizza()
		else:
			# spawn next if dragged away OR trashed
			if global_position.distance_to(spawn_pos) > 50.0 or thrown_in_trash:
				has_left_spawn = true
				get_parent().is_spawn_plate_empty = true 
				get_parent().spawn_next_pizza()
			
	# safely delete the pizza if it's in the trash
	if thrown_in_trash:
		queue_free()
										
func _process(delta: float) -> void:
	if is_dragging:
		global_position = get_global_mouse_position()
		
	if is_in_oven:
		# Add the unpaused seconds since the last update × the current cook rate.
		# Hidden time is caught up here on return (always at base rate); the rate
		# only rises while the player holds the Oven Booster button for this oven.
		var elapsed = Global.game_clock - _last_cook_clock
		_last_cook_clock = Global.game_clock
		var oven_idx := -1
		if is_instance_valid(current_timer_bar):
			var oven_name: String = current_timer_bar.get_parent().name
			if oven_name.begins_with("Oven") and oven_name.length() > 4:
				oven_idx = int(oven_name.substr(4)) - 1
		cooked_time += elapsed * Global.current_cook_rate(oven_idx)
		pizza_data["cooked_time"] = cooked_time
		
		var new_state = "raw"
		if cooked_time > 10.0:
			new_state = "overcooked"
		elif cooked_time >= 7.0:
			new_state = "cooked"
			
		if new_state != current_cook_state:
			current_cook_state = new_state
			pizza_data["cook_state"] = new_state  # Persist so serving scene can restore it
			update_visuals()
		
		if current_timer_bar:
			current_timer_bar.max_value = 10.0
			current_timer_bar.value = min(cooked_time, 10.0)
			
			var style_box = StyleBoxFlat.new()
			if cooked_time < 7.0:
				style_box.bg_color = Color.YELLOW
			elif cooked_time <= 10.0:
				style_box.bg_color = Color.ORANGE
			else: 
				style_box.bg_color = Color.RED
			current_timer_bar.add_theme_stylebox_override("fill", style_box)
