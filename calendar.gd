extends Control

@onready var _season_day_lbl: Label = $Season_Day

const _DAY_NAMES := ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]


func _get_cross(week: int, day_in_week: int) -> Sprite2D:
	var cal_node := "calendar" + str(week + 1)
	return get_node(cal_node + "/" + _DAY_NAMES[day_in_week] + "/x") as Sprite2D


# Called just before the scene is shown. Sets the header label and shows
# crosses for every day that has already been completed this season.
func update_calendar() -> void:
	var season        := Global.get_season()
	var day_name      := Global.get_day_name().to_lower()
	var day_of_season := Global.get_day_of_season()   # 1..28

	_season_day_lbl.text = season + ", " + day_name + " " + str(day_of_season)

	# Reset all 28 crosses, then light up the ones before today.
	for d in range(28):
		_get_cross(d / 7, d % 7).visible = d < (day_of_season - 1)


# Called after the 1-second pause — crosses off the day that just finished.
func show_today_cross() -> void:
	var d := Global.get_day_of_season() - 1   # 0-indexed
	_get_cross(d / 7, d % 7).visible = true
