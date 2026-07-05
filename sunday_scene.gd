extends Control

# ── Scene refs ────────────────────────────────────────────────────────────────
@onready var _pizza_canvas : Sprite2D    = $canvas
@onready var _top_layer    : TextureRect = $top_layer
@onready var _overlay      : ColorRect   = $Overlay
@onready var _title        : Label       = $Title
@onready var _stats        : Label       = $Stats
@onready var _start_btn    : Button      = $Start
@onready var _start_lbl    : Label       = $Start/Start

# ── Spiral tuning ─────────────────────────────────────────────────────────────
const _SP_MIN_R     := 16.0
const _SP_TURNS     := 2.5
const _SP_MAX_T     := _SP_TURNS * TAU
const _SP_GUIDE_PTS := 300
const _SP_SAUCE_W   := 86.0
const _SP_TOL       := 43.0
const _SP_SEARCH    := 25
const _SP_TIME_LIM  := 25.0
const _SP_FLASH_DUR := 0.45
const _SP_RMAX      := 50.0
const _SP_TRAIL_MAX := 2000

# ── Derived from canvas sprite position/scale (set in _ready) ─────────────────
var _SP_CENTER  : Vector2
var _SP_CRUST_R : float

# ── State ─────────────────────────────────────────────────────────────────────
enum _SS { READY, PLAYING, DONE }
var _ss : _SS = _SS.READY

# ── Guide / trail data ────────────────────────────────────────────────────────
var _sp_guide : PackedVector2Array = PackedVector2Array()
var _sp_trail : PackedVector2Array = PackedVector2Array()

# ── Scoring state ─────────────────────────────────────────────────────────────
var _sp_progress_idx   : int   = 0
var _sp_accuracy_hits  : int   = 0
var _sp_accuracy_total : int   = 0
var _sp_time           : float = 0.0
var _sp_completed      : bool  = false

# ── Input state ───────────────────────────────────────────────────────────────
var _sp_is_pressing : bool  = false
var _sp_error_flash : float = 0.0

# ── Dynamically-created nodes ─────────────────────────────────────────────────
var _draw_canvas : Control = null   # inserted between $canvas and $top_layer
var _hud_lbl     : Label   = null   # progress/time shown while playing


# ─────────────────────────────────────────────────────────────────────────────
func _ready() -> void:
	# Derive spiral bounds from the pizza canvas Sprite2D
	_SP_CENTER  = _pizza_canvas.position
	var img_r   := _pizza_canvas.texture.get_width() * _pizza_canvas.scale.x * 0.5
	_SP_CRUST_R = img_r - 8.0   # tiny inset so we stay inside the edge art

	_build_guide()

	# Drawing canvas must sit BETWEEN $canvas (pizza image) and $top_layer
	# (edge mask), so sauce paints over the pizza but stays clipped by the mask.
	_draw_canvas              = Control.new()
	_draw_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_canvas.draw.connect(_on_draw_canvas_draw)
	add_child(_draw_canvas)
	move_child(_draw_canvas, _top_layer.get_index())  # slip it just before top_layer

	# HUD timer label (shown only during play)
	_hud_lbl = Label.new()
	_hud_lbl.add_theme_font_override("font",      _title.get_theme_font("font"))
	_hud_lbl.add_theme_font_size_override("font_size", 24)
	_hud_lbl.add_theme_color_override("font_color", Color(0.20, 0.10, 0.08))
	_hud_lbl.position = Vector2(24, 14)
	_hud_lbl.z_index  = 10
	_hud_lbl.visible  = false
	add_child(_hud_lbl)

	_start_btn.pressed.connect(_on_start_pressed)

	_show_start()
	_draw_canvas.queue_redraw()


func _build_guide() -> void:
	_sp_guide.clear()
	for i in range(_SP_GUIDE_PTS + 1):
		_sp_guide.append(_spiral_pt(_SP_MAX_T * float(i) / float(_SP_GUIDE_PTS)))


func _spiral_pt(theta: float) -> Vector2:
	var r := _SP_MIN_R + (_SP_CRUST_R - _SP_MIN_R) * (theta / _SP_MAX_T)
	return _SP_CENTER + Vector2(cos(theta), sin(theta)) * r


# ── Overlay screens ───────────────────────────────────────────────────────────
func _show_start() -> void:
	_overlay.visible   = true
	_title.visible     = true
	_stats.visible     = true
	_start_btn.visible = true
	_title.text        = "SAUCE SPIRAL!"
	_stats.text        = "Trace the swirl from green to gold\nHold mouse and follow the path!"
	_start_lbl.text    = "START"


func _show_done() -> void:
	var accuracy   := 0.0
	if _sp_accuracy_total > 0:
		accuracy = float(_sp_accuracy_hits) / float(_sp_accuracy_total)
	var prog_ratio  := float(_sp_progress_idx) / float(_SP_GUIDE_PTS)
	var speed_bonus := clampf(1.0 - _sp_time / _SP_TIME_LIM, 0.0, 1.0)
	var reward      := _SP_RMAX * (accuracy * 0.70 + speed_bonus * 0.30) * prog_ratio
	reward = clampf(reward, 0.0, _SP_RMAX)

	if _sp_completed:
		_title.text = "PERFECT SPIRAL!"
	elif prog_ratio >= 0.5:
		_title.text = "GOOD EFFORT!"
	else:
		_title.text = "TIME'S UP!"

	_stats.text = (
		"Accuracy: %d%%   Covered: %d%%   Time: %.1fs\n+$%.2f bonus!"
		% [int(accuracy * 100), int(prog_ratio * 100), _sp_time, reward]
	)
	_start_lbl.text    = "NEXT DAY"
	_overlay.visible   = true
	_title.visible     = true
	_stats.visible     = true
	_start_btn.visible = true
	_overlay.set_meta("reward", reward)


