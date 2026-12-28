class_name SalvageMinigameBar
extends Control
## Floating 140x16px brass pixel rhythm bar for Safe-Island Magnetic Hook Salvage.
## Never pauses the world; resolves on interact/flare input within 6.0s (2 oscillations).

signal salvage_resolved(grade: StringName, offset_sec: float)

const BAR_WIDTH_PX: float = 140.0
const TOTAL_DURATION_SEC: float = RunEncounterOps.SALVAGE_DURATION_SEC
const HALF_CYCLE_SEC: float = 1.5
const PERFECT_HALF_SEC: float = RunEncounterOps.SALVAGE_PERFECT_HALF_SEC
const GOOD_HALF_SEC: float = RunEncounterOps.SALVAGE_GOOD_HALF_SEC

var _active: bool = false
var _elapsed: float = 0.0
var _lamp_key: String = ""

@onready var _needle: ColorRect = $Frame/Track/Needle
@onready var _hint_label: Label = $HintLabel


func _ready() -> void:
	if get_tree().current_scene != self:
		visible = false


func begin_salvage(lamp_key: String, screen_pos: Vector2 = Vector2.ZERO) -> void:
	_lamp_key = lamp_key
	_elapsed = 0.0
	_active = true
	if screen_pos != Vector2.ZERO:
		position = screen_pos - Vector2(80.0, 56.0)
	visible = true
	if _hint_label != null:
		_hint_label.text = "[E / Space] 磁钩打捞"
	_update_needle_visual()
	AudioManager.play_sfx_named("salvage_cast", "SFX_UI", 0.03, -4.0)


func is_salvage_active() -> bool:
	return _active


func get_active_lamp_key() -> String:
	return _lamp_key


func get_current_offset_sec() -> float:
	# Normalized triangle wave across [0, 1]; center 0.5 corresponds to 0.0s timing error
	var phase: float = fmod(_elapsed, HALF_CYCLE_SEC * 2.0)
	var dist_from_half: float = absf(phase - HALF_CYCLE_SEC)
	var dist_from_center: float = absf(dist_from_half - HALF_CYCLE_SEC * 0.5)
	return dist_from_center


func trigger_attempt() -> StringName:
	if not _active:
		return &"miss"
	var offset_s: float = get_current_offset_sec()
	var grade: StringName = &"miss"
	if offset_s <= PERFECT_HALF_SEC:
		grade = &"perfect"
		AudioManager.play_sfx_named("salvage_perfect", "SFX_UI", 0.02, -3.0)
	elif offset_s <= GOOD_HALF_SEC:
		grade = &"good"
		AudioManager.play_sfx_named("salvage_good", "SFX_UI", 0.03, -4.0)
	_active = false
	visible = false
	salvage_resolved.emit(grade, offset_s)
	return grade


func cancel_salvage() -> void:
	_active = false
	visible = false


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	_update_needle_visual()
	if _elapsed >= TOTAL_DURATION_SEC:
		_active = false
		visible = false
		salvage_resolved.emit(&"miss", 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("flare"):
		get_viewport().set_input_as_handled()
		trigger_attempt()


func _update_needle_visual() -> void:
	if _needle == null:
		return
	var phase: float = fmod(_elapsed, HALF_CYCLE_SEC * 2.0)
	var ratio: float = (
		phase / HALF_CYCLE_SEC
		if phase <= HALF_CYCLE_SEC
		else (2.0 * HALF_CYCLE_SEC - phase) / HALF_CYCLE_SEC
	)
	_needle.position.x = round(clampf(ratio, 0.0, 1.0) * (BAR_WIDTH_PX - 4.0))
