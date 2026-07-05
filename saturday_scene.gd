extends Control

# ── Scene node refs ───────────────────────────────────────────────────────────
@onready var _gnd_a        : Sprite2D        = $GndA
@onready var _gnd_b        : Sprite2D        = $GndB
@onready var _score_lbl    : Label           = $Label
@onready var _overlay      : ColorRect       = $Overlay
@onready var _ov_title     : Label           = $Title
@onready var _ov_stats     : Label           = $Stats
@onready var _ov_btn       : Button          = $Start
@onready var _ov_start_lbl : Label           = $Start/Start
@onready var _char         : AnimatedSprite2D = $character
@onready var _pizza        : Sprite2D        = $character/SaturdayPizza
@onready var _house        : Sprite2D        = $SaturdayHouse


# ── Layout / physics ──────────────────────────────────────────────────────────
const _SW    := 1152.0
const _SH    := 648.0
const _GY    := 452.0    # ground surface y  (GndA centre 552 − half-height 99.9)
# Character AnimatedSprite2D ground position — taken directly from the scene node.
# Sprite is 246×450 @ scale 0.7 → rendered 172×315 px.
# Feet land at _GY = 452, which is 44 px below the sprite centre → centre-y on ground = 408.
const _CHAR_GY := 421.0   # AnimatedSprite2D centre-y when standing on ground
                           # (scene position 421; sprite 246×450 @ 0.5 → 123×225 px;
                           #  feet at _GY=452 = 421 + 31)
const _CHAR_X  := 144.0   # AnimatedSprite2D x (fixed — only y changes during jump)
const _JF    := -700.0
const _GRAV  := 1750.0
const _V0    := 380.0
const _VINC  := 22.0
const _VMAX  := 950.0
const _GND_W    := 1152.0   # rendered tile width  (1280 × scale 0.9)
const _WIN_TIME  := 15.0    # seconds until house starts sliding in
const _HOUSE_DIST := 493.0  # pixels the house must travel to reach the win position

# ── Obstacle specs — sized to match the invisible reference Sprite2Ds in the tscn ─
# ObstacleBig : 253×409 @ 0.48  → rendered 121×196   centre-y = 452 (ground level)
const _BIG_HW  := 60.7;  const _BIG_HH  := 98.2;  const _BIG_CY  := 452.0; const _BIG_INS  := 12.0
# OilSpill    : 469×215 @ 0.53  → rendered 249×114   centre-y = 528
const _OIL_HW  := 124.3; const _OIL_HH  := 57.0;  const _OIL_CY  := 528.0; const _OIL_INS  := 16.0
# Bird        : 163×~118 @ (0.626,0.702) → rendered 102×83   centre-y = 208, osc ±25 px
const _BIRD_HW := 51.0;  const _BIRD_HH := 41.0;  const _BIRD_CY := 208.0; const _BIRD_INS := 10.0
const _BIRD_AMP  := 25.0   # vertical oscillation amplitude (px)
const _BIRD_FREQ := 1.8    # oscillation cycles per second

# ── State machine ─────────────────────────────────────────────────────────────
enum _RS { OFF, READY, PLAYING, DEAD, WIN }
var _rs : _RS = _RS.OFF

# ── Textures (character uses AnimatedSprite2D in scene) ──────────────────────
var _t_obs_big   : Texture2D
var _t_oil       : Texture2D
var _t_bird_up   : Texture2D
var _t_bird_down : Texture2D

# ── Player state ──────────────────────────────────────────────────────────────
var _char_y    : float = 421.0   # AnimatedSprite2D centre-y (ground = _CHAR_GY)
var _vel_y     : float = 0.0
var _grounded  : bool  = true

# Obstacle dict: { node: Sprite2D, half_w, half_h, inset, bird_t }
#   bird_t >= 0  → bird (oscillates);  bird_t = -1 → ground obstacle
var _obstacles : Array = []

# ── Game counters ─────────────────────────────────────────────────────────────
var _speed  : float = _V0
var _dist   : float = 0.0
var _spwn_t : float = 0.0

# ── House / win tracking ──────────────────────────────────────────────────────
var _game_time    : float = 0.0
var _house_moved  : float = 0.0
var _house_active : bool  = false
var _house_start  : Vector2


# ─────────────────────────────────────────────────────────────────────────────
func _ready() -> void:
	_t_obs_big   = load("res://assets/obstacle_big.png")
	_t_oil       = load("res://assets/oil_spill.png")
	_t_bird_up   = load("res://assets/bird_up.png")
	_t_bird_down = load("res://assets/bird_down.png")

	_house_start = _house.position

	# Character is an AnimatedSprite2D set to hidden in the scene editor
	# (so it doesn't show as a static frame before the script runs).
	# Show it here and start animating immediately.
	_char.show()
	_char_y = _CHAR_GY
	_char.play("run")
	_pizza.visible = true

	_score_lbl.visible = false
	_ov_btn.pressed.connect(_on_start_pressed)

	_rs = _RS.READY
	_show_start()


