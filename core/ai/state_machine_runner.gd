class_name StateMachineRunner
extends EnemyBehavior
## Zero-allocation precompiled integer-opcode runtime for all official and Mod combat brains.
##
## Guarantees:
## 1. Strict visibility symmetry: NEVER reads player 18-stat values, owned weapon/ace IDs,
##    weapon cooldowns, or raw input actions.
## 2. Seed determinism: uses `host.spawn_serial_id` and `_sim_elapsed` (never `get_instance_id()`
##    or wall-clock `Time.get_ticks_*()`).
## 3. `query_threats_near`: gated strictly to `allow_threat_sense` Elites/Bosses with a
##    mandatory `>= 15` physics-frame cooldown and `<= 8` position cap.

const THREAT_SENSE_COOLDOWN_FRAMES: int = 15
const THREAT_SENSE_MAX_RESULTS: int = 8

var brain: CompiledBrainSpec = null

var _state_idx: int = 0
var _state_timer: float = 0.0
var _state_total_dur: float = 0.0
var _cds: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _op_timers: PackedFloat32Array = PackedFloat32Array()

var _cycle: int = 0
var _fast_beat: bool = false
var _siphon_stacks: int = 0
var _hits_accum: int = 0
var _revived_once: bool = false
var _ignited: bool = false
var _relay_refill_done: bool = false
var _ceasefire_active: bool = false
var _wall_bounced: bool = false
var _state_hit_landed: bool = false

var _action_dir: Vector2 = Vector2.RIGHT
var _weave_phase: float = 0.0
var _rot_accum: float = 0.0
var _standoff_timer: float = 0.0
var _pending_facing: float = 1.0
var _turn_hold_timer: float = 0.0
var _pressure_pulse_stage: int = 0
var _windup_rear_damage: float = 0.0
var _block_rage: int = 0
var _block_rage_icd: float = 0.0
var _reflect_icd_timer: float = 0.0
var _trail_timer: float = 0.0
var _sap_timer: float = 0.0
var _pull_aura_timer: float = 0.0
var _pull_aura_speed: float = 0.0

var _shell_timer: float = 0.0
var _shell_broken: bool = false

var _last_threat_query_frame: int = -9999
var _cached_threats: Array[Vector2] = []


func bind_brain(p_brain: CompiledBrainSpec, p_host: EnemyBase) -> void:
	brain = p_brain
	setup(p_host)


func reset() -> void:
	if brain == null:
		return
	var op_n: int = brain.op_codes.size()
	if _op_timers.size() != op_n:
		_op_timers.resize(op_n)
	for i: int in range(4):
		_cds[i] = brain.cooldown_init[i]
	_cycle = 0
	_fast_beat = false
	_siphon_stacks = 0
	_hits_accum = 0
	_revived_once = false
	_ignited = false
	_relay_refill_done = false
	_wall_bounced = false
	_state_hit_landed = false
	_action_dir = Vector2.RIGHT
	var serial: int = host.spawn_serial_id if host != null else 0
	_weave_phase = float((serial * 137) % 628) * 0.01
	_rot_accum = 0.0
	_standoff_timer = 0.0
	_pending_facing = host.facing_sign if host != null else 1.0
	_turn_hold_timer = 0.0
	_pressure_pulse_stage = 0
	_windup_rear_damage = 0.0
	_block_rage = 0
	_block_rage_icd = 0.0
	_reflect_icd_timer = 0.0
	_trail_timer = brain.trail_init_cd
	_sap_timer = 0.0
	_pull_aura_timer = 0.0
	_pull_aura_speed = 0.0
	_shell_timer = 0.0
	_shell_broken = false
	_last_threat_query_frame = -9999
	_cached_threats.clear()

	_ceasefire_active = false
	if brain.ceasefire_relic_id != &"":
		var relics: Array = GameState.meta.get("relics_found", []) as Array
		_ceasefire_active = relics.has(String(brain.ceasefire_relic_id))

	if host != null:
		host.clear_action_anim()
		host.hide_telegraph()
	_enter_state(brain.initial_state_idx, Vector2.RIGHT, false)


func get_state_name() -> StringName:
	if brain == null or _state_idx < 0 or _state_idx >= brain.state_count:
		return &"default"
	return brain.state_names[_state_idx]


func get_shell_remaining_sec() -> float:
	return _shell_timer if not _shell_broken else 0.0


func handles_boss_casting() -> bool:
	return brain != null and brain.handles_boss_casting


func is_front_block_active() -> bool:
	if brain == null or _state_idx < 0 or _state_idx >= brain.state_count:
		return true
	var mode: int = brain.state_front_block_mode[_state_idx]
	if mode == CompiledBrainSpec.FrontBlockMode.FORCE_OFF:
		return false
	if mode == CompiledBrainSpec.FrontBlockMode.FORCE_ON:
		return true
	return true


func is_unstoppable() -> bool:
	if brain == null or _state_idx < 0 or _state_idx >= brain.state_count:
		return false
	return brain.state_unstoppable[_state_idx] != 0


func get_extra_vuln_pct() -> float:
	if brain == null or _state_idx < 0 or _state_idx >= brain.state_count:
		return 0.0
	return brain.state_extra_vuln[_state_idx]


func get_damage_taken_mult(is_piercing: bool) -> float:
	if brain == null:
		return 1.0
	var mult: float = 1.0
	if _shell_timer > 0.0 and not _shell_broken:
		mult *= brain.shell_dmg_mult
	if not is_piercing:
		mult *= brain.non_piercing_dmg_mult
		if _state_idx >= 0 and _state_idx < brain.state_count:
			mult *= brain.state_non_pierce_mult[_state_idx]
	return mult


func on_front_blocked(_hit_source_pos: Vector2) -> void:
	if brain == null or _state_idx < 0 or _state_idx >= brain.state_count:
		return
	var req_stacks: int = brain.state_block_rage_stacks[_state_idx]
	if req_stacks <= 0 or _block_rage_icd > 0.0:
		return
	_block_rage_icd = brain.state_block_rage_icd[_state_idx]
	_block_rage += 1
	if _block_rage >= req_stacks:
		_block_rage = 0
		var slot: int = clampi(brain.state_block_rage_cd_slot[_state_idx], 0, 3)
		_cds[slot] = minf(_cds[slot], brain.state_block_rage_cd_target[_state_idx])
		if host != null:
			host.trigger_behavior_flash(Vector2(0.76, 0.52), Vector3(1.0, 0.24, 0.34), 0.18)


