extends Node

var baked_pizzas = []
var completed_pizzas = []
var is_music_muted = false
var is_sfx_muted = false

var saved_baking_index = 0
var saved_serving_index = 0
var total_served_pizzas = 0
var total_cash: float = 0.0

# --- ACHIEVEMENTS ---
# Counters (cumulative, never reset on new game)
var ach_aloha_count:   int = 0   # ham+pineapple pizzas served
var ach_perfect_count: int = 0   # orders with score >= 90
var ach_overcook_count: int = 0  # overcooked pizzas served (cooked_time > 10)
# Unlocked flags
var ach_aloha:   bool = false    # Aloha chief  — 20 ham+pineapple
var ach_chef:    bool = false    # Master chef  — 25 perfect orders
var ach_dough:   bool = false    # Got dough    — $1000 total cash
var ach_oven:    bool = false    # Overcooked   — overcook 50

# Seconds of UNPAUSED gameplay. Advanced by Main._process only while not paused,
# so ovens (which cook against this clock) keep cooking while you're at another
# station but freeze while the game is paused.
var game_clock: float = 0.0

# --- SHOP UPGRADES ---
var max_orders_per_day: int = 3
var patience_bonus: float = 0.0
var has_auto_drink: bool = false
var oven_booster_owned: Array = [false, false, false, false]  # per-oven
var oven_alarm_owned:   Array = [false, false, false, false]  # per-oven
var has_arrival_bell: bool = false

# --- OVEN / COOKING SPEED ---
const COOK_BASE_RATE := 0.75   # cooked-seconds gained per real second (slower)
const COOK_BOOST_RATE := 3.0   # while the Oven Booster button is held
var oven_boost_active: Array = [false, false, false, false]   # transient (held button), not saved

func current_cook_rate(oven_index: int = -1) -> float:
	if oven_index >= 0 and oven_index < oven_booster_owned.size():
		if oven_booster_owned[oven_index] and oven_boost_active[oven_index]:
			return COOK_BOOST_RATE
	return COOK_BASE_RATE

# --- NEW DAY & PATIENCE VARIABLES ---
var current_day: int = 1
var orders_today: int = 0
var active_orders: Array = []

var daily_build: Array = []
var daily_bake: Array = []
var daily_serve: Array = []
var daily_patience: Array = []
var daily_tips: float = 0.0     # tips earned this day
var daily_points: float = 0.0   # order scores earned this day
var last_order: Dictionary = {} # subscores for the most recently served order
var last_char_index: int = 1    # which character (1–3) placed the last order
var decoration_level: int = 0

# --- PLAYER IDENTITY & PROGRESSION ---
var player_name: String = ""
var total_points: float = 0.0   # lifetime cumulative order scores; drives rank

# --- DAY-OF-WEEK HELPERS ---

func get_day_of_week() -> int:
	# 0 = Monday, 1 = Tuesday, ..., 5 = Saturday, 6 = Sunday
	return (current_day - 1) % 7

func get_day_name() -> String:
	var names = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
	return names[get_day_of_week()]

func is_weekend() -> bool:
	return get_day_of_week() >= 5

# --- RANK SYSTEM ---
# Gap to advance from rank R to R+1 = 250 + 50*R
# Cumulative threshold for rank R = 250*R + 25*R*(R-1)
#   rank 1 = 250, rank 2 = 550, rank 3 = 900, rank 4 = 1300 …

func get_points_for_rank(rank: int) -> float:
	return 250.0 * rank + 25.0 * rank * (rank - 1)

func get_rank_for_points(pts: float) -> int:
	var r := 0
	while get_points_for_rank(r + 1) <= pts:
		r += 1
	return r

func get_rank() -> int:
	return get_rank_for_points(total_points)

func get_points_to_next_rank() -> float:
	return get_points_for_rank(get_rank() + 1) - total_points

