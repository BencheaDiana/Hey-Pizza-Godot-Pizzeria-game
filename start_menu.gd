extends Control

func _on_load_btn_pressed() -> void:
	get_parent().switch_to_scene("load")

func _on_options_btn_pressed() -> void:
	get_parent().switch_to_scene("options")
