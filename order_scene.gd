extends Control

@onready var background     = $Background
@onready var take_order_btn = $TakeOrderBtn
@onready var _char1         : Sprite2D         = $Char1
@onready var _char2         : Sprite2D         = $Char2
@onready var _char3         : Sprite2D         = $Char3
@onready var _anim          : AnimatedSprite2D = $Animations

var is_playing_sequence: bool = false
var current_char: int = 1   # 1, 2, or 3 , read by main.gd when order is taken

func _ready() -> void:
	UiTheme.style_dynamic_btn(take_order_btn, 28)
	set_customer_waiting(false)

func update_visuals():
	background.texture = load("res://assets/order_bg.png")

func set_customer_waiting(is_waiting: bool) -> void:
	if is_playing_sequence and not is_waiting:
		return
	is_playing_sequence = false
	_anim.visible = false

	if is_waiting:
		current_char = randi_range(1, 3)
		_show_char(current_char)
	else:
		_show_char(0)

	take_order_btn.visible = is_waiting

# Show only the given char sprite (0 = hide all).
func _show_char(n: int) -> void:
	_char1.visible = (n == 1)
	_char2.visible = (n == 2)
	_char3.visible = (n == 3)

func _on_take_order_btn_pressed() -> void:
	Global.last_char_index = current_char   # stamp before handing off to main
	var game_manager = get_parent()
	if game_manager.has_method("take_waiting_order"):
		game_manager.take_waiting_order()
	_play_order_sequence()

func _play_order_sequence() -> void:
	is_playing_sequence = true
	_show_char(0)
	take_order_btn.visible = false

	# Play the talk animation matching the current character
	_anim.visible = true
	_anim.play("talk%d" % current_char)

	await get_tree().create_timer(2.0).timeout
	if not is_playing_sequence:
		return

	_anim.stop()
	_anim.visible = false
	_show_char(current_char)

	await get_tree().create_timer(1.0).timeout
	if not is_playing_sequence:
		return
	_show_char(0)
	is_playing_sequence = false
