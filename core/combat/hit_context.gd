class_name HitContext
extends RefCounted
## Complete unified combat hit settlement input contract (`CombatResolver.resolve_hit`).
## Carries weapon/phase identity, multi-word open tags, directional block/guard-break flags,
## DoT vs direct hit distinction, and secondary trigger recursion depth.

var attacker_player: Node2D = null
var target_enemy: Node2D = null
var weapon_id: StringName = &""
var phase_id: StringName = &"primary"
var tags: PackedInt64Array = PackedInt64Array()
var raw_damage: float = 0.0
var is_crit: bool = false
var suppress_crit_events: bool = false
var knockback: Vector2 = Vector2.ZERO
var hit_source_pos: Vector2 = Vector2.ZERO
var bypass_front_block: bool = false
var break_guard: bool = false
var is_dot_tick: bool = false
var is_piercing: bool = false
var surface_fx: int = 0
var proc_coeff: float = 0.75
var trigger_depth: int = 0


func has_tag(tag: StringName) -> bool:
	return TagRegistry.bitset_has(tags, tag)
