extends Node

@onready var building_scene = $BuildingScene
@onready var baking_scene = $BakingScene
@onready var serving_scene = $ServingScene
@onready var order_scene = $OrderScene
@onready var table_scene = $TableScene
@onready var options_scene = $OptionsScene
@onready var load_scene = $LoadScene
@onready var day_results_scene = $DayResultsScene
@onready var shop_scene = $ShopScene
@onready var saturday_scene    = $SaturdayScene
@onready var sunday_scene      = $SundayScene
@onready var achievement_scene = $AchievementScene


@onready var nav_bar = $NavBar
@onready var start_menu = $StartMenu
@onready var pause_menu = $PauseMenu
@onready var game_timer = $GameTimer
@onready var order_hud = $OrderHUD
@onready var bg_music = $AudioStreamPlayer2D
@onready var night_music = $AudioStreamPlayer2D2
@onready var bell_sound = $BellSound
@onready var day_label = $OrderHUD/DayLabel
@onready var order_list = $OrderHUD/OrderList


var is_paused = false
var options_from_bar = false
var curr_scene = "start"
var hud_update_timer = 0.0

var _calendar_scene: Control = null
var _new_season_scene: Control = null
var _payday_scene: Control = null

var ticket_card_scene = preload("res://ticket_card.tscn")

# --- DRAGGABLE TICKETS (focus slot + line) ---
var focus_card = null          # the single full-size ticket in the top-right slot
var line_cards: Array = []     # smaller tickets along the rail (index 0 = nearest focus)

const CARD_W := 135.0
const FOCUS_POS := Vector2(1005.0, 50.0)   # top-left of the focus slot (on the cloud)
const LINE_SCALE := 0.55
const LINE_Y := 55.0
const LINE_RIGHT := 985.0                  # right edge of the rightmost line ticket
const LINE_GAP := 8.0

# --- AUTOMATIC CUSTOMER ARRIVALS ---
# A single customer walks up to the counter and waits. The player must press
# "Take order" to take it (moving it into active_orders, where its patience
# timer starts). Only one customer stands in line at a time — the next won't
# arrive until the current one's order has been taken.
var waiting_customer = null                # order Dictionary not yet taken, or null
var customer_timer: float = 0.0
var next_customer_interval: float = 4.0    # first customer of a day arrives quickly

const FIRST_CUSTOMER_DELAY := 4.0
const CUSTOMER_MIN_GAP := 15.0
const CUSTOMER_MAX_GAP := 20.0

func _ready() -> void:
	pause_menu.hide()
	switch_to_scene("start")
	curr_scene = start_menu

	# Force the night music to stay quiet when booting up
	night_music.stop()

	# Transition scenes are instantiated dynamically so they render on top of
	# everything else (last-added sibling = highest draw order).
	_payday_scene = preload("res://payday.tscn").instantiate()
	_payday_scene.visible = false
	add_child(_payday_scene)

	_calendar_scene = preload("res://calendar.tscn").instantiate()
	_calendar_scene.visible = false
	add_child(_calendar_scene)

	_new_season_scene = preload("res://new_season.tscn").instantiate()
	_new_season_scene.visible = false
	add_child(_new_season_scene)

	# --- PASTEL THEME ---
	# (NavBar and OrderHUD now use image art; only the day counter needs styling.)
	# OrderHUD day label (sits in the ticket-bar cloud, top-right)
	var font := UiTheme.get_font()
	day_label.add_theme_font_override("font", font)
	day_label.add_theme_font_size_override("font_size", 14)
	day_label.add_theme_color_override("font_color", UiTheme.FONT_DARK)
	day_label.hide()   # day counter / "customer waiting" text removed from the HUD
	# Window scaling (canvas_items / keep aspect / 1152x648 base) is configured
	# in Project Settings → Display, so it applies from the very first frame.

