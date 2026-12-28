class_name BehTrainingDummy
extends EnemyBehavior
## Combat Training Dummy (战斗木桩) for F6 sandbox weapon/DPS, on-kill & movement testing.
## - Real killable HP bar: hitting 0 HP enters real dead state (`HealthComponent.is_dead = true`),
##   firing ALL genuine death/on-kill hooks (Soul Butterfly soul-siphon heal, Oil Flask death burst,
##   kill energy, kill counters) without despawning from the battlefield!
## - Brief KO beat (0.45s) then auto-revives to full HP; also auto-refills HP after 2.2s idle.
## - Tracks live rolling DPS (3.0s sliding window) & KO count for the overhead readout.
## - Supports 3 movement modes: STATIONARY (静止), PATROL_LINE (直线), RANDOM_ROAM (随机).

enum MoveMode {
	STATIONARY = 0,
	PATROL_LINE = 1,
	RANDOM_ROAM = 2,
}

const KO_REVIVE_DELAY_SEC: float = 0.45
const IDLE_REFILL_DELAY_SEC: float = 2.2
const DPS_WINDOW_SEC: float = 3.0
const DPS_IDLE_CLEAR_SEC: float = 4.0
const PATROL_HALF_SPAN_PX: float = 110.0
const PATROL_SPEED_PX: float = 96.0
const ROAM_RADIUS_X: float = 120.0
const ROAM_RADIUS_Y: float = 76.0
const ROAM_SPEED_PX: float = 92.0
const ROAM_PAUSE_MIN_SEC: float = 0.14
const ROAM_PAUSE_MAX_SEC: float = 0.32

var _anchor_pos: Vector2 = Vector2.ZERO
var _has_anchor: bool = false
var _sim_clock: float = 0.0
var _idle_timer: float = 0.0
var _dead_revive_timer: float = 0.0
var _move_mode: MoveMode = MoveMode.STATIONARY
var _patrol_dir: float = 1.0
var _roam_target: Vector2 = Vector2.ZERO
var _roam_pause_timer: float = 0.0
var _roam_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _facing_dir: float = 1.0
var _paused_for_drag: bool = false
var _paused_for_hover: bool = false
var _dmg_samples: Array[Dictionary] = []
var _combat_start_t: float = -1.0
var _combat_total_dmg: float = 0.0
var _kill_count: int = 0


func reset() -> void:
	_sim_clock = 0.0
	_idle_timer = 0.0
	_dead_revive_timer = 0.0
	_move_mode = MoveMode.STATIONARY
	_patrol_dir = 1.0
	_roam_pause_timer = 0.0
	_facing_dir = 1.0
	_paused_for_drag = false
	_paused_for_hover = false
	_dmg_samples.clear()
	_combat_start_t = -1.0
	_combat_total_dmg = 0.0
	_kill_count = 0
	if host != null and is_instance_valid(host):
		_anchor_pos = host.global_position
		_has_anchor = true
		_roam_target = _anchor_pos
		var serial_seed: int = host.spawn_serial_id if host.spawn_serial_id > 0 else 1
		_roam_rng.seed = serial_seed ^ 0x517CC1B7
		var sp: Sprite2D = host.get_node_or_null("Sprite2D") as Sprite2D
		if sp != null:
			sp.rotation = 0.0
			sp.modulate = Color.WHITE
		var hp_bg: Control = host.get_node_or_null("HpBarBg") as Control
		if hp_bg != null:
			hp_bg.visible = true
			host.call("_update_hp_bar")
	else:
		_anchor_pos = Vector2.ZERO
		_has_anchor = false
		_roam_target = Vector2.ZERO
		_roam_rng.seed = 20261128


func set_anchor_position(pos: Vector2) -> void:
	_anchor_pos = pos
	_has_anchor = true
	_roam_target = pos
	_roam_pause_timer = 0.0
	if host != null and is_instance_valid(host):
		host.global_position = pos
		host.velocity = Vector2.ZERO
		host.set("_knockback_vel", Vector2.ZERO)
		host.set("_external_pull_vel", Vector2.ZERO)
		host.set("_external_pull_timer", 0.0)
	if _move_mode == MoveMode.RANDOM_ROAM:
		_pick_next_roam_target()


func get_anchor_position() -> Vector2:
	return _anchor_pos


func set_paused_for_drag(paused: bool) -> void:
	_paused_for_drag = paused
	if paused and host != null and is_instance_valid(host):
		host.velocity = Vector2.ZERO


func set_paused_for_hover(paused: bool) -> void:
	_paused_for_hover = paused
	if paused and host != null and is_instance_valid(host):
		host.velocity = Vector2.ZERO


func is_paused_for_hover() -> bool:
	return _paused_for_hover


func get_move_mode() -> MoveMode:
	return _move_mode


