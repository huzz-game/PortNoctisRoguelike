class_name RunEncounterOps
extends RefCounted
## Field Human Encounters (E12/E13/E14) & Safe-Island Magnetic Hook Salvage / Stele Ops.
## Run encounter and world event operations with strict anti-softlock,
## deterministic seeded RNG, and zero hard-coded global RNG calls.

const WINDOW_MAX_REMAINING_SEC: float = 660.0 # 11:00 remaining
const WINDOW_MIN_REMAINING_SEC: float = 240.0 # 04:00 remaining
const MINIBOSS_AVOID_CENTER_SEC: float = 450.0 # 07:30 remaining
const MINIBOSS_AVOID_MARGIN_SEC: float = 45.0 # +/-45s safe buffer

const E12_DURATION_SEC: float = 60.0
const E12_SPAWN_MULT_BONUS: float = 0.25
const E12_WIN_CORES: int = 40
const E12_LOSE_CORES: int = 12

const E13_DURATION_SEC: float = 55.0
const E13_MAX_PURCHASES: int = 2

const E14_ESCORT_DURATION_SEC: float = 30.0
const E14_RING_RADIUS_PX: float = 180.0
const E14_NPC_MAX_HP: float = 200.0
const E14_DAMAGE_TAKEN_SCALE: float = 0.15
const E14_REWARD_REP: int = 15
const E14_REWARD_CORES: int = 25

const SALVAGE_MAX_PER_RUN: int = 3
const SALVAGE_DURATION_SEC: float = 6.0
const SALVAGE_PERFECT_HALF_SEC: float = 0.085
const SALVAGE_GOOD_HALF_SEC: float = 0.170
const SAFE_ISLAND_BASE_RADIUS_PX: float = 260.0

const E13_GOODS_CATALOG: Array[Dictionary] = [
	{"id": &"temp_blessing", "name": "临时祈星祝福", "base_cost": 35, "desc": "本局攻击 +12%、移速 +8%"},
	{"id": &"full_charge_pill", "name": "满槽聚星环药丸", "base_cost": 25, "desc": "立即补满 3 格聚星环"},
	{"id": &"material_blind_bag", "name": "便携残材盲袋", "base_cost": 30, "desc": "随机获得 3 份本域稀缺残材"},
	{"id": &"reroll_voucher", "name": "定向升级刷新券", "base_cost": 20, "desc": "本局升级重随次数 +1"},
]

const REGION_SALVAGE_MATERIALS: Dictionary = {
	&"wisteria_shallows": [
		&"m_r1_01_phosphor", &"m_r1_02_wisteria_resin", &"m_r1_03_bronze_shard", &"m_r1_04_bell_ash"
	],
	&"wreckmist_bay": [
		&"m_r2_01_wreck_tar", &"m_r2_02_mithril_rivet", &"m_r2_03_bell_sand", &"m_r2_04_whale_oil_core"
	],
	&"sol_crater": [
		&"m_r3_01_chrono_sand", &"m_r3_02_obsidian_prism", &"m_r3_03_siphon_coil", &"m_r3_04_dying_sun_ash"
	],
}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _region_id: StringName = &"wisteria_shallows"
var _encounter_triggered: bool = false
var _active_encounter: Dictionary = {}
var _salvage_used_lamps: Dictionary = {}
var _salvage_run_count: int = 0
var _steles_rubbed: Dictionary = {}


func reset(run_seed: int, region_id: StringName) -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = absi(hash("encounters:%d:%s" % [run_seed, String(region_id)]))
	_region_id = region_id
	_encounter_triggered = false
	_active_encounter = {}
	_salvage_used_lamps.clear()
	_salvage_run_count = 0
	_steles_rubbed.clear()


func is_in_encounter_window(remaining_sec: float) -> bool:
	if remaining_sec > WINDOW_MAX_REMAINING_SEC or remaining_sec < WINDOW_MIN_REMAINING_SEC:
		return false
	if absf(remaining_sec - MINIBOSS_AVOID_CENTER_SEC) <= MINIBOSS_AVOID_MARGIN_SEC:
		return false
	return true


func has_active_encounter() -> bool:
	return not _active_encounter.is_empty() and str(_active_encounter.get("state", "")) == "active"


func get_active_encounter() -> Dictionary:
	return _active_encounter


func get_effective_safe_island_radius(pact_mods: Dictionary) -> float:
	var mult: float = float(pact_mods.get("lamp_radius_mult", 1.0))
	return SAFE_ISLAND_BASE_RADIUS_PX * clampf(mult, 0.5, 1.5)