func _process(delta: float) -> void:
	# Advance the shared kitchen clock only while unpaused (drives oven cooking).
	if not is_paused:
		Global.game_clock += delta
		_update_customer_arrivals(delta)

		# The waiting customer loses patience too, their timer starts the moment
		# they arrive at the counter, before their order is even taken.
		if waiting_customer != null:
			waiting_customer["time"] += delta

		# Taken orders keep losing patience while they're prepared.
		for order in Global.active_orders:
			order["time"] += delta

		# Refresh the HUD ~once a second whenever anyone is waiting or in progress.
		if waiting_customer != null or not Global.active_orders.is_empty():
			hud_update_timer += delta
			if hud_update_timer >= 1.0:
				update_order_hud()
				hud_update_timer = 0.0
			
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"): 
		toggle_pause()

func toggle_pause():
	# Pausing is only allowed on actual gameplay screens. This stops Esc from
	# opening the pause menu (and Settings) over menu screens like Load/Start.
	var pausable_scenes = ["building", "baking", "serving", "order", "table"]
	if not is_paused and not (curr_scene in pausable_scenes):
		return

	is_paused = !is_paused
	get_tree().paused = is_paused

	# Pause the correct music based on what time of day it is
	if curr_scene == "day_results" or curr_scene == "shop":
		if night_music: night_music.stream_paused = is_paused
	else:
		if bg_music: bg_music.stream_paused = is_paused

	if is_paused:
		pause_menu.show()
		nav_bar.hide()
		order_hud.hide()
	else:
		pause_menu.hide()
		# switch_to_scene already shows/hides the NavBar, OrderHUD and Pause
		# button correctly for each scene, so we don't force them on here.
		switch_to_scene(curr_scene)
func _on_pause_btn_pressed() -> void:
	toggle_pause()

# Opens Settings directly from the nav-bar gear (pauses the game underneath).
func _on_settings_btn_pressed() -> void:
	if start_menu.visible or is_paused:
		return
	options_from_bar = true
	is_paused = true
	get_tree().paused = true
	if curr_scene == "day_results" or curr_scene == "shop":
		if night_music: night_music.stream_paused = true
	else:
		if bg_music: bg_music.stream_paused = true
	nav_bar.hide()
	order_hud.hide()
	options_scene.show()

# Called by the Options "back" button when it was opened from the nav-bar gear.
func close_settings_from_bar() -> void:
	options_from_bar = false
	is_paused = false
	get_tree().paused = false
	if curr_scene == "day_results" or curr_scene == "shop":
		if night_music: night_music.stream_paused = false
	else:
		if bg_music: bg_music.stream_paused = false
	switch_to_scene(curr_scene)

func quit_to_title():
	# Quitting abandons the current day's in-progress work: clear the pending
	# orders + kitchen FIRST, then save, so reloading the slot starts the day
	# fresh (cash, day, and upgrades are still saved). This is what makes a quit
	# actually reset the orders instead of resuming them.
	Global.active_orders.clear()
	Global.completed_pizzas.clear()
	Global.orders_today = 0
	Global.baked_pizzas.clear()
	waiting_customer = null
	customer_timer = 0.0

	# Save the cleared state (indexes 0 — the kitchen is empty now).
	Global.save_game(Global.current_slot, game_timer.time_left, 0, 0)

	is_paused = false
	get_tree().paused = false
	game_timer.stop()

	# Wipe the kitchen scenes + the ticket cards so nothing lingers on screen.
	if baking_scene.has_method("reset_scene"):
		baking_scene.reset_scene(0)
	if serving_scene.has_method("reset_scene"):
		serving_scene.reset_scene(0)
	if building_scene.has_method("reset_station"):
		building_scene.reset_station()
	update_order_hud()

	pause_menu.hide()
	switch_to_scene("start")

# --- GAMEPLAY WRAPPERS (Bridging to Global) ---

func start_new_game():
	Global.start_new_game()

	# WIPE THE KITCHEN CLEAN(0 = start from the beginning)
	if baking_scene.has_method("reset_scene"):
		baking_scene.reset_scene(0)
	if serving_scene.has_method("reset_scene"):
		serving_scene.reset_scene(0)
	if building_scene.has_method("reset_station"):
		building_scene.reset_station()

	_reset_customer_timer()
	update_order_hud()
	game_timer.start()

	# Persist player_name (and initial state) immediately so the slot shows
	# the correct data even if the player quits before the first day autosave.
	Global.save_game(Global.current_slot, 0.0, 0, 0)

	switch_to_scene("order")



