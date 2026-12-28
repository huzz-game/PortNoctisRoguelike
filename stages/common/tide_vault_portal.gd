class_name TideVaultPortal
extends Node2D
## Real physical V1-V5 TideVault doorway placed on R1/R2/R3 fields.
## Entering pauses the 15:00 night countdown and launches PocketTrialHost's real vault trial!

signal vault_enter_requested(portal: TideVaultPortal, vault_id: StringName)

@export var vault_id: StringName = &"v1_tidal_calibrator"
@export var display_name: String = "V1 · 停摆潮汐校准室"

var _entered_this_run: bool = false
var _pulse_t: float = 0.0

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _interact_zone: InteractableZone = $InteractZone


func _ready() -> void:
	if _interact_zone != null:
		_interact_zone.zone_id = vault_id
		if not _interact_zone.interacted.is_connected(_on_zone_interacted):
			_interact_zone.interacted.connect(_on_zone_interacted)
	refresh_visual()


func _process(delta: float) -> void:
	_pulse_t += delta
	if _sprite != null and not _entered_this_run:
		var glow: float = 0.90 + 0.10 * sin(_pulse_t * 2.8)
		_sprite.modulate = Color(glow, glow * 0.96, 1.0, 1.0)


func refresh_visual() -> void:
	var cleared: bool = GameState.is_vault_cleared(vault_id)
	if _interact_zone != null:
		if _entered_this_run:
			_interact_zone.set_zone_enabled(false)
		elif cleared:
			_interact_zone.set_prompt_text("[E] 再访星髓密室 · %s（已收档）" % display_name)
		else:
			_interact_zone.set_prompt_text("[E] 潜入星髓密室 · %s（暂停夜潮计时）" % display_name)


func mark_entered() -> void:
	_entered_this_run = true
	refresh_visual()


func is_available() -> bool:
	return not _entered_this_run


func _on_zone_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _entered_this_run:
		return
	vault_enter_requested.emit(self, vault_id)
