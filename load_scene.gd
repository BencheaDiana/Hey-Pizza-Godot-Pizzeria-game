extends Control

# ── Slot references ───────────────────────────────────────────────────────
# Each entry maps to one of the Save_SlotN Area2D nodes in the scene.
# Keys: slot_name, save_slot_lbl, name_lbl, rank_lbl, funds_lbl, pts_lbl, delete_btn
var _slots: Array = []

var _create_slot: Control = null


func _ready() -> void:
	_init_slot_refs()
	update_slot_buttons()
	_create_slot = preload("res://create_slot.tscn").instantiate()
	add_child(_create_slot)
	_create_slot.name_confirmed.connect(_on_name_confirmed)
	_create_slot.cancelled.connect(_on_name_entry_cancelled)


# ---------------------------------------------------------------------------
# Wire up signals and cache node references for all 3 slot cards.
# ---------------------------------------------------------------------------
func _init_slot_refs() -> void:
	var root_names := ["Save_Slot1", "Save_Slot2", "Save_Slot3"]
	for i in range(3):
		var root       := get_node(root_names[i])
		var bg_sprite  := root.get_node("Sprite2D")               # card bg Sprite2D
		var select_btn := bg_sprite.get_node("Select") as Button  # Select button inside card sprite
		var delete_btn      := root.get_node("Delete")     as Button
		var save_slot_lbl   := root.get_node("Save_Slot") as Label
		var name_lbl        := root.get_node("name")      as Label
		var rank_lbl        := root.get_node("Rank")      as Label
		var funds_lbl  := rank_lbl.get_node("funds")      as Label
		var pts_lbl    := rank_lbl.get_node("points")     as Label

		var idx := i
		select_btn.pressed.connect(func() -> void: _on_select(idx))
		delete_btn.pressed.connect(func() -> void: _on_delete(idx))

		_slots.append({
			"slot_name":      "slot_" + str(i + 1),
			"save_slot_lbl":  save_slot_lbl,
			"name_lbl":       name_lbl,
			"rank_lbl":       rank_lbl,
			"funds_lbl":      funds_lbl,
			"pts_lbl":        pts_lbl,
			"delete_btn":     delete_btn,
		})


# ---------------------------------------------------------------------------
# Refresh all three slot cards from the current save files.
# ---------------------------------------------------------------------------
func update_slot_buttons() -> void:
	var all_saves := Global.get_all_saves()
	for i in range(3):
		_refresh_slot(i, all_saves)


func _refresh_slot(idx: int, all_saves: Dictionary) -> void:
	var s: Dictionary = _slots[idx]
	var s_name: String = s["slot_name"]

	if all_saves.has(s_name):
		var save: Dictionary = all_saves[s_name]
		var pname := str(save.get("player_name", "Unknown"))
		var pts   := float(save.get("total_points", 0.0))
		var cash  := float(save.get("total_cash",   0.0))
		var rank  := Global.get_rank_for_points(pts)

		(s["save_slot_lbl"] as Label).visible = true

		(s["name_lbl"] as Label).text    = pname
		(s["name_lbl"] as Label).visible = true
		(s["name_lbl"] as Label).add_theme_color_override("font_color",
				Color(0.8235294, 0.5137255, 0.61960787, 1))

		(s["rank_lbl"] as Label).text    = "RANK\n" + str(rank)
		(s["rank_lbl"] as Label).visible = true

		(s["funds_lbl"] as Label).text    = "$" + ("%.2f" % cash) + " funds"
		(s["funds_lbl"] as Label).visible = true

		(s["pts_lbl"] as Label).text    = str(int(pts)) + " points"
		(s["pts_lbl"] as Label).visible = true

		(s["delete_btn"] as Button).visible = true
	else:
		(s["save_slot_lbl"] as Label).visible = true

		(s["name_lbl"] as Label).text    = "Empty Slot"
		(s["name_lbl"] as Label).visible = true
		(s["name_lbl"] as Label).add_theme_color_override("font_color",
				Color(0.8235294, 0.5137255, 0.61960787, 1))

		(s["rank_lbl"]  as Label).visible  = false
		(s["funds_lbl"] as Label).visible  = false
		(s["pts_lbl"]   as Label).visible  = false
		(s["delete_btn"] as Button).visible = false


# ---------------------------------------------------------------------------
# SELECT button handler
# ---------------------------------------------------------------------------
func _on_select(idx: int) -> void:
	var s_name: String = _slots[idx]["slot_name"]
	Global.current_slot = s_name
	var all_saves := Global.get_all_saves()
	if all_saves.has(s_name):
		get_parent().load_saved_game(s_name)
	else:
		_hide_all_slot_labels()
		_create_slot.show_for_slot(idx)

func _hide_all_slot_labels() -> void:
	for entry in _slots:
		var s: Dictionary = entry
		(s["save_slot_lbl"] as Label).visible  = false
		(s["name_lbl"]      as Label).visible  = false
		(s["rank_lbl"]      as Label).visible  = false
		(s["funds_lbl"]     as Label).visible  = false
		(s["pts_lbl"]       as Label).visible  = false
		(s["delete_btn"]    as Button).visible = false


# ---------------------------------------------------------------------------
# DELETE (X) button handler
# ---------------------------------------------------------------------------
func _on_delete(idx: int) -> void:
	Global.delete_save(_slots[idx]["slot_name"])
	update_slot_buttons()


# ---------------------------------------------------------------------------
# create_slot.tscn signal handlers
# ---------------------------------------------------------------------------
func _on_name_confirmed(player_name: String) -> void:
	Global.player_name = player_name
	get_parent().start_new_game()

func _on_name_entry_cancelled() -> void:
	update_slot_buttons()


# ---------------------------------------------------------------------------
# Legacy VBoxContainer connections (still wired in tscn, kept for safety).
# ---------------------------------------------------------------------------
func _on_slot_1_btn_pressed() -> void: _on_select(0)
func _on_slot_2_btn_pressed() -> void: _on_select(1)
func _on_slot_3_btn_pressed() -> void: _on_select(2)
func _on_resume_pressed()     -> void: get_parent().switch_to_scene("start")
