class_name ActionGraphRunner
extends RefCounted
## Deterministic runtime executor for `CompiledActionGraph` instances.
## Enforces 3 hard anti-meltdown guardrails:
##   1. Per-node non-zero ICD timers (ticked deterministically by simulation `delta`, never
## wall-clock).
##   2. Layered depth fuse: `trigger_depth == 0` primary weapon hits are NEVER dropped;
##      `trigger_depth >= MAX_TRIGGER_DEPTH (2)` is blocked; `trigger_depth >= 1` secondary hits
##      are hard-capped at `MAX_SECONDARY_HITS_PER_FRAME (128)` per physics frame.
##   3. Presentation budget cap (`MAX_PRESENTATION_OPS_PER_FRAME = 8`) silently drops excess
## VFX/SFX.

const MAX_TRIGGER_DEPTH: int = 2
const MAX_SECONDARY_HITS_PER_FRAME: int = 128
const MAX_PRESENTATION_OPS_PER_FRAME: int = 8

var _graphs: Array[CompiledActionGraph] = []
var _node_icds: Array[PackedFloat32Array] = []
var _node_applied_stacks: Array[PackedInt32Array] = []
var _counters: Dictionary = {}

var _frame_id: int = -1
var _secondary_hits_in_frame: int = 0
var _presentation_ops_in_frame: int = 0


func clear_all() -> void:
	_graphs.clear()
	_node_icds.clear()
	_node_applied_stacks.clear()
	_counters.clear()
	_frame_id = -1
	_secondary_hits_in_frame = 0
	_presentation_ops_in_frame = 0


func register_graph(graph: CompiledActionGraph) -> void:
	if graph == null or graph.node_count <= 0:
		return
	for ex: CompiledActionGraph in _graphs:
		if ex.owner_id == graph.owner_id:
			return
	_graphs.append(graph)
	var icd_arr := PackedFloat32Array()
	icd_arr.resize(graph.node_count)
	icd_arr.fill(0.0)
	_node_icds.append(icd_arr)
	var st_arr := PackedInt32Array()
	st_arr.resize(graph.node_count)
	st_arr.fill(0)
	_node_applied_stacks.append(st_arr)


func tick_timers(delta: float) -> void:
	if delta <= 0.0:
		return
	for g_i: int in range(_node_icds.size()):
		var arr: PackedFloat32Array = _node_icds[g_i]
		for n_i: int in range(arr.size()):
			if arr[n_i] > 0.0:
				arr[n_i] = maxf(0.0, arr[n_i] - delta)


func advance_frame_if_needed(sim_frame: int) -> void:
	if sim_frame != _frame_id:
		_frame_id = sim_frame
		_secondary_hits_in_frame = 0
		_presentation_ops_in_frame = 0


func get_secondary_hits_in_frame() -> int:
	return _secondary_hits_in_frame


func set_counter(counter_id: StringName, value: int) -> void:
	_counters[counter_id] = maxi(0, value)


func add_counter(counter_id: StringName, delta_val: int = 1) -> int:
	var next_v: int = maxi(0, int(_counters.get(counter_id, 0)) + delta_val)
	_counters[counter_id] = next_v
	return next_v


func get_counter(counter_id: StringName) -> int:
	return int(_counters.get(counter_id, 0))


func _try_consume_secondary_budget(requested: int) -> int:
	var rem: int = MAX_SECONDARY_HITS_PER_FRAME - _secondary_hits_in_frame
	if rem <= 0:
		return 0
	var take: int = mini(requested, rem)
	_secondary_hits_in_frame += take
	return take


