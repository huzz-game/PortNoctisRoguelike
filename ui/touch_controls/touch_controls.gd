class_name TouchControlsOverlay
extends Control
## Mobile virtual joystick + Space/Q/E action buttons.
## Automatically shown on mobile or when Settings.force_touch_controls is enabled.

var _dragging: bool = false
var _drag_index: int = -1
var _stick_center: Vector2 = Vector2(124.0, 586.0)
const STICK_RADIUS: float = 56.0

@onready var _knob: ColorRect = $StickBase/StickKnob


func _ready() -> void:
	if get_tree().current_scene != self:
		visible = Settings.should_show_touch_controls()
	Settings.settings_changed.connect(_on_settings_changed)


func _on_settings_changed() -> void:
	visible = Settings.should_show_touch_controls()
	if not visible:
		_release_move_actions()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed and touch.position.x < 420.0 and touch.position.y > 380.0 and not _dragging:
			_dragging = true
			_drag_index = touch.index
			_update_stick(touch.position)
		elif not touch.pressed and touch.index == _drag_index:
			_dragging = false
			_drag_index = -1
			_knob.position = Vector2(36.0, 36.0)
			_release_move_actions()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if _dragging and drag.index == _drag_index:
			_update_stick(drag.position)


func _update_stick(screen_pos: Vector2) -> void:
	var delta_vec: Vector2 = screen_pos - _stick_center
	if delta_vec.length() > STICK_RADIUS:
		delta_vec = delta_vec.normalized() * STICK_RADIUS
	_knob.position = Vector2(36.0, 36.0) + delta_vec
	var norm: Vector2 = delta_vec / STICK_RADIUS
	_set_action_strength("move_left", maxf(0.0, -norm.x))
	_set_action_strength("move_right", maxf(0.0, norm.x))
	_set_action_strength("move_up", maxf(0.0, -norm.y))
	_set_action_strength("move_down", maxf(0.0, norm.y))


func _set_action_strength(action_name: StringName, strength: float) -> void:
	if strength > 0.15:
		Input.action_press(action_name, strength)
	else:
		Input.action_release(action_name)


func _release_move_actions() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_up")
	Input.action_release("move_down")


func _on_dash_down() -> void:
	Input.action_press("flare")


func _on_dash_up() -> void:
	Input.action_release("flare")


func _on_ult_down() -> void:
	Input.action_press("ultimate")


func _on_ult_up() -> void:
	Input.action_release("ultimate")


func _on_interact_down() -> void:
	Input.action_press("interact")


func _on_interact_up() -> void:
	Input.action_release("interact")


func _on_assist_down() -> void:
	Input.action_press("assist")


func _on_assist_up() -> void:
	Input.action_release("assist")
