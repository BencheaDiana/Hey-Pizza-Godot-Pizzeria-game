extends Control

# ── Weekly calendar (pause_menu's mini calendar) ─────────────────────────────
# Ordered Mon→Sun (index matches Global.get_day_of_week(): 0=Mon … 6=Sun).
@onready var _crosses: Array = [
	$calendar/mon/x,
	$calendar/tue/x,
	$calendar/wed/x,
	$calendar/thu/x,
	$calendar/fri/x,
	$calendar/sat/x,
	$calendar/sun/x,
]

# ── Stats value labels ────────────────────────────────────────────────────────
@onready var _rank_val       : Label    = $RANK/value
@onready var _rank_stars     : Sprite2D = $RANK/rank_stars
@onready var _today_pts_val  : Label    = $stats/todays_points/value
@onready var _total_pts_val  : Label    = $stats/total_points/value
@onready var _level_up_val   : Label    = $stats/level_up/value
@onready var _today_tips_val : Label    = $stats/todays_tips/value
@onready var _total_cash_val : Label    = $stats/total_cash/value


func _ready() -> void:
	_update_calendar()
	_update_stats()


# Refresh both calendar and stats whenever the menu becomes visible.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible:
		_update_calendar()
		_update_stats()


# ── Calendar ──────────────────────────────────────────────────────────────────
# Show a cross for every day that has already passed this week.
# e.g. Wednesday (dow=2): Mon and Tue crosses visible, rest hidden.
func _update_calendar() -> void:
	var dow: int = Global.get_day_of_week()
	for i in range(_crosses.size()):
		_crosses[i].visible = i < dow


# ── Stats ─────────────────────────────────────────────────────────────────────
func _update_stats() -> void:
	var rank := Global.get_rank()
	_rank_val.text       = str(rank)
	_rank_stars.visible  = rank > 0
	_today_pts_val.text  = str(int(Global.daily_points))
	_total_pts_val.text  = str(int(Global.total_points))
	_level_up_val.text   = str(int(Global.get_points_to_next_rank()))
	_today_tips_val.text = "$%.2f" % Global.daily_tips
	_total_cash_val.text = "$%.2f" % Global.total_cash


# ── Button handlers ───────────────────────────────────────────────────────────
func _on_resume_btn_pressed() -> void:
	get_parent().toggle_pause()


func _on_settings_btn_pressed() -> void:
	hide()
	get_parent().options_scene.show()


func _on_achievements_btn_pressed() -> void:
	hide()
	get_parent().achievement_scene.show()


func _on_quit_btn_pressed() -> void:
	get_parent().quit_to_title()
