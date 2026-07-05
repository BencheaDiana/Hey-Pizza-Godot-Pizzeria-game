extends Control

signal next_day_pressed

@onready var _value_lbl: Label = $TextureRect/Pay_day/value_lbl
@onready var _next_btn:  Button = $NextDayBtn


# Show the splash and fill in the pay amount.
func show_payday(amount: int) -> void:
	_value_lbl.text = "+ $%d" % amount
	show()


func _on_next_day_btn_pressed() -> void:
	next_day_pressed.emit()