func _on_start_pressed() -> void:
	if _ss == _SS.READY:
		_begin()
	elif _ss == _SS.DONE:
		var reward : float = _overlay.get_meta("reward", 0.0)
		Global.total_cash += reward
		get_parent().start_next_day()


func _begin() -> void:
	_overlay.visible   = false
	_title.visible     = false
	_stats.visible     = false
	_start_btn.visible = false
	_hud_lbl.visible   = true

	_ss                = _SS.PLAYING
	_sp_time           = 0.0
	_sp_trail.clear()
	_sp_progress_idx   = 0
	_sp_accuracy_hits  = 0
	_sp_accuracy_total = 0
	_sp_error_flash    = 0.0
	_sp_completed      = false
	_sp_is_pressing    = false
	_upd_hud()
	_draw_canvas.queue_redraw()


# ── Main loop ─────────────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	if _ss != _SS.PLAYING:
		return
	_sp_time        += delta
	_sp_error_flash  = maxf(_sp_error_flash - delta * (1.0 / _SP_FLASH_DUR), 0.0)

	if _sp_time >= _SP_TIME_LIM:
		_end()
		return

	if _sp_is_pressing:
		var mp := get_global_mouse_position()

		_sp_trail.append(mp)
		if _sp_trail.size() > _SP_TRAIL_MAX:
			_sp_trail.remove_at(0)

		if mp.distance_to(_SP_CENTER) > _SP_CRUST_R + 6.0:
			_sp_error_flash = 1.0

		# Advance progress along the guide path
		var search_start := maxi(_sp_progress_idx, 0)
		var search_end   := mini(_sp_progress_idx + _SP_SEARCH, _SP_GUIDE_PTS)
		var best_dist    := INF
		var best_idx     := _sp_progress_idx

		for i in range(search_start, search_end + 1):
			var d := mp.distance_to(_sp_guide[i])
			if d < best_dist:
				best_dist = d
				best_idx  = i

		if best_idx > _sp_progress_idx and best_dist <= _SP_TOL:
			_sp_progress_idx = best_idx

		_sp_accuracy_total += 1
		if best_dist <= _SP_TOL and mp.distance_to(_SP_CENTER) <= _SP_CRUST_R + 6.0:
			_sp_accuracy_hits += 1

		if _sp_progress_idx >= _SP_GUIDE_PTS - 2:
			_sp_completed = true
			_end()
			return

	_upd_hud()
	_draw_canvas.queue_redraw()


func _end() -> void:
	_ss              = _SS.DONE
	_sp_is_pressing  = false
	_hud_lbl.visible = false
	_show_done()
	_draw_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if _ss != _SS.PLAYING:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_sp_is_pressing = event.pressed
		if event.pressed:
			_sp_trail.clear()   # fresh stroke each press


# ── Drawing ───────────────────────────────────────────────────────────────────
func _on_draw_canvas_draw() -> void:
	if not is_instance_valid(_draw_canvas):
		return
	var cv := _draw_canvas

	# 1. Pizza base fill
	cv.draw_circle(_SP_CENTER, _SP_CRUST_R, Color(0.99, 0.94, 0.82, 0.60))

	# 2. Crust ring
	cv.draw_arc(_SP_CENTER, _SP_CRUST_R, 0.0, TAU, 80,
			Color(0.78, 0.55, 0.28, 0.95), 13.0, true)

	if _sp_guide.is_empty():
		return

	# 3. Ghost guide — untraced portion only
	var untraced_start := maxi(0, _sp_progress_idx - 1)
	if untraced_start < _sp_guide.size() - 1:
		var ghost := _sp_guide.slice(untraced_start, _sp_guide.size())
		if ghost.size() > 1:
			cv.draw_polyline(ghost, Color(0.90, 0.72, 0.55, 0.22), _SP_SAUCE_W, true)

	# 4. Player sauce trail
	if _sp_trail.size() > 1:
		var base_col := Color(0.82, 0.09, 0.09, 1.0)
		if _sp_error_flash > 0.0:
			var t := _sp_error_flash / _SP_FLASH_DUR
			base_col = base_col.lerp(Color(1.0, 0.75, 0.05, 1.0), t)
		cv.draw_polyline(_sp_trail, base_col, _SP_SAUCE_W, true)

	# 5. Start marker (green dot)
	cv.draw_circle(_sp_guide[0], 18.0, Color(0.20, 0.78, 0.35, 0.95))

	# 6. End marker (gold dot)
	cv.draw_circle(_sp_guide[-1], 18.0, Color(0.95, 0.72, 0.12, 0.95))

	# 7. Moving target ring (shown while playing)
	if _ss == _SS.PLAYING:
		var ahead := mini(_sp_progress_idx + 6, _sp_guide.size() - 1)
		cv.draw_arc(_sp_guide[ahead], _SP_SAUCE_W * 0.55, 0.0, TAU, 32,
				Color(1.0, 0.92, 0.25, 0.90), 5.0, true)


# ── HUD ───────────────────────────────────────────────────────────────────────
func _upd_hud() -> void:
	if not is_instance_valid(_hud_lbl):
		return
	var pct      := int(100.0 * float(_sp_progress_idx) / float(_SP_GUIDE_PTS))
	var acc      := 0
	if _sp_accuracy_total > 0:
		acc = int(100.0 * float(_sp_accuracy_hits) / float(_sp_accuracy_total))
	var time_left := maxf(_SP_TIME_LIM - _sp_time, 0.0)
	_hud_lbl.text = "Progress: %d%%     Accuracy: %d%%     Time left: %.1fs" \
	                % [pct, acc, time_left]