# ── Overlay screens ───────────────────────────────────────────────────────────
func _show_start() -> void:
	_overlay.visible    = true
	_ov_title.visible   = true
	_ov_stats.visible   = true
	_ov_btn.visible     = true
	_score_lbl.visible  = false
	_ov_title.text      = "SATURDAY RUN!"
	_ov_stats.text      = "Survive 15 seconds\nand make it home!"
	_ov_start_lbl.text  = "START"


func _show_game_over() -> void:
	_overlay.visible    = true
	_ov_title.visible   = true
	_ov_stats.visible   = true
	_ov_btn.visible     = true
	_score_lbl.visible  = false
	_ov_title.text      = "GAME OVER"
	_ov_stats.text      = "%dm — better luck next time!" % int(_dist / 10)
	_ov_start_lbl.text  = "NEXT DAY"


func _show_win() -> void:
	_overlay.visible    = true
	_ov_title.visible   = true
	_ov_stats.visible   = true
	_ov_btn.visible     = true
	_score_lbl.visible  = false
	_ov_title.text      = "YOU WIN!"
	_ov_stats.text      = "You made it home!\n+$20.00"
	_ov_start_lbl.text  = "NEXT DAY"


func _on_start_pressed() -> void:
	if _rs == _RS.READY:
		_begin()
	elif _rs == _RS.DEAD:
		get_parent().start_next_day()
	elif _rs == _RS.WIN:
		Global.total_cash += 20.0
		get_parent().start_next_day()


func _begin() -> void:
	_overlay.visible   = false
	_ov_title.visible  = false
	_ov_stats.visible  = false
	_ov_btn.visible    = false
	_score_lbl.visible = true
	_rs           = _RS.PLAYING
	_speed        = _V0
	_dist         = 0.0
	_char_y       = _CHAR_GY
	_vel_y        = 0.0
	_grounded     = true
	_spwn_t       = 1.5
	_game_time    = 0.0
	_house_moved  = 0.0
	_house_active = false
	_house.position = _house_start
	_clear_objects()
	_char.position = Vector2(_CHAR_X, _CHAR_GY)
	_char.play("run")
	# Re-attach pizza if it was detached by a previous death (shouldn't happen
	# in normal flow since DEAD always goes to next day, but just in case).
	if _pizza.get_parent() != _char:
		_pizza.reparent(_char)
		_pizza.position = Vector2(57.142807, -11.42865)
	_pizza.visible = true
	_update_score()


func _clear_objects() -> void:
	for o in _obstacles:
		if is_instance_valid(o.node): o.node.queue_free()
	_obstacles.clear()


# ── Main loop ─────────────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	if _rs != _RS.PLAYING:
		return
	_speed      = minf(_speed + _VINC * delta, _VMAX)
	_dist      += _speed * delta
	_game_time += delta
	_scroll_ground(delta)
	_update_player(delta)
	_update_obstacles(delta)
	_spawn_obstacles(delta)
	_update_house(delta)
	_update_score()


func _update_house(delta: float) -> void:
	if _game_time >= _WIN_TIME and not _house_active:
		_house_active = true

	if not _house_active:
		return

	var move := _speed * delta
	_house.position.x -= move
	_house_moved      += move
	if _house_moved >= _HOUSE_DIST:
		_win()


func _input(event: InputEvent) -> void:
	if _rs != _RS.PLAYING:
		return
	var jump := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		jump = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_UP:
			jump = true
	if jump and _grounded:
		_vel_y    = _JF
		_grounded = false


# ── Ground scrolling ──────────────────────────────────────────────────────────
# GndA/GndB are Sprite2D (centre pivot).  Initial positions: x=576 and x=1728.
# Rendered tile width = 1280 × 0.9 = 1152.  Wrap when the right edge goes off-screen.
func _scroll_ground(delta: float) -> void:
	var move := _speed * delta
	_gnd_a.position.x -= move
	_gnd_b.position.x -= move
	var half := _GND_W * 0.5                         # 576
	if _gnd_a.position.x + half < 0.0:
		_gnd_a.position.x += _GND_W * 2.0            # wrap: +2304
	if _gnd_b.position.x + half < 0.0:
		_gnd_b.position.x += _GND_W * 2.0


# ── Player ────────────────────────────────────────────────────────────────────
func _update_player(delta: float) -> void:
	if not _grounded:
		_vel_y  += _GRAV * delta
		_char_y  = minf(_char_y + _vel_y * delta, _CHAR_GY)
		if _char_y >= _CHAR_GY:
			_vel_y    = 0.0
			_grounded = true
	# AnimatedSprite2D "run" animation plays automatically; no manual frame swapping needed.
	_char.position = Vector2(_CHAR_X, _char_y)


