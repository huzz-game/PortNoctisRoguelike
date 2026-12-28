class_name ActionGraphCompiler
extends RefCounted
## Load-time compiler converting declarative JSON/Dictionary Event-Action Graphs into
## `CompiledActionGraph` flat integer/float instruction arrays while enforcing anti-meltdown
## minimum ICD floors (`>= 0.10s` on high-frequency combat secondary spawners).

const DEFAULT_HIGH_FREQ_SPAWN_ICD_SEC: float = 0.10
const MIN_COOLDOWN_REDUCE_ICD_SEC: float = 0.25


static func parse_event_name(event_key: String) -> int:
	match event_key.strip_edges().to_lower():
		"on_acquire":
			return CompiledActionGraph.EventType.ON_ACQUIRE
		"on_fire":
			return CompiledActionGraph.EventType.ON_FIRE
		"on_hit":
			return CompiledActionGraph.EventType.ON_HIT
		"on_hit_blocked":
			return CompiledActionGraph.EventType.ON_HIT_BLOCKED
		"on_dot_tick":
			return CompiledActionGraph.EventType.ON_DOT_TICK
		"on_crit":
			return CompiledActionGraph.EventType.ON_CRIT
		"on_kill":
			return CompiledActionGraph.EventType.ON_KILL
		"on_elite_kill":
			return CompiledActionGraph.EventType.ON_ELITE_KILL
		"on_orb_cut":
			return CompiledActionGraph.EventType.ON_ORB_CUT
		"on_expire":
			return CompiledActionGraph.EventType.ON_EXPIRE
		"on_dash":
			return CompiledActionGraph.EventType.ON_DASH
		"on_overload", "on_overload_start":
			return CompiledActionGraph.EventType.ON_OVERLOAD_START
		"on_overload_end":
			return CompiledActionGraph.EventType.ON_OVERLOAD_END
		"on_shield_break":
			return CompiledActionGraph.EventType.ON_SHIELD_BREAK
		"on_level_up":
			return CompiledActionGraph.EventType.ON_LEVEL_UP
		"on_status_applied":
			return CompiledActionGraph.EventType.ON_STATUS_APPLIED
		"on_boss_phase":
			return CompiledActionGraph.EventType.ON_BOSS_PHASE
		"on_timer":
			return CompiledActionGraph.EventType.ON_TIMER
		"on_midnight":
			return CompiledActionGraph.EventType.ON_MIDNIGHT
		"on_counter_sync":
			return CompiledActionGraph.EventType.ON_COUNTER_SYNC
		_:
			return -1


static func parse_op_name(op_key: String) -> int:
	match op_key.strip_edges().to_lower():
		"spawn_split_projectiles":
			return CompiledActionGraph.OpCode.SPAWN_SPLIT_PROJECTILES
		"grant_shield":
			return CompiledActionGraph.OpCode.GRANT_SHIELD
		"spawn_counter_projectile":
			return CompiledActionGraph.OpCode.SPAWN_COUNTER_PROJECTILE
		"apply_status":
			return CompiledActionGraph.OpCode.APPLY_STATUS
		"deal_area_damage":
			return CompiledActionGraph.OpCode.DEAL_AREA_DAMAGE
		"stack_on_counter":
			return CompiledActionGraph.OpCode.STACK_ON_COUNTER
		"reduce_weapon_cooldowns":
			return CompiledActionGraph.OpCode.REDUCE_WEAPON_COOLDOWNS
		"refund_energy":
			return CompiledActionGraph.OpCode.REFUND_ENERGY
		"grant_rerolls":
			return CompiledActionGraph.OpCode.GRANT_REROLLS
		"heal_player":
			return CompiledActionGraph.OpCode.HEAL_PLAYER
		"play_vfx":
			return CompiledActionGraph.OpCode.PLAY_VFX
		"play_sfx":
			return CompiledActionGraph.OpCode.PLAY_SFX
		"screen_shake":
			return CompiledActionGraph.OpCode.SCREEN_SHAKE
		_:
			return CompiledActionGraph.OpCode.NOP