# --- SEASON / CALENDAR HELPERS ---
# 28 days per season, cycling Spring -> Summer -> Fall -> Winter. This is the
# backbone for future holidays / seasonal ingredients (check get_day_of_season()
# or current_day against a holiday table).

const DAYS_PER_SEASON := 28
const SEASONS := ["Spring", "Summer", "Fall", "Winter"]
# One seasonal topping per season, in the same order as SEASONS.
const SEASON_TOPPINGS := ["pepper", "pineapple", "corn", "ham"]

func get_season_index() -> int:
	return int((current_day - 1) / DAYS_PER_SEASON) % SEASONS.size()

func get_season() -> String:
	return SEASONS[get_season_index()]

func get_day_of_season() -> int:
	# 1..DAYS_PER_SEASON
	return ((current_day - 1) % DAYS_PER_SEASON) + 1

func get_year() -> int:
	# One full year = the four seasons = 112 days.
	return int((current_day - 1) / (DAYS_PER_SEASON * SEASONS.size())) + 1

func get_season_color() -> Color:
	match get_season_index():
		0: return Color(0.45, 0.72, 0.45)  # Spring green
		1: return Color(0.95, 0.72, 0.25)  # Summer gold
		2: return Color(0.82, 0.45, 0.22)  # Fall orange
		3: return Color(0.45, 0.62, 0.88)  # Winter blue
	return Color(1, 1, 1)

# Compact one-line date string for the end-of-day banner.
func get_date_banner() -> String:
	return get_season() + " · Day " + str(get_day_of_season()) + "/" + str(DAYS_PER_SEASON) + " · Year " + str(get_year())

func start_new_game():
	baked_pizzas.clear()
	completed_pizzas.clear()
	active_orders.clear()
	total_served_pizzas = 0
	total_cash = 0.0
	total_points = 0.0
	# player_name is intentionally NOT reset here; it is set by the load scene
	# before calling start_new_game().
	current_day = 1
	orders_today = 0
	max_orders_per_day = 3
	patience_bonus = 0.0
	has_auto_drink = false
	oven_booster_owned = [false, false, false, false]
	oven_alarm_owned   = [false, false, false, false]
	oven_boost_active = [false, false, false, false]
	has_arrival_bell = false
	decoration_level = 0
	_order_id_counter = 0
	_day_order_count = 0
	reset_daily_stats()

func reset_daily_stats():
	daily_build.clear()
	daily_bake.clear()
	daily_serve.clear()
	daily_patience.clear()
	daily_tips   = 0.0
	daily_points = 0.0

func prepare_next_day():
	current_day += 1
	orders_today = 0
	_day_order_count = 0
	reset_daily_stats()

	# Throw away any leftover food from yesterday
	completed_pizzas.clear()
	baked_pizzas.clear()
	active_orders.clear()

# Maps a sauce type to its pizza-layer sprite, dont foret "sweet" sauce uses red-sauce art
func sauce_texture_path(sauce_type: String) -> String:
	if sauce_type == "hot":
		return "res://assets/hot_sauce.png"
	return "res://assets/red_sauce.png"

# Maps an order's topping type (plural, as used in orders) to its sprite file
# (singular filenames) in the assets folder
func topping_texture_path(type: String) -> String:
	var file := type
	match type:
		"mushrooms": file = "mushroom"
		"olives": file = "olive"
		"pepperoni": file = "pepperoni"
	return "res://assets/" + file + ".png"

var _order_id_counter := 0   # unique, for card tracking
var _day_order_count := 0    # resets each day, shown on the ticket (1..N)

