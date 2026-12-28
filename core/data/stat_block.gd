class_name StatBlock
extends RefCounted
## Exact 18-attribute + custom Mod stat calculator with scoped/conditional modifiers,
## bounded-probability `POST_CAP_MORE` protection, monotonic crit-overflow anchor
## (`min(effective_cap, CRIT_CAP)`), and topological conversion support.

const CRIT_CAP: float = PlayerBalance.CRIT_CAP
const CRIT_OVERFLOW_MULT: float = PlayerBalance.CRIT_OVERFLOW_MULT
const DODGE_CAP: float = PlayerBalance.DODGE_CAP
const CDR_CAP: float = PlayerBalance.CDR_CAP
const ATTACK_SPEED_CAP: float = PlayerBalance.ATTACK_SPEED_CAP
const SKILL_AREA_CAP: float = PlayerBalance.SKILL_AREA_CAP
const DURATION_MULT_CAP: float = PlayerBalance.DURATION_MULT_CAP
const MOVE_SPEED_BONUS_CAP: float = PlayerBalance.MOVE_SPEED_BONUS_CAP
const LIGHT_RADIUS_MULT_CAP: float = PlayerBalance.LIGHT_RADIUS_MULT_CAP
const PICKUP_RADIUS_MULT_CAP: float = PlayerBalance.PICKUP_RADIUS_MULT_CAP

var level: int = 1

# Base defaults (Yao baseline; overridden from CharacterData)
var base_max_hp: float = PlayerBalance.DEFAULT_BASE_MAX_HP
var base_attack: float = PlayerBalance.DEFAULT_BASE_ATTACK
var base_armor: float = PlayerBalance.DEFAULT_BASE_ARMOR
var base_move_speed: float = PlayerBalance.DEFAULT_BASE_MOVE_SPEED
var base_light_radius: float = PlayerBalance.DEFAULT_BASE_LIGHT_RADIUS
var base_pickup_radius: float = PlayerBalance.DEFAULT_BASE_PICKUP_RADIUS

# Flat & multiplicative bonuses from meta enchants, wicks, buffs, overload
var bonus_max_hp: float = 0.0
var bonus_attack_flat: float = 0.0
var bonus_attack_pct: float = 0.0
var bonus_armor: float = 0.0
var bonus_attack_speed: float = 0.0
var bonus_crit_chance: float = 0.0
var bonus_crit_damage: float = 0.0
var bonus_extra_projectiles: int = 0
var bonus_pierce: int = 0
var bonus_skill_area: float = 0.0
var bonus_duration_pct: float = 0.0
var bonus_max_shield: float = 0.0
var bonus_move_speed_pct: float = 0.0
var bonus_dodge: float = 0.0
var bonus_hp_regen: float = 0.0
var bonus_cdr: float = 0.0
var bonus_light_radius_pct: float = 0.0
var bonus_charge_rate: float = 0.0
var bonus_pickup_radius_pct: float = 0.0
var bonus_shard_xp_mult: float = 0.0

# Temporary overload multipliers (Q 燃夜超载)
var overload_attack_speed_mult: float = 1.0
var overload_light_radius_mult: float = 1.0

# Instance cap overrides & T3 Ace Seal / Mod runtime state flags
var crit_overflow_mult: float = CRIT_OVERFLOW_MULT
var cdr_cap: float = CDR_CAP
var duration_mult_cap: float = DURATION_MULT_CAP
var is_shield_active: bool = false
var ace_shield_atk_spd_bonus: float = 0.0
var ace_elite_boss_dmg_bonus: float = 0.0
var ace_overload_guaranteed_crit: bool = false
var ace_a08_enabled: bool = false
var ace_a08_stacks: int = 0
var ace_midnight_active: bool = false

# Declarative scoped/conditional modifiers & custom Mod stat channels
var _modifiers: Array[Dictionary] = []
var _custom_base_values: Dictionary = {}
var _runtime_counters: Dictionary = {}
var _eval_depth: int = 0
var _eval_memo: Dictionary = {}
var _eval_visiting: Dictionary = {}


func clear_modifiers() -> void:
	_modifiers.clear()
	_custom_base_values.clear()
	_runtime_counters.clear()
	_eval_memo.clear()
	_eval_visiting.clear()
	_eval_depth = 0


func set_runtime_counter(counter_id: StringName, count: int) -> void:
	_runtime_counters[counter_id] = maxi(0, count)


func get_runtime_counter(counter_id: StringName) -> int:
	return int(_runtime_counters.get(counter_id, 0))


func set_custom_stat_base(stat_id: StringName, base_val: float) -> void:
	_custom_base_values[stat_id] = base_val