# --- AUTOMATIC CUSTOMER ARRIVALS ---

func _reset_customer_timer():
	# Called at the start of each working day: clear the line, first customer soon
	waiting_customer = null
	customer_timer = 0.0
	next_customer_interval = FIRST_CUSTOMER_DELAY
	_refresh_order_station()

func _customer_arrivals_active() -> bool:
	# Customers only walk in during the working-day stations (not menus/weekend)
	if Global.is_weekend():
		return false
	if not (curr_scene in ["order", "building", "baking", "serving", "table"]):
		return false
	# Only one customer stands in line at a time.
	if waiting_customer != null:
		return false
	# Stop once the day's whole order quota has been accounted for
	# (taken-but-not-served + already-served).
	if Global.orders_today + Global.active_orders.size() >= Global.max_orders_per_day:
		return false
	return true

func _update_customer_arrivals(delta: float):
	# The timer only advances when a customer could actually walk in, so a full
	# line or finished quota simply holds the next arrival instead of losing it
	if not _customer_arrivals_active():
		return
	customer_timer += delta
	if customer_timer >= next_customer_interval:
		_spawn_waiting_customer()

func _spawn_waiting_customer():
	# A new customer arrives at the counter (order not yet taken)
	waiting_customer = Global.create_order()
	_play_arrival_bell()
	_refresh_order_station()
	update_order_hud()

func _play_arrival_bell():
	# Only if the Arrival Bell upgrade is owned and SFX aren't muted
	if not Global.has_arrival_bell or Global.is_sfx_muted:
		return
	# Auto-detect a bell sound file dropped into the project (any common format)
	for path in ["res://bell.wav", "res://bell.ogg", "res://bell.mp3"]:
		if ResourceLoader.exists(path):
			bell_sound.stream = load(path)
			bell_sound.play()
			return

func take_waiting_order():
	# Player pressed "Take order": the waiting customer's order becomes active
	# Its patience timer keeps the time already accrued while they waited in line
	if waiting_customer == null:
		return
	Global.active_orders.append(waiting_customer)
	waiting_customer = null
	# Schedule the next arrival
	customer_timer = 0.0
	next_customer_interval = randf_range(CUSTOMER_MIN_GAP, CUSTOMER_MAX_GAP)
	_refresh_order_station()
	update_order_hud()

func _refresh_order_station():
	# Show/hide the customer sprite + Take Order button based on the line state
	if order_scene.has_method("set_customer_waiting"):
		order_scene.set_customer_waiting(waiting_customer != null)

func submit_pizza(dough: String, sauce: String, cheese: String, placed_toppings: Array):
	Global.submit_pizza(dough, sauce, cheese, placed_toppings)

# --- UI UPDATES ---

func update_order_hud():
	# Keep the ticket cards in sync with the active orders (add/remove only)
	if order_list.get_child_count() != Global.active_orders.size():
		_sync_tickets()

# --- TICKET CARD MANAGER (focus slot + draggable line) ---

func _sync_tickets():
	# Which order ids are still active?
	var active_ids := {}
	for o in Global.active_orders:
		active_ids[int(o.get("id", -1))] = true

	# Remove cards whose order has been served / cleared
	var all_cards := []
	if focus_card: all_cards.append(focus_card)
	all_cards.append_array(line_cards)
	for card in all_cards:
		if not active_ids.has(card.order_id):
			if focus_card == card:
				focus_card = null
			else:
				line_cards.erase(card)
			card.queue_free()

	# Add cards for newly taken orders
	var have_ids := {}
	if focus_card: have_ids[focus_card.order_id] = true
	for c in line_cards: have_ids[c.order_id] = true
	for o in Global.active_orders:
		if not have_ids.has(int(o.get("id", -1))):
			_add_card(o)

	_reposition_tickets()

