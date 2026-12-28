class_name StatRegistry
extends RefCounted
## Unified attribute definition registry, probability/reduction hard-cap enforcer,
## and load-time Kahn's topological sort DAG validator for cross-stat conversions.

enum StageOp {
	FLAT = 0,
	ADD_PCT = 1,
	MORE = 2,
	CAP_ADD = 3,
	POST_CAP_MORE = 4,
}

# Bounded probability / reduction channels that FORBID post_cap_more and enforce absolute ceiling
const BOUNDED_PROB_OR_REDUCTION_MAX: Dictionary = {
	"crit_chance": 1.00,
	"cdr": 0.80,
	"dodge": PlayerBalance.DODGE_CAP,
}

static var _initialized: bool = false
static var _defs: Dictionary = {}
static var _conversions: Array[Dictionary] = []
static var _incoming_by_stat: Dictionary = {}
static var _topo_order: Array[StringName] = []


static func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_defs.clear()
	_conversions.clear()
	_incoming_by_stat.clear()
	_topo_order.clear()
	_register_official_stats()


static func reset_for_reload() -> void:
	_initialized = false
	ensure_initialized()


static func _register_official_stats() -> void:
	var specs: Array[Dictionary] = [
		{
			"id": &"max_hp", "label": "最大生命", "base": PlayerBalance.DEFAULT_BASE_MAX_HP, "min": 1.0,
			"max": 999999.0, "bounded": false, "scaling_tag": &""
		},
		{
			"id": &"attack", "label": "基础攻击", "base": PlayerBalance.DEFAULT_BASE_ATTACK, "min": 1.0,
			"max": 999999.0, "bounded": false, "scaling_tag": &""
		},
		{
			"id": &"armor", "label": "护甲减伤", "base": PlayerBalance.DEFAULT_BASE_ARMOR, "min": 0.0,
			"max": 9999.0, "bounded": false, "scaling_tag": &""
		},
		{
			"id": &"attack_speed", "label": "攻击速度", "base": 1.0, "min": 0.25,
			"max": PlayerBalance.ATTACK_SPEED_CAP, "bounded": false, "scaling_tag": &"cooldown"
		},
		{
			"id": &"crit_chance", "label": "暴击率", "base": PlayerBalance.BASE_CRIT_CHANCE, "min": 0.0,
			"max": PlayerBalance.CRIT_CAP, "abs_max": 1.00, "bounded": true, "scaling_tag": &"crit"
		},
		{
			"id": &"crit_damage", "label": "暴击伤害", "base": PlayerBalance.BASE_CRIT_DAMAGE, "min": 1.0,
			"max": 99.0, "bounded": false, "scaling_tag": &"crit"
		},
		{
			"id": &"extra_projectiles", "label": "额外弹道", "base": 0.0, "min": 0.0,
			"max": float(PlayerBalance.EXTRA_PROJECTILES_CAP), "bounded": false, "is_int": true,
			"scaling_tag": &"amount"
		},
		{
			"id": &"pierce", "label": "弹道穿透", "base": 0.0, "min": 0.0, "max": 99.0, "bounded": false,
			"is_int": true, "scaling_tag": &"pierce"
		},
		{
			"id": &"skill_area", "label": "技能范围", "base": 1.0, "min": 0.5,
			"max": PlayerBalance.SKILL_AREA_CAP, "bounded": false, "scaling_tag": &"area"
		},
		{
			"id": &"duration_mult", "label": "技能持续", "base": 1.0, "min": 0.5,
			"max": PlayerBalance.DURATION_MULT_CAP, "bounded": false, "scaling_tag": &"duration"
		},
		{
			"id": &"max_shield", "label": "护盾上限", "base": 0.0, "min": 0.0, "max": 99999.0, "bounded": false,
			"scaling_tag": &""
		},
		{
			"id": &"move_speed", "label": "移动速度", "base": PlayerBalance.DEFAULT_BASE_MOVE_SPEED, "min": 40.0,
			"max": 999.0, "bounded": false, "scaling_tag": &"speed"
		},
		{
			"id": &"dodge", "label": "闪避率", "base": 0.0, "min": 0.0, "max": PlayerBalance.DODGE_CAP,
			"abs_max": PlayerBalance.DODGE_CAP, "bounded": true, "scaling_tag": &""
		},
		{
			"id": &"hp_regen", "label": "生命回复", "base": 0.0, "min": 0.0, "max": 9999.0, "bounded": false,
			"scaling_tag": &""
		},
		{
			"id": &"cdr", "label": "冷却缩减", "base": 0.0, "min": 0.0, "max": PlayerBalance.CDR_CAP,
			"abs_max": 0.80, "bounded": true, "scaling_tag": &"cooldown"
		},
		{
			"id": &"light_radius", "label": "光域半径", "base": PlayerBalance.DEFAULT_BASE_LIGHT_RADIUS,
			"min": 135.0, "max": 999.0, "bounded": false, "scaling_tag": &""
		},
		{
			"id": &"charge_rate", "label": "蓄能效率", "base": 1.0, "min": 0.2, "max": 10.0, "bounded": false,
			"scaling_tag": &""
		},
		{
			"id": &"pickup_radius", "label": "拾取磁吸", "base": PlayerBalance.DEFAULT_BASE_PICKUP_RADIUS,
			"min": 24.0, "max": 999.0, "bounded": false, "scaling_tag": &""
		},
		{
			"id": &"shard_xp_mult", "label": "星核经验", "base": 1.0, "min": 0.2, "max": 20.0, "bounded": false,
			"scaling_tag": &""
		},
		{
			"id": &"crit_overflow_mult", "label": "溢出转暴伤", "base": PlayerBalance.CRIT_OVERFLOW_MULT,
			"min": 0.0, "max": 10.0, "bounded": false, "scaling_tag": &"crit"
		},
		{
			"id": &"elite_boss_vuln", "label": "强敌易伤", "base": 0.0, "min": 0.0, "max": 0.65,
			"bounded": false, "scaling_tag": &""
		},
		{
			"id": &"awaken_min_level_delta", "label": "觉醒等级偏移", "base": 0.0, "min": -3.0, "max": 0.0,
			"bounded": false, "is_int": true, "scaling_tag": &""
		},
		{
			"id": &"trial_bonus_sec", "label": "试炼延时", "base": 0.0, "min": 0.0, "max": 30.0,
			"bounded": false, "scaling_tag": &""
		},
	]
	for item: Dictionary in specs:
		var sid: StringName = item["id"] as StringName
		var copy: Dictionary = item.duplicate()
		copy["is_official"] = true
		_defs[sid] = copy