static func parse_modifier_op(op_raw: Variant) -> int:
	if typeof(op_raw) == TYPE_INT:
		return int(op_raw)
	match str(op_raw).strip_edges().to_lower():
		"flat":
			return StatRegistry.StageOp.FLAT
		"add_pct":
			return StatRegistry.StageOp.ADD_PCT
		"more":
			return StatRegistry.StageOp.MORE
		"cap_add":
			return StatRegistry.StageOp.CAP_ADD
		"post_cap_more":
			return StatRegistry.StageOp.POST_CAP_MORE
		_:
			return StatRegistry.StageOp.ADD_PCT


func apply_permanent_stat_modifier(
	source_id: StringName,
	stat_id: StringName,
	op: int,
	value: float,
	scope_tags: PackedInt64Array = PackedInt64Array(),
	condition_id: StringName = &""
) -> void:
	if stat_id == &"":
		return
	if not TagRegistry.bitset_is_empty(scope_tags) or condition_id != &"":
		add_scoped_modifier(source_id, stat_id, op, value, scope_tags, condition_id)
		return
	if op == StatRegistry.StageOp.MORE or op == StatRegistry.StageOp.POST_CAP_MORE:
		add_scoped_modifier(source_id, stat_id, op, value)
		return
	if op == StatRegistry.StageOp.CAP_ADD:
		match stat_id:
			&"cdr":
				cdr_cap = clampf(cdr_cap + value, 0.0, StatRegistry.get_absolute_ceiling(&"cdr"))
			&"duration_mult":
				duration_mult_cap = maxf(0.5, duration_mult_cap + value)
			&"crit_overflow_mult":
				crit_overflow_mult = maxf(0.0, crit_overflow_mult + value)
			_:
				add_scoped_modifier(source_id, stat_id, op, value)
		return
	match stat_id:
		&"max_hp":
			if op == StatRegistry.StageOp.FLAT:
				bonus_max_hp += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"attack":
			if op == StatRegistry.StageOp.FLAT:
				bonus_attack_flat += value
			elif op == StatRegistry.StageOp.ADD_PCT:
				bonus_attack_pct += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"armor":
			if op == StatRegistry.StageOp.FLAT:
				bonus_armor += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"attack_speed":
			if op == StatRegistry.StageOp.ADD_PCT or op == StatRegistry.StageOp.FLAT:
				bonus_attack_speed += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"crit_chance":
			if op == StatRegistry.StageOp.ADD_PCT or op == StatRegistry.StageOp.FLAT:
				bonus_crit_chance += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"crit_damage":
			if op == StatRegistry.StageOp.ADD_PCT or op == StatRegistry.StageOp.FLAT:
				bonus_crit_damage += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"crit_overflow_mult":
			if op == StatRegistry.StageOp.ADD_PCT or op == StatRegistry.StageOp.FLAT:
				crit_overflow_mult += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"extra_projectiles":
			if op == StatRegistry.StageOp.FLAT or op == StatRegistry.StageOp.ADD_PCT:
				bonus_extra_projectiles += int(round(value))
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"pierce":
			if op == StatRegistry.StageOp.FLAT or op == StatRegistry.StageOp.ADD_PCT:
				bonus_pierce += int(round(value))
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"skill_area":
			if op == StatRegistry.StageOp.ADD_PCT or op == StatRegistry.StageOp.FLAT:
				bonus_skill_area += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"duration_mult":
			if op == StatRegistry.StageOp.ADD_PCT or op == StatRegistry.StageOp.FLAT:
				bonus_duration_pct += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"max_shield":
			if op == StatRegistry.StageOp.FLAT:
				bonus_max_shield += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"move_speed":
			if op == StatRegistry.StageOp.ADD_PCT:
				bonus_move_speed_pct += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"dodge":
			if op == StatRegistry.StageOp.ADD_PCT or op == StatRegistry.StageOp.FLAT:
				bonus_dodge += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"hp_regen":
			if op == StatRegistry.StageOp.FLAT:
				bonus_hp_regen += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"cdr":
			if op == StatRegistry.StageOp.ADD_PCT or op == StatRegistry.StageOp.FLAT:
				bonus_cdr += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"light_radius":
			if op == StatRegistry.StageOp.ADD_PCT:
				bonus_light_radius_pct += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"charge_rate":
			if op == StatRegistry.StageOp.ADD_PCT or op == StatRegistry.StageOp.FLAT:
				bonus_charge_rate += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"pickup_radius":
			if op == StatRegistry.StageOp.ADD_PCT:
				bonus_pickup_radius_pct += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"shard_xp_mult":
			if op == StatRegistry.StageOp.ADD_PCT or op == StatRegistry.StageOp.FLAT:
				bonus_shard_xp_mult += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		&"elite_boss_vuln":
			if op == StatRegistry.StageOp.ADD_PCT or op == StatRegistry.StageOp.FLAT:
				ace_elite_boss_dmg_bonus += value
			else:
				add_scoped_modifier(source_id, stat_id, op, value)
		_:
			add_scoped_modifier(source_id, stat_id, op, value)