func on_damage_taken(
	damage: float,
	is_crit: bool,
	hit_source_pos: Vector2,
	weapon_id: StringName
) -> void:
	if brain == null or host == null:
		return

	# 1. Tag-accelerated Boss phase shell shatter (e.g. #54 Leviathan P2 + mechanic.starlight_beacon)
	if _shell_timer > 0.0 and not _shell_broken:
		if (
			brain.shell_shave_tag != &""
			and ContentRegistry.weapon_has_tag(weapon_id, brain.shell_shave_tag)
		):
			_shell_timer = maxf(0.0, _shell_timer - brain.shell_tag_shave_sec)
		else:
			_shell_timer = maxf(0.0, _shell_timer - brain.shell_normal_shave_sec)
		if _shell_timer <= 0.0:
			_shell_broken = true
			if not brain.shell_shatter_sfx.is_empty():
				host.emit_custom_sfx(brain.shell_shatter_sfx)

	# 2. Multi-hit / heavy-hit defensive shell trigger (e.g. #03 Hermit Crab)
	if (
		brain.hit_shell_state_idx >= 0
		and _state_idx != brain.hit_shell_state_idx
		and (brain.hit_shell_cd_slot < 0 or _cds[brain.hit_shell_cd_slot] <= 0.0)
	):
		_hits_accum += 1
		var heavy: bool = (
			brain.hit_heavy_hp_ratio > 0.0
			and host.get_max_hp() > 0.0
			and (damage / host.get_max_hp()) >= brain.hit_heavy_hp_ratio
		)
		if _hits_accum >= brain.hit_accum_threshold or heavy:
			_hits_accum = 0
			if brain.hit_shell_cd_slot >= 0:
				_cds[brain.hit_shell_cd_slot] = brain.hit_shell_cd_sec
			_enter_state(brain.hit_shell_state_idx, _action_dir, true)
			return

	# 3. Rear-flank windup interrupt -> Guard Break (e.g. #13 Rust Guard)
	if _state_idx >= 0 and _state_idx < brain.state_count:
		var intr_idx: int = brain.state_rear_interrupt_idx[_state_idx]
		if intr_idx >= 0:
			var to_attacker: Vector2 = (hit_source_pos - host.global_position).normalized()
			var forward := Vector2(host.facing_sign, 0.0)
			if to_attacker.dot(forward) < -0.15:
				_windup_rear_damage += damage
				var thresh: float = host.get_max_hp() * brain.state_rear_interrupt_ratio[_state_idx]
				var crit_ok: bool = (brain.state_rear_interrupt_crit[_state_idx] != 0) and is_crit
				if crit_ok or (thresh > 0.0 and _windup_rear_damage >= thresh):
					_enter_state(intr_idx, _action_dir, true)


func on_stun_applied() -> void:
	if brain == null or host == null:
		return
	if brain.stun_clears_telegraph:
		host.hide_telegraph()
		host.clear_action_anim()
	_pull_aura_timer = 0.0
	if brain.stun_interrupt_state_idx >= 0 and _state_idx != brain.stun_interrupt_state_idx:
		_enter_state(brain.stun_interrupt_state_idx, _action_dir, true)


func on_slide_collision(normal: Vector2) -> void:
	if brain == null or _state_idx < 0 or _state_idx >= brain.state_count:
		return
	var wm: int = brain.state_wall_mode[_state_idx]
	if wm == CompiledBrainSpec.WallMode.HEADON_TO_STATE:
		if normal.dot(_action_dir) < -0.55:
			_enter_state(brain.state_wall_target_idx[_state_idx], _action_dir, true)
	elif wm == CompiledBrainSpec.WallMode.ANY_TO_STATE:
		_enter_state(brain.state_wall_target_idx[_state_idx], _action_dir, true)
	elif wm == CompiledBrainSpec.WallMode.BOUNCE_ONCE:
		if _action_dir.length_squared() > 0.01 and not _wall_bounced:
			_wall_bounced = true
			_action_dir = _action_dir.bounce(normal.normalized()).normalized()
		else:
			_enter_state(brain.state_next_idx[_state_idx], _action_dir, true)


func on_boss_phase_changed(new_phase: int) -> void:
	if brain == null or host == null:
		return
	_pull_aura_timer = 0.0
	_cds[0] = brain.phase_cd0_reset
	host.hide_telegraph()
	if brain.phase_anim_clip != &"":
		host.play_action_clip(brain.phase_anim_clip, 10.0, false)
	if not brain.phase_sfx_key.is_empty():
		host.emit_custom_sfx(brain.phase_sfx_key)
	if _state_idx != brain.phase_reset_state_idx:
		_enter_state(brain.phase_reset_state_idx, _action_dir, false)

	if new_phase == brain.shell_phase_trigger and brain.shell_duration_sec > 0.0:
		_shell_timer = brain.shell_duration_sec
		_shell_broken = false
	elif new_phase >= brain.shell_shatter_phase and brain.shell_duration_sec > 0.0:
		_shell_timer = 0.0
		_shell_broken = true

	if new_phase == 2:
		if brain.phase2_light_suppress_pct > 0.0 and host.target_player != null:
			host.target_player.apply_light_suppression(
				brain.phase2_light_suppress_pct, brain.phase2_light_suppress_dur
			)
		if brain.phase2_diamond_pillars:
			_cast_diamond_pillars()
		if brain.phase2_spawn_minion_count > 0 and brain.phase2_spawn_minion_id != &"":
			host.emit_minion_spawn(
				brain.phase2_spawn_minion_id, host.global_position, brain.phase2_spawn_minion_count
			)
	elif new_phase == 3:
		if brain.phase3_energy_grant > 0.0 and host.target_player != null:
			host.target_player.add_energy(brain.phase3_energy_grant, true)


func intercept_lethal_damage() -> bool:
	if brain == null or host == null or brain.lethal_intercept_state_idx < 0 or _revived_once:
		return false
	_revived_once = true
	_enter_state(brain.lethal_intercept_state_idx, _action_dir, true)
	return true