func _add_card(order: Dictionary):
	var card = ticket_card_scene.instantiate()
	order_list.add_child(card)
	card.setup(order)
	card.serve_pressed.connect(_on_card_serve.bind(card))
	card.dropped.connect(_on_card_dropped)
	if curr_scene == "serving":
		card.set_snap_target(serving_scene.get_serve_slot_center())
	# Empty focus slot -> new ticket lands there; otherwise it joins the line
	# just left of whatever line ticket is currently furthest left
	if focus_card == null:
		_place_in_focus(card)
	else:
		line_cards.append(card)
		# Spawn at the same height the drop logic uses keep these in sync
		_place_on_line(card, Vector2(_next_left_x(card) + CARD_W * LINE_SCALE * 0.5, 0))

func _next_left_x(exclude) -> float:
	var min_x := LINE_RIGHT
	for c in line_cards:
		if c != exclude:
			min_x = min(min_x, c.position.x)
	if min_x < LINE_RIGHT:
		return min_x - CARD_W * LINE_SCALE - LINE_GAP
	return LINE_RIGHT - CARD_W * LINE_SCALE

func _place_in_focus(card):
	focus_card = card
	card.scale = Vector2.ONE
	card.position = FOCUS_POS

func _place_on_line(card, at_pos: Vector2):
	# Free X wherever it was dropped snapped to the rail height
	card.scale = Vector2(LINE_SCALE, LINE_SCALE)
	card.position = Vector2(at_pos.x - CARD_W * LINE_SCALE * 0.5, LINE_Y-15)

func _on_card_serve(card):
	_try_serve_card(card)

func _try_serve_card(card) -> bool:
	# Find this card's order in the (possibly reshuffled) active list and serve it
	for i in range(Global.active_orders.size()):
		if int(Global.active_orders[i].get("id", -1)) == card.order_id:
			return _on_order_ticket_pressed(i)
	return false

func _on_card_dropped(card, drop_pos: Vector2):
	# Drop onto the green slot at the serving station -> serve that order
	if curr_scene == "serving" and serving_scene.has_method("is_on_serve_slot") and serving_scene.is_on_serve_slot(drop_pos):
		if _try_serve_card(card):
			return
	if drop_pos.x > FOCUS_POS.x - 30.0:
		# Dropped on the right -> becomes the focus ticket
		if focus_card != null and focus_card != card:
			var old = focus_card
			line_cards.append(old)
			_place_on_line(old, FOCUS_POS + Vector2(-30.0, 0))
		line_cards.erase(card)
		_place_in_focus(card)
	else:
		# Dropped on the line -> stays exactly where dropped
		if focus_card == card:
			focus_card = null
		if not line_cards.has(card):
			line_cards.append(card)
		_place_on_line(card, drop_pos)

func _reposition_tickets():
	# Only the focus card snaps to its slot, line tickets keep their free positions
	if focus_card:
		focus_card.scale = Vector2.ONE
		focus_card.position = FOCUS_POS


func _get_all_ticket_cards() -> Array:
	var cards: Array = []
	if focus_card:
		cards.append(focus_card)
	cards.append_array(line_cards)
	return cards

func _set_ticket_snap_targets() -> void:
	var pos: Vector2 = serving_scene.get_serve_slot_center()
	for card in _get_all_ticket_cards():
		card.set_snap_target(pos)

func _clear_ticket_snap_targets() -> void:
	for card in _get_all_ticket_cards():
		card.clear_snap_target()