func dispatch_event(
	event_type: int,
	ctx: Dictionary,
	wmgr: WeaponManager,
	owner_filter: StringName = &""
) -> Dictionary:
	var result: Dictionary = {
		"executed_ops": 0,
		"cooldown_reduced": false,
		"rerolls_granted": 0,
		"floating_texts": [],
	}
	if _graphs.is_empty():
		return result

	var cur_depth: int = int(ctx.get("trigger_depth", 0))
	if cur_depth >= MAX_TRIGGER_DEPTH:
		return result

	if ctx.has("physics_frame"):
		advance_frame_if_needed(int(ctx["physics_frame"]))
	elif _frame_id < 0:
		advance_frame_if_needed(Engine.get_physics_frames())

	var player: PlayerController = wmgr.player if wmgr != null else (
		ctx.get("player") as PlayerController
	)
	for g_i: int in range(_graphs.size()):
		var g: CompiledActionGraph = _graphs[g_i]
		if owner_filter != &"" and g.owner_id != owner_filter:
			continue
		var icd_arr: PackedFloat32Array = _node_icds[g_i]
		var stack_arr: PackedInt32Array = _node_applied_stacks[g_i]
		for n_i: int in range(g.node_count):
			if g.node_event[n_i] != event_type:
				continue
			if icd_arr[n_i] > 0.0:
				continue
			var flags: int = g.node_flags[n_i]
			var src_wid: StringName = ctx.get("weapon_id", &"") as StringName
			if (flags & CompiledActionGraph.FLAG_EXCLUDE_SELF_OWNER) != 0 and src_wid == g.owner_id:
				continue
			var proj_ref: CombatProjectile = ctx.get("projectile") as CombatProjectile
			if (flags & CompiledActionGraph.FLAG_REQUIRE_SPLIT_ELIGIBLE) != 0:
				if proj_ref == null or not proj_ref.can_crit_split:
					continue

			var op: int = g.node_op[n_i]
			var executed: bool = _execute_single_op(
				g, n_i, op, flags, cur_depth, ctx, wmgr, player, stack_arr, result
			)
			if executed:
				result["executed_ops"] = int(result["executed_ops"]) + 1
				if g.node_icd_sec[n_i] > 0.0:
					icd_arr[n_i] = g.node_icd_sec[n_i]
	return result