# Build a fresh randomized order. The caller decides when it becomes "active"
# (its patience timer starts counting only once it's added to active_orders).
func create_order() -> Dictionary:
	_order_id_counter += 1
	_day_order_count += 1
	var doughs = ["normal", "fluffy"]
	var sauces = ["sweet", "hot"]
	var cheeses = ["normal", "vegan"]
	var drinks = ["cherry", "peach", "lime", ""]

	# Pick 0-3 distinct toppings, each with its own amount.
	# The current season also contributes its seasonal topping to the pool.
	var topping_pool = ["pepperoni", "mushrooms", "olives"]
	topping_pool.append(SEASON_TOPPINGS[get_season_index()])
	topping_pool.shuffle()
	var num_toppings = randi_range(0, 3)
	var order_toppings = []
	for i in range(num_toppings):
		order_toppings.append({"type": topping_pool[i], "amount": randi_range(3, 6)})

	# Pick a drink + (if there is one) a cup size.
	var selected_drink = drinks.pick_random()
	var selected_size = ""
	if selected_drink != "":
		selected_size = ["S", "L"].pick_random()

	return {
		"id": _order_id_counter,
		"num": _day_order_count,
		"dough": doughs.pick_random(),
		"sauce": sauces.pick_random(),
		"cheese": cheeses.pick_random(),
		"drink": selected_drink,
		"size": selected_size,
		"toppings": order_toppings,
		"time": 0.0
	}

func submit_pizza(player_dough: String, player_sauce: String, player_cheese: String, placed_toppings: Array):
	var new_pizza = {
		"dough": player_dough,
		"sauce": player_sauce,
		"cheese": player_cheese,
		"toppings": placed_toppings
	}
	completed_pizzas.append(new_pizza)

# --- DRINK POUR TUNING (shared with serving_scene's minigame) ---
const POUR_PERFECT_MIN := 0.85  # Anywhere in this zone earns full pour points
const POUR_PERFECT_MAX := 0.90
const POUR_TOLERANCE := 0.5      # How far outside the zone before pour points hit 0

func _score_pour(fill: float) -> float:
	# Overfilling past the brim overflows the glass: sharp penalty, no pour points.
	if fill > 1.0:
		return 0.0
	# Inside the perfect zone = no miss; otherwise measure distance to the nearest edge.
	var miss := 0.0
	if fill < POUR_PERFECT_MIN:
		miss = POUR_PERFECT_MIN - fill
	elif fill > POUR_PERFECT_MAX:
		miss = fill - POUR_PERFECT_MAX
	var quality = clampf(1.0 - miss / POUR_TOLERANCE, 0.0, 1.0)
	return 12.5 * quality