func on_death() -> void:
	if brain == null or host == null or host.enemy_data == null:
		return
	if brain.death_explosion_radius > 0.0:
		if not brain.death_explosion_requires_ignite or _ignited:
			host.chain_explosion_requested.emit(
				host.global_position,
				brain.death_explosion_radius,
				host.enemy_data.contact_damage * host.dmg_scale * brain.death_explosion_dmg_mult,
				host
			)


func on_projectile_hit(hit_source_pos: Vector2, is_piercing: bool) -> Dictionary:
	if brain == null or host == null or host.enemy_data == null or is_piercing:
		return {}
	if (
		_state_idx < 0
		or _state_idx >= brain.state_count
		or brain.state_reflect_active[_state_idx] == 0
	):
		return {}
	if _reflect_icd_timer <= 0.0:
		_reflect_icd_timer = brain.state_reflect_icd[_state_idx]
		var out_d: Vector2 = (hit_source_pos - host.get_torso_global_position()).normalized()
		if out_d.length_squared() < 0.01:
			out_d = Vector2.LEFT
		var dmg: float = host.enemy_data.contact_damage * host.dmg_scale * brain.state_reflect_dmg_mult[
			_state_idx
		]
		host.emit_orb(
			host.get_torso_global_position(), out_d, brain.state_reflect_orb_speed[_state_idx], dmg, true
		)
	return {"blocked": true, "damage_mult": brain.state_reflect_taken_mult[_state_idx]}


func query_threats_near(radius: float) -> Array[Vector2]:
	## Strictly throttled spatial threat sense for flagged Elites/Bosses:
	## - Never available to Normal mobs or brains without `allow_threat_sense`.
	## - Enforces deterministic `>= 15` physics-frame cooldown & `<= 8` position cap.
	## - Returns bare world positions ONLY (never weapon IDs, damage, or player stats).
	if (
		brain == null
		or not brain.allow_threat_sense
		or host == null
		or host.enemy_data == null
		or host.enemy_data.tier < EnemyData.Tier.ELITE
	):
		var empty_res: Array[Vector2] = []
		return empty_res
	var cur_pf: int = Engine.get_physics_frames()
	if cur_pf - _last_threat_query_frame < THREAT_SENSE_COOLDOWN_FRAMES:
		return _cached_threats
	_last_threat_query_frame = cur_pf
	_cached_threats.clear()
	var tree: SceneTree = host.get_tree()
	if tree == null:
		return _cached_threats
	var r_sq: float = radius * radius
	var origin: Vector2 = host.global_position
	for node: Node in tree.get_nodes_in_group("friendly_projectiles"):
		if _cached_threats.size() >= THREAT_SENSE_MAX_RESULTS:
			break
		if node is Node2D and (node as Node2D).visible:
			var np: Vector2 = (node as Node2D).global_position
			if np.distance_squared_to(origin) <= r_sq:
				_cached_threats.append(np)
	return _cached_threats


