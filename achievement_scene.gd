extends Control

# Modulate applied to icons that have not been unlocked yet.
const _LOCKED_COLOR := Color(0.30980393, 0.30980393, 0.30980393, 0.28235295)
const _UNLOCKED_COLOR := Color(1.0, 1.0, 1.0, 1.0)

@onready var _aloha : Sprite2D = $AlohaAchievement
@onready var _chef  : Sprite2D = $ChefAchievement
@onready var _dough : Sprite2D = $DoughAchievement
@onready var _oven  : Sprite2D = $OvenAchievement


func _ready() -> void:
	_aloha.modulate = _UNLOCKED_COLOR if Global.ach_aloha else _LOCKED_COLOR
	_chef.modulate  = _UNLOCKED_COLOR if Global.ach_chef  else _LOCKED_COLOR
	_dough.modulate = _UNLOCKED_COLOR if Global.ach_dough else _LOCKED_COLOR
	_oven.modulate  = _UNLOCKED_COLOR if Global.ach_oven  else _LOCKED_COLOR


func _on_back_pressed() -> void:
	hide()
	get_parent().pause_menu.show()


func _on_back_btn_pressed() -> void:
	_on_back_pressed()
