extends Control

@onready var spawn_point = $LeftPlatform/SpawnPoint
@onready var oven_fire = $OvenFire
var draggable_pizza_scene = preload("res://draggable_pizza.tscn")
var current_pizza_index: int = 0
var is_spawn_plate_empty: bool = true
var current_plate_pizza = null   # the raw pizza currently on the spawn plate
var _oven_delete_btns: Dictionary = {}  # pizza node → its delete button
var _pizzas: Array = []               # every pizza spawned this day (untyped for duck typing)

# Per-oven booster Area2D nodes and their Sprite2D icons.
var _booster_nodes: Array = []   # [Area2D, ...]  one per oven (index 0-3)
var _booster_sprites: Array = [] # [Sprite2D, ...] matching sprites

func _ready() -> void:
	_setup_new_oven_layout()
	_setup_booster_nodes()
	_animate_fire()

func _setup_new_oven_layout() -> void:
	$LeftPlatform.visible = false
	$Table2.visible = false
	for oven in $Node2D.get_children():
		if oven.has_node("Sprite2D"):
			oven.get_node("Sprite2D").visible = false
		# Timer bar fill direction.
		if oven.has_node("TimerBar"):
			var bar: ProgressBar = oven.get_node("TimerBar")
			bar.anchor_left = 0
			bar.anchor_top = 0
			bar.anchor_right = 0
			bar.anchor_bottom = 0
			bar.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
		# Oven Binzones are position markers for delete buttons.
		for child in oven.get_children():
			if child.name.begins_with("Binzone") and child is Area2D:
				child.monitorable = false
				child.monitoring = false
	# Bin Binzone is the position/size marker for the spawn-plate X button.
	$Bin.visible = false
	if $Bin.has_node("Binzone"):
		$Bin/Binzone.monitorable = false
		$Bin/Binzone.monitoring = false
	var btn_size: float = 65
	var x_btn := TextureButton.new()
	x_btn.texture_normal = load("res://assets/cancel_btn_bake.png")
	x_btn.ignore_texture_size = true
	x_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	x_btn.custom_minimum_size = Vector2(btn_size, btn_size)
	x_btn.size = Vector2(btn_size, btn_size)
	x_btn.position = $Bin/Binzone/CollisionShape2D.global_position
	x_btn.pressed.connect(_on_trash_x_pressed)
	add_child(x_btn)

func _setup_booster_nodes() -> void:
	# Collect the booster Area2D and Sprite2D for each oven, connect input events.
	var oven_names = ["Oven1", "Oven2", "Oven3", "Oven4"]
	for i in range(4):
		var oven = $Node2D.get_node(oven_names[i])
		var booster: Area2D = oven.get_node("booster")
		var sprite: Sprite2D = booster.get_node("Sprite2D")
		_booster_nodes.append(booster)
		_booster_sprites.append(sprite)
		# Connect mouse input for hold-to-boost.
		var idx = i  # capture for lambda
		booster.input_event.connect(func(_viewport, event, _shape):
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
				Global.oven_boost_active[idx] = event.pressed
		)

func _refresh_booster_visuals() -> void:
	# Show the booster icon only for ovens where the upgrade has been purchased.
	for i in range(4):
		_booster_sprites[i].visible = Global.oven_booster_owned[i]

func _process(_delta: float) -> void:
	_update_oven_delete_buttons()

func _update_oven_delete_buttons() -> void:
	# Drop stale pizza references.
	_pizzas = _pizzas.filter(func(p): return is_instance_valid(p))

	# Remove buttons for pizzas no longer in the oven.
	var to_remove: Array = []
	for pizza in _oven_delete_btns.keys():
		if not is_instance_valid(pizza) or not pizza.is_in_oven:
			to_remove.append(pizza)
	for pizza in to_remove:
		if is_instance_valid(_oven_delete_btns[pizza]):
			_oven_delete_btns[pizza].queue_free()
		_oven_delete_btns.erase(pizza)

	# Add buttons for pizzas now in the oven.
	for pizza in _pizzas:
		if pizza.is_in_oven and not _oven_delete_btns.has(pizza):
			_spawn_oven_delete_btn(pizza)

func _spawn_oven_delete_btn(pizza) -> void:
	# Position: center of the oven's Binzone collision zone.
	var btn_pos: Vector2 = pizza.global_position  # fallback: pizza center
	if is_instance_valid(pizza.current_timer_bar):
		var oven: Node = pizza.current_timer_bar.get_parent()
		for child in oven.get_children():
			if child.name.begins_with("Binzone"):
				var gp = child.get("global_position")
				if gp != null:
					btn_pos = gp
				break

	# Size: 1/5 of the pizza's diameter (oven circle radius × 2 ÷ 5).
	var oven_cs := $Node2D/Oven1/OvenZone/CollisionShape2D
	var oven_r: float = (oven_cs.shape as CircleShape2D).radius
	var btn_size: float = oven_r * 2.0 / 4.0

	var btn := TextureButton.new()
	btn.texture_normal = load("res://assets/cancel_btn_bake.png")
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.custom_minimum_size = Vector2(btn_size, btn_size)
	btn.size = Vector2(btn_size, btn_size)
	btn.position = btn_pos - Vector2(btn_size * 0.5, btn_size * 0.5)
	btn.pressed.connect(_on_oven_delete_pressed.bind(pizza))
	add_child(btn)
	_oven_delete_btns[pizza] = btn