func try_trigger_encounter(
	remaining_sec: float,
	bounty_rank: int,
	forecast_mods: Dictionary,
	player_pos: Vector2,
	pact_mods: Dictionary
) -> Dictionary:
	if _encounter_triggered or has_active_encounter():
		return {}
	if not is_in_encounter_window(remaining_sec):
		return {}
	var forced_id: String = str(forecast_mods.get("force_encounter", ""))
	var candidates: Array[StringName] = []
	if forced_id == "e13_smuggler_raft" or FactionDirector.has_perk(&"perk_bm_smuggler_order"):
		candidates.append(&"e13_smuggler_raft")
	else:
		if bounty_rank <= 6:
			candidates.append(&"e12_chixiao_race")
		if bounty_rank <= 7:
			candidates.append(&"e13_smuggler_raft")
		if bounty_rank <= 8:
			candidates.append(&"e14_rescue_hunter")
	if candidates.is_empty():
		return {}
	var chosen: StringName = candidates[_rng.randi_range(0, candidates.size() - 1)]
	return start_encounter(chosen, player_pos, pact_mods)


func start_encounter(
	encounter_id: StringName, player_pos: Vector2, pact_mods: Dictionary
) -> Dictionary:
	_encounter_triggered = true
	var price_mult: float = float(pact_mods.get("shop_price_mult", 1.0))
	match encounter_id:
		&"e12_chixiao_race":
			_active_encounter = {
				"id": &"e12_chixiao_race",
				"name": "赤枭竞速挑衅",
				"state": "active",
				"remaining": E12_DURATION_SEC,
				"elapsed": 0.0,
				"player_kills": 0,
				"rival_kills": 0.0,
				"rival_ratio": _rng.randf_range(0.78, 0.92),
				"spawn_mult": 1.0 + E12_SPAWN_MULT_BONUS,
				"world_pos": player_pos + Vector2(180.0, -40.0),
			}
		&"e13_smuggler_raft":
			var pool: Array[Dictionary] = E13_GOODS_CATALOG.duplicate(true)
			var stall: Array[Dictionary] = []
			var first_discount: bool = FactionDirector.has_perk(&"perk_guild_supply_raft")
			for i: int in range(3):
				if pool.is_empty():
					break
				var pick_idx: int = _rng.randi_range(0, pool.size() - 1)
				var item: Dictionary = pool[pick_idx]
				pool.remove_at(pick_idx)
				var raw_cost: float = float(int(item.get("base_cost", 30))) * price_mult
				if i == 0 and first_discount:
					raw_cost *= 0.70
				item["cost"] = maxi(1, int(round(raw_cost)))
				item["sold"] = false
				stall.append(item)
			_active_encounter = {
				"id": &"e13_smuggler_raft",
				"name": "残灯偷渡小筏",
				"state": "active",
				"remaining": E13_DURATION_SEC,
				"purchases": 0,
				"max_purchases": E13_MAX_PURCHASES,
				"items": stall,
				"world_pos": player_pos + Vector2(320.0, 90.0),
			}
		&"e14_rescue_hunter":
			var ang: float = _rng.randf_range(0.0, TAU)
			var dist: float = _rng.randf_range(450.0, 700.0)
			var npc_tag: StringName = StringName("salvaged_hunter_%d" % _rng.randi_range(1, 6))
			var fac_pool: Array[StringName] = [&"harbor_guild", &"expedition_kin", &"starfall"]
			var fac: StringName = fac_pool[_rng.randi_range(0, fac_pool.size() - 1)]
			_active_encounter = {
				"id": &"e14_rescue_hunter",
				"name": "受伤同行求援",
				"state": "active",
				"remaining": E14_ESCORT_DURATION_SEC,
				"ring_started": false,
				"npc_hp": E14_NPC_MAX_HP,
				"npc_max_hp": E14_NPC_MAX_HP,
				"npc_id": npc_tag,
				"faction_id": fac,
				"ring_radius": E14_RING_RADIUS_PX,
				"world_pos": player_pos + Vector2(cos(ang) * dist, sin(ang) * dist * 0.62),
			}
		_:
			return {}
	return _active_encounter


func notify_enemy_killed() -> void:
	if not has_active_encounter():
		return
	if (_active_encounter.get("id", &"") as StringName) == &"e12_chixiao_race":
		_active_encounter["player_kills"] = int(_active_encounter.get("player_kills", 0)) + 1