func add_scoped_modifier(
	source_id: StringName,
	stat_id: StringName,
	op: int,
	value: float,
	scope_tags: PackedInt64Array = PackedInt64Array(),
	condition_id: StringName = &""
) -> bool:
	## Registers a scoped/conditional stat modifier. Rejects POST_CAP_MORE on bounded stats!
	if stat_id == &"" or not StatRegistry.is_stage_allowed(stat_id, op):
		return false
	_modifiers.append({
		"source_id": source_id,
		"stat_id": stat_id,
		"op": op,
		"value": value,
		"scope_tags": scope_tags,
		"condition_id": condition_id,
	})
	return true


func remove_modifiers_by_source(source_id: StringName) -> void:
	var idx: int = _modifiers.size() - 1
	while idx >= 0:
		if (_modifiers[idx]["source_id"] as StringName) == source_id:
			_modifiers.remove_at(idx)
		idx -= 1


func _is_condition_met(cond_id: StringName) -> bool:
	if cond_id == &"":
		return true
	if cond_id == &"while_shielded":
		return is_shield_active
	if cond_id == &"while_overload":
		return overload_attack_speed_mult > 1.05
	if cond_id == &"while_midnight":
		return ace_midnight_active
	return false


func _accumulate_stage_mods(
	stat_id: StringName,
	context_tags: PackedInt64Array = PackedInt64Array()
) -> Dictionary:
	var flat_sum: float = 0.0
	var add_pct_sum: float = 0.0
	var more_prod: float = 1.0
	var cap_add_sum: float = 0.0
	var post_cap_more_prod: float = 1.0
	var inc_convs: Array = StatRegistry.get_incoming_conversions(stat_id)
	if _modifiers.is_empty() and inc_convs.is_empty():
		return {
			"flat": 0.0,
			"add_pct": 0.0,
			"more": 1.0,
			"cap_add": 0.0,
			"post_cap_more": 1.0,
		}
	var is_root_eval: bool = (_eval_depth == 0)
	if is_root_eval:
		_eval_memo.clear()
		_eval_visiting.clear()
	_eval_depth += 1

	var has_ctx: bool = not TagRegistry.bitset_is_empty(context_tags)
	for m: Dictionary in _modifiers:
		if (m["stat_id"] as StringName) != stat_id:
			continue
		if not _is_condition_met(m["condition_id"] as StringName):
			continue
		var req_scope: PackedInt64Array = m["scope_tags"] as PackedInt64Array
		if not TagRegistry.bitset_is_empty(req_scope):
			if not has_ctx or not TagRegistry.bitset_has_any(context_tags, req_scope):
				continue
		var op: int = int(m["op"])
		var val: float = float(m["value"])
		match op:
			StatRegistry.StageOp.FLAT:
				flat_sum += val
			StatRegistry.StageOp.ADD_PCT:
				add_pct_sum += val
			StatRegistry.StageOp.MORE:
				more_prod *= maxf(0.0, 1.0 + val)
			StatRegistry.StageOp.CAP_ADD:
				cap_add_sum += val
			StatRegistry.StageOp.POST_CAP_MORE:
				if StatRegistry.is_stage_allowed(stat_id, op):
					post_cap_more_prod *= maxf(0.0, 1.0 + val)

	if not inc_convs.is_empty() and not _eval_visiting.has(stat_id):
		_eval_visiting[stat_id] = true
		for conv_v: Variant in inc_convs:
			var conv: Dictionary = conv_v as Dictionary
			var src_id: StringName = conv["from"] as StringName
			if src_id == &"" or src_id == stat_id or _eval_visiting.has(src_id):
				continue
			var src_val: float = 0.0
			if _eval_memo.has(src_id):
				src_val = float(_eval_memo[src_id])
			else:
				src_val = get_stat_value(src_id, context_tags)
				_eval_memo[src_id] = src_val
			var conv_val: float = src_val * float(conv["ratio"])
			if absf(conv_val) <= 0.000001:
				continue
			var cop: int = int(conv["op"])
			match cop:
				StatRegistry.StageOp.FLAT:
					flat_sum += conv_val
				StatRegistry.StageOp.ADD_PCT:
					add_pct_sum += conv_val
				StatRegistry.StageOp.MORE:
					more_prod *= maxf(0.0, 1.0 + conv_val)
				StatRegistry.StageOp.CAP_ADD:
					cap_add_sum += conv_val
				StatRegistry.StageOp.POST_CAP_MORE:
					if StatRegistry.is_stage_allowed(stat_id, cop):
						post_cap_more_prod *= maxf(0.0, 1.0 + conv_val)
		_eval_visiting.erase(stat_id)

	_eval_depth = maxi(0, _eval_depth - 1)
	if _eval_depth == 0:
		_eval_memo.clear()
		_eval_visiting.clear()
	return {
		"flat": flat_sum,
		"add_pct": add_pct_sum,
		"more": more_prod,
		"cap_add": cap_add_sum,
		"post_cap_more": post_cap_more_prod,
	}