func _on_oven_delete_pressed(pizza) -> void:
	if not is_instance_valid(pizza):
		return
	# Remove the button immediately.
	if _oven_delete_btns.has(pizza):
		if is_instance_valid(_oven_delete_btns[pizza]):
			_oven_delete_btns[pizza].queue_free()
		_oven_delete_btns.erase(pizza)
	# Reset the timer bar for this oven slot.
	if is_instance_valid(pizza.current_timer_bar):
		pizza.current_timer_bar.value = 0.0
	pizza.is_in_oven = false
	pizza.current_timer_bar = null
	# Slide the pizza downward and free it.
	var tw = create_tween()
	tw.set_ease(Tween.EASE_IN)
	tw.set_trans(Tween.TRANS_QUAD)
	tw.tween_property(pizza, "global_position", pizza.global_position + Vector2(0, 400), 0.4)
	await tw.finished
	if is_instance_valid(pizza):
		pizza.queue_free()

func _on_trash_x_pressed() -> void:
	# Trash the raw pizza on the spawn plate: slide it down out of view, then refill.
	if not is_instance_valid(current_plate_pizza) or current_plate_pizza.is_in_oven:
		return
	var p = current_plate_pizza
	current_plate_pizza = null
	is_spawn_plate_empty = true
	p.is_dragging = false
	var tw = create_tween()
	tw.set_ease(Tween.EASE_IN)
	tw.set_trans(Tween.TRANS_QUAD)
	tw.tween_property(p, "global_position", p.global_position + Vector2(0, 380), 0.5)
	await tw.finished
	if is_instance_valid(p):
		p.queue_free()
	spawn_next_pizza()

func _animate_fire() -> void:
	oven_fire.scale = Vector2(1.02, 1.02)
	var t = create_tween().set_loops()
	t.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(oven_fire, "position", Vector2(0, 2), 1.8)
	t.parallel().tween_property(oven_fire, "modulate", Color(1, 0.95, 0.88), 1.8)
	t.tween_property(oven_fire, "position", Vector2(0, -2), 1.8)
	t.parallel().tween_property(oven_fire, "modulate", Color(1, 1, 1), 1.8)

func check_for_new_pizzas():
	# Refresh booster visuals whenever we enter the baking scene.
	_refresh_booster_visuals()
	if is_spawn_plate_empty:
		spawn_next_pizza()

func _get_pizza_scale() -> float:
	# Match the pizza's visual size to the oven zone's collision circle.
	var cs := $Node2D/Oven1/OvenZone/CollisionShape2D
	return (cs.shape as CircleShape2D).radius / 136.0

func spawn_next_pizza():
	if current_pizza_index < Global.completed_pizzas.size():
		var current_pizza_data = Global.completed_pizzas[current_pizza_index]
		var new_pizza = draggable_pizza_scene.instantiate()
		add_child(new_pizza)
		var target_pos: Vector2 = spawn_point.global_position
		# Start off the left edge so the pizza slides in.
		new_pizza.global_position = Vector2(-150.0, target_pos.y)
		new_pizza.setup(current_pizza_data)
		new_pizza.scale = Vector2.ONE * _get_pizza_scale()
		current_plate_pizza = new_pizza
		_pizzas.append(new_pizza)
		is_spawn_plate_empty = false
		current_pizza_index += 1
		# Slide in from the left; block dragging until the pizza has settled.
		new_pizza.input_pickable = false
		var tw = new_pizza.create_tween()
		tw.set_ease(Tween.EASE_OUT)
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(new_pizza, "global_position", target_pos, 0.4)
		await tw.finished
		if is_instance_valid(new_pizza):
			new_pizza.input_pickable = true

func reset_scene(loaded_index: int = 0):
	# 1. Clear oven delete buttons before freeing pizzas.
	for btn in _oven_delete_btns.values():
		if is_instance_valid(btn):
			btn.queue_free()
	_oven_delete_btns.clear()
	_pizzas.clear()

	# 2. Destroy all pizzas left in the ovens or on the plate
	for child in get_children():
		if child.has_method("update_visuals"):
			child.queue_free()

	# 3. Reset all Oven Timers safely
	if has_node("Node2D"):
		var oven_container = $Node2D
		for oven in oven_container.get_children():
			if oven.has_node("TimerBar"):
				oven.get_node("TimerBar").value = 0.0

	# 4. Restore the index from the save file
	current_plate_pizza = null
	current_pizza_index = loaded_index
	is_spawn_plate_empty = true