func serve_specific_order(pizza_data: Dictionary, player_drink: String, player_size: String, player_fill: float, order_index: int) -> float:
	# Double check the order actually exists
	if active_orders.is_empty() or order_index >= active_orders.size():
		print("Error: Tried to serve a non-existent order!")
		return 0.0

	# Grab the exact order the player clicked
	var order = active_orders[order_index]

	# 1. PATIENCE SCORE (more forgiving timings)
	var p_score = 0.0
	if order["time"] < (35.0 + patience_bonus): p_score = 25.0
	elif order["time"] < (65.0 + patience_bonus): p_score = 16.6
	elif order["time"] < (95.0 + patience_bonus): p_score = 8.3

	# 2. BUILD SCORE (dough/sauce/cheese 6.25 each + toppings 6.25)
	var build_score = 0.0
	if pizza_data["dough"] == order["dough"]: build_score += 6.25
	if pizza_data["sauce"] == order["sauce"]: build_score += 6.25
	if pizza_data["cheese"] == order["cheese"]: build_score += 6.25

	# --- MULTI-TOPPING GRADING (type + amount, max 6.25) ---
	var placed_toppings = pizza_data.get("toppings", [])
	var ordered_amounts := {}            # topping type -> required amount
	for ot in order.get("toppings", []):
		ordered_amounts[ot["type"]] = int(ot["amount"])
	var placed_counts := {}              # topping type -> placed count
	for t in placed_toppings:
		placed_counts[t["type"]] = placed_counts.get(t["type"], 0) + 1

	var topping_score = 6.25
	# Lose points for missing/extra of each ordered topping
	for type in ordered_amounts:
		topping_score -= abs(ordered_amounts[type] - placed_counts.get(type, 0)) * 0.6
	# and for any topping the customer didn't ask for
	for type in placed_counts:
		if not ordered_amounts.has(type):
			topping_score -= placed_counts[type] * 1.0
	topping_score = clampf(topping_score, 0.0, 6.25)
	build_score += topping_score

	# 3. BAKE SCORE
	var bake_score = 0.0
	var c_time = pizza_data["cooked_time"]
	if c_time > 10.0: bake_score = 10.0
	elif c_time >= 7.0: bake_score = 25.0

	# 4. SERVE SCORE — flavour 6.25 + size 6.25 + pour accuracy 12.5
	var drink_score = 0.0
	if order["drink"] == "":
		# No drink was ordered.
		if player_drink == "":
			drink_score = 25.0  # Correctly brought nothing
		else:
			drink_score = 0.0   # Brought an unwanted drink
	elif player_drink != "":
		# A drink was poured: grade flavour, size, and pour
		if player_drink == order["drink"]:
			drink_score += 6.25
		if player_size == order.get("size", ""):
			drink_score += 6.25
		drink_score += _score_pour(player_fill)

	var final_score = p_score + build_score + bake_score + drink_score
	var order_time_taken = order["time"]

	# REMOVE the specific order we just fulfilled from the array
	active_orders.remove_at(order_index)

	daily_build.append(build_score)
	daily_bake.append(bake_score)
	daily_serve.append(drink_score)
	daily_patience.append(p_score)

	print("\n--- ORDER SERVED (", snapped(order_time_taken, 0.1), " seconds) ---")
	print("Patience: ", p_score, " | Build: ", build_score, " | Bake: ", bake_score, " | Drink: ", drink_score)
	print(" FINAL RATING: ", snapped(final_score, 0.1), "/100")
	print("---------------------------------------")

	total_served_pizzas += 1
	orders_today += 1
	total_points += final_score

	# Tips formula: $4 max per order, zero for scores at or below 50.
	var tips := maxf(0.0, 4.0 * (final_score - 50.0) / 50.0)
	total_cash   += tips
	daily_tips   += tips
	daily_points += final_score

	# --- ACHIEVEMENT CHECKS ---
	# Aloha chief: ham AND pineapple on the same pizza
	if not ach_aloha:
		var has_ham := false
		var has_pine := false
		for t in placed_toppings:
			if t["type"] == "ham":       has_ham  = true
			if t["type"] == "pineapple": has_pine = true
		if has_ham and has_pine:
			ach_aloha_count += 1
			if ach_aloha_count >= 20:
				ach_aloha = true

	# Master chef: order score >= 90
	if not ach_chef:
		if final_score >= 90.0:
			ach_perfect_count += 1
			if ach_perfect_count >= 25:
				ach_chef = true

	# Overcooked: pizza was overcooked (cooked_time > 10)
	if not ach_oven:
		if pizza_data.get("cooked_time", 0.0) > 10.0:
			ach_overcook_count += 1
			if ach_overcook_count >= 50:
				ach_oven = true

	# Got dough: lifetime cash >= $1000
	if not ach_dough and total_cash >= 1000.0:
		ach_dough = true

	last_order = {
		"score":      final_score,
		"build":      build_score,
		"bake":       bake_score,
		"patience":   p_score,
		"drink":      drink_score,
		"tips":       tips,
		"pizza_data": pizza_data,
		"drink_name": player_drink,
		"drink_size": player_size,
		"drink_fill": player_fill,
	}

	return final_score

# --- AUDIO  ---
func toggle_music(muted: bool):
	is_music_muted = muted
	var master_bus = AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master_bus, muted)

func toggle_sfx(muted: bool):
	is_sfx_muted = muted

const SAVE_PATH = "user://pizza_saves.json"
var current_slot = "slot_1"