# Player hitbox — centre-based (AnimatedSprite2D at (_CHAR_X, _char_y)).
# Sprite 246×450 @ 0.7 → rendered 172×315 px.  Feet at _GY=452 = _char_y+44.
# Head ≈ 157 px above centre.  Hitbox covers torso-to-feet with a small inset.
func _plr_rect() -> Rect2:
	# Sprite 246×450 @ 0.5 → 123×225 px.  Feet 31 px below centre (_GY=452, centre=421).
	const HALF_W := 28.0    # half-width of hitbox (sprite half = 61.5 px, inset for fairness)
	const TOP    := -95.0   # offset from centre-y to top of hitbox
	const BOT    :=  31.0   # offset from centre-y to bottom (feet at ground)
	return Rect2(_CHAR_X - HALF_W, _char_y + TOP, HALF_W * 2.0, BOT - TOP)


# ── Obstacle spawning ─────────────────────────────────────────────────────────
func _spawn_obstacles(delta: float) -> void:
	_spwn_t -= delta
	if _spwn_t > 0.0:
		return
	var gap  := clampf(3.2 - (_speed - _V0) / 450.0, 1.6, 3.2)
	_spwn_t   = gap + randf_range(-0.1, 0.3)
	var roll := randf()
	if roll < 0.33:
		_spawn_big(_SW + 80.0)
	elif roll < 0.60:
		_spawn_oil(_SW + 80.0)
	elif roll < 0.80:
		_spawn_bird(_SW + 80.0)
	else:
		# Double big obstacle
		_spawn_big(_SW + 80.0)
		_spawn_big(_SW + 80.0 + randf_range(220.0, 300.0))


func _spawn_big(x: float) -> void:
	var n := _mk_sprite(_t_obs_big, Vector2(x, _BIG_CY), Vector2(0.48, 0.48), 4)
	_obstacles.append({ node = n, half_w = _BIG_HW, half_h = _BIG_HH,
						 inset = _BIG_INS, bird_t = -1.0 })


func _spawn_oil(x: float) -> void:
	var n := _mk_sprite(_t_oil, Vector2(x, _OIL_CY), Vector2(0.530, 0.530), 4)
	_obstacles.append({ node = n, half_w = _OIL_HW, half_h = _OIL_HH,
						 inset = _OIL_INS, bird_t = -1.0 })


func _spawn_bird(x: float) -> void:
	var n := _mk_sprite(_t_bird_down, Vector2(x, _BIRD_CY), Vector2(0.625559, 0.7015962), 4)
	_obstacles.append({ node = n, half_w = _BIRD_HW, half_h = _BIRD_HH,
						 inset = _BIRD_INS, bird_t = 0.0 })


# ── Obstacle update ───────────────────────────────────────────────────────────
func _update_obstacles(delta: float) -> void:
	var kill : Array = []
	for o in _obstacles:
		o.node.position.x -= _speed * delta

		# Bird: sine-wave vertical oscillation + texture swap (up when rising)
		if o.bird_t >= 0.0:
			o.bird_t         += delta
			var dy            := sin(o.bird_t * _BIRD_FREQ * TAU) * _BIRD_AMP
			o.node.position.y  = _BIRD_CY + dy
			o.node.texture     = _t_bird_up if dy < 0.0 else _t_bird_down

		# Collision: Sprite2D uses centre pivot, so we derive AABB from position
		if _obs_rect(o).intersects(_plr_rect()):
			_die()
			return

		if o.node.position.x + o.half_w < 0.0:
			kill.append(o)

	for o in kill:
		o.node.queue_free()
		_obstacles.erase(o)


# Obstacle AABB with inset (Sprite2D — centre pivot)
func _obs_rect(o: Dictionary) -> Rect2:
	var hw : float = float(o.half_w) - float(o.inset)
	var hh : float = float(o.half_h) - float(o.inset)
	return Rect2(o.node.position.x - hw, o.node.position.y - hh, hw * 2.0, hh * 2.0)


# ── Death ─────────────────────────────────────────────────────────────────────
func _die() -> void:
	_rs = _RS.DEAD
	_char.play("loss")

	# Detach the pizza from the character so it can animate independently.
	var pizza_world := _pizza.global_position
	_pizza.reparent(self)            # re-parent to scene root
	_pizza.global_position = pizza_world

	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_ease(Tween.EASE_IN)
	tw.set_trans(Tween.TRANS_QUAD)
	# If the player was mid-air, fall back down to the ground.
	tw.tween_property(_char, "position:y", _CHAR_GY, 0.25)
	# Pizza tumbles off the bottom of the screen.
	tw.tween_property(_pizza, "position:y", _SH + 200.0, 0.55)

	await tw.finished
	_char_y = _CHAR_GY
	if _rs == _RS.DEAD:
		_show_game_over()


func _win() -> void:
	_rs = _RS.WIN
	_char.play("finish")
	_show_win()


func _update_score() -> void:
	_score_lbl.text = "%dm" % int(_dist / 10)


# ── Node factories ────────────────────────────────────────────────────────────
func _mk_sprite(tex: Texture2D, pos: Vector2, sc: Vector2, z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture  = tex
	s.position = pos
	s.scale    = sc
	s.z_index  = z
	add_child(s)
	return s