func get_stat_value(
	stat_id: StringName, context_tags: PackedInt64Array = PackedInt64Array()
) -> float:
	match stat_id:
		&"max_hp":
			return get_max_hp()
		&"attack":
			return get_attack(context_tags)
		&"armor":
			return get_armor()
		&"attack_speed":
			return get_attack_speed(context_tags)
		&"crit_chance":
			return get_crit_chance(context_tags)
		&"crit_damage":
			return get_crit_damage(context_tags)
		&"extra_projectiles":
			return float(get_extra_projectiles(context_tags))
		&"pierce":
			return float(get_pierce(context_tags))
		&"skill_area":
			return get_skill_area(context_tags)
		&"duration_mult":
			return get_duration_mult(context_tags)
		&"max_shield":
			return get_max_shield()
		&"move_speed":
			return get_move_speed()
		&"dodge":
			return get_dodge()
		&"hp_regen":
			return get_hp_regen()
		&"cdr":
			return get_cdr(context_tags)
		&"light_radius":
			return get_light_radius()
		&"charge_rate":
			return get_charge_rate()
		&"pickup_radius":
			return get_pickup_radius()
		&"shard_xp_mult":
			return get_shard_xp_mult()
		_:
			return get_custom_stat(stat_id, context_tags)


func configure_from_character(data: CharacterData) -> void:
	if data == null:
		return
	base_max_hp = maxf(1.0, data.base_max_hp)
	base_attack = maxf(1.0, data.base_attack)
	base_armor = maxf(0.0, data.base_armor)
	base_move_speed = data.base_move_speed
	base_light_radius = data.base_light_radius
	for sm: Dictionary in data.starting_stat_modifiers:
		var raw_sid: String = str(sm.get("stat_id", sm.get("stat", ""))).strip_edges()
		if raw_sid == "magnet_radius":
			raw_sid = "pickup_radius"
		elif raw_sid == "cooldown_reduction":
			raw_sid = "cdr"
		var sid: StringName = StringName(raw_sid)
		if sid != &"":
			var raw_op: Variant = sm.get("op", "add_pct")
			if typeof(raw_op) == TYPE_STRING and str(raw_op).strip_edges().to_lower() == "pct":
				raw_op = "add_pct"
			var op: int = parse_modifier_op(raw_op)
			var sc_arr: Array = sm.get("scope_tags", []) as Array if typeof(
				sm.get("scope_tags")
			) == TYPE_ARRAY else []
			var sc_bits: PackedInt64Array = TagRegistry.make_bitset(sc_arr)
			var cond_id := StringName(str(sm.get("condition_id", "")))
			apply_permanent_stat_modifier(
				data.character_id, sid, op, float(sm.get("value", 0.0)), sc_bits, cond_id
			)


func apply_meta_enchants(meta_dict: Dictionary) -> void:
	var enchants: Dictionary = meta_dict.get("enchant_levels", {}) as Dictionary
	bonus_max_hp += _meta_enchant_val(enchants, "star_hp")
	bonus_max_shield += _meta_enchant_val(enchants, "star_shield")
	bonus_move_speed_pct += _meta_enchant_val(enchants, "star_speed")
	bonus_hp_regen += _meta_enchant_val(enchants, "star_regen")
	bonus_attack_flat += _meta_enchant_val(enchants, "star_attack")
	bonus_attack_speed += _meta_enchant_val(enchants, "star_atk_spd")
	bonus_crit_chance += _meta_enchant_val(enchants, "star_crit")
	bonus_skill_area += _meta_enchant_val(enchants, "star_area")
	bonus_charge_rate += _meta_enchant_val(enchants, "star_charge")
	bonus_pickup_radius_pct += _meta_enchant_val(enchants, "star_pickup")
	bonus_armor += _meta_enchant_val(enchants, "star_def")
	bonus_crit_damage += _meta_enchant_val(enchants, "star_crit_dmg")
	bonus_shard_xp_mult += _meta_enchant_val(enchants, "star_xp")

	# Apply Page-2+ Mod MetaUpgradeDef entries (official IDs stay on Page 1 via _meta_enchant_val ->
	# zero double-stacking)
	for up_spec: Dictionary in ContentRegistry.get_mod_meta_upgrades():
		var uid: String = String(up_spec.get("id", ""))
		var lvl: int = clampi(int(enchants.get(uid, 0)), 0, int(up_spec.get("max_lvl", 5)))
		if lvl <= 0:
			continue
		var total_v: float = float(lvl) * float(up_spec.get("per_lvl", 0.0))
		var target_stat: StringName = StringName(str(up_spec.get("stat_id", "attack")))
		var op: int = parse_modifier_op(up_spec.get("op", StatRegistry.StageOp.ADD_PCT))
		var scope_arr: Array = up_spec.get("scope_tags", []) as Array if typeof(
			up_spec.get("scope_tags")
		) == TYPE_ARRAY else []
		var scope_bits: PackedInt64Array = TagRegistry.make_bitset(scope_arr)
		add_scoped_modifier(StringName("meta_" + uid), target_stat, op, total_v, scope_bits)


