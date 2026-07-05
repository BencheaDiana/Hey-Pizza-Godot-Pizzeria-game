extends Control

# ── Node refs ──────────────────────────────────────────────────────────────
@onready var _tips_val   : Label    = $results_cash/todays_tips/value
@onready var _cash_val   : Label    = $results_cash/total_tips/value
@onready var _pay_val    : Label    = $results_cash/weekly_pay/value
@onready var _payday_lbl : Label    = $results_cash/payday
@onready var _pts_val    : Label    = $results_points/todays_points/value
@onready var _tpts_val   : Label    = $results_points/total_points/value
@onready var _rank_val   : Label    = $results_points/RANK/value
@onready var _rank_stars : Sprite2D = $results_points/RANK/rank_stars
@onready var _shop_btn   : Button   = $ShopBtn
@onready var _next_btn   : Button   = $NextDayBtn

# True once the animation has fully played for this day's results.
var _revealed: bool = false


func _ready() -> void:
	_hide_all()


# Called by main.gd every time this scene is shown.
func update_results() -> void:
	if _revealed:
		# Returning from the shop — everything is already populated, just show it.
		_show_all()
		return
	_hide_all()
	_reveal_results()


func _hide_all() -> void:
	_tips_val.visible   = false
	_cash_val.visible   = false
	_pay_val.visible    = false
	_payday_lbl.visible = false
	_pts_val.visible    = false
	_tpts_val.visible   = false
	_rank_val.visible   = false
	_rank_stars.visible = false
	_shop_btn.visible   = false
	_next_btn.visible   = false


func _show_all() -> void:
	_tips_val.visible   = true
	_cash_val.visible   = true
	_pay_val.visible    = true
	_payday_lbl.visible = true
	_pts_val.visible    = true
	_tpts_val.visible   = true
	_rank_val.visible   = true
	_rank_stars.visible = true
	_shop_btn.visible   = true
	_next_btn.visible   = true


func _reveal_results() -> void:
	var prev_rank  := Global.get_rank_for_points(Global.total_points - Global.daily_points)
	var rank       := Global.get_rank()
	var leveled_up := rank > prev_rank
	var dow        := Global.get_day_of_week()
	var days_left  : int = (4 - dow + 7) % 7
	var weekly_pay : int = 50 + rank * 50

	# ── Cash section — 0.5 s between each ──────────────────────────────────
	await get_tree().create_timer(0.5).timeout
	_tips_val.text    = "$%.2f" % Global.daily_tips
	_tips_val.visible = true

	await get_tree().create_timer(0.5).timeout
	_cash_val.text    = "$%.2f" % Global.total_cash
	_cash_val.visible = true

	await get_tree().create_timer(0.5).timeout
	_pay_val.text    = "$%d" % weekly_pay
	_pay_val.visible = true

	await get_tree().create_timer(0.5).timeout
	if days_left == 0:
		_payday_lbl.text = "payday today!"
	elif days_left == 1:
		_payday_lbl.text = "payday in 1 day!"
	else:
		_payday_lbl.text = "payday in %d days!" % days_left
	_payday_lbl.visible = true

	# ── 1 s gap ─────────────────────────────────────────────────────────────
	await get_tree().create_timer(1.0).timeout

	# ── Points section ───────────────────────────────────────────────────────
	_pts_val.text    = str(int(Global.daily_points))
	_pts_val.visible = true

	await get_tree().create_timer(0.5).timeout
	_tpts_val.text    = str(int(Global.total_points))
	_tpts_val.visible = true

	# ── Gap then rank: 2 s on level-up, 0.5 s otherwise ────────────────────
	await get_tree().create_timer(2.0 if leveled_up else 0.5).timeout
	_rank_val.text      = str(rank)
	_rank_val.visible   = true
	_rank_stars.visible = true

	# ── Buttons appear only after the full animation ─────────────────────────
	_shop_btn.visible = true
	_next_btn.visible = true
	_revealed = true


func _on_shop_btn_pressed() -> void:
	get_parent().switch_to_scene("shop")

func _on_next_day_btn_pressed() -> void:
	_revealed = false   # next day gets a fresh animation
	get_parent().start_next_day()