func save_game(slot_name: String, time_left: float, b_index: int, s_index: int):
	var all_saves = get_all_saves()

	all_saves[slot_name] = {
		"player_name": player_name,
		"total_points": total_points,
		"completed_pizzas": completed_pizzas,
		"baked_pizzas": baked_pizzas,
		"time_left": time_left,
		"baking_index": b_index,
		"serving_index": s_index,
		"total_served_pizzas": total_served_pizzas,
		"total_cash": total_cash,
		"active_orders": active_orders,
		"max_orders_per_day": max_orders_per_day,
		"patience_bonus": patience_bonus,
		"has_auto_drink": has_auto_drink,
		"oven_booster_owned": oven_booster_owned,
		"oven_alarm_owned":   oven_alarm_owned,
		"has_arrival_bell": has_arrival_bell,
		"current_day": current_day,
		"orders_today": orders_today,
		"daily_build": daily_build,
		"daily_bake": daily_bake,
		"daily_serve": daily_serve,
		"daily_patience": daily_patience,
		"decoration_level": decoration_level,
		"ach_aloha_count":   ach_aloha_count,
		"ach_perfect_count": ach_perfect_count,
		"ach_overcook_count": ach_overcook_count,
		"ach_aloha":  ach_aloha,
		"ach_chef":   ach_chef,
		"ach_dough":  ach_dough,
		"ach_oven":   ach_oven
	}

	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(all_saves, "\t"))
	file.close()


func delete_save(slot_name: String) -> void:
	var all_saves := get_all_saves()
	all_saves.erase(slot_name)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(all_saves))
		file.close()

func get_all_saves() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH): return {}
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null: return {}
	var content = file.get_as_text()
	file.close()
	if content == "": return {}
	var parsed_data = JSON.parse_string(content)
	if typeof(parsed_data) == TYPE_DICTIONARY: return parsed_data
	return {}

func load_game(slot_name: String) -> float:
	var all_saves = get_all_saves()

	if all_saves.has(slot_name):
		var data = all_saves[slot_name]
		completed_pizzas = data.get("completed_pizzas", [])
		baked_pizzas = data.get("baked_pizzas", [])
		current_slot = slot_name

		saved_baking_index = int(data.get("baking_index", 0))
		saved_serving_index = int(data.get("serving_index", 0))
		total_served_pizzas = int(data.get("total_served_pizzas", 0))
		total_cash = float(data.get("total_cash", 0.0))
		active_orders = data.get("active_orders", [])
		# Keep new order ids from colliding with any loaded ones
		for o in active_orders:
			_order_id_counter = max(_order_id_counter, int(o.get("id", 0)))
		max_orders_per_day = int(data.get("max_orders_per_day", 3))
		patience_bonus = float(data.get("patience_bonus", 0.0))
		has_auto_drink = data.get("has_auto_drink", false)
		oven_booster_owned = data.get("oven_booster_owned", [false, false, false, false])
		oven_alarm_owned   = data.get("oven_alarm_owned",   [false, false, false, false])
		oven_boost_active = [false, false, false, false]
		has_arrival_bell = data.get("has_arrival_bell", false)
		# Load day metrics
		current_day = int(data.get("current_day", 1))
		orders_today = int(data.get("orders_today", 0))
		daily_build = data.get("daily_build", [])
		daily_bake = data.get("daily_bake", [])
		daily_serve = data.get("daily_serve", [])
		daily_patience = data.get("daily_patience", [])
		decoration_level = int(data.get("decoration_level", 0))
		player_name  = str(data.get("player_name", ""))
		total_points = float(data.get("total_points", 0.0))

		ach_aloha_count   = int(data.get("ach_aloha_count",   0))
		ach_perfect_count = int(data.get("ach_perfect_count", 0))
		ach_overcook_count = int(data.get("ach_overcook_count", 0))
		ach_aloha  = bool(data.get("ach_aloha",  false))
		ach_chef   = bool(data.get("ach_chef",   false))
		ach_dough  = bool(data.get("ach_dough",  false))
		ach_oven   = bool(data.get("ach_oven",   false))

		return data.get("time_left", 0.0)
	return -1.0