static func register_custom_stat(stat_id: StringName, spec: Dictionary) -> bool:
	ensure_initialized()
	if stat_id == &"" or _defs.has(stat_id):
		return false
	var entry: Dictionary = {
		"id": stat_id,
		"label": str(spec.get("label", String(stat_id))),
		"base": float(spec.get("base", 0.0)),
		"min": float(spec.get("min", -999999.0)),
		"max": float(spec.get("max", 999999.0)),
		"abs_max": float(spec.get("abs_max", spec.get("max", 999999.0))),
		"bounded": bool(spec.get("bounded", false)),
		"is_int": bool(spec.get("is_int", false)),
		"scaling_tag": StringName(str(spec.get("scaling_tag", ""))),
		"is_official": false,
	}
	_defs[stat_id] = entry
	return true


static func has_stat(stat_id: StringName) -> bool:
	ensure_initialized()
	return _defs.has(stat_id)


static func get_stat_def(stat_id: StringName) -> Dictionary:
	ensure_initialized()
	return _defs.get(stat_id, {}) as Dictionary


static func is_bounded_prob_or_reduction(stat_id: StringName) -> bool:
	ensure_initialized()
	var key: String = String(stat_id)
	if BOUNDED_PROB_OR_REDUCTION_MAX.has(key):
		return true
	var d: Dictionary = _defs.get(stat_id, {}) as Dictionary
	return bool(d.get("bounded", false))


static func get_absolute_ceiling(stat_id: StringName) -> float:
	ensure_initialized()
	var key: String = String(stat_id)
	if BOUNDED_PROB_OR_REDUCTION_MAX.has(key):
		return float(BOUNDED_PROB_OR_REDUCTION_MAX[key])
	var d: Dictionary = _defs.get(stat_id, {}) as Dictionary
	return float(d.get("abs_max", d.get("max", 999999.0)))


static func is_stage_allowed(stat_id: StringName, op: int) -> bool:
	if op == StageOp.POST_CAP_MORE and is_bounded_prob_or_reduction(stat_id):
		return false
	return true