func set_move_mode(mode: MoveMode) -> void:
	_move_mode = mode
	_roam_pause_timer = 0.0
	if host != null and is_instance_valid(host):
		if mode == MoveMode.STATIONARY:
			_anchor_pos = host.global_position
			_has_anchor = true
		elif not _has_anchor:
			_anchor_pos = host.global_position
			_has_anchor = true
	if mode == MoveMode.PATROL_LINE:
		_patrol_dir = 1.0
	elif mode == MoveMode.RANDOM_ROAM:
		_pick_next_roam_target()


func cycle_move_mode() -> MoveMode:
	var next_idx: int = (int(_move_mode) + 1) % 3
	set_move_mode(next_idx as MoveMode)
	return _move_mode


static func get_move_mode_short_label(mode: MoveMode) -> String:
	match mode:
		MoveMode.PATROL_LINE:
			return "直线"
		MoveMode.RANDOM_ROAM:
			return "随机"
		_:
			return "静止"


static func get_move_mode_desc(mode: MoveMode) -> String:
	match mode:
		MoveMode.PATROL_LINE:
			return "固定直线来回运动（±110px 往返走位）"
		MoveMode.RANDOM_ROAM:
			return "固定范围随机运动（120×76px 内自由折返）"
		_:
			return "原地静止（定身测试 DPS 与击破）"


func get_current_dps() -> float:
	_prune_dps_samples()
	if _dmg_samples.is_empty() or _idle_timer >= DPS_IDLE_CLEAR_SEC:
		return 0.0
	var total: float = 0.0
	for entry: Dictionary in _dmg_samples:
		total += float(entry.get("dmg", 0.0))
	var active_span: float = _sim_clock - _combat_start_t if _combat_start_t >= 0.0 else 1.0
	var denom: float = clampf(active_span, 1.0, DPS_WINDOW_SEC)
	return total / denom


func get_combat_total_damage() -> float:
	return _combat_total_dmg


func get_kill_count() -> int:
	return _kill_count


func is_ko_recovering() -> bool:
	return _dead_revive_timer > 0.0


func _prune_dps_samples() -> void:
	var cutoff: float = _sim_clock - DPS_WINDOW_SEC
	while not _dmg_samples.is_empty() and float(_dmg_samples[0].get("t", 0.0)) < cutoff:
		_dmg_samples.remove_at(0)
	if _dmg_samples.is_empty() and _idle_timer >= DPS_IDLE_CLEAR_SEC:
		_combat_start_t = -1.0
		_combat_total_dmg = 0.0


func _pick_next_roam_target() -> void:
	if not _has_anchor:
		return
	var stage: StageFieldBase = host.stage_ref if (host != null and is_instance_valid(host)) else null
	var cur_pos: Vector2 = host.global_position if (
		host != null
		and is_instance_valid(host)
	) else _anchor_pos
	for _attempt: int in range(8):
		var ang: float = _roam_rng.randf_range(0.0, TAU)
		var rad: float = sqrt(_roam_rng.randf_range(0.18, 1.0))
		var cand: Vector2 = _anchor_pos + Vector2(
			cos(ang) * ROAM_RADIUS_X * rad,
			sin(ang) * ROAM_RADIUS_Y * rad
		)
		if stage != null and is_instance_valid(stage):
			if not stage.camera_bounds.has_point(cand):
				continue
			cand = stage.find_clear_point(cand, 16.0, true)
			if _is_outside_roam_ellipse(cand, 1.12):
				continue
		if cand.distance_to(cur_pos) >= 34.0:
			_roam_target = cand
			return
	_roam_target = _anchor_pos


func _is_outside_roam_ellipse(pos: Vector2, scale_pad: float = 1.0) -> bool:
	var dx: float = (pos.x - _anchor_pos.x) / (ROAM_RADIUS_X * scale_pad)
	var dy: float = (pos.y - _anchor_pos.y) / (ROAM_RADIUS_Y * scale_pad)
	return (dx * dx + dy * dy) > 1.0


func _get_effective_slow_mult() -> float:
	if host == null or not is_instance_valid(host):
		return 1.0
	var eff_slow: float = host.status_table.get_channel_max(&"slow", 0.70)
	return maxf(0.25, 1.0 - eff_slow)


func on_slide_collision(_normal: Vector2) -> void:
	if _move_mode == MoveMode.PATROL_LINE:
		_patrol_dir = -_patrol_dir
	elif _move_mode == MoveMode.RANDOM_ROAM:
		_pick_next_roam_target()