func apply_e14_npc_damage(raw_enemy_dmg: float) -> Dictionary:
	if not has_active_encounter():
		return {}
	if (_active_encounter.get("id", &"") as StringName) != &"e14_rescue_hunter":
		return {}
	var taken: float = maxf(0.0, raw_enemy_dmg) * E14_DAMAGE_TAKEN_SCALE
	var hp: float = maxf(0.0, float(_active_encounter.get("npc_hp", E14_NPC_MAX_HP)) - taken)
	_active_encounter["npc_hp"] = hp
	if hp <= 0.0:
		# Non-lethal emergency ebb-whistle withdrawal: ZERO story death / ZERO softlock
		_active_encounter["state"] = "failed_whistle_escape"
		return {
			"finished": true,
			"id": &"e14_rescue_hunter",
			"won": false,
			"non_lethal_escape": true,
			"message": "同行拉响应急退潮哨安全撤离（无剧情断链）",
		}
	return {"finished": false, "npc_hp": hp}


func buy_smuggler_item(slot_idx: int, current_run_cores: int) -> Dictionary:
	if not has_active_encounter():
		return {"ok": false, "reason": "no_active_encounter"}
	if (_active_encounter.get("id", &"") as StringName) != &"e13_smuggler_raft":
		return {"ok": false, "reason": "not_smuggler_raft"}
	var buys: int = int(_active_encounter.get("purchases", 0))
	var max_b: int = int(_active_encounter.get("max_purchases", E13_MAX_PURCHASES))
	if buys >= max_b:
		return {"ok": false, "reason": "purchase_limit_reached"}
	var items: Array = _active_encounter.get("items", []) as Array
	if slot_idx < 0 or slot_idx >= items.size():
		return {"ok": false, "reason": "invalid_slot"}
	var entry: Dictionary = items[slot_idx] as Dictionary
	if bool(entry.get("sold", false)):
		return {"ok": false, "reason": "already_sold"}
	var cost: int = int(entry.get("cost", 30))
	if current_run_cores < cost:
		return {"ok": false, "reason": "insufficient_run_cores"}
	entry["sold"] = true
	items[slot_idx] = entry
	_active_encounter["items"] = items
	_active_encounter["purchases"] = buys + 1
	return {
		"ok": true,
		"item_id": entry["id"] as StringName,
		"cost": cost,
		"purchases_left": max_b - (buys + 1),
	}


func tick(delta: float, player_pos: Vector2) -> Dictionary:
	if not has_active_encounter():
		return {}
	var eid: StringName = _active_encounter.get("id", &"") as StringName
	match eid:
		&"e12_chixiao_race":
			var el: float = float(_active_encounter.get("elapsed", 0.0)) + delta
			var rem: float = maxf(0.0, float(_active_encounter.get("remaining", E12_DURATION_SEC)) - delta)
			_active_encounter["elapsed"] = el
			_active_encounter["remaining"] = rem
			var p_kills: int = int(_active_encounter.get("player_kills", 0))
			var ratio: float = float(_active_encounter.get("rival_ratio", 0.85))
			var rate: float = maxf(0.18, float(p_kills) / maxf(1.0, el))
			_active_encounter["rival_kills"] = float(_active_encounter.get("rival_kills", 0.0)) + rate * ratio * delta
			if rem <= 0.0:
				var won: bool = float(p_kills) >= float(_active_encounter["rival_kills"])
				_active_encounter["state"] = "won" if won else "lost"
				GameState.record_rival_result(won)
				return {
					"finished": true,
					"id": &"e12_chixiao_race",
					"won": won,
					"cores": E12_WIN_CORES if won else E12_LOSE_CORES,
					"grant_reliquary": won,
				}
		&"e13_smuggler_raft":
			var rem_raft: float = maxf(0.0, float(_active_encounter.get("remaining", E13_DURATION_SEC)) - delta)
			_active_encounter["remaining"] = rem_raft
			if rem_raft <= 0.0:
				_active_encounter["state"] = "departed"
				return {"finished": true, "id": &"e13_smuggler_raft", "won": true}
		&"e14_rescue_hunter":
			var wpos: Vector2 = _active_encounter.get("world_pos", Vector2.ZERO) as Vector2
			if not bool(_active_encounter.get("ring_started", false)):
				if AssistDirector.is_in_ground_ellipse(wpos, player_pos, E14_RING_RADIUS_PX):
					_active_encounter["ring_started"] = true
			else:
				var rem_e: float = maxf(0.0, float(_active_encounter.get("remaining", E14_ESCORT_DURATION_SEC)) - delta)
				_active_encounter["remaining"] = rem_e
				if rem_e <= 0.0:
					_active_encounter["state"] = "rescued"
					var npc_id: StringName = _active_encounter.get("npc_id", &"salvaged_hunter_1") as StringName
					var fid: StringName = _active_encounter.get("faction_id", &"harbor_guild") as StringName
					GameState.record_salvaged_npc(npc_id)
					FactionDirector.adjust_reputation(fid, E14_REWARD_REP, true, false)
					return {
						"finished": true,
						"id": &"e14_rescue_hunter",
						"won": true,
						"cores": E14_REWARD_CORES,
						"rep": E14_REWARD_REP,
						"faction_id": fid,
						"npc_id": npc_id,
					}
	return {}


