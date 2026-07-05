class_name DraggableControl
extends Control

# Shared press -> threshold -> drag -> drop state machine for draggable Control
# nodes (drink glasses, order tickets, ...). Subclasses override the _on_* hooks
# below for their own drag/drop behaviour instead of re-implementing input handling.

const DRAG_THRESHOLD := 8.0

var _pressing := false
var _dragging := false
var _press_pos := Vector2.ZERO
var _grab_offset := Vector2.ZERO

# Override to gate dragging (e.g. only once a drink is finished). Default: always.
func _can_drag() -> bool:
	return true

func _gui_input(event: InputEvent) -> void:
	if not _can_drag():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_pressing = true
		_dragging = false
		_press_pos = get_global_mouse_position()
		_grab_offset = global_position - _press_pos
		accept_event()

func _input(event: InputEvent) -> void:
	if not _pressing:
		return
	if event is InputEventMouseMotion:
		var gm := get_global_mouse_position()
		if not _dragging and gm.distance_to(_press_pos) > DRAG_THRESHOLD:
			_dragging = true
			_on_drag_start()
		if _dragging:
			global_position = gm + _grab_offset
			_on_drag_move(gm)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_pressing = false
		if _dragging:
			_dragging = false
			_on_drop(get_global_mouse_position())
		else:
			_on_tap()

# --- Virtual hooks (override as needed) ---

# Called once, when a drag actually begins (after passing DRAG_THRESHOLD).
func _on_drag_start() -> void:
	move_to_front()

# Called every motion frame while dragging. global_position is already updated.
func _on_drag_move(_mouse_pos: Vector2) -> void:
	pass

# Called on release after a drag.
func _on_drop(_drop_pos: Vector2) -> void:
	pass

# Called on release that never became a drag (i.e. a click/tap).
func _on_tap() -> void:
	pass
