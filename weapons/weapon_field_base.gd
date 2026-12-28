class_name WeaponFieldBase
extends Node2D
## Unified Scene-First base class for non-projectile active weapon fields (W09, W10, W16, W17).
## Eliminates per-weapon signal & glue bloat in run.gd by routing all hits and orb cuts through
## 2 canonical upward signals (`combat_hit_requested`, `orb_cut_requested`) plus
## `field_effect_requested`.

signal combat_hit_requested(req: Dictionary)
signal orb_cut_requested(proj: CombatProjectile, world_pos: Vector2, outward_dir: Vector2)
@warning_ignore("unused_signal")
signal field_effect_requested(evt: Dictionary)

const PERSPECTIVE_Y: float = 0.62

var stage_ref: StageFieldBase = null
var player_ref: PlayerController = null
var _spatial_grid: SpatialGrid = null
var _projectiles_ref: Array[CombatProjectile] = []
var _has_projectiles_ref: bool = false
var _grid_scratch: Array[EnemyBase] = []
@warning_ignore("unused_private_class_variable")
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func bind_context(ctx: Dictionary) -> void:
	if ctx.has("stage"):
		stage_ref = ctx["stage"] as StageFieldBase
	if ctx.has("player"):
		player_ref = ctx["player"] as PlayerController
	if ctx.has("spatial_grid"):
		_spatial_grid = ctx["spatial_grid"] as SpatialGrid
	if ctx.has("projectiles"):
		_projectiles_ref = ctx["projectiles"] as Array[CombatProjectile]
		_has_projectiles_ref = true


func reset_field() -> void:
	pass


func trigger_from_spec(_spec: Dictionary) -> void:
	pass


func _query_ellipse_enemies(
	center: Vector2,
	radius: float,
	pad: float = 0.0,
	include_frozen: bool = false
) -> Array[EnemyBase]:
	if _spatial_grid != null:
		_spatial_grid.query_ellipse_ground(
			center, radius, PERSPECTIVE_Y, pad, _grid_scratch, include_frozen
		)
		return _grid_scratch
	_grid_scratch.clear()
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase:
			var e: EnemyBase = node as EnemyBase
			if e.visible and (include_frozen or not e.is_amber_frozen()):
				if e.is_within_ground_ellipse(center, radius, pad, PERSPECTIVE_Y):
					_grid_scratch.append(e)
	return _grid_scratch


func _query_circle_enemies(
	center: Vector2,
	radius: float,
	include_frozen: bool = false
) -> Array[EnemyBase]:
	if _spatial_grid != null:
		_spatial_grid.query_circle_ground(center, radius, _grid_scratch, include_frozen)
		return _grid_scratch
	_grid_scratch.clear()
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase:
			var e: EnemyBase = node as EnemyBase
			if e.visible and (include_frozen or not e.is_amber_frozen()):
				if e.global_position.distance_to(center) <= radius + e.get_ground_footprint_radius():
					_grid_scratch.append(e)
	return _grid_scratch


func _emit_hit(
	enemy: EnemyBase,
	damage: float,
	is_crit: bool,
	knockback: Vector2,
	origin: Vector2,
	weapon_id: StringName,
	bypass_front_block: bool = false,
	is_dot_tick: bool = false,
	surface_fx: int = 0,
	is_piercing: bool = false,
	break_guard: bool = false,
	mark_friendly_zone: bool = false
) -> void:
	if enemy == null or not is_instance_valid(enemy) or not enemy.visible:
		return
	combat_hit_requested.emit({
		"enemy": enemy,
		"damage": damage,
		"is_crit": is_crit,
		"knockback": knockback,
		"origin": origin,
		"weapon_id": weapon_id,
		"bypass_front_block": bypass_front_block,
		"is_dot_tick": is_dot_tick,
		"surface_fx": surface_fx,
		"is_piercing": is_piercing,
		"break_guard": break_guard,
		"mark_friendly_zone": mark_friendly_zone,
	})


func _cut_enemy_orbs_in_sector(
	origin: Vector2,
	aim_dir: Vector2,
	radius: float,
	min_dot: float
) -> int:
	if not _has_projectiles_ref:
		return 0
	var cut_count: int = 0
	for i: int in range(_projectiles_ref.size() - 1, -1, -1):
		var proj: CombatProjectile = _projectiles_ref[i]
		if proj == null or not is_instance_valid(proj) or not proj.visible:
			continue
		if not proj.is_enemy or not proj.cuttable:
			continue
		var rel: Vector2 = proj.global_position - origin
		var ell_dist: float = Vector2(rel.x, rel.y / PERSPECTIVE_Y).length()
		if ell_dist > radius:
			continue
		var dir_norm: Vector2 = rel.normalized() if rel.length_squared() > 0.01 else aim_dir
		if ell_dist <= 36.0 or dir_norm.dot(aim_dir) >= min_dot:
			orb_cut_requested.emit(proj, proj.global_position, dir_norm)
			cut_count += 1
	return cut_count