static func _is_high_freq_event(evt: int) -> bool:
	return (
		evt == CompiledActionGraph.EventType.ON_HIT
		or evt == CompiledActionGraph.EventType.ON_CRIT
		or evt == CompiledActionGraph.EventType.ON_DOT_TICK
		or evt == CompiledActionGraph.EventType.ON_ORB_CUT
		or evt == CompiledActionGraph.EventType.ON_STATUS_APPLIED
		or evt == CompiledActionGraph.EventType.ON_HIT_BLOCKED
	)


static func _is_secondary_spawner_op(op: int) -> bool:
	return (
		op == CompiledActionGraph.OpCode.SPAWN_SPLIT_PROJECTILES
		or op == CompiledActionGraph.OpCode.SPAWN_COUNTER_PROJECTILE
		or op == CompiledActionGraph.OpCode.DEAL_AREA_DAMAGE
	)


static func _parse_color(raw: Variant) -> Color:
	if raw is Color:
		return raw as Color
	if raw is Array:
		var arr: Array = raw as Array
		if arr.size() >= 4:
			return Color(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))
		if arr.size() == 3:
			return Color(float(arr[0]), float(arr[1]), float(arr[2]), 1.0)
	return Color(1.0, 0.92, 0.56, 0.95)


static func compile_graph(owner_id: StringName, raw_graph: Dictionary) -> CompiledActionGraph:
	var g := CompiledActionGraph.new()
	g.owner_id = owner_id
	if raw_graph.is_empty():
		return g

	for k_raw: Variant in raw_graph.keys():
		var evt: int = parse_event_name(str(k_raw))
		if evt < 0:
			continue
		var actions_var: Variant = raw_graph[k_raw]
		var action_list: Array = []
		if typeof(actions_var) == TYPE_ARRAY:
			action_list = actions_var as Array
		elif typeof(actions_var) == TYPE_DICTIONARY:
			action_list = [actions_var]
		for item_v: Variant in action_list:
			if typeof(item_v) != TYPE_DICTIONARY:
				continue
			var item: Dictionary = item_v as Dictionary
			var op: int = parse_op_name(str(item.get("op", "")))
			if op == CompiledActionGraph.OpCode.NOP:
				continue

			var raw_icd: float = float(item.get("icd", -1.0))
			var eff_icd: float = maxf(0.0, raw_icd)
			# Anti-meltdown guardrail #1: mandatory >= 0.10s ICD on high-freq secondary hit/projectile
			# spawners!
			if _is_high_freq_event(evt) and _is_secondary_spawner_op(op):
				eff_icd = maxf(eff_icd, DEFAULT_HIGH_FREQ_SPAWN_ICD_SEC)
			elif op == CompiledActionGraph.OpCode.REDUCE_WEAPON_COOLDOWNS:
				eff_icd = maxf(eff_icd, MIN_COOLDOWN_REDUCE_ICD_SEC)

			var flags: int = 0
			if bool(item.get("require_split_flag", false)):
				flags |= CompiledActionGraph.FLAG_REQUIRE_SPLIT_ELIGIBLE
			if bool(item.get("exclude_self_owner", false)):
				flags |= CompiledActionGraph.FLAG_EXCLUDE_SELF_OWNER
			if bool(item.get("scale_midnight", false)):
				flags |= CompiledActionGraph.FLAG_SCALE_MIDNIGHT_SUSTAIN
			if str(item.get("motion", "straight")).strip_edges().to_lower() == "homing":
				flags |= CompiledActionGraph.FLAG_HOMING_MOTION
			if bool(item.get("allow_overshield", false)):
				flags |= CompiledActionGraph.FLAG_ALLOW_OVERSHIELD

			var f0: float = 0.0
			var f1: float = 0.0
			var f2: float = 0.0
			var f3: float = 0.0
			var i0: int = 0
			var i1: int = 0
			var s0: StringName = &""
			var s1: StringName = &""
			var txt: String = str(item.get("floating_text", ""))
			var tint: Color = _parse_color(item.get("tint", null))
			var grants_n: Array = []
			var grants_m: Array = []

			match op:
				CompiledActionGraph.OpCode.SPAWN_SPLIT_PROJECTILES:
					i0 = maxi(1, int(item.get("count", 2)))
					f0 = float(item.get("dmg_ratio", 0.45))
					f1 = float(item.get("spread_rad", 0.42))
					f2 = float(item.get("lifetime", 0.90))
					f3 = float(item.get("scale", 0.78))
				CompiledActionGraph.OpCode.GRANT_SHIELD:
					f0 = float(item.get("amount", 3.0))
					f1 = float(item.get("overshield_cap", 24.0))
				CompiledActionGraph.OpCode.SPAWN_COUNTER_PROJECTILE:
					f0 = float(item.get("atk_mult", 0.65))
					f1 = float(item.get("speed", 560.0))
					f2 = float(item.get("lifetime", 1.40))
					f3 = float(item.get("scale", 0.90))
				CompiledActionGraph.OpCode.APPLY_STATUS:
					s0 = StringName(str(item.get("status_id", "")))
					f0 = float(item.get("duration", 3.0))
					f1 = float(item.get("magnitude", 0.18))
				CompiledActionGraph.OpCode.DEAL_AREA_DAMAGE:
					f0 = float(item.get("atk_mult", 0.50))
					f1 = float(item.get("radius", 64.0))
					f2 = float(item.get("knockback", 40.0))
				CompiledActionGraph.OpCode.STACK_ON_COUNTER:
					s0 = StringName(str(item.get("counter", "")))
					i0 = maxi(1, int(item.get("step", 1)))
					i1 = maxi(1, int(item.get("max_stacks", 8)))
					if typeof(item.get("grants")) == TYPE_ARRAY:
						grants_n = (item["grants"] as Array).duplicate(true)
					elif typeof(item.get("grants_normal")) == TYPE_ARRAY:
						grants_n = (item["grants_normal"] as Array).duplicate(true)
					if typeof(item.get("grants_midnight")) == TYPE_ARRAY:
						grants_m = (item["grants_midnight"] as Array).duplicate(true)
				CompiledActionGraph.OpCode.REDUCE_WEAPON_COOLDOWNS:
					f0 = clampf(float(item.get("amount", 1.0)), 0.05, 4.0)
				CompiledActionGraph.OpCode.REFUND_ENERGY:
					f0 = clampf(float(item.get("amount", 0.85)), 0.05, 3.0)
				CompiledActionGraph.OpCode.GRANT_REROLLS:
					i0 = maxi(1, int(item.get("amount", 1)))
				CompiledActionGraph.OpCode.HEAL_PLAYER:
					f0 = float(item.get("amount", 5.0))
					f1 = float(item.get("pct_max_hp", 0.0))
				CompiledActionGraph.OpCode.PLAY_VFX:
					s0 = StringName(str(item.get("vfx_kind", "warm_burst")))
				CompiledActionGraph.OpCode.PLAY_SFX:
					txt = str(item.get("sfx_key", "fire_bolt"))
					f0 = clampf(
						float(item.get("volume_db", -5.0)), AudioSpec.MIN_VOLUME_DB, AudioSpec.MAX_VOLUME_DB
					)
				CompiledActionGraph.OpCode.SCREEN_SHAKE:
					f0 = clampf(float(item.get("trauma", 0.08)), 0.0, 0.35)

			g.node_event.append(evt)
			g.node_op.append(op)
			g.node_icd_sec.append(eff_icd)
			g.node_flags.append(flags)
			g.node_f0.append(f0)
			g.node_f1.append(f1)
			g.node_f2.append(f2)
			g.node_f3.append(f3)
			g.node_i0.append(i0)
			g.node_i1.append(i1)
			g.node_s0.append(s0)
			g.node_s1.append(s1)
			g.node_text.append(txt)
			g.node_tint.append(tint)
			g.node_grants_normal.append(grants_n)
			g.node_grants_midnight.append(grants_m)
			g.node_count += 1
	return g
