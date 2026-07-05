extends Control

signal name_confirmed(player_name: String)
signal cancelled

var _typed: String = ""

@onready var _name_lbl  : Label  = $Create_Slot/name
@onready var _cancel_btn: Button = $Create_Slot/Cancel
@onready var _start_btn : Button = $Create_Slot/Start

func _ready() -> void:
	_cancel_btn.pressed.connect(_on_cancel_pressed)
	_start_btn.pressed.connect(_on_start_pressed)
	visible = false

# Call this from load_scene.gd when an empty slot is selected.
func show_for_slot(_idx: int) -> void:
	_typed = ""
	_update_label()
	visible = true

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if not (event is InputEventKey) or not event.pressed:
		return
	match event.keycode:
		KEY_ESCAPE:
			_on_cancel_pressed()
		KEY_ENTER, KEY_KP_ENTER:
			_on_start_pressed()
		KEY_BACKSPACE:
			if _typed.length() > 0:
				_typed = _typed.left(_typed.length() - 1)
				_update_label()
		_:
			if event.unicode >= 32 and _typed.length() < 15:
				_typed += char(event.unicode)
				_update_label()

func _update_label() -> void:
	if _typed.is_empty():
		_name_lbl.text = "_"
		_name_lbl.add_theme_color_override("font_color", Color(0.62, 0.58, 0.62, 0.7))
	else:
		_name_lbl.text = _typed + "_"
		_name_lbl.add_theme_color_override("font_color",
				Color(0.8235294, 0.5137255, 0.61960787, 1))

func _on_start_pressed() -> void:
	var cleaned := _typed.strip_edges().left(15)
	if cleaned.is_empty():
		return
	visible = false
	name_confirmed.emit(cleaned)

func _on_cancel_pressed() -> void:
	visible = false
	cancelled.emit()