func _meta_enchant_val(enchants: Dictionary, node_id: String) -> float:
	var reg_cfg: Dictionary = ContentRegistry.get_meta_upgrade(StringName(node_id))
	if not reg_cfg.is_empty():
		var r_lvl: int = clampi(int(enchants.get(node_id, 0)), 0, int(reg_cfg.get("max_lvl", 0)))
		return float(r_lvl) * float(reg_cfg.get("per_lvl", 0.0))
	if not DraftEconomyBalance.META_ENCHANTS.has(node_id):
		return 0.0
	var cfg: Dictionary = DraftEconomyBalance.META_ENCHANTS[node_id] as Dictionary
	var lvl: int = clampi(int(enchants.get(node_id, 0)), 0, int(cfg.get("max_lvl", 0)))
	return float(lvl) * float(cfg.get("per_lvl", 0.0))


func get_max_hp() -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"max_hp")
	var raw: float = (
		base_max_hp
		+ float(level - 1) * PlayerBalance.HP_PER_LEVEL
		+ bonus_max_hp
		+ float(sm["flat"])
	)
	return maxf(
		1.0, raw * (1.0 + float(sm["add_pct"])) * float(sm["more"]) * float(sm["post_cap_more"])
	)


func get_attack(context_tags: PackedInt64Array = PackedInt64Array()) -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"attack", context_tags)
	var raw: float = base_attack + float(level - 1) * PlayerBalance.ATTACK_PER_LEVEL
	var a08_dmg: float = 0.0
	if ace_a08_enabled and ace_a08_stacks > 0:
		var per_stack: float = (
			WickBalance.ACE_A08_MIDNIGHT_DMG_PER_STACK
			if ace_midnight_active
			else WickBalance.ACE_A08_DMG_PER_STACK
		)
		a08_dmg = float(mini(ace_a08_stacks, WickBalance.ACE_A08_MAX_STACKS)) * per_stack
	var total_atk: float = raw * (
		1.0
		+ bonus_attack_pct
		+ a08_dmg
		+ float(sm["add_pct"])
	) + bonus_attack_flat + float(sm["flat"])
	return maxf(1.0, total_atk * float(sm["more"]) * float(sm["post_cap_more"]))


func get_armor() -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"armor")
	return (
		base_armor
		+ float(level - 1) * PlayerBalance.ARMOR_PER_LEVEL
		+ bonus_armor
		+ float(sm["flat"])
	) * (1.0 + float(sm["add_pct"])) * float(sm["more"])


func get_damage_taken_multiplier() -> float:
	return PlayerBalance.ARMOR_CURVE_CONSTANT / (
		PlayerBalance.ARMOR_CURVE_CONSTANT
		+ maxf(0.0, get_armor())
	)


func get_attack_speed(context_tags: PackedInt64Array = PackedInt64Array()) -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"attack_speed", context_tags)
	var shield_spd: float = ace_shield_atk_spd_bonus if is_shield_active else 0.0
	var eff_cap: float = ATTACK_SPEED_CAP + float(sm["cap_add"])
	var val: float = clampf(
		(
			1.0
			+ bonus_attack_speed
			+ shield_spd
			+ float(sm["add_pct"])
			+ float(sm["flat"])
		) * overload_attack_speed_mult * float(sm["more"]),
		0.25, eff_cap
	)
	return val * float(sm["post_cap_more"])


func get_raw_crit_chance(context_tags: PackedInt64Array = PackedInt64Array()) -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"crit_chance", context_tags)
	return (
		PlayerBalance.BASE_CRIT_CHANCE
		+ bonus_crit_chance
		+ float(sm["flat"])
		+ float(sm["add_pct"])
	) * float(sm["more"])


