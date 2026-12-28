class_name OutpostStructure
extends Node2D
## Scene-First uninhabited coastal sealed outpost landmark (H6 / H7 / H8).
## Embedded directly in R1/R2/R3 stages with 0 permanent residents; swaps Lv.0..3
## pixel sprites and provides in-run tactical support interaction.

signal supply_activated(outpost_id: StringName, effect_kind: String)

@export var outpost_id: StringName = &"h6_wisteria_lighthouse"

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _status_label: Label = $StatusLabel
@onready var _beacon_glow: Sprite2D = $BeaconGlow
@onready var _interact_area: Area2D = $InteractArea

var _current_level: int = 0
var _supply_used_this_run: bool = false


func _ready() -> void:
	z_index = 0
	refresh_visual()


func refresh_visual(override_level: int = -1) -> void:
	var lv: int = override_level if override_level >= 0 else OutpostDirector.get_level(outpost_id)
	_current_level = clampi(lv, 0, OutpostDirector.MAX_LEVEL)
	var tex_path: String = OutpostDirector.get_sprite_path(outpost_id, _current_level)
	if _sprite != null and not tex_path.is_empty() and ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path) as Texture2D
		if tex != null:
			_sprite.texture = tex
	if _beacon_glow != null:
		_beacon_glow.visible = _current_level >= 2
		_beacon_glow.modulate = Color(1.0, 0.88, 0.55, 0.35 if _current_level == 2 else 0.65)
	if _status_label != null:
		var spec: Dictionary = OutpostDirector.get_spec(outpost_id)
		var title: String = str(spec.get("name", str(outpost_id)))
		var state_txt: String = "待推闸启封"
		if _current_level == 1:
			state_txt = "Lv.1 应急启封"
		elif _current_level == 2:
			state_txt = "Lv.2 稳态加固"
		elif _current_level >= 3:
			state_txt = "Lv.3 全阵列共振"
		_status_label.text = "%s · %s" % [title, state_txt]


func get_current_level() -> int:
	return _current_level


func get_interact_area() -> Area2D:
	return _interact_area


func trigger_field_supply() -> Dictionary:
	if _current_level < 1 or _supply_used_this_run:
		return {"ok": false, "reason": "unavailable"}
	_supply_used_this_run = true
	var effect_kind: String = "supply"
	if outpost_id == &"h6_wisteria_lighthouse":
		effect_kind = "heal_balm"
	elif outpost_id == &"h7_driftwood_flotilla":
		effect_kind = "mailback_materials"
	elif outpost_id == &"h8_starwatch_spire":
		effect_kind = "prism_charge"
	supply_activated.emit(outpost_id, effect_kind)
	AudioManager.play_sfx_named("lamp_lit", "SFX_Priority", 0.04, -2.0)
	return {"ok": true, "outpost_id": str(outpost_id), "effect": effect_kind}