func tick(
	delta: float,
	to_player: Vector2,
	dist: float,
	nav_dir: Vector2,
	base_speed: float
) -> Dictionary:
	if brain == null or host == null or host.enemy_data == null:
		return {}

	var direct_dir: Vector2 = (
		to_player.normalized()
		if to_player.length_squared() > 0.0001
		else nav_dir
	)
	_weave_phase += delta * 6.0

	if _ceasefire_active and dist <= brain.ceasefire_range:
		return {
			"override_movement": true,
			"velocity": Vector2.ZERO,
			"suppress_contact": true,
			"stance_idle": true,
		}

	if _block_rage_icd > 0.0:
		_block_rage_icd = maxf(0.0, _block_rage_icd - delta)
	if _reflect_icd_timer > 0.0:
		_reflect_icd_timer = maxf(0.0, _reflect_icd_timer - delta)
	if _shell_timer > 0.0 and not _shell_broken:
		_shell_timer = maxf(0.0, _shell_timer - delta)
		if _shell_timer <= 0.0:
			_shell_broken = true

	# Passive HP threshold triggers (#40 Ember Hound ignite, #54 Leviathan P3 <=15% HP energy relay)
	if (not _ignited and brain.ignite_hp_ratio > 0.0) or (
		not _relay_refill_done
		and brain.relay_hp_ratio > 0.0
	):
		var max_h: float = host.get_max_hp()
		if max_h > 0.0:
			var hc: HealthComponent = host.get_node_or_null("Health") as HealthComponent
			if hc != null:
				var hp_r: float = hc.current_hp / max_h
				if not _ignited and brain.ignite_hp_ratio > 0.0 and hp_r <= brain.ignite_hp_ratio:
					_ignited = true
					if brain.ignite_anim_clip != &"":
						host.play_action_clip(brain.ignite_anim_clip, 14.0, true)
					if brain.ignite_state_idx >= 0 and _state_idx != brain.ignite_state_idx:
						_enter_state(brain.ignite_state_idx, direct_dir, false)
				if (
					not _relay_refill_done
					and brain.relay_hp_ratio > 0.0
					and host.boss_phase >= brain.relay_min_phase
					and hp_r <= brain.relay_hp_ratio
					and host.target_player != null
				):
					_relay_refill_done = true
					host.target_player.add_energy(brain.relay_energy_bars, true)

	# Passive trail hazard & energy sap & gravity maw pull
	if brain.trail_interval_sec > 0.0 and brain.trail_hazard_kind != &"":
		_trail_timer -= delta
		if _trail_timer <= 0.0:
			_trail_timer = brain.trail_interval_sec
			var tdmg: float = host.enemy_data.contact_damage * host.dmg_scale * brain.trail_dmg_mult
			host.emit_custom_hazard(
				brain.trail_hazard_kind, host.global_position, brain.trail_radius, tdmg,
				brain.trail_duration_sec
			)

	if brain.sap_range_px > 0.0:
		if _sap_timer > 0.0:
			_sap_timer = maxf(0.0, _sap_timer - delta)
		if dist <= brain.sap_range_px and _sap_timer <= 0.0 and host.target_player != null:
			_sap_timer = brain.sap_icd_sec
			host.target_player.try_sap_energy(brain.sap_amount)

	if _pull_aura_timer > 0.0:
		_pull_aura_timer = maxf(0.0, _pull_aura_timer - delta)
		if host.target_player != null:
			var pv: Vector2 = (
				host.global_position
				- host.target_player.global_position
			).normalized() * _pull_aura_speed
			host.target_player.apply_external_pull(pv, 0.25)

	# Cooldown ticks
	var is_initial_state: bool = (_state_idx == brain.initial_state_idx)
	var enrage_rate: float = (
		1.0 / MonsterBalance.MIDNIGHT_ENRAGED_CAST_CD_MULT
	) if host.is_enraged else 1.0
	for c_i: int in range(4):
		if _cds[c_i] > 0.0 and (brain.cooldown_tick_in_all_states[c_i] != 0 or is_initial_state):
			var rate: float = enrage_rate if (brain.cooldown_enrage_rate_in_march[c_i] != 0) else 1.0
			_cds[c_i] = maxf(0.0, _cds[c_i] - delta * rate)

	# Evaluate state transitions BEFORE stepping current state movement
	var tr_start: int = brain.state_trans_start[_state_idx]
	var tr_end: int = tr_start + brain.state_trans_count[_state_idx]
	var ellip_dist: float = Vector2(to_player.x, to_player.y / 0.62).length()
	var triggered_standoff: bool = false
	for t_i: int in range(tr_start, tr_end):
		var cond: int = brain.trans_cond[t_i]
		var matched: bool = false
		match cond:
			CompiledBrainSpec.CondType.ALWAYS:
				matched = true
			CompiledBrainSpec.CondType.DIST_RANGE_AND_CD:
				var d_eval: float = ellip_dist if brain.trans_use_ellip[t_i] != 0 else dist
				var cd_slot: int = brain.trans_cd_slot[t_i]
				var cd_ok: bool = (cd_slot < 0) or (_cds[cd_slot] <= 0.0)
				if (
					cd_ok
					and d_eval >= brain.trans_min_dist[t_i]
					and d_eval <= brain.trans_max_dist[t_i]
					and host.boss_phase >= brain.trans_phase_min[t_i]
					and host.boss_phase <= brain.trans_phase_max[t_i]
				):
					var c_mod: int = brain.trans_cycle_mod[t_i]
					var c_ok: bool = true
					if c_mod > 0:
						var eval_cyc: int = (_cycle + 1) if brain.trans_pre_inc_cycle[t_i] != 0 else _cycle
						c_ok = ((eval_cyc % c_mod) == brain.trans_cycle_rem[t_i])
					if c_ok and (brain.trans_req_ground_los[t_i] == 0 or _has_clear_ground_los()):
						matched = true
			CompiledBrainSpec.CondType.STANDOFF_ACCUM:
				var stop_px: float = brain.trans_stop_px[t_i]
				var cd_s: int = brain.trans_cd_slot[t_i]
				var slam_busy: bool = (cd_s >= 0 and _cds[cd_s] > 0.0) or (ellip_dist <= stop_px)
				if ellip_dist <= brain.trans_max_dist[t_i] and slam_busy:
					triggered_standoff = true
					_standoff_timer += delta
					if _standoff_timer >= brain.trans_wait_sec[t_i]:
						_standoff_timer = 0.0
						matched = true
			CompiledBrainSpec.CondType.ELAPSED_AND_DIST_GT:
				var el: float = _state_total_dur - _state_timer
				if (
					el >= brain.trans_wait_sec[t_i]
					and dist > brain.trans_min_dist[t_i]
					and _has_clear_ground_los()
				):
					matched = true
			CompiledBrainSpec.CondType.TETHER_BROKEN:
				var p_dash: bool = host.target_player != null and host.target_player.is_dashing()
				if dist > brain.trans_max_dist[t_i] or p_dash:
					matched = true
		if matched:
			if brain.trans_pre_inc_cycle[t_i] != 0:
				_cycle += 1
			var tgt_idx: int = brain.trans_target_idx[t_i]
			_enter_state(tgt_idx, direct_dir, true)
			return _step_current_state(0.0, to_player, dist, ellip_dist, nav_dir, direct_dir, base_speed)

	if not triggered_standoff and _standoff_timer > 0.0:
		_standoff_timer = maxf(0.0, _standoff_timer - delta * 1.5)

	return _step_current_state(delta, to_player, dist, ellip_dist, nav_dir, direct_dir, base_speed)


func _enter_state(new_idx: int, direct_dir: Vector2, run_enter_ops: bool) -> void:
	if brain == null or new_idx < 0 or new_idx >= brain.state_count:
		return
	var prev_idx: int = _state_idx
	if run_enter_ops and prev_idx >= 0 and prev_idx < brain.state_count and prev_idx != new_idx:
		if brain.state_hide_telegraph_on_exit[prev_idx] != 0 and host != null:
			host.hide_telegraph()
		if brain.state_clear_anim_on_exit[prev_idx] != 0 and host != null:
			host.clear_action_anim()

	_state_idx = new_idx
	_state_total_dur = brain.state_durations[new_idx]
	_state_timer = _state_total_dur
	_state_hit_landed = false
	_wall_bounced = false
	_pressure_pulse_stage = 0
	_windup_rear_damage = 0.0
	_standoff_timer = 0.0

	if host != null:
		var aim_mode: int = brain.state_aim_init_mode[new_idx]
		match aim_mode:
			CompiledBrainSpec.AimInitMode.TO_PLAYER:
				_action_dir = direct_dir if direct_dir.length_squared() > 0.001 else Vector2(
					host.facing_sign, 0.0
				)
			CompiledBrainSpec.AimInitMode.TO_PLAYER_ALT_SIDE:
				var side: float = 1.0 if ((host.spawn_serial_id + _cycle) % 2 == 0) else -1.0
				var base_d: Vector2 = direct_dir if direct_dir.length_squared() > 0.001 else Vector2(
					host.facing_sign, 0.0
				)
				_action_dir = base_d.rotated(side * brain.state_aim_init_angle[new_idx]).normalized()
			CompiledBrainSpec.AimInitMode.HORIZONTAL_BIAS:
				var bx: float = 1.0 if direct_dir.x >= 0.0 else -1.0
				_action_dir = Vector2(bx, direct_dir.y * 0.25).normalized()
			CompiledBrainSpec.AimInitMode.FACING_FORWARD:
				_action_dir = Vector2(host.facing_sign, 0.0)
		if (
			aim_mode != CompiledBrainSpec.AimInitMode.KEEP
			and absf(_action_dir.x) > 0.08
			and brain.state_lock_facing[new_idx] != 0
		):
			host.set_facing_immediate(1.0 if _action_dir.x >= 0.0 else -1.0)

		if brain.state_hide_telegraph_on_enter[new_idx] != 0:
			host.hide_telegraph()
		if brain.state_clear_anim_on_enter[new_idx] != 0:
			host.clear_action_anim()
		var clip: StringName = brain.state_anim_clip[new_idx]
		if clip != &"":
			host.play_action_clip(
				clip,
				brain.state_anim_fps[new_idx],
				brain.state_anim_loop[new_idx] != 0,
				brain.state_anim_f0[new_idx],
				brain.state_anim_f1[new_idx]
			)
		_render_state_telegraph(new_idx, 0.04, dist_to_player_safe())

	# Reset periodic tick op timers for this state
	var t_start: int = brain.state_tick_op_start[new_idx]
	var t_end: int = t_start + brain.state_tick_op_count[new_idx]
	for op_i: int in range(t_start, t_end):
		_op_timers[op_i] = brain.op_init_delay_sec[op_i]

	if run_enter_ops:
		var e_start: int = brain.state_enter_op_start[new_idx]
		var e_end: int = e_start + brain.state_enter_op_count[new_idx]
		for op_i: int in range(e_start, e_end):
			_execute_op(op_i, direct_dir, dist_to_player_safe(), 0.0)