func get_effective_crit_cap(context_tags: PackedInt64Array = PackedInt64Array()) -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"crit_chance", context_tags)
	return clampf(
		CRIT_CAP + float(sm["cap_add"]), 0.0, StatRegistry.get_absolute_ceiling(&"crit_chance")
	)


func get_crit_chance(context_tags: PackedInt64Array = PackedInt64Array()) -> float:
	return clampf(get_raw_crit_chance(context_tags), 0.0, get_effective_crit_cap(context_tags))


func get_crit_damage(context_tags: PackedInt64Array = PackedInt64Array()) -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"crit_damage", context_tags)
	var sm_ov: Dictionary = _accumulate_stage_mods(&"crit_overflow_mult", context_tags)
	var eff_ov_mult: float = maxf(
		0.0,
		(
			crit_overflow_mult
			+ float(sm_ov["flat"])
			+ float(sm_ov["add_pct"])
		) * float(sm_ov["more"]) * float(sm_ov["post_cap_more"])
	)
	var raw_crit: float = get_raw_crit_chance(context_tags)
	var eff_cap: float = get_effective_crit_cap(context_tags)
	# Monotonic anchor: overflow threshold stays anchored at min(effective_cap, CRIT_CAP 0.85)
	# so raising crit_cap via cap_add NEVER lowers expected crit DPS under A01 (1:2.4 overflow)!
	var overflow_anchor: float = minf(eff_cap, CRIT_CAP)
	var overflow: float = maxf(0.0, raw_crit - overflow_anchor)
	var base_cd: float = (
		PlayerBalance.BASE_CRIT_DAMAGE
		+ bonus_crit_damage
		+ float(sm["flat"])
		+ float(sm["add_pct"])
		+ overflow * eff_ov_mult
	)
	return maxf(1.0, base_cd * float(sm["more"]) * float(sm["post_cap_more"]))


func get_extra_projectiles(context_tags: PackedInt64Array = PackedInt64Array()) -> int:
	var sm: Dictionary = _accumulate_stage_mods(&"extra_projectiles", context_tags)
	var eff_cap: int = PlayerBalance.EXTRA_PROJECTILES_CAP + int(round(float(sm["cap_add"])))
	var raw_cnt: float = (
		float(bonus_extra_projectiles)
		+ float(sm["flat"])
		+ float(sm["add_pct"])
	) * float(sm["more"])
	var clamped_cnt: float = clampf(raw_cnt, 0.0, float(eff_cap)) * float(sm["post_cap_more"])
	return maxi(0, int(round(clamped_cnt)))


func get_pierce(context_tags: PackedInt64Array = PackedInt64Array()) -> int:
	var sm: Dictionary = _accumulate_stage_mods(&"pierce", context_tags)
	var eff_cap: int = 99 + int(round(float(sm["cap_add"])))
	var raw_p: float = (
		float(bonus_pierce)
		+ float(sm["flat"])
		+ float(sm["add_pct"])
	) * float(sm["more"])
	var clamped_p: float = clampf(raw_p, 0.0, float(eff_cap)) * float(sm["post_cap_more"])
	return maxi(0, int(round(clamped_p)))


func get_effective_area_cap(context_tags: PackedInt64Array = PackedInt64Array()) -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"skill_area", context_tags)
	return SKILL_AREA_CAP + float(sm["cap_add"])


func get_skill_area(context_tags: PackedInt64Array = PackedInt64Array()) -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"skill_area", context_tags)
	var eff_cap: float = SKILL_AREA_CAP + float(sm["cap_add"])
	return clampf(
		(1.0 + bonus_skill_area + float(sm["add_pct"]) + float(sm["flat"])) * float(sm["more"]), 0.5,
		eff_cap
	) * float(sm["post_cap_more"])


func get_duration_mult(context_tags: PackedInt64Array = PackedInt64Array()) -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"duration_mult", context_tags)
	var eff_cap: float = duration_mult_cap + float(sm["cap_add"])
	return clampf(
		(1.0 + bonus_duration_pct + float(sm["add_pct"]) + float(sm["flat"])) * float(sm["more"]), 0.5,
		eff_cap
	) * float(sm["post_cap_more"])


func get_max_shield() -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"max_shield")
	return maxf(
		0.0, (bonus_max_shield + float(sm["flat"])) * (1.0 + float(sm["add_pct"])) * float(sm["more"])
	)