func _execute_single_op(
	g: CompiledActionGraph,
	n_i: int,
	op: int,
	flags: int,
	cur_depth: int,
	ctx: Dictionary,
	wmgr: WeaponManager,
	player: PlayerController,
	stack_arr: PackedInt32Array,
	result: Dictionary
) -> bool:
	match op:
		CompiledActionGraph.OpCode.SPAWN_SPLIT_PROJECTILES:
			if wmgr == null:
				return false
			var proj: CombatProjectile = ctx.get("projectile") as CombatProjectile
			var req_cnt: int = g.node_i0[n_i]
			var allowed_cnt: int = _try_consume_secondary_budget(req_cnt)
			if allowed_cnt <= 0:
				return false
			if proj != null:
				proj.can_crit_split = false
			var base_vel: Vector2 = (
				proj.velocity.normalized()
				if (proj != null and proj.velocity.length_squared() > 1.0)
				else (ctx.get("dir", Vector2.RIGHT) as Vector2).normalized()
			)
			var base_dmg: float = proj.damage if proj != null else float(ctx.get("damage", 10.0))
			var base_spd: float = maxf(460.0, proj.speed * 0.95) if proj != null else 460.0
			var base_kb: float = proj.knockback * 0.4 if proj != null else 20.0
			var origin_p: Vector2 = proj.global_position if proj != null else (
				ctx.get("world_pos", Vector2.ZERO) as Vector2
			)
			var wid_s: StringName = proj.weapon_id if proj != null else (
				ctx.get("weapon_id", g.owner_id) as StringName
			)
			var shard_dmg: float = maxf(1.0, round(base_dmg * g.node_f0[n_i]))
			var spread: float = g.node_f1[n_i]
			for s_idx: int in range(allowed_cnt):
				var side_s: float = -1.0 if (s_idx % 2 == 0) else 1.0
				var mult_k: float = float((s_idx >> 1) + 1)
				wmgr.friendly_projectile_requested.emit({
					"origin": origin_p,
					"dir": base_vel.rotated(side_s * spread * mult_k),
					"speed": base_spd,
					"damage": shard_dmg,
					"is_crit": false,
					"knockback": base_kb,
					"pierce": 0,
					"infinite_pierce": false,
					"motion_type": CombatProjectile.MotionType.STRAIGHT,
					"weapon_id": wid_s,
					"lifetime": g.node_f2[n_i],
					"scale": g.node_f3[n_i],
					"can_crit_split": false,
					"trigger_depth": cur_depth + 1,
					"tint": g.node_tint[n_i],
				})
			return true

		CompiledActionGraph.OpCode.GRANT_SHIELD:
			if player == null:
				return false
			var hc: HealthComponent = player.get_health_component()
			if hc == null or hc.is_dead:
				return false
			var amt: float = g.node_f0[n_i]
			if (flags & CompiledActionGraph.FLAG_SCALE_MIDNIGHT_SUSTAIN) != 0:
				amt *= player.midnight_sustain_mult
			var allow_over: bool = (flags & CompiledActionGraph.FLAG_ALLOW_OVERSHIELD) != 0
			hc.add_shield(amt, allow_over, g.node_f1[n_i])
			return true

		CompiledActionGraph.OpCode.SPAWN_COUNTER_PROJECTILE:
			if wmgr == null or player == null:
				return false
			if _try_consume_secondary_budget(1) <= 0:
				return false
			var blade_dmg: float = maxf(2.0, round(player.stats.get_attack() * g.node_f0[n_i]))
			var raw_d: Vector2 = ctx.get("dir", Vector2.RIGHT) as Vector2
			var launch_d: Vector2 = raw_d.normalized() if raw_d.length_squared() > 0.01 else Vector2.RIGHT
			var m_type: int = (
				CombatProjectile.MotionType.HOMING
				if (flags & CompiledActionGraph.FLAG_HOMING_MOTION) != 0
				else CombatProjectile.MotionType.STRAIGHT
			)
			wmgr.friendly_projectile_requested.emit({
				"origin": ctx.get("world_pos", player.get_weapon_anchor_global()) as Vector2,
				"dir": launch_d,
				"speed": g.node_f1[n_i],
				"damage": blade_dmg,
				"is_crit": false,
				"knockback": 35.0,
				"pierce": 0,
				"infinite_pierce": false,
				"motion_type": m_type,
				"weapon_id": g.owner_id,
				"lifetime": g.node_f2[n_i],
				"scale": g.node_f3[n_i],
				"can_crit_split": false,
				"trigger_depth": cur_depth + 1,
				"tint": g.node_tint[n_i],
			})
			return true

		CompiledActionGraph.OpCode.APPLY_STATUS:
			var target_e: EnemyBase = ctx.get("enemy") as EnemyBase
			if target_e == null or not is_instance_valid(target_e) or player == null:
				return false
			var st_id: StringName = g.node_s0[n_i]
			if st_id == &"ace_burn":
				target_e.apply_ace_burn(player.stats.get_attack(), g.owner_id)
				return true
			return StatusTable.try_apply_named_status(
				target_e, st_id, g.node_f0[n_i], g.node_f1[n_i], g.owner_id, player.stats.get_attack()
			)

		CompiledActionGraph.OpCode.DEAL_AREA_DAMAGE:
			if wmgr == null or player == null:
				return false
			var center_p: Vector2 = ctx.get("world_pos", player.global_position) as Vector2
			var rad: float = g.node_f1[n_i]
			var raw_dmg: float = maxf(1.0, round(player.stats.get_attack() * g.node_f0[n_i]))
			var cands: Array[EnemyBase] = wmgr._collect_candidates_circle_ground(
				center_p, rad, false
			).duplicate()
			var landed_any: bool = false
			for enemy: EnemyBase in cands:
				if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
					continue
				if _try_consume_secondary_budget(1) <= 0:
					break
				var hctx := HitContext.new()
				hctx.attacker_player = player
				hctx.target_enemy = enemy
				hctx.weapon_id = g.owner_id
				hctx.phase_id = &"graph_aoe"
				hctx.raw_damage = raw_dmg
				hctx.is_crit = false
				hctx.suppress_crit_events = true
				hctx.bypass_front_block = true
				hctx.knockback = (enemy.global_position - center_p).normalized() * g.node_f2[n_i]
				hctx.hit_source_pos = center_p
				hctx.trigger_depth = cur_depth + 1
				CombatResolver.resolve_hit(hctx)
				landed_any = true
			return landed_any

		CompiledActionGraph.OpCode.STACK_ON_COUNTER:
			if player == null:
				return false
			var cnt_id: StringName = g.node_s0[n_i]
			var cur_cnt: int = get_counter(cnt_id)
			var step_v: int = maxi(1, g.node_i0[n_i])
			var max_st: int = maxi(1, g.node_i1[n_i])
			var target_stacks: int = mini(max_st, int(floorf(float(cur_cnt) / float(step_v))))
			var is_mid: bool = bool(ctx.get("is_midnight", player.stats.ace_midnight_active))
			var grants_mid: Array = g.node_grants_midnight[n_i] as Array
			if not grants_mid.is_empty():
				# Dynamic replaceable stack modifier (e.g. A08 normal vs post-midnight rates)
				var src_tag := StringName("graph_stack_" + String(g.owner_id) + "_" + str(n_i))
				player.stats.remove_modifiers_by_source(src_tag)
				var active_grants: Array = grants_mid if is_mid else (g.node_grants_normal[n_i] as Array)
				if target_stacks > 0:
					for gr_v: Variant in active_grants:
						if typeof(gr_v) == TYPE_DICTIONARY:
							var gr: Dictionary = gr_v as Dictionary
							var sid := StringName(str(gr.get("stat_id", "attack")))
							var op_st: int = StatBlock.parse_modifier_op(str(gr.get("op", "add_pct")))
							var per_v: float = float(gr.get("value", 0.0)) * float(target_stacks)
							player.stats.add_scoped_modifier(src_tag, sid, op_st, per_v)
				stack_arr[n_i] = target_stacks
				if cnt_id == &"star_cores_earned":
					player.stats.ace_a08_stacks = target_stacks
					player.stats.ace_midnight_active = is_mid
				player.refresh_stats_and_vitals(false)
				return true
			if target_stacks > stack_arr[n_i]:
				var delta_st: int = target_stacks - stack_arr[n_i]
				stack_arr[n_i] = target_stacks
				for gr_v2: Variant in (g.node_grants_normal[n_i] as Array):
					if typeof(gr_v2) == TYPE_DICTIONARY:
						var gr2: Dictionary = gr_v2 as Dictionary
						var sid2 := StringName(str(gr2.get("stat_id", "attack")))
						var op2: int = StatBlock.parse_modifier_op(str(gr2.get("op", "flat")))
						player.stats.apply_permanent_stat_modifier(
							g.owner_id, sid2, op2, float(gr2.get("value", 0.0)) * float(delta_st)
						)
				player.refresh_stats_and_vitals(false)
				if wmgr != null:
					wmgr._rebuild_orbit_visuals()
				return true
			return false

		CompiledActionGraph.OpCode.REDUCE_WEAPON_COOLDOWNS:
			if wmgr == null:
				return false
			var cut_sec: float = g.node_f0[n_i]
			wmgr.reduce_active_weapon_cooldowns(cut_sec)
			result["cooldown_reduced"] = true
			return true

		CompiledActionGraph.OpCode.REFUND_ENERGY:
			if player == null:
				return false
			player.add_energy(g.node_f0[n_i], true)
			if not g.node_text[n_i].is_empty():
				(result["floating_texts"] as Array).append({
					"text": g.node_text[n_i],
					"color": Color(0.98, 0.88, 0.45, 1.0),
				})
			return true

		CompiledActionGraph.OpCode.GRANT_REROLLS:
			result["rerolls_granted"] = int(result["rerolls_granted"]) + g.node_i0[n_i]
			return true

		CompiledActionGraph.OpCode.HEAL_PLAYER:
			if player == null:
				return false
			var hc_h: HealthComponent = player.get_health_component()
			if hc_h == null or hc_h.is_dead:
				return false
			var heal_v: float = g.node_f0[n_i] + hc_h.max_hp * g.node_f1[n_i]
			hc_h.heal(maxf(0.0, heal_v * player.midnight_sustain_mult))
			return true

		(
			CompiledActionGraph.OpCode.PLAY_VFX
		), (
			CompiledActionGraph.OpCode.PLAY_SFX
		), (
			CompiledActionGraph.OpCode.SCREEN_SHAKE
		):
			if _presentation_ops_in_frame >= MAX_PRESENTATION_OPS_PER_FRAME:
				return false
			_presentation_ops_in_frame += 1
			if op == CompiledActionGraph.OpCode.PLAY_SFX and not g.node_text[n_i].is_empty():
				AudioManager.play_sfx_named(g.node_text[n_i], "SFX_Weapon", 0.05, g.node_f0[n_i])
			elif op == CompiledActionGraph.OpCode.PLAY_VFX and wmgr != null:
				var vfx_pos: Vector2 = ctx.get(
					"world_pos", player.global_position if player != null else Vector2.ZERO
				) as Vector2
				wmgr.graph_vfx_requested.emit(g.node_s0[n_i], vfx_pos)
			elif op == CompiledActionGraph.OpCode.SCREEN_SHAKE and wmgr != null:
				wmgr.graph_shake_requested.emit(g.node_f0[n_i])
			return true

	return false