func tick(
	delta: float,
	_to_player: Vector2,
	_dist: float,
	_dir: Vector2,
	_base_speed: float
) -> Dictionary:
	_sim_clock += delta
	_idle_timer += delta
	_prune_dps_samples()
	var vel := Vector2.ZERO
	if host != null and is_instance_valid(host):
		host.set("_knockback_vel", Vector2.ZERO)
		host.set("_external_pull_vel", Vector2.ZERO)
		host.set("_external_pull_timer", 0.0)
		var hc: HealthComponent = host.get_node_or_null("Health") as HealthComponent
		if hc != null and not hc.is_dead and hc.max_hp > 0.0:
			if _idle_timer >= IDLE_REFILL_DELAY_SEC and hc.current_hp < hc.max_hp:
				hc.current_hp = hc.max_hp
				host.set("_hp_trail_val", hc.max_hp)
				host.call("_update_hp_bar")

		if _paused_for_drag or _paused_for_hover:
			vel = Vector2.ZERO
		elif _move_mode == MoveMode.STATIONARY:
			if _has_anchor and host.global_position.distance_squared_to(_anchor_pos) > 0.25:
				host.global_position = _anchor_pos
		elif _move_mode == MoveMode.PATROL_LINE:
			vel = _compute_patrol_velocity(_get_effective_slow_mult())
		elif _move_mode == MoveMode.RANDOM_ROAM:
			vel = _compute_roam_velocity(delta, _get_effective_slow_mult())

	return {
		"override_movement": true,
		"velocity": vel,
		"unstoppable": false,
		"lock_facing": true,
		"desired_facing": _facing_dir,
		"suppress_contact": true,
		"stance_idle": true,
	}


func on_death() -> void:
	_kill_count += 1
	_dead_revive_timer = KO_REVIVE_DELAY_SEC
	if host != null and is_instance_valid(host):
		host.velocity = Vector2.ZERO
		var sp: Sprite2D = host.get_node_or_null("Sprite2D") as Sprite2D
		if sp != null:
			sp.rotation = 0.22 * _facing_dir
			sp.modulate = Color(0.72, 0.72, 0.78, 0.78)


func tick_while_dead(delta: float) -> bool:
	_sim_clock += delta
	_idle_timer += delta
	_prune_dps_samples()
	if _dead_revive_timer > 0.0:
		_dead_revive_timer = maxf(0.0, _dead_revive_timer - delta)
	return _dead_revive_timer <= 0.0


func on_revive() -> void:
	_dead_revive_timer = 0.0
	if host != null and is_instance_valid(host):
		var sp: Sprite2D = host.get_node_or_null("Sprite2D") as Sprite2D
		if sp != null:
			sp.rotation = 0.0
			sp.modulate = Color.WHITE


func _compute_patrol_velocity(speed_mult: float) -> Vector2:
	var pos: Vector2 = host.global_position
	var left_x: float = _anchor_pos.x - PATROL_HALF_SPAN_PX
	var right_x: float = _anchor_pos.x + PATROL_HALF_SPAN_PX
	if pos.x >= right_x:
		_patrol_dir = -1.0
	elif pos.x <= left_x:
		_patrol_dir = 1.0
	var stage: StageFieldBase = host.stage_ref
	if stage != null and is_instance_valid(stage):
		var probe: Vector2 = pos + Vector2(_patrol_dir * 22.0, 0.0)
		if not stage.camera_bounds.has_point(probe) or stage.get_clearance_at(probe) < 15.0:
			_patrol_dir = -_patrol_dir
	var vy: float = clampf((_anchor_pos.y - pos.y) * 4.0, -40.0, 40.0)
	_facing_dir = _patrol_dir
	return Vector2(_patrol_dir * PATROL_SPEED_PX * speed_mult, vy)


func _compute_roam_velocity(delta: float, speed_mult: float) -> Vector2:
	if _roam_pause_timer > 0.0:
		_roam_pause_timer = maxf(0.0, _roam_pause_timer - delta)
		return Vector2.ZERO
	var pos: Vector2 = host.global_position
	if _is_outside_roam_ellipse(pos, 1.15):
		_roam_target = _anchor_pos
	var to_target: Vector2 = _roam_target - pos
	var dist: float = to_target.length()
	if dist <= 10.0:
		_roam_pause_timer = _roam_rng.randf_range(ROAM_PAUSE_MIN_SEC, ROAM_PAUSE_MAX_SEC)
		_pick_next_roam_target()
		return Vector2.ZERO
	var move_dir: Vector2 = to_target / dist
	var stage: StageFieldBase = host.stage_ref
	if stage != null and is_instance_valid(stage):
		var probe: Vector2 = pos + move_dir * 20.0
		if not stage.camera_bounds.has_point(probe) or stage.get_clearance_at(probe) < 15.0:
			_pick_next_roam_target()
			return Vector2.ZERO
	if absf(move_dir.x) > 0.12:
		_facing_dir = 1.0 if move_dir.x > 0.0 else -1.0
	return move_dir * (ROAM_SPEED_PX * speed_mult)


func on_damage_taken(
	damage: float,
	_is_crit: bool,
	_hit_source_pos: Vector2,
	_weapon_id: StringName
) -> void:
	if damage <= 0.0:
		return
	if _idle_timer >= DPS_IDLE_CLEAR_SEC or _combat_start_t < 0.0:
		_dmg_samples.clear()
		_combat_start_t = _sim_clock
		_combat_total_dmg = 0.0
	_idle_timer = 0.0
	_combat_total_dmg += damage
	_dmg_samples.append({"t": _sim_clock, "dmg": damage})


func get_state_name() -> StringName:
	return &"training_dummy_ko" if _dead_revive_timer > 0.0 else &"training_dummy"