func dist_to_player_safe() -> float:
	if host != null and host.target_player != null and is_instance_valid(host.target_player):
		return host.global_position.distance_to(host.target_player.global_position)
	return 9999.0


func _step_current_state(
	delta: float,
	to_player: Vector2,
	dist: float,
	ellip_dist: float,
	nav_dir: Vector2,
	direct_dir: Vector2,
	base_speed: float
) -> Dictionary:
	var idx: int = _state_idx
	if _state_total_dur > 0.0:
		_state_timer -= delta
	var prog: float = (
		clampf(1.0 - maxf(0.0, _state_timer) / maxf(_state_total_dur, 0.05), 0.0, 1.0)
		if _state_total_dur > 0.0
		else 0.0
	)
	var elapsed: float = _state_total_dur - maxf(0.0, _state_timer)

	if brain.state_rot_accum_speed[idx] != 0.0:
		_rot_accum += delta * brain.state_rot_accum_speed[idx]

	# Track aim during windup initial window, then strictly lock direction
	var track_sec: float = brain.state_aim_track_sec[idx]
	if track_sec > 0.0 and elapsed <= track_sec and direct_dir.length_squared() > 0.001:
		var track_spd: float = brain.state_aim_track_speed[idx]
		if track_spd >= 50.0:
			_action_dir = direct_dir
		else:
			_action_dir = _action_dir.lerp(direct_dir, clampf(delta * track_spd, 0.0, 1.0)).normalized()
		if absf(_action_dir.x) > 0.08 and host != null:
			host.set_facing_immediate(1.0 if _action_dir.x >= 0.0 else -1.0)

	# Escalating pulse flashes (#13 pressure buildup)
	if brain.state_pulse_flashes[idx] != 0 and host != null:
		if _pressure_pulse_stage == 0 and prog >= 0.24:
			_pressure_pulse_stage = 1
			host.trigger_behavior_flash(Vector2(0.72, 0.50), Vector3(1.0, 0.20, 0.30), 0.22)
		elif _pressure_pulse_stage == 1 and prog >= 0.50:
			_pressure_pulse_stage = 2
			host.trigger_behavior_flash(Vector2(0.72, 0.48), Vector3(1.0, 0.30, 0.36), 0.24)
		elif _pressure_pulse_stage == 2 and prog >= 0.74:
			_pressure_pulse_stage = 3
			host.trigger_behavior_flash(Vector2(0.70, 0.48), Vector3(1.0, 0.46, 0.50), 0.22)
		elif _pressure_pulse_stage == 3 and prog >= 0.90:
			_pressure_pulse_stage = 4
			host.trigger_behavior_flash(Vector2(0.68, 0.48), Vector3(1.0, 0.72, 0.74), 0.16)

	if delta > 0.0:
		_render_state_telegraph(idx, prog, dist)

	# Execute tick ops
	var t_start: int = brain.state_tick_op_start[idx]
	var t_end: int = t_start + brain.state_tick_op_count[idx]
	for op_i: int in range(t_start, t_end):
		var per: float = brain.op_period_sec[op_i]
		if per > 0.0:
			_op_timers[op_i] -= delta
			if _op_timers[op_i] <= 0.0:
				_op_timers[op_i] += per
				_execute_op(op_i, direct_dir, dist, prog)
		else:
			_execute_op(op_i, direct_dir, dist, prog)
			if _state_idx != idx:
				return _step_current_state(0.0, to_player, dist, ellip_dist, nav_dir, direct_dir, base_speed)

	# Timed state completion
	if _state_total_dur > 0.0 and _state_timer <= 0.0:
		var x_start: int = brain.state_exit_op_start[idx]
		var x_end: int = x_start + brain.state_exit_op_count[idx]
		for op_i: int in range(x_start, x_end):
			_execute_op(op_i, direct_dir, dist, 1.0)
		var next_target: int = brain.state_next_idx[idx]
		var hook_tgt: int = brain.state_end_hook_cone_target_idx[idx]
		if hook_tgt >= 0:
			if (
				dist <= brain.state_end_hook_max_dist[idx]
				and direct_dir.dot(_action_dir) >= brain.state_end_hook_min_dot[idx]
			):
				next_target = hook_tgt
		_enter_state(next_target, direct_dir, true)
		if _state_total_dur > 0.0:
			return _step_current_state(0.0, to_player, dist, ellip_dist, nav_dir, direct_dir, base_speed)
		idx = _state_idx

	return _build_move_output(idx, delta, dist, ellip_dist, nav_dir, direct_dir, base_speed, prog)


