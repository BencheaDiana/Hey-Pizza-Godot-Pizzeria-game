extends Control

const _PIZZA_SCENE := preload("res://draggable_pizza.tscn")
const _DRINK_SCENE := preload("res://drink_glass.tscn")

# Tray positioning — mirrors serving_scene constants scaled by 0.4.
# Tray sprite: Sprite2D at (420.4, 425.6), scale 0.4, image 1152×648.
# image_center = (576, 324); screen_pos = tray_origin + (img_px - img_center) * 0.4
const _TRAY_ORIGIN  := Vector2(420.4, 425.6)
const _IMG_CENTER   := Vector2(576.0, 324.0)
const _TRAY_SCALE   := 0.4

# Positions read from the invisible reference nodes placed in table_scene.tscn:
#   CookedPizzaFluffyDoughHotsauce Sprite2D → position (400, 470), scale 0.2
#   GlassBack Sprite2D              → position (492.54, 450), scale 0.44
# GlassBack center (492.54, 450) at scale 0.44 → half-height = 200*0.44/2 = 44
# → drink bottom-centre = (492.54, 450 + 44) = (492.54, 494)
const _PIZZA_POS    := Vector2(400.0, 470.0)
const _PIZZA_SCALE  := Vector2(0.2, 0.147)   # y ≈ 73% of x, matching serving_scene's 0.44/0.6 ratio
const _DRINK_BC     := Vector2(492.54, 494.0)  # bottom-centre of drink slot
const _DRINK_SCALE  := 0.44

# ── Bubble Sprite2D refs ────────────────────────────────────────────────────
@onready var _patience_bubble : Sprite2D = $PatienceBubble
@onready var _build_bubble    : Sprite2D = $BuildBubble
@onready var _bake_bubble     : Sprite2D = $BakeBubble
@onready var _drink_bubble    : Sprite2D = $DrinkBubble
@onready var _score_bubble    : Sprite2D = $ScoreBubble
@onready var _tips_bubble     : Sprite2D = $TipsBubble
@onready var _tray_front      : Sprite2D = $TrayFront

# ── Score Label refs ────────────────────────────────────────────────────────
@onready var _patience_lbl : Label = $PatienceLbl
@onready var _build_lbl    : Label = $BuildLbl
@onready var _bake_lbl     : Label = $BakeLbl
@onready var _drink_lbl    : Label = $DrinkLbl
@onready var _score_lbl    : Label = $ScoreLbl
@onready var _tips_lbl     : Label = $TipsLbl

# ── Character animation ──────────────────────────────────────────────────────
@onready var _animations : AnimatedSprite2D = $Animations

# ── Coin refs ────────────────────────────────────────────────────────────────
@onready var _coin1 : Sprite2D = $Coin
@onready var _coin2 : Sprite2D = $Coin2
@onready var _coin3 : Sprite2D = $Coin3

var _coin_origins  : Array = []
var _table_pizza              = null  # currently spawned pizza node
var _table_drink              = null  # currently spawned drink node


func _ready() -> void:
	_coin_origins = [_coin1.position, _coin2.position, _coin3.position]
	_hide_all()


func _hide_all() -> void:
	# Free previous order's tray items.
	if is_instance_valid(_table_pizza):
		_table_pizza.queue_free()
		_table_pizza = null
	if is_instance_valid(_table_drink):
		_table_drink.queue_free()
		_table_drink = null

	_patience_bubble.visible = false
	_build_bubble.visible    = false
	_bake_bubble.visible     = false
	_drink_bubble.visible    = false
	_score_bubble.visible    = false
	_tips_bubble.visible     = false
	_patience_lbl.visible    = false
	_build_lbl.visible       = false
	_bake_lbl.visible        = false
	_drink_lbl.visible       = false
	_score_lbl.visible       = false
	_tips_lbl.visible        = false
	_animations.visible = false
	_coin1.visible = false
	_coin2.visible = false
	_coin3.visible = false
	if _coin_origins.size() == 3:
		_coin1.position = _coin_origins[0]
		_coin2.position = _coin_origins[1]
		_coin3.position = _coin_origins[2]


# Called by main.gd after every served order.
func show_rating(_score: float) -> void:
	_hide_all()
	_spawn_tray_items()
	_show_character(_score)
	_reveal_animation()