func get_move_speed() -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"move_speed")
	var a08_spd: float = 0.0
	if ace_a08_enabled and ace_a08_stacks > 0:
		var per_spd: float = (
			WickBalance.ACE_A08_MIDNIGHT_SPEED_PER_STACK
			if ace_midnight_active
			else WickBalance.ACE_A08_SPEED_PER_STACK
		)
		a08_spd = float(mini(ace_a08_stacks, WickBalance.ACE_A08_MAX_STACKS)) * per_spd
	var eff_cap: float = MOVE_SPEED_BONUS_CAP + float(sm["cap_add"])
	var mult: float = 1.0 + clampf(
		bonus_move_speed_pct + a08_spd + float(sm["add_pct"]), -0.5, eff_cap
	)
	return (
		base_move_speed
		+ float(sm["flat"])
	) * mult * float(sm["more"]) * float(sm["post_cap_more"])


func get_dodge() -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"dodge")
	var eff_cap: float = clampf(
		DODGE_CAP + float(sm["cap_add"]), 0.0, StatRegistry.get_absolute_ceiling(&"dodge")
	)
	return clampf(
		(bonus_dodge + float(sm["flat"]) + float(sm["add_pct"])) * float(sm["more"]), 0.0, eff_cap
	)


func get_hp_regen() -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"hp_regen")
	return maxf(
		0.0, (bonus_hp_regen + float(sm["flat"])) * (1.0 + float(sm["add_pct"])) * float(sm["more"])
	)


func get_effective_cdr_cap(context_tags: PackedInt64Array = PackedInt64Array()) -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"cdr", context_tags)
	return clampf(cdr_cap + float(sm["cap_add"]), 0.0, StatRegistry.get_absolute_ceiling(&"cdr"))


func get_cdr(context_tags: PackedInt64Array = PackedInt64Array()) -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"cdr", context_tags)
	return clampf(
		(bonus_cdr + float(sm["flat"]) + float(sm["add_pct"])) * float(sm["more"]), 0.0,
		get_effective_cdr_cap(context_tags)
	)


func get_light_radius() -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"light_radius")
	var eff_cap: float = LIGHT_RADIUS_MULT_CAP + float(sm["cap_add"])
	var mult: float = clampf(
		(1.0 + bonus_light_radius_pct + float(sm["add_pct"])) * float(sm["more"]), 0.5, eff_cap
	)
	return maxf(135.0, (base_light_radius + float(sm["flat"])) * mult * overload_light_radius_mult)


func get_charge_rate() -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"charge_rate")
	var eff_cap: float = 10.0 + float(sm["cap_add"])
	var pre_c: float = clampf(
		(1.0 + bonus_charge_rate + float(sm["add_pct"]) + float(sm["flat"])) * float(sm["more"]), 0.2,
		eff_cap
	)
	return maxf(0.2, pre_c * float(sm["post_cap_more"]))


func get_pickup_radius() -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"pickup_radius")
	var eff_cap: float = PICKUP_RADIUS_MULT_CAP + float(sm["cap_add"])
	var mult: float = clampf(
		(1.0 + bonus_pickup_radius_pct + float(sm["add_pct"])) * float(sm["more"]), 0.5, eff_cap
	)
	return maxf(24.0, (base_pickup_radius + float(sm["flat"])) * mult * float(sm["post_cap_more"]))


func get_shard_xp_mult() -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"shard_xp_mult")
	var eff_cap: float = 20.0 + float(sm["cap_add"])
	var pre_x: float = clampf(
		(1.0 + bonus_shard_xp_mult + float(sm["add_pct"]) + float(sm["flat"])) * float(sm["more"]), 0.2,
		eff_cap
	)
	return maxf(0.2, pre_x * float(sm["post_cap_more"]))


func get_elite_boss_vuln(context_tags: PackedInt64Array = PackedInt64Array()) -> float:
	var sm: Dictionary = _accumulate_stage_mods(&"elite_boss_vuln", context_tags)
	var eff_cap: float = 0.65 + float(sm["cap_add"])
	var pre_v: float = clampf(
		(ace_elite_boss_dmg_bonus + float(sm["flat"]) + float(sm["add_pct"])) * float(sm["more"]), 0.0,
		eff_cap
	)
	return maxf(0.0, pre_v * float(sm["post_cap_more"]))