func _render_state_telegraph(idx: int, prog: float, dist: float) -> void:
	if host == null:
		return
	var tm: int = brain.state_telegraph_mode[idx]
	if tm == CompiledBrainSpec.TelegraphMode.CHARGE_LANE:
		host.show_charge_telegraph(
			_action_dir, brain.state_telegraph_f0[idx], brain.state_telegraph_f1[idx], prog
		)
	elif tm == CompiledBrainSpec.TelegraphMode.SECTOR:
		host.show_sector_telegraph(
			_action_dir, brain.state_telegraph_f0[idx], brain.state_telegraph_f1[idx], prog
		)
	elif tm == CompiledBrainSpec.TelegraphMode.TETHER_LINE:
		var d_dir: Vector2 = _action_dir
		if host.target_player != null:
			d_dir = (host.target_player.global_position - host.global_position).normalized()
		host.show_charge_telegraph(
			d_dir, minf(dist, brain.state_telegraph_f0[idx]), brain.state_telegraph_f1[idx], prog
		)


func _build_move_output(
	idx: int,
	delta: float,
	dist: float,
	ellip_dist: float,
	nav_dir: Vector2,
	direct_dir: Vector2,
	base_speed: float,
	prog: float
) -> Dictionary:
	var mode: int = brain.state_move_mode[idx]
	var f0: float = brain.state_move_f0[idx]
	var f1: float = brain.state_move_f1[idx]
	var f2: float = brain.state_move_f2[idx]
	var f3: float = brain.state_move_f3[idx]

	if mode == CompiledBrainSpec.MoveMode.APPROACH:
		if brain.state_override_false[idx] != 0:
			return {"override_movement": false, "velocity": nav_dir * base_speed}
		return {}

	var vel: Vector2 = Vector2.ZERO
	var desired_face: float = host.facing_sign if host != null else 1.0
	var stance_idle: bool = brain.state_stance_idle[idx] != 0
	var lock_face: bool = brain.state_lock_facing[idx] != 0

	match mode:
		CompiledBrainSpec.MoveMode.STATIONARY:
			vel = Vector2.ZERO
			if lock_face and absf(_action_dir.x) > 0.05:
				desired_face = 1.0 if _action_dir.x >= 0.0 else -1.0

		CompiledBrainSpec.MoveMode.GUARD_MARCH:
			var holding_guard: bool = ellip_dist <= f1
			stance_idle = holding_guard
			lock_face = true
			if absf(direct_dir.x) > 0.14:
				var want_face: float = 1.0 if direct_dir.x > 0.0 else -1.0
				if want_face != desired_face:
					if _pending_facing != want_face:
						_pending_facing = want_face
						_turn_hold_timer = f0
					else:
						_turn_hold_timer -= delta
						if _turn_hold_timer <= 0.0:
							desired_face = want_face
							_turn_hold_timer = 0.0
				else:
					_pending_facing = want_face
					_turn_hold_timer = 0.0
			var move_d: Vector2 = nav_dir
			if host != null and host.boids_steer.length_squared() > 0.0004:
				move_d = (nav_dir + host.boids_steer * 0.45).normalized()
			vel = Vector2.ZERO if holding_guard else (move_d * base_speed)

		CompiledBrainSpec.MoveMode.ORBIT_SPIRAL:
			var tang := Vector2(-direct_dir.y, direct_dir.x)
			var r_w: float = f0 if dist < f3 else f1
			vel = (direct_dir * r_w + tang * f2).normalized() * base_speed

		CompiledBrainSpec.MoveMode.KITE_RETREAT:
			if dist < f0:
				vel = -direct_dir * (base_speed * f1)
			else:
				return {}

		CompiledBrainSpec.MoveMode.DASH_CONSTANT:
			vel = _action_dir * (base_speed * f0)
			if lock_face:
				desired_face = 1.0 if _action_dir.x >= 0.0 else -1.0

		CompiledBrainSpec.MoveMode.DASH_CURVE:
			var spd_m: float = host.speed_scale if host != null else 1.0
			var r_spd: float = lerpf(f0, f1, prog * prog) * spd_m
			vel = _action_dir * r_spd
			desired_face = host.facing_sign if host != null else 1.0

		CompiledBrainSpec.MoveMode.LUNGE_DECAY:
			var lunge_f: float = pow(maxf(0.0, 1.0 - prog * 1.45), 1.6)
			vel = _action_dir * (f0 * lunge_f)
			desired_face = host.facing_sign if host != null else 1.0

		CompiledBrainSpec.MoveMode.SKID_RECOVER:
			var slide_t: float = 1.0 - prog
			vel = _action_dir * (f0 * pow(maxf(0.0, (slide_t - 0.72) / 0.28), 2.0))
			desired_face = host.facing_sign if host != null else 1.0

		CompiledBrainSpec.MoveMode.DASH_WEAVE:
			var perp := Vector2(-_action_dir.y, _action_dir.x)
			vel = (_action_dir + perp * sin(_weave_phase) * f1).normalized() * (base_speed * f0)

		CompiledBrainSpec.MoveMode.CHASE_BOOST:
			vel = direct_dir * (base_speed * f0)

	var sup_dist: float = brain.state_suppress_contact_dist[idx]
	var suppress_contact: bool = false
	if sup_dist >= 0.0:
		suppress_contact = (dist > sup_dist)

	return {
		"override_movement": true,
		"velocity": vel,
		"lock_facing": lock_face,
		"desired_facing": desired_face,
		"unstoppable": brain.state_unstoppable[idx] != 0,
		"allow_overlap": brain.state_allow_overlap[idx] != 0,
		"stance_idle": stance_idle,
		"suppress_contact": suppress_contact,
	}


