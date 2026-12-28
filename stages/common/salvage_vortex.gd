class_name SalvageVortex
extends Node2D
## Visual magnetic salvage whirlpool prop placed along coastlines in R1/R2/R3.
## Interacting triggers SalvageMinigameBar with real loot + BeltSatchelOverlay bounce.

signal salvage_requested(vortex: SalvageVortex)

const COOLDOWN_SEC: float = 35.0

@export var vortex_id: StringName = &"vortex_1"

var _cooldown_left: float = 0.0
var _bob_t: float = 0.0

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _interact_zone: InteractableZone = $InteractZone


func _ready() -> void:
	if _interact_zone != null:
		_interact_zone.zone_id = &"salvage_vortex"
		if not _interact_zone.interacted.is_connected(_on_zone_interacted):
			_interact_zone.interacted.connect(_on_zone_interacted)


func _process(delta: float) -> void:
	_bob_t += delta
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(0.0, _cooldown_left - delta)
		if _cooldown_left <= 0.0 and _interact_zone != null:
			_interact_zone.set_zone_enabled(true)
			_interact_zone.set_prompt_text("[E] 星辉磁钩打捞沉物")
	if _sprite != null:
		var pulse: float = 0.82 + 0.18 * sin(_bob_t * 3.4)
		_sprite.modulate = Color(0.68, 0.94, 1.0, pulse if _cooldown_left <= 0.0 else 0.32)


func is_ready() -> bool:
	return _cooldown_left <= 0.0


func consume_vortex() -> void:
	_cooldown_left = COOLDOWN_SEC
	if _interact_zone != null:
		_interact_zone.set_zone_enabled(false)


func _on_zone_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _cooldown_left > 0.0:
		return
	salvage_requested.emit(self)