func get_custom_stat(
	stat_id: StringName, context_tags: PackedInt64Array = PackedInt64Array()
) -> float:
	var def: Dictionary = StatRegistry.get_stat_def(stat_id)
	var base_v: float = float(_custom_base_values.get(stat_id, def.get("base", 0.0)))
	var min_v: float = float(def.get("min", -999999.0))
	var max_v: float = float(def.get("max", 999999.0))
	var abs_max: float = StatRegistry.get_absolute_ceiling(stat_id)
	var sm: Dictionary = _accumulate_stage_mods(stat_id, context_tags)
	var eff_cap: float = minf(abs_max, max_v + float(sm["cap_add"]))
	var pre_cap: float = 0.0
	if (
		is_zero_approx(base_v)
		and absf(float(sm["flat"])) <= 0.000001
		and absf(float(sm["add_pct"])) > 0.0
	):
		pre_cap = float(sm["add_pct"]) * float(sm["more"])
	else:
		pre_cap = (base_v + float(sm["flat"])) * (1.0 + float(sm["add_pct"])) * float(sm["more"])
	var clamped: float = clampf(pre_cap, min_v, eff_cap)
	if StatRegistry.is_bounded_prob_or_reduction(stat_id):
		return clampf(clamped, min_v, eff_cap)
	return maxf(min_v, clamped * float(sm["post_cap_more"]))


func compute_hit_damage(
	skill_mult: float,
	rng: RandomNumberGenerator,
	context_tags: PackedInt64Array = PackedInt64Array()
) -> Dictionary:
	var dmg: float = skill_mult * get_attack(context_tags)
	var is_crit: bool = false
	if ace_overload_guaranteed_crit and overload_attack_speed_mult > 1.05:
		is_crit = true
		dmg *= get_crit_damage(context_tags)
	elif rng != null and rng.randf() < get_crit_chance(context_tags):
		is_crit = true
		dmg *= get_crit_damage(context_tags)
	return {"damage": maxf(1.0, round(dmg)), "is_crit": is_crit}


func compute_phase_damage(
	phase: PhaseSpec,
	parent_roll: Dictionary,
	rng: RandomNumberGenerator
) -> Dictionary:
	## Evaluates explicit 3-state `PhaseSpec.crit_mode`:
	## - ROLL_INDEPENDENT: rolls independent crit and allows `on_crit` events
	## - INHERIT_PARENT_NO_CRIT_EVENT: scales parent rolled damage (`parent_roll["damage"] *
	## phase.damage_mult`), sets `suppress_crit_events = true`
	## - NEVER_CRIT: un-critted `round(get_attack(tags) * phase.damage_mult)`, `is_crit = false`.
	if phase == null:
		return compute_hit_damage(1.0, rng)
	if phase.crit_mode == PhaseSpec.CritMode.NEVER_CRIT:
		var flat_d: float = maxf(1.0, round(get_attack(phase.tags) * phase.damage_mult))
		return {"damage": flat_d, "is_crit": false, "suppress_crit_events": true}
	if phase.crit_mode == PhaseSpec.CritMode.INHERIT_PARENT_NO_CRIT_EVENT:
		var p_dmg: float = float(parent_roll.get("damage", get_attack(phase.tags)))
		return {
			"damage": maxf(1.0, round(p_dmg * phase.damage_mult)),
			"is_crit": false,
			"suppress_crit_events": true,
		}
	var indep: Dictionary = compute_hit_damage(phase.damage_mult, rng, phase.tags)
	indep["suppress_crit_events"] = false
	return indep


func get_display_rows() -> Array[Dictionary]:
	return [
		{"name": "最大生命", "value": "%d" % int(round(get_max_hp()))},
		{"name": "基础攻击", "value": "%d" % int(round(get_attack()))},
		{
			"name": "护甲减伤",
			"value": "%.1f (%.0f%%)" % [get_armor(), (1.0 - get_damage_taken_multiplier()) * 100.0]
		},
		{"name": "攻击速度", "value": "%d%%" % int(round(get_attack_speed() * 100.0))},
		{"name": "暴击率", "value": "%d%%" % int(round(get_crit_chance() * 100.0))},
		{"name": "暴击伤害", "value": "%d%%" % int(round(get_crit_damage() * 100.0))},
		{"name": "额外弹道", "value": "+%d" % get_extra_projectiles()},
		{"name": "弹道穿透", "value": "+%d" % get_pierce()},
		{"name": "技能范围", "value": "%d%%" % int(round(get_skill_area() * 100.0))},
		{"name": "护盾上限", "value": "%d" % int(round(get_max_shield()))},
		{"name": "移动速度", "value": "%d" % int(round(get_move_speed()))},
		{"name": "闪避率", "value": "%d%%" % int(round(get_dodge() * 100.0))},
		{"name": "生命回复", "value": "%.1f/s" % get_hp_regen()},
		{"name": "冷却缩减", "value": "%d%%" % int(round(get_cdr() * 100.0))},
		{"name": "光域半径", "value": "%d px" % int(round(get_light_radius()))},
		{"name": "蓄能效率", "value": "%d%%" % int(round(get_charge_rate() * 100.0))},
		{"name": "拾取磁吸", "value": "%d px" % int(round(get_pickup_radius()))},
		{"name": "星核经验", "value": "%d%%" % int(round(get_shard_xp_mult() * 100.0))},
	]