func _execute_op(op_i: int, direct_dir: Vector2, dist: float, prog: float) -> void:
	if brain == null or host == null or host.enemy_data == null:
		return
	var code: int = brain.op_codes[op_i]
	var i0: int = brain.op_i0[op_i]
	var i1: int = brain.op_i1[op_i]
	var i2: int = brain.op_i2[op_i]
	var i3: int = brain.op_i3[op_i]
	var f0: float = brain.op_f0[op_i]
	var f1: float = brain.op_f1[op_i]
	var f2: float = brain.op_f2[op_i]
	var f3: float = brain.op_f3[op_i]
	var f4: float = brain.op_f4[op_i]
	var f5: float = brain.op_f5[op_i]
	var s0: StringName = brain.op_s0[op_i]
	var str_v: String = brain.op_str[op_i]
	var base_dmg: float = host.enemy_data.contact_damage * host.dmg_scale

	match code:
		CompiledBrainSpec.OpCode.SET_CD:
			var slot: int = clampi(i0, 0, 3)
			var sec: float = f0
			if host.boss_phase == 2:
				sec = f1
			elif host.boss_phase >= 3:
				sec = f2
			if f3 > 0.0 and (_cycle % 2 == 1):
				sec = f3
			if i1 != 0 and host.is_enraged:
				sec *= MonsterBalance.MIDNIGHT_ENRAGED_CAST_CD_MULT
			if i2 != 0:
				_cds[slot] = maxf(_cds[slot], sec)
			else:
				_cds[slot] = sec

		CompiledBrainSpec.OpCode.INC_CYCLE:
			_cycle += 1

		CompiledBrainSpec.OpCode.EMIT_SFX:
			if not str_v.is_empty():
				host.emit_custom_sfx(str_v)

		CompiledBrainSpec.OpCode.EMIT_TELEGRAPH_SIGNAL:
			if s0 != &"":
				host.emit_melee_telegraph(s0)

		CompiledBrainSpec.OpCode.EMIT_IMPACT_SIGNAL:
			if s0 != &"":
				host.emit_melee_impact(s0, host.global_position + _action_dir * f0, _action_dir)

		CompiledBrainSpec.OpCode.EMIT_GUARD_BROKEN:
			_block_rage = 0
			host.emit_guard_broken()

		CompiledBrainSpec.OpCode.FLASH_BEHAVIOR:
			host.trigger_behavior_flash(Vector2(f0, f1), Vector3(f2, f3, f4), f5)

		CompiledBrainSpec.OpCode.FIRE_ORB_FAN:
			var cnt: int = i0
			if host.boss_phase == 2:
				cnt = i1
			elif host.boss_phase >= 3:
				cnt = i2
			var cut_mode: int = i3 & 0xFF
			var skip_idx: int = ((i3 >> 8) & 0xFF) - 1
			var use_torso: bool = (i3 & (1 << 16)) != 0
			var origin_f: Vector2 = (
				host.get_torso_global_position()
				if use_torso
				else host.get_cast_anchor_global()
			)
			var ref_dir: Vector2 = _action_dir if brain.state_aim_init_mode[
				_state_idx
			] != CompiledBrainSpec.AimInitMode.KEEP else direct_dir
			for k: int in range(cnt):
				if k == skip_idx:
					continue
				var t: float = float(k) - float(cnt - 1) * 0.5
				var ang: float = t * f2 + f3
				var cut: bool = _eval_cut(cut_mode, k)
				host.emit_orb(origin_f, ref_dir.rotated(ang), f0, base_dmg * f1, cut)

		CompiledBrainSpec.OpCode.FIRE_ORB_RING:
			var cnt_r: int = maxi(1, i0)
			var origin_r: Vector2 = (
				host.get_torso_global_position()
				if i3 != 0
				else host.get_cast_anchor_global()
			)
			var base_a: float = _rot_accum if i2 != 0 else (direct_dir.angle() + float(_cycle) * f2 + f4)
			if f4 < -9.0:
				base_a = direct_dir.angle() + (0.25 if _fast_beat else 0.0)
			for k: int in range(cnt_r):
				var a: float = base_a + float(k) * (TAU / float(cnt_r))
				var cut_r: bool = _eval_cut(i1, k)
				var spd_r: float = f0 if cut_r else f3
				host.emit_orb(origin_r, Vector2(cos(a), sin(a)), spd_r, base_dmg * f1, cut_r)

		CompiledBrainSpec.OpCode.FIRE_REVERSE_ORB:
			host.emit_reverse_orb(host.get_cast_anchor_global(), direct_dir, f0, base_dmg * f1, i0 != 0)

		CompiledBrainSpec.OpCode.CAST_SIGIL:
			if i1 != 0 and (_cycle % 2 != 0):
				return
			if i2 != 0:
				_cast_diamond_pillars()
				return
			if host.target_player == null:
				return
			var rc: int = maxi(1, i0)
			if rc == 1:
				host.emit_sigil(host.target_player.global_position, f0, base_dmg * f1)
			else:
				for k: int in range(rc):
					var off_s: Vector2 = Vector2.RIGHT.rotated(float(k) * TAU / float(rc)) * f2
					host.emit_sigil(host.target_player.global_position + off_s, f0, base_dmg * f1)

		CompiledBrainSpec.OpCode.EMIT_HAZARD:
			var hdmg: float = base_dmg * f1
			if i1 != 0:
				var dirs: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
				for d_c: Vector2 in dirs:
					host.emit_custom_hazard(s0, host.global_position + d_c * f3, f0, hdmg, f2)
			elif i2 != 0:
				if host.target_player != null:
					var ahead: Vector2 = host.target_player.global_position + host.target_player.velocity * f3
					host.emit_custom_hazard(s0, ahead, f0, hdmg, f2)
			elif i3 != 0:
				var w_pos: Vector2 = host.global_position + direct_dir * minf(dist * 0.55, f3)
				host.emit_custom_hazard(s0, w_pos, f0, hdmg, f2)
			elif i0 <= 1:
				host.emit_custom_hazard(s0, host.global_position + direct_dir * f3, f0, hdmg, f2)
			else:
				var perp_h := Vector2(-direct_dir.y, direct_dir.x)
				var half_h: float = float(i0 - 1) * 0.5
				for k: int in range(i0):
					var rel_k: float = float(k) - half_h
					var drop_p: Vector2 = host.global_position + direct_dir * f3 + perp_h * (rel_k * f4)
					host.emit_custom_hazard(s0, drop_p, f0, hdmg, f2 + float(k) * f5)

		CompiledBrainSpec.OpCode.SPAWN_MINIONS:
			if s0 != &"" and i0 > 0:
				var sp_pos: Vector2 = host.global_position
				if i1 != 0 and host.target_player != null:
					sp_pos = host.target_player.global_position
				host.emit_minion_spawn(s0, sp_pos, i0)

		CompiledBrainSpec.OpCode.MELEE_SECTOR_HIT:
			host.emit_melee_impact(s0, host.global_position + _action_dir * f5, _action_dir)
			if host.target_player != null and is_instance_valid(host.target_player):
				var to_p: Vector2 = host.target_player.global_position - host.global_position
				var ellip_vec := Vector2(to_p.x, to_p.y / 0.62)
				var e_dist: float = ellip_vec.length()
				var slam_ellip_dir: Vector2 = Vector2(_action_dir.x, _action_dir.y / 0.62).normalized()
				var raw_d: float = to_p.length()
				var in_pb: bool = raw_d <= f2
				var in_sec: bool = (
					e_dist <= f0
					and (ellip_vec / maxf(e_dist, 0.001)).dot(slam_ellip_dir) >= f1
				)
				if in_pb or in_sec:
					var push_d: Vector2 = to_p.normalized() if raw_d > 1.0 else _action_dir
					host.apply_melee_hit_to_player(base_dmg * f3, push_d * f4)

		CompiledBrainSpec.OpCode.MELEE_BOX_HIT:
			if _state_hit_landed or prog > f5:
				return
			if host.target_player == null or not is_instance_valid(host.target_player):
				return
			var to_pb: Vector2 = host.target_player.global_position - host.global_position
			var fwd_d: float = to_pb.dot(_action_dir)
			var perp_b := Vector2(-_action_dir.y, _action_dir.x)
			var lat_d: float = absf(to_pb.dot(perp_b))
			var in_box: bool = (fwd_d >= -18.0 and fwd_d <= f0 and lat_d <= f1)
			var in_pb2: bool = to_pb.length() <= f2
			if in_box or in_pb2:
				_state_hit_landed = true
				host.apply_melee_hit_to_player(base_dmg * f3, _action_dir * f4)

		CompiledBrainSpec.OpCode.DASH_SHIELD_HIT:
			if _state_hit_landed or host.target_player == null or not is_instance_valid(host.target_player):
				return
			var shield_front: Vector2 = host.global_position + _action_dir * f0
			var hit_d: float = host.target_player.global_position.distance_to(shield_front)
			if hit_d <= f1 or dist <= f2:
				_state_hit_landed = true
				var side_push: Vector2 = (
					_action_dir
					+ Vector2(-_action_dir.y, _action_dir.x) * f5
				).normalized()
				host.apply_melee_hit_to_player(base_dmg * f3, side_push * f4)
				if s0 != &"":
					host.emit_melee_impact(s0, shield_front, _action_dir)

		CompiledBrainSpec.OpCode.TETHER_PULL_STEP:
			if host.target_player != null:
				if host.target_player.is_dashing():
					host.target_player.break_tether()
					_enter_state(brain.initial_state_idx, direct_dir, true)
					return
				host.target_player.apply_external_tether_pull(host.global_position, f0, 0.25)
			if _state_timer <= 0.02 and dist <= f1:
				host.apply_melee_hit_to_player(base_dmg * f2, direct_dir * f3)
				if not str_v.is_empty():
					host.emit_custom_sfx(str_v)

		CompiledBrainSpec.OpCode.PLAYER_PULL:
			_pull_aura_speed = f0
			_pull_aura_timer = f1

		CompiledBrainSpec.OpCode.PLAYER_LIGHT_SUPPRESS:
			if host.target_player != null:
				host.target_player.apply_light_suppression(f0, f1)

		CompiledBrainSpec.OpCode.ALLY_BUFF_AOE:
			var tree: SceneTree = host.get_tree()
			if tree != null:
				var r_sq: float = f0 * f0
				var my_id: StringName = host.enemy_data.enemy_id
				for node: Node in tree.get_nodes_in_group("enemies"):
					if node is EnemyBase and node != host:
						var ally: EnemyBase = node as EnemyBase
						if not ally.visible or ally.enemy_data == null:
							continue
						if i0 != 0 and ally.enemy_data.enemy_id == my_id:
							continue
						if ally.global_position.distance_squared_to(host.global_position) <= r_sq:
							if f3 > 0.0:
								ally.apply_ally_heal(f3, f4)
							if f1 > 0.0:
								ally.apply_horn_haste(f1, f2)

		CompiledBrainSpec.OpCode.SELF_SIPHON_HEAL:
			if _siphon_stacks < i0:
				_siphon_stacks += 1
				host.apply_ally_heal(f0, f1)

		CompiledBrainSpec.OpCode.TEMPO_TOGGLE:
			_fast_beat = not _fast_beat
			host.emit_tempo_change(f0 if _fast_beat else f1, f2)

		CompiledBrainSpec.OpCode.BLINK_STEP:
			var step_px: float = minf(f0, maxf(0.0, dist - f1))
			var target_p: Vector2 = host.global_position + direct_dir * step_px
			if host.stage_ref != null and is_instance_valid(host.stage_ref):
				target_p = host.stage_ref.find_clear_point(target_p, host.enemy_data.foot_radius + 4.0, false)
			host.global_position = target_p

		CompiledBrainSpec.OpCode.SELF_EXPIRE:
			host.receive_combat_hit(
				99999.0, false, Vector2.ZERO, host.global_position, &"puppet_expire", true
			)


