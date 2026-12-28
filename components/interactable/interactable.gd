@tool
class_name InteractableZone
extends Area2D
## Reusable 360-degree proximity interaction zone (supports both Circle and Rectangle shapes)
## with crisp elevated pixel pill bubble, automatic nearest-target arbitration, per-frame range
## safety (zero ghost prompts), optional walk-through auto-trigger, and pulsing quest beacon.

signal interacted(zone_id: StringName, actor: Node)
signal focus_changed(is_focused: bool)

enum ZoneShapeMode {
	CIRCLE = 0,
	RECTANGLE = 1,
}

const GROUP_INTERACTABLE: StringName = &"interactable_zones"
const ENTRY_AUTO_GRACE_SEC: float = 0.50

@export var zone_id: StringName = &"station"
@export var prompt_text: String = "[E] 交互"
@export var prompt_offset_y: float = -126.0
@export var shape_mode: ZoneShapeMode = ZoneShapeMode.CIRCLE:
	set(v):
		shape_mode = v
		if is_inside_tree():
			_apply_shape()
@export var interaction_radius: float = 48.0:
	set(v):
		interaction_radius = maxf(16.0, v)
		if is_inside_tree():
			_apply_shape()
@export var interaction_rect_size: Vector2 = Vector2(140.0, 56.0):
	set(v):
		interaction_rect_size = Vector2(maxf(16.0, v.x), maxf(16.0, v.y))
		if is_inside_tree():
			_apply_shape()
@export var interaction_priority: int = 0
@export var auto_trigger_on_enter: bool = false
@export var suppress_text_beacon: bool = false
@export var suppress_prompt_bubble: bool = false
@export var entry_grace_sec: float = ENTRY_AUTO_GRACE_SEC
@export var require_velocity_for_auto_trigger: bool = true

var _actor_in_range: Node2D = null
var _bob_time: float = 0.0
var _zone_enabled: bool = true
var _is_nearest_focus: bool = false
var _entry_grace_timer: float = ENTRY_AUTO_GRACE_SEC
var _auto_triggered: bool = false
var _quest_highlighted: bool = false
var _beacon_base_y: float = -104.0

@onready var _bubble: PanelContainer = $PromptBubble
@onready var _prompt_label: Label = $PromptBubble/PromptLabel
@onready var _beacon: Label = $QuestBeacon
@onready var _col_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_entry_grace_timer = maxf(0.0, entry_grace_sec)
	_apply_shape()
	if _prompt_label != null:
		_prompt_label.text = prompt_text
	if _bubble != null:
		_bubble.position.y = prompt_offset_y
		_fit_bubble_size()
		_bubble.visible = false
	if Engine.is_editor_hint():
		return
	add_to_group(GROUP_INTERACTABLE)
	if _beacon != null:
		_beacon_base_y = clampf(prompt_offset_y - 10.0, -148.0, -64.0)
		_beacon.position.y = _beacon_base_y
		_beacon.visible = _quest_highlighted


func _apply_shape() -> void:
	var cs: CollisionShape2D = _col_shape if _col_shape != null else (get_node_or_null("CollisionShape2D") as CollisionShape2D)
	if cs == null:
		return
	if shape_mode == ZoneShapeMode.RECTANGLE:
		var rect_shape: RectangleShape2D = RectangleShape2D.new()
		rect_shape.size = Vector2(maxf(16.0, interaction_rect_size.x), maxf(16.0, interaction_rect_size.y))
		cs.shape = rect_shape
	else:
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = maxf(16.0, interaction_radius)
		cs.shape = circle


func set_interaction_radius(new_radius: float) -> void:
	shape_mode = ZoneShapeMode.CIRCLE
	interaction_radius = maxf(16.0, new_radius)
	_apply_shape()


func set_interaction_rect(new_size: Vector2) -> void:
	shape_mode = ZoneShapeMode.RECTANGLE
	interaction_rect_size = Vector2(maxf(16.0, new_size.x), maxf(16.0, new_size.y))
	_apply_shape()


func set_zone_enabled(enabled: bool) -> void:
	_zone_enabled = enabled
	set_deferred("monitoring", enabled)
	if not enabled:
		_clear_focus()


func set_quest_highlight(enabled: bool, badge: String = "★") -> void:
	_quest_highlighted = enabled and not suppress_text_beacon
	if _beacon != null:
		_beacon.text = badge
		_beacon.visible = _quest_highlighted and _zone_enabled


func is_actor_in_range() -> bool:
	if not _zone_enabled or _actor_in_range == null or not is_instance_valid(_actor_in_range):
		return false
	var rel: Vector2 = _actor_in_range.global_position - global_position
	if shape_mode == ZoneShapeMode.RECTANGLE:
		var half: Vector2 = interaction_rect_size * 0.5 + Vector2(14.0, 14.0)
		return absf(rel.x) <= half.x and absf(rel.y) <= half.y
	var max_dist: float = maxf(interaction_radius, 32.0) + 24.0
	return rel.length_squared() <= max_dist * max_dist


func _distance_squared_to_actor(actor_pos: Vector2) -> float:
	if shape_mode == ZoneShapeMode.RECTANGLE:
		var rel: Vector2 = actor_pos - global_position
		var half: Vector2 = interaction_rect_size * 0.5
		var clamped := Vector2(clampf(rel.x, -half.x, half.x), clampf(rel.y, -half.y, half.y))
		return (rel - clamped).length_squared()
	return global_position.distance_squared_to(actor_pos)


