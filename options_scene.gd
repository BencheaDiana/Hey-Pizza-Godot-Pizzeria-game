extends Control

@onready var music_btn = $VBoxContainer/MusicBtn 
@onready var sfx_btn = $VBoxContainer/SfxBtn    
@onready var save_btn = $VBoxContainer/SaveBtn # <-- Add this reference!

func _ready() -> void:
	music_btn.button_pressed = Global.is_music_muted
	sfx_btn.button_pressed = Global.is_sfx_muted

func _on_save_btn_pressed() -> void:
	get_parent().trigger_save_game(Global.current_slot)
	
	# Give the player visual feedback
	save_btn.text = "Saved!"
	await get_tree().create_timer(1.5).timeout
	save_btn.text = "Save Game"

func _on_back_pressed() -> void:
	var main = get_parent()
	if main.options_from_bar:
		# Opened from the nav-bar gear, just resume the game
		hide()
		main.close_settings_from_bar()
	elif main.is_paused:
		main.pause_menu.show()
		hide()
	elif main.curr_scene == "options":
		# Opened from the start menu, go back there instead of reloading Options
		main.switch_to_scene("start")
	else:
		main.switch_to_scene(main.curr_scene)

func _on_music_btn_toggled(toggled_on: bool) -> void:
	Global.toggle_music(toggled_on)

func _on_sfx_btn_toggled(toggled_on: bool) -> void:
	Global.toggle_sfx(toggled_on)