static func validate_conversion_dag(conversions: Array[Dictionary]) -> Dictionary:
	## Load-time O(V + E) Kahn topological sort verifying zero cyclic cross-stat conversions.
	## Each conversion entry: {"from": StringName, "to": StringName, "ratio": float, "op": int}.
	ensure_initialized()
	var nodes: Dictionary = {}
	var adj: Dictionary = {}
	var indegree: Dictionary = {}
	for conv: Dictionary in conversions:
		var src: StringName = StringName(str(conv.get("from", "")))
		var dst: StringName = StringName(str(conv.get("to", "")))
		if src == &"" or dst == &"":
			return {"ok": false, "error": "Empty stat id in conversion edge", "order": []}
		if src == dst:
			return {
				"ok": false, "error": "Self-loop conversion forbidden: %s -> %s" % [String(src), String(dst)],
				"order": []
			}
		nodes[src] = true
		nodes[dst] = true
		if not adj.has(src):
			adj[src] = []
		if not adj.has(dst):
			adj[dst] = []
		if not indegree.has(src):
			indegree[src] = 0
		if not indegree.has(dst):
			indegree[dst] = 0
		var edge_list: Array = adj[src] as Array
		if not edge_list.has(dst):
			edge_list.append(dst)
			indegree[dst] = int(indegree[dst]) + 1

	# Built-in implicit dependency: StatBlock.get_crit_damage() reads raw crit_chance (crit_chance ->
	# crit_damage)
	if nodes.has(&"crit_chance") or nodes.has(&"crit_damage"):
		nodes[&"crit_chance"] = true
		nodes[&"crit_damage"] = true
		if not adj.has(&"crit_chance"):
			adj[&"crit_chance"] = []
		if not adj.has(&"crit_damage"):
			adj[&"crit_damage"] = []
		if not indegree.has(&"crit_chance"):
			indegree[&"crit_chance"] = 0
		if not indegree.has(&"crit_damage"):
			indegree[&"crit_damage"] = 0
		var cc_edges: Array = adj[&"crit_chance"] as Array
		if not cc_edges.has(&"crit_damage"):
			cc_edges.append(&"crit_damage")
			indegree[&"crit_damage"] = int(indegree[&"crit_damage"]) + 1

	var queue: Array[StringName] = []
	var sorted_keys: Array[String] = []
	for k: Variant in nodes.keys():
		sorted_keys.append(String(k))
	sorted_keys.sort()
	for ks: String in sorted_keys:
		var sn := StringName(ks)
		if int(indegree[sn]) == 0:
			queue.append(sn)

	var order: Array[StringName] = []
	var head: int = 0
	while head < queue.size():
		var u: StringName = queue[head]
		head += 1
		order.append(u)
		var neighbors: Array = adj.get(u, []) as Array
		for v_raw: Variant in neighbors:
			var v: StringName = v_raw as StringName
			var next_deg: int = int(indegree[v]) - 1
			indegree[v] = next_deg
			if next_deg == 0:
				queue.append(v)

	if order.size() != nodes.size():
		var cycle_nodes: PackedStringArray = PackedStringArray()
		for ks: String in sorted_keys:
			var sn := StringName(ks)
			if int(indegree[sn]) > 0:
				cycle_nodes.append(ks)
		return {
			"ok": false,
			"error": "Cyclic stat conversion detected among: %s" % ", ".join(cycle_nodes),
			"order": [],
		}

	return {"ok": true, "error": "", "order": order}


static func register_conversions(conversions: Array[Dictionary]) -> Dictionary:
	var res: Dictionary = validate_conversion_dag(conversions)
	if not bool(res["ok"]):
		return res
	_conversions.clear()
	_incoming_by_stat.clear()
	for raw_c: Dictionary in conversions:
		var src_sn := StringName(str(raw_c.get("from", "")))
		var dst_sn := StringName(str(raw_c.get("to", "")))
		var op_int: int = StatBlock.parse_modifier_op(raw_c.get("op", StageOp.ADD_PCT))
		var norm_c: Dictionary = {
			"from": src_sn,
			"to": dst_sn,
			"ratio": float(raw_c.get("ratio", 0.0)),
			"op": op_int,
		}
		_conversions.append(norm_c)
		if not _incoming_by_stat.has(dst_sn):
			_incoming_by_stat[dst_sn] = []
		(_incoming_by_stat[dst_sn] as Array).append(norm_c)
	_topo_order.clear()
	for item: Variant in res["order"] as Array:
		_topo_order.append(item as StringName)
	return res


static func get_registered_conversions() -> Array[Dictionary]:
	ensure_initialized()
	return _conversions


static func get_incoming_conversions(stat_id: StringName) -> Array:
	ensure_initialized()
	return _incoming_by_stat.get(stat_id, []) as Array


static func get_topological_order() -> Array[StringName]:
	ensure_initialized()
	return _topo_order


static func get_all_stat_defs() -> Dictionary:
	ensure_initialized()
	return _defs.duplicate(true)
