class_name EnemyBehavior
extends RefCounted
## Optional per-monster combat brain plugged into EnemyBase via EnemyData.behavior_script.
## Keeps base lifecycle (pooling, dual colliders, status effects, base move/death) shared in
## EnemyBase while letting each monster own completely bespoke attack logic and pacing.

var host: EnemyBase = null


func setup(p_host: EnemyBase) -> void:
	host = p_host
	reset()


func reset() -> void:
	pass


## Called every physics step when host is alive, not phase-locked, and not frozen/stunned.
## Return an empty Dictionary to let EnemyBase run default approach movement, or return keys:
## - "override_movement": bool
## - "velocity": Vector2
## - "lock_facing": bool
## - "desired_facing": float
## - "turn_delay": float
## - "unstoppable": bool
## - "suppress_contact": bool
func tick(
	_delta: float,
	_to_player: Vector2,
	_dist: float,
	_dir: Vector2,
	_base_speed: float
) -> Dictionary:
	return {}


func is_front_block_active() -> bool:
	return true


func is_unstoppable() -> bool:
	return false


func get_extra_vuln_pct() -> float:
	return 0.0


func on_front_blocked(_hit_source_pos: Vector2) -> void:
	pass


func on_damage_taken(
	_damage: float,
	_is_crit: bool,
	_hit_source_pos: Vector2,
	_weapon_id: StringName
) -> void:
	pass


func on_stun_applied() -> void:
	pass


func on_slide_collision(_normal: Vector2) -> void:
	pass


func handles_boss_casting() -> bool:
	return false


func on_boss_phase_changed(_new_phase: int) -> void:
	pass


func get_damage_taken_mult(_is_piercing: bool) -> float:
	return 1.0


func intercept_lethal_damage() -> bool:
	return false


func on_death() -> void:
	pass


func tick_while_dead(_delta: float) -> bool:
	return false


func on_revive() -> void:
	pass


func on_projectile_hit(_hit_source_pos: Vector2, _is_piercing: bool) -> Dictionary:
	return {}


func get_state_name() -> StringName:
	return &"default"