func switch_to_scene(scene_name: String):
	# Leaving any scene cancels all held oven boosts so they can't get stuck on
	Global.oven_boost_active = [false, false, false, false]
	# Clear ticket snap targets; re-apply only when entering serving
	_clear_ticket_snap_targets()

	building_scene.hide()
	baking_scene.hide()
	serving_scene.hide()
	order_scene.hide()
	table_scene.hide()
	start_menu.hide()
	options_scene.hide()
	load_scene.hide()
	day_results_scene.hide()
	shop_scene.hide()
	saturday_scene.hide()
	sunday_scene.hide()
	achievement_scene.hide()
	building_scene.process_mode = Node.PROCESS_MODE_DISABLED
	baking_scene.process_mode = Node.PROCESS_MODE_DISABLED
	serving_scene.process_mode = Node.PROCESS_MODE_DISABLED

	if scene_name in ["table", "start", "load", "day_results", "shop", "saturday", "sunday", "options"]:
		nav_bar.hide()
		order_hud.hide()
	else:
		nav_bar.show()
		order_hud.show()
		
	if scene_name == "building":
		building_scene.show()
		curr_scene = "building"
		building_scene.process_mode = Node.PROCESS_MODE_INHERIT
	elif scene_name == "baking":
		baking_scene.show()
		curr_scene = "baking"
		baking_scene.process_mode = Node.PROCESS_MODE_INHERIT
		if baking_scene.has_method("check_for_new_pizzas"):
			baking_scene.check_for_new_pizzas()
	elif scene_name == "serving":
		serving_scene.show()
		curr_scene = "serving"
		serving_scene.process_mode = Node.PROCESS_MODE_INHERIT
		if serving_scene.has_method("load_serving_station"):
			serving_scene.load_serving_station()
		_set_ticket_snap_targets()
	elif scene_name == "order":
		# Tell the order scene to update its background before showing it
		if order_scene.has_method("update_visuals"):
			order_scene.update_visuals()
		# Show/hide the customer + Take Order button for the current line state
		_refresh_order_station()

		order_scene.show()
		curr_scene = "order"
	elif scene_name == "table":
		table_scene.show()
		curr_scene = "table"
	elif scene_name == "start":
		start_menu.show()
		curr_scene = "start"
	elif scene_name == "options":
		options_scene.show()
		curr_scene = "options"
	elif scene_name == "load":
		if load_scene.has_method("update_slot_buttons"):
			load_scene.update_slot_buttons()
			
		load_scene.show()
		curr_scene = "load"
	elif scene_name == "pause":
		curr_scene = "pause"
	elif scene_name == "day_results":
		if day_results_scene.has_method("update_results"):
			day_results_scene.update_results()
		day_results_scene.show()
		curr_scene = "day_results"
	elif scene_name == "shop":
		if shop_scene.has_method("update_shop_ui"):
			shop_scene.update_shop_ui()
		shop_scene.show()
		curr_scene = "shop"
	elif scene_name == "saturday":
		saturday_scene.show()
		curr_scene = "saturday"
	elif scene_name == "sunday":
		sunday_scene.show()
		curr_scene = "sunday"

func trigger_save_game(slot_name: String):
	Global.save_game(slot_name, game_timer.time_left, baking_scene.current_pizza_index, serving_scene.current_serving_index)

func load_saved_game(slot_name: String):
	var saved_time = Global.load_game(slot_name)
	
	if saved_time != -1.0:
		# WIPE THE KITCHEN CLEAN AND RESTORE THE INDEXES
		if baking_scene.has_method("reset_scene"):
			baking_scene.reset_scene(Global.saved_baking_index)
		if serving_scene.has_method("reset_scene"):
			serving_scene.reset_scene(Global.saved_serving_index)
		if building_scene.has_method("reset_station"):
			building_scene.reset_station()

		_reset_customer_timer()
		update_order_hud()

		if saved_time > 0:
			game_timer.start(saved_time)
		else:
			game_timer.start()

		is_paused = false
		get_tree().paused = false

		# Route to the weekend scene if the saved day lands on a weekend
		# otherwise the game always boots into the order station
		if Global.is_weekend():
			switch_to_scene("saturday" if Global.get_day_of_week() == 5 else "sunday")
		else:
			switch_to_scene("order")
	else:
		print("No save data found in ", slot_name)

func table_finished():
	if Global.orders_today >= Global.max_orders_per_day:
		switch_to_scene("day_results")
		
		# SWAP THE TRACKS
		bg_music.stop()
		night_music.play()
	else:
		switch_to_scene("order")
		