func can_salvage_at_lamp(lamp_key: String) -> bool:
	if _salvage_run_count >= SALVAGE_MAX_PER_RUN:
		return false
	if lamp_key.is_empty() or _salvage_used_lamps.has(lamp_key):
		return false
	return true


func evaluate_salvage_timing(offset_from_center_sec: float) -> StringName:
	var d: float = absf(offset_from_center_sec)
	if d <= SALVAGE_PERFECT_HALF_SEC:
		return &"perfect"
	if d <= SALVAGE_GOOD_HALF_SEC:
		return &"good"
	return &"miss"


func resolve_salvage_drop(
	lamp_key: String,
	grade: StringName,
	forecast_mods: Dictionary,
	h6_outpost_lv: int = 0
) -> Dictionary:
	if not can_salvage_at_lamp(lamp_key):
		return {"ok": false, "reason": "salvage_capped_or_used"}
	_salvage_used_lamps[lamp_key] = true
	_salvage_run_count += 1
	var eff_grade: StringName = grade
	# H6 Lv.3 upgrade guarantees Good+ salvage in R1
	if h6_outpost_lv >= 3 and _region_id == &"wisteria_shallows" and eff_grade == &"miss":
		eff_grade = &"good"
	var rare_mult: float = float(forecast_mods.get("salvage_rare_mult", 1.0))
	if FactionDirector.has_perk(&"perk_kin_salvage_luck"):
		rare_mult *= 1.15

	var mat_pool: Array = REGION_SALVAGE_MATERIALS.get(
		_region_id, REGION_SALVAGE_MATERIALS[&"wisteria_shallows"]
	) as Array
	var roll: float = _rng.randf()
	var result: Dictionary = {
		"ok": true,
		"grade": eff_grade,
		"salvage_count": _salvage_run_count,
		"cores": 0,
		"mat_id": &"",
		"mat_qty": 0,
		"heal_pct": 0.0,
		"energy_bars": 0.0,
		"stardust": 0,
		"bottle_rep": 0,
	}
	if eff_grade == &"perfect":
		var bottle_thresh: float = clampf(0.15 * rare_mult, 0.15, 0.30)
		if roll < 0.45:
			result["mat_id"] = mat_pool[_rng.randi_range(0, mat_pool.size() - 1)] as StringName
			result["mat_qty"] = _rng.randi_range(2, 3)
		elif roll < 0.75:
			result["cores"] = _rng.randi_range(18, 28)
		elif roll < 0.75 + bottle_thresh:
			result["bottle_rep"] = 10
		else:
			result["heal_pct"] = 0.30
			result["energy_bars"] = 1.0
	elif eff_grade == &"good":
		if roll < 0.55:
			result["mat_id"] = mat_pool[_rng.randi_range(0, mat_pool.size() - 1)] as StringName
			result["mat_qty"] = _rng.randi_range(1, 2)
		elif roll < 0.90:
			result["cores"] = _rng.randi_range(10, 15)
		else:
			result["heal_pct"] = 0.20
	else:
		result["stardust"] = 12

	if result["mat_id"] != &"" and int(result["mat_qty"]) > 0:
		GameState.add_material(result["mat_id"] as StringName, int(result["mat_qty"]))
	if int(result["bottle_rep"]) > 0:
		FactionDirector.adjust_reputation(&"expedition_kin", int(result["bottle_rep"]), false, false)
	GameState.run["salvage_count"] = _salvage_run_count
	StoryDirector.emit_event(&"salvage_caught", {"grade": String(eff_grade)})
	return result


func resolve_stele_rubbing(stele_id: String, clue_id: String) -> Dictionary:
	if stele_id.is_empty() or _steles_rubbed.has(stele_id):
		return {"ok": false, "reason": "already_rubbed"}
	_steles_rubbed[stele_id] = true
	var bb: WorldBlackboard = StoryDirector.get_blackboard()
	var already_had_clue: bool = clue_id.is_empty() or bool(bb.get_fact("clue." + clue_id, false))
	if not already_had_clue:
		bb.set_fact("clue." + clue_id, true)
		StoryDirector.persist_to_game_state()
		return {"ok": true, "granted_clue": clue_id, "cores": 0}
	var mat_pool: Array = REGION_SALVAGE_MATERIALS.get(
		_region_id, REGION_SALVAGE_MATERIALS[&"wisteria_shallows"]
	) as Array
	var mat: StringName = mat_pool[mat_pool.size() - 1] as StringName
	GameState.add_material(mat, 1)
	return {"ok": true, "granted_clue": "", "cores": 20, "mat_id": mat, "mat_qty": 1}