func _eval_cut(cut_mode: int, idx: int) -> bool:
	match cut_mode:
		CompiledBrainSpec.CutMode.ALL:
			return true
		CompiledBrainSpec.CutMode.EVEN:
			return (idx % 2) == 0
		CompiledBrainSpec.CutMode.ODD:
			return (idx % 2) == 1
		CompiledBrainSpec.CutMode.CYCLE_ALT:
			return ((idx + _cycle) % 2) == 0
	return false


func _cast_diamond_pillars() -> void:
	if host == null or host.enemy_data == null or host.target_player == null:
		return
	var c: Vector2 = host.target_player.global_position
	var dmg: float = host.enemy_data.contact_damage * host.dmg_scale * 1.35
	var offsets: Array[Vector2] = [Vector2(128, 0), Vector2(-128, 0), Vector2(0, 82), Vector2(0, -82)]
	for off: Vector2 in offsets:
		host.emit_sigil(c + off, 66.0, dmg)
		host.emit_custom_hazard(&"scorch_crack", c + off, 54.0, dmg * 0.45, 4.2)


func _has_clear_ground_los() -> bool:
	if host == null or host.target_player == null or not is_instance_valid(host.target_player):
		return false
	if host.stage_ref != null and is_instance_valid(host.stage_ref):
		return host.stage_ref.has_ground_walk_line_of_sight(
			host.global_position, host.target_player.global_position
		)
	return true