func _show_character(score: float) -> void:
	var n    : int    = clampi(Global.last_char_index, 1, 3)
	var mood : String
	if score < 50.0:
		mood = "angry"
	elif score <= 80.0:
		mood = "neutral"
	else:
		mood = "happy"
	_animations.play("%s%d" % [mood, n])
	_animations.visible = true


# ── Tray items ───────────────────────────────────────────────────────────────

func _spawn_tray_items() -> void:
	var o          := Global.last_order
	var pizza_data : Dictionary = o.get("pizza_data", {})
	var drink_name : String     = o.get("drink_name", "")
	var drink_size : String     = o.get("drink_size", "L")
	var drink_fill : float      = o.get("drink_fill", 0.0)

	# ── Pizza ──────────────────────────────────────────────────────────────
	if not pizza_data.is_empty():
		_table_pizza = _PIZZA_SCENE.instantiate()
		add_child(_table_pizza)
		# Slot it between TrayBack and TrayFront for correct layering.
		move_child(_table_pizza, _tray_front.get_index())
		_table_pizza.setup(pizza_data)
		_table_pizza.position    = _PIZZA_POS
		_table_pizza.scale       = _PIZZA_SCALE
		_table_pizza.input_pickable = false   # non-interactive display

	# ── Drink ──────────────────────────────────────────────────────────────
	if drink_name != "":
		_table_drink = _DRINK_SCENE.instantiate()
		add_child(_table_drink)
		move_child(_table_drink, _tray_front.get_index())
		_table_drink.build(drink_name, drink_size)
		_table_drink.set_fill(drink_fill)
		_table_drink.scale        = Vector2(_DRINK_SCALE, _DRINK_SCALE)
		_table_drink.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# place_bc() positions the Control so its bottom-centre aligns with _DRINK_BC.
		# This matches the invisible GlassBack reference node in the scene.
		_table_drink.place_bc(_DRINK_BC)


# ── Score reveal animation ───────────────────────────────────────────────────

func _reveal_animation() -> void:
	var o        := Global.last_order
	var score    : float = o.get("score",    0.0)
	var build    : float = o.get("build",    0.0)
	var bake     : float = o.get("bake",     0.0)
	var patience : float = o.get("patience", 0.0)
	var drink    : float = o.get("drink",    0.0)
	var tips     : float = o.get("tips",     0.0)

	_patience_lbl.text = str(int(round(patience * 4.0)))
	_build_lbl.text    = str(int(round(build    * 4.0)))
	_bake_lbl.text     = str(int(round(bake     * 4.0)))
	_drink_lbl.text    = str(int(round(drink    * 4.0)))
	_score_lbl.text    = str(int(round(score)))
	_tips_lbl.text     = "$%.2f" % tips

	# Station bubbles: 0.5 s apart (user's timing).
	await get_tree().create_timer(0.5).timeout
	_patience_bubble.visible = true
	_patience_lbl.visible    = true

	await get_tree().create_timer(0.5).timeout
	_build_bubble.visible = true
	_build_lbl.visible    = true

	await get_tree().create_timer(0.5).timeout
	_bake_bubble.visible = true
	_bake_lbl.visible    = true

	await get_tree().create_timer(0.5).timeout
	_drink_bubble.visible = true
	_drink_lbl.visible    = true

	# General score bubble.
	await get_tree().create_timer(1.0).timeout
	_score_bubble.visible = true
	_score_lbl.visible    = true

	# Coins.
	var num_coins := 0
	if tips > 1.5:
		num_coins = 3
	elif tips > 0.5:
		num_coins = 2
	elif tips > 0.0:
		num_coins = 1

	var coins := [_coin1, _coin2, _coin3]
	for i in range(3):
		coins[i].visible = i < num_coins

	if num_coins > 0:
		var tw = create_tween()
		tw.set_parallel(true)
		tw.set_ease(Tween.EASE_IN)
		tw.set_trans(Tween.TRANS_QUAD)
		for i in range(num_coins):
			tw.tween_property(coins[i], "position",
				coins[i].position + Vector2(0, 80), 0.3)
		await tw.finished

	# Tips bubble: 0.5 s after coin animation.
	await get_tree().create_timer(0.5).timeout
	_tips_bubble.visible = true
	_tips_lbl.visible    = true

	# Auto-advance after 2 s.
	await get_tree().create_timer(2.0).timeout
	var game_manager = get_parent()
	if game_manager.has_method("table_finished"):
		game_manager.table_finished()
