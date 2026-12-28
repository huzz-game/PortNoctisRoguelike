class_name HitResult
extends RefCounted
## Unified combat hit settlement output contract returned by `CombatResolver.resolve_hit`.
## Strictly gates post-hit events (`on_hit`, `on_crit`, `on_hit_blocked`, `on_dot_tick`)
## so blocked/frozen-deflected hits or DoT ticks never falsely trigger direct-hit procs.

var landed: bool = false
var blocked: bool = false
var frozen_deflected: bool = false
var killed: bool = false
var dealt_damage: float = 0.0
var contact_pos: Vector2 = Vector2.ZERO
var phase_transitioned_to: int = 0
var can_trigger_on_hit: bool = false
var can_trigger_on_crit: bool = false
var can_trigger_on_hit_blocked: bool = false
var can_trigger_on_dot_tick: bool = false


func to_legacy_dict() -> Dictionary:
	return {
		"landed": landed,
		"blocked": blocked,
		"frozen_deflected": frozen_deflected,
		"killed": killed,
		"dealt_damage": dealt_damage,
		"phase_transitioned_to": phase_transitioned_to,
	}