func _compute_is_nearest_to_actor() -> bool:
	if not is_actor_in_range():
		return false
	var tree: SceneTree = get_tree()
	if tree == null:
		return true
	var actor_pos: Vector2 = _actor_in_range.global_position
	var my_dist_sq: float = _distance_squared_to_actor(actor_pos)
	for n: Node in tree.get_nodes_in_group(GROUP_INTERACTABLE):
		if n == self or not (n is InteractableZone):
			continue
		var other: InteractableZone = n as InteractableZone
		if not other.is_actor_in_range() or other._actor_in_range != _actor_in_range:
			continue
		if not other.is_visible_in_tree():
			continue
		if other.interaction_priority > interaction_priority:
			return false
		if other.interaction_priority < interaction_priority:
			continue
		var other_dist_sq: float = other._distance_squared_to_actor(actor_pos)
		if other_dist_sq + 0.5 < my_dist_sq:
			return false
		if absf(other_dist_sq - my_dist_sq) <= 0.5 and other.get_instance_id() < get_instance_id():
			return false
	return true


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _entry_grace_timer > 0.0:
		_entry_grace_timer = maxf(0.0, _entry_grace_timer - delta)
	if not _zone_enabled or not is_visible_in_tree():
		if _bubble != null and _bubble.visible:
			_bubble.visible = false
		if _beacon != null and _beacon.visible:
			_beacon.visible = false
		_is_nearest_focus = false
		return

	# Guard against stale body_exited on teleport/scene-snap (zero ghost bubbles)
	if _actor_in_range != null:
		if not is_instance_valid(_actor_in_range) or not is_actor_in_range():
			_clear_focus()

	if _actor_in_range != null and is_instance_valid(_actor_in_range):
		var locked: bool = bool(_actor_in_range.get("movement_locked"))
		var want_focus: bool = (not locked) and _compute_is_nearest_to_actor()
		if want_focus != _is_nearest_focus:
			_is_nearest_focus = want_focus
			if _is_nearest_focus:
				_bob_time = 0.0
			focus_changed.emit(_is_nearest_focus)
		if _bubble != null:
			_bubble.visible = _is_nearest_focus and not suppress_prompt_bubble
		if (
			auto_trigger_on_enter
			and not _auto_triggered
			and _entry_grace_timer <= 0.0
			and not locked
			and _is_nearest_focus
		):
			var can_fire: bool = not require_velocity_for_auto_trigger
			if not can_fire:
				var vel_v: Variant = _actor_in_range.get("velocity")
				can_fire = vel_v is Vector2 and (vel_v as Vector2).length_squared() > 16.0
			if can_fire:
				_auto_triggered = true
				interacted.emit(zone_id, _actor_in_range)
	else:
		_is_nearest_focus = false
		_auto_triggered = false
		if _bubble != null:
			_bubble.visible = false

	_bob_time += delta * 4.5
	if _bubble != null and _bubble.visible:
		_bubble.position.y = prompt_offset_y + round(sin(_bob_time) * 2.0)
	if _beacon != null:
		_beacon.visible = _quest_highlighted and not (_bubble != null and _bubble.visible)
		if _beacon.visible:
			_beacon.position.y = _beacon_base_y + round(sin(_bob_time * 1.15) * 3.0)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if not _zone_enabled or not is_visible_in_tree():
		return
	if _actor_in_range == null or not is_instance_valid(_actor_in_range):
		return
	if not is_actor_in_range():
		_clear_focus()
		return
	if bool(_actor_in_range.get("movement_locked")):
		return
	if not _compute_is_nearest_to_actor():
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		interacted.emit(zone_id, _actor_in_range)


func set_prompt_text(new_text: String) -> void:
	prompt_text = new_text
	if _prompt_label != null:
		_prompt_label.text = prompt_text
	_fit_bubble_size()


func _fit_bubble_size() -> void:
	if _bubble == null:
		return
	_bubble.reset_size()
	var min_sz: Vector2 = _bubble.get_combined_minimum_size()
	_bubble.size = min_sz
	_bubble.position.x = -roundf(min_sz.x * 0.5)


func _clear_focus() -> void:
	var had_focus: bool = _is_nearest_focus
	_actor_in_range = null
	_is_nearest_focus = false
	_auto_triggered = false
	if _bubble != null:
		_bubble.visible = false
	if had_focus:
		focus_changed.emit(false)


func _on_body_entered(body: Node2D) -> void:
	if Engine.is_editor_hint() or not _zone_enabled or not body.is_in_group("player"):
		return
	_actor_in_range = body
	_auto_triggered = false
	_bob_time = 0.0
	var locked: bool = bool(body.get("movement_locked"))
	if not locked and _compute_is_nearest_to_actor():
		_is_nearest_focus = true
		if _bubble != null:
			_bubble.visible = not suppress_prompt_bubble
		focus_changed.emit(true)
		if (
			auto_trigger_on_enter
			and not require_velocity_for_auto_trigger
			and _entry_grace_timer <= 0.0
		):
			_auto_triggered = true
			interacted.emit(zone_id, body)


func _on_body_exited(body: Node2D) -> void:
	if Engine.is_editor_hint() or body != _actor_in_range:
		return
	_clear_focus()
