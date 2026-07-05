extends Control

@onready var _spring : TextureRect = $Spring
@onready var _summer : TextureRect = $Summer
@onready var _fall   : TextureRect = $Fall
@onready var _winter : TextureRect = $Winter


# Show the splash for the season that is just beginning, then return.
# Sequence: season title alone for 2 s → "new topping!" revealed for 2 s.
# Caller should: await new_season_scene.show_for_season(idx)
#                new_season_scene.hide()
func show_for_season(season_idx: int) -> void:
	var panels : Array = [_spring, _summer, _fall, _winter]

	# Show the correct panel; hide all "new topping" labels initially.
	for i in range(panels.size()):
		panels[i].visible = (i == season_idx)
		panels[i].get_node("new").visible = false

	show()

	# 2 s: player reads the season title
	await get_tree().create_timer(2.0).timeout

	# Hide the season title and reveal the "new topping!" label
	panels[season_idx].get_node("Season").visible = false
	panels[season_idx].get_node("new").visible = true

	# 2 s: player sees the new topping
	await get_tree().create_timer(2.0).timeout