func start_next_day() -> void:
	# ── Hide whatever screen is currently showing so nothing bleeds through ──
	day_results_scene.hide()
	saturday_scene.hide()
	sunday_scene.hide()

	# ── Capture today's state BEFORE advancing ───────────────────────────────
	var is_friday      : bool = Global.get_day_of_week() == 4
	var weekly_pay     : int  = 50 + Global.get_rank() * 50
	var day_of_season  : int  = Global.get_day_of_season()   # 1..28
	var is_season_end  : bool = day_of_season == 28
	var next_season_idx: int  = (Global.get_season_index() + 1) % 4

	# ── Payday splash (Friday only) — player presses Next Day to continue ────
	if is_friday:
		_payday_scene.show_payday(weekly_pay)
		await _payday_scene.next_day_pressed
		_payday_scene.hide()
		Global.total_cash += float(weekly_pay)   # apply bonus after the splash

	# ── Calendar pop-up ──────────────────────────────────────────────────────
	_calendar_scene.update_calendar()
	_calendar_scene.show()
	await get_tree().create_timer(1.0).timeout   # player reads the calendar
	_calendar_scene.show_today_cross()            # cross off the day just finished
	await get_tree().create_timer(0.5).timeout
	_calendar_scene.hide()

	# ── Season-transition splash (day 28 of a season only) ───────────────────
	if is_season_end:
		await _new_season_scene.show_for_season(next_season_idx)
		_new_season_scene.hide()

	# ── Advance day ───────────────────────────────────────────────────────────
	Global.prepare_next_day()

	night_music.stop()
	bg_music.play()

	if baking_scene.has_method("reset_scene"): baking_scene.reset_scene(0)
	if serving_scene.has_method("reset_scene"): serving_scene.reset_scene(0)
	if building_scene.has_method("reset_station"): building_scene.reset_station()

	_reset_customer_timer()
	update_order_hud()

	print("Autosaving progress for Day ", Global.current_day, " (", Global.get_day_name(), ")...")
	trigger_save_game(Global.current_slot)

	if Global.is_weekend():
		switch_to_scene("saturday" if Global.get_day_of_week() == 5 else "sunday")
	else:
		switch_to_scene("order")

func _on_build_btn_pressed() -> void:
	switch_to_scene("building")

func _on_bake_btn_pressed() -> void:
	switch_to_scene("baking")

func _on_serve_btn_pressed() -> void:
	switch_to_scene("serving")

func _on_order_btn_pressed() -> void:
	switch_to_scene("order")

func _on_order_ticket_pressed(order_index: int) -> bool:
	if curr_scene != "serving":
		print("Go to the Serving Station to serve an order!")
		return false
	if serving_scene.served_pizza_node == null:
		print("Place a baked pizza on the serving plate first!")
		return false

	var pizza_node = serving_scene.served_pizza_node   # keep ref for animation
	var p_data    = pizza_node.pizza_data
	var drink     = serving_scene.current_drink
	var size      = serving_scene.current_drink_size
	var fill      = serving_scene.current_fill

	var final_score = Global.serve_specific_order(p_data, drink, size, fill, order_index)

	# Clear serving, pizza flow in baking is never blocked by
	# the async animation, regardless of how long it takes or whether it finishes
	serving_scene.served_pizza_node = null
	serving_scene.is_spawn_plate_empty = true
	update_order_hud()

	# Fire-and-forget: slide the tray off screen, then switch to the rating scene
	_finish_serve(pizza_node, final_score)
	return true

# Slides the tray out, frees the pizza, resets the serve station, then navigates
# to the table scene to show the rating. Called fire-and-forget — all state that
# matters for pizza flow has already been cleared in _on_order_ticket_pressed
func _finish_serve(pizza_node, final_score: float) -> void:
	await serving_scene.slide_tray_out(pizza_node)
	if is_instance_valid(pizza_node):
		pizza_node.queue_free()
	serving_scene.reset_pour()
	if curr_scene == "serving":
		switch_to_scene("table")
		if table_scene.has_method("show_rating"):
			table_scene.show_rating(final_score)
