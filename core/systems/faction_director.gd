class_name FactionDirector
extends RefCounted
## 6-Faction Reputation Politics, Anti-Deadlock Floor, Dynamic Daily Bounties & Daily Seed SSOT.
## Faction reputation and bounty commission director.
## Physical law: NO faction (including Black Market) ever provides solid Star-Core forging
## (exclusive to Old Anchor's Starfall Forge); factions only offer paper blueprints, materials,
## intel, pact privileges, and structural components.

const FACTION_IDS: Array[StringName] = [
	&"starfall",
	&"council",
	&"old_schools",
	&"expedition_kin",
	&"harbor_guild",
	&"black_market",
]

const OPPOSED_MAP: Dictionary = {
	&"starfall": [&"council"],
	&"council": [&"starfall", &"black_market"],
	&"harbor_guild": [&"black_market"],
	&"black_market": [&"council", &"harbor_guild"],
	&"expedition_kin": [&"council"],
	&"old_schools": [],
}

const FACTION_NAMES: Dictionary = {
	&"starfall": "落星酒馆",
	&"council": "执政议会",
	&"old_schools": "旧世四学派",
	&"expedition_kin": "远征军遗属会",
	&"harbor_guild": "港务灯油行会",
	&"black_market": "港底暗渠旧货网",
}

const OPPOSITION_RATIO: float = 0.35
const DONATION_CORE_COST: int = 50
const DONATION_REP_GAIN: int = 10
const EVIDENCE_REP_GAIN: int = 25
const RECOVERY_BOUNTY_REP_GAIN: int = 12
const DAILY_SEED_FIRST_CLEAR_CORES: int = 120

const FACTION_PERKS: Dictionary = {
	&"starfall": {
		"trusted_id": &"perk_starfall_respec",
		"trusted_name": "百炼回炉许可",
		"trusted_cost": 160,
		"trusted_desc": "老锚工坊重铸返还率 100% · 解锁残材转化纸谱",
		"allied_id": &"perk_starfall_shield",
		"allied_name": "北门微光庇护",
		"allied_cost": 360,
		"allied_desc": "出港自带 1 层免费微光护盾（+25 灰白盾）",
	},
	&"council": {
		"trusted_id": &"perk_council_sell_bonus",
		"trusted_name": "圣台高价售核特许",
		"trusted_cost": 180,
		"trusted_desc": "圣台外阶残材换星核收益 +20%",
		"allied_id": &"perk_council_patrol_pass",
		"allied_name": "暗哨夜巡通行印",
		"allied_cost": 400,
		"allied_desc": "议会暗哨夜况免盘查并享双倍悬赏金",
	},
	&"old_schools": {
		"trusted_id": &"perk_schools_chart_pages",
		"trusted_name": "旧世星图残页",
		"trusted_cost": 180,
		"trusted_desc": "在书肆购入星图残页，直指未发现线索区域",
		"allied_id": &"perk_schools_vault_grace",
		"allied_name": "钟楼校准诀",
		"allied_cost": 420,
		"allied_desc": "密室档案解析加速，单局密室倒计时宽限 +5s",
	},
	&"expedition_kin": {
		"trusted_id": &"perk_kin_salvage_luck",
		"trusted_name": "远征磁钩配重图",
		"trusted_cost": 160,
		"trusted_desc": "安全岛与码头磁钩打捞稀有率 +15%",
		"allied_id": &"perk_kin_bay_lamp",
		"allied_name": "远征先导灯桩",
		"allied_cost": 380,
		"allied_desc": "沉舟雾湾起手自带 1 座已点亮古灯桩",
	},
	&"harbor_guild": {
		"trusted_id": &"perk_guild_potion_discount",
		"trusted_name": "行会灯油配给券",
		"trusted_cost": 160,
		"trusted_desc": "便携药剂制作耗材 -20% · 鱼市收购价 +25%",
		"allied_id": &"perk_guild_supply_raft",
		"allied_name": "商舟熟客契约",
		"allied_cost": 360,
		"allied_desc": "局内补给商舟出现率提升且首件商品 7 折",
	},
	&"black_market": {
		"trusted_id": &"perk_bm_paper_blueprints",
		"trusted_name": "暗渠无核纸谱册",
		"trusted_cost": 200,
		"trusted_desc": "开放双刃符文纸谱与 24 条夜行契约全目录预览（不含固态压模）",
		"allied_id": &"perk_bm_smuggler_order",
		"allied_name": "偷渡筏定向刷新令",
		"allied_cost": 420,
		"allied_desc": "可保底当夜触发残灯偷渡筏交易",
	},
}

const BOUNTY_TEMPLATES: Array[Dictionary] = [
	{
		"template": "kill_with_weapon_tag",
		"tier": "normal",
		"title": "精准清潮",
		"desc": "单局使用武装驱散 45 只潮兽",
		"target": 45,
		"cores": 40,
		"mat_id": "m_r1_01_phosphor",
		"mat_qty": 2,
		"rep": 10,
	},
	{
		"template": "light_lamps_in_run",
		"tier": "normal",
		"title": "海岸复明",
		"desc": "单局重燃 2 座旧港古灯桩",
		"target": 2,
		"cores": 45,
		"mat_id": "m_r1_02_wisteria_resin",
		"mat_qty": 2,
		"rep": 12,
	},
	{
		"template": "salvage_count",
		"tier": "normal",
		"title": "退潮磁钩手",
		"desc": "单局在安全岛完成 2 次磁钩打捞",
		"target": 2,
		"cores": 50,
		"mat_id": "m_r1_03_bronze_shard",
		"mat_qty": 3,
		"rep": 12,
	},
	{
		"template": "clear_without_potion",
		"tier": "advanced",
		"title": "轻装巡夜",
		"desc": "不饮用便携药剂的情况下存活满 6 分钟或凯旋",
		"target": 1,
		"cores": 70,
		"mat_id": "m_r2_01_wreck_tar",
		"mat_qty": 3,
		"rep": 14,
	},
	{
		"template": "beat_miniboss_fast",
		"tier": "advanced",
		"title": "速斩小首领",
		"desc": "90 秒内击败 07:30 区域小首领",
		"target": 90,
		"cores": 80,
		"mat_id": "m_r2_03_bell_sand",
		"mat_qty": 3,
		"rep": 16,
	},
	{
		"template": "extract_midnight_cycle",
		"tier": "faction",
		"title": "零点越潮撤离",
		"desc": "跨过 00:00 后通过零号归港信标安全撤离",
		"target": 1,
		"cores": 90,
		"mat_id": "m_r3_01_chrono_sand",
		"mat_qty": 4,
		"rep": 18,
	},
]


static func get_reputation(faction_id: StringName) -> int:
	var rep_var: Variant = GameState.meta.get("faction_rep", {})
	if typeof(rep_var) == TYPE_DICTIONARY:
		return clampi(int((rep_var as Dictionary).get(String(faction_id), 0)), -100, 100)
	return 10 if faction_id == &"starfall" else 0


static func get_tier_info(rep_val: int) -> Dictionary:
	if rep_val <= -40:
		return {
			"id": &"hostile",
			"name": "敌对",
			"price_mult": 1.20,
			"can_trusted": false,
			"can_allied": false,
		}
	if rep_val <= -10:
		return {
			"id": &"wary",
			"name": "冷淡",
			"price_mult": 1.10,
			"can_trusted": false,
			"can_allied": false,
		}
	if rep_val <= 24:
		return {
			"id": &"neutral",
			"name": "中立",
			"price_mult": 1.00,
			"can_trusted": false,
			"can_allied": false,
		}
	if rep_val <= 59:
		return {
			"id": &"trusted",
			"name": "信赖",
			"price_mult": 0.90,
			"can_trusted": true,
			"can_allied": false,
		}
	return {
		"id": &"allied",
		"name": "同盟",
		"price_mult": 0.80,
		"can_trusted": true,
		"can_allied": true,
	}


static func get_faction_price_mult(faction_id: StringName) -> float:
	return float(get_tier_info(get_reputation(faction_id)).get("price_mult", 1.0))


static func adjust_reputation(
	faction_id: StringName, delta: int, apply_opposition: bool = true, save_now: bool = true
) -> Dictionary:
	if not FACTION_IDS.has(faction_id) or delta == 0:
		return {"ok": false, "reason": "invalid_faction_or_delta"}
	var rep_var: Variant = GameState.meta.get("faction_rep", {})
	var rep_map: Dictionary = (
		(rep_var as Dictionary).duplicate(true) if typeof(rep_var) == TYPE_DICTIONARY else {}
	)
	var key: String = String(faction_id)
	var old_val: int = clampi(int(rep_map.get(key, 10 if faction_id == &"starfall" else 0)), -100, 100)
	var new_val: int = clampi(old_val + delta, -100, 100)
	rep_map[key] = new_val
	var opposed_changes: Dictionary = {}
	if apply_opposition and delta > 0 and OPPOSED_MAP.has(faction_id):
		var penalty: int = int(floor(float(delta) * OPPOSITION_RATIO))
		if penalty > 0:
			var opp_list: Array = OPPOSED_MAP[faction_id] as Array
			for opp_v: Variant in opp_list:
				var ok_str: String = String(opp_v as StringName)
				var opp_old: int = clampi(int(rep_map.get(ok_str, 0)), -100, 100)
				var opp_new: int = clampi(opp_old - penalty, -100, 100)
				rep_map[ok_str] = opp_new
				opposed_changes[ok_str] = opp_new - opp_old
	GameState.meta["faction_rep"] = rep_map
	StoryDirector.sync_from_game_state(false)
	StoryDirector.persist_to_game_state()
	if save_now:
		GameState.save_meta_profile()
	EventBus.meta_profile_changed.emit()
	return {
		"ok": true,
		"faction_id": faction_id,
		"old_rep": old_val,
		"new_rep": new_val,
		"opposed_changes": opposed_changes,
	}


static func can_donate_tonight(faction_id: StringName) -> bool:
	var cur_night: int = int(GameState.meta.get("night_count", 0))
	var d_var: Variant = GameState.meta.get("faction_donated_night", {})
	if typeof(d_var) == TYPE_DICTIONARY:
		return int((d_var as Dictionary).get(String(faction_id), -1)) < cur_night
	return true


static func donate_star_cores(faction_id: StringName) -> Dictionary:
	if not FACTION_IDS.has(faction_id):
		return {"ok": false, "reason": "unknown_faction"}
	if not can_donate_tonight(faction_id):
		return {"ok": false, "reason": "already_donated_tonight"}
	if not GameState.spend_star_cores(DONATION_CORE_COST):
		return {"ok": false, "reason": "insufficient_cores"}
	var cur_night: int = int(GameState.meta.get("night_count", 0))
	var d_var: Variant = GameState.meta.get("faction_donated_night", {})
	var d_map: Dictionary = (
		(d_var as Dictionary).duplicate(true) if typeof(d_var) == TYPE_DICTIONARY else {}
	)
	d_map[String(faction_id)] = cur_night
	GameState.meta["faction_donated_night"] = d_map
	return adjust_reputation(faction_id, DONATION_REP_GAIN, true, true)


static func submit_vault_evidence(faction_id: StringName, evidence_id: StringName) -> Dictionary:
	if not FACTION_IDS.has(faction_id) or evidence_id == &"":
		return {"ok": false, "reason": "invalid_args"}
	var res: Dictionary = adjust_reputation(faction_id, EVIDENCE_REP_GAIN, true, true)
	if bool(res.get("ok", false)):
		GameState.add_star_cores(25)
		res["bonus_cores"] = 25
	return res


static func complete_recovery_bounty(faction_id: StringName) -> Dictionary:
	## Anti-deadlock repeatable low-threshold recovery bounty (+12 rep, no opposition penalty).
	if not FACTION_IDS.has(faction_id):
		return {"ok": false, "reason": "unknown_faction"}
	return adjust_reputation(faction_id, RECOVERY_BOUNTY_REP_GAIN, false, true)


static func has_perk(perk_id: StringName) -> bool:
	var raw: Variant = GameState.meta.get("faction_perks_purchased", [])
	if typeof(raw) == TYPE_ARRAY:
		return (raw as Array).has(String(perk_id))
	return false


static func purchase_faction_perk(faction_id: StringName, tier: StringName) -> Dictionary:
	if not FACTION_PERKS.has(faction_id):
		return {"ok": false, "reason": "unknown_faction"}
	var cfg: Dictionary = FACTION_PERKS[faction_id] as Dictionary
	var tier_info: Dictionary = get_tier_info(get_reputation(faction_id))
	var is_allied: bool = (tier == &"allied")
	if is_allied and not bool(tier_info.get("can_allied", false)):
		return {"ok": false, "reason": "rep_too_low"}
	if not is_allied and not bool(tier_info.get("can_trusted", false)):
		return {"ok": false, "reason": "rep_too_low"}
	var pid: StringName = (
		cfg["allied_id"] as StringName if is_allied else cfg["trusted_id"] as StringName
	)
	if has_perk(pid):
		return {"ok": false, "reason": "already_owned"}
	var base_cost: int = int(cfg["allied_cost"] if is_allied else cfg["trusted_cost"])
	var final_cost: int = maxi(1, int(round(float(base_cost) * float(tier_info["price_mult"]))))
	if not GameState.spend_star_cores(final_cost):
		return {"ok": false, "reason": "insufficient_cores"}
	var owned_raw: Variant = GameState.meta.get("faction_perks_purchased", [])
	var owned: Array = (owned_raw as Array).duplicate() if typeof(owned_raw) == TYPE_ARRAY else []
	owned.append(String(pid))
	GameState.meta["faction_perks_purchased"] = owned
	GameState.save_meta_profile()
	EventBus.meta_profile_changed.emit()
	return {"ok": true, "perk_id": pid, "cost": final_cost}


static func refresh_daily_bounties(force: bool = false) -> Array[Dictionary]:
	var night: int = GameState.get_upcoming_night_number()
	var existing_var: Variant = GameState.meta.get("daily_bounties", {})
	if (
		not force
		and typeof(existing_var) == TYPE_DICTIONARY
		and int((existing_var as Dictionary).get("night", 0)) == night
	):
		var slots_v: Variant = (existing_var as Dictionary).get("slots", [])
		if typeof(slots_v) == TYPE_ARRAY and (slots_v as Array).size() == 4:
			var typed_cached: Array[Dictionary] = []
			for s: Variant in (slots_v as Array):
				if typeof(s) == TYPE_DICTIONARY:
					typed_cached.append(s as Dictionary)
			if typed_cached.size() == 4:
				return typed_cached

	var rng := RandomNumberGenerator.new()
	rng.seed = hash("bounties:%d:%s" % [night, GameState.get_player_name()])
	var normals: Array[Dictionary] = []
	var advanceds: Array[Dictionary] = []
	var faction_tpls: Array[Dictionary] = []
	for tpl: Dictionary in BOUNTY_TEMPLATES:
		match str(tpl.get("tier", "normal")):
			"normal":
				normals.append(tpl)
			"advanced":
				advanceds.append(tpl)
			_:
				faction_tpls.append(tpl)

	var slots: Array[Dictionary] = []
	var used_tpls: Array[String] = []
	# 2 normal
	for i: int in range(2):
		if normals.is_empty():
			break
		var pick_idx: int = rng.randi_range(0, normals.size() - 1)
		var picked: Dictionary = normals[pick_idx].duplicate(true)
		normals.remove_at(pick_idx)
		var fid: StringName = FACTION_IDS[rng.randi_range(0, FACTION_IDS.size() - 1)]
		picked["id"] = "b_%d_%d" % [night, i]
		picked["faction_id"] = String(fid)
		picked["completed"] = false
		picked["claimed"] = false
		used_tpls.append(str(picked.get("template", "")))
		slots.append(picked)
	# 1 advanced
	if not advanceds.is_empty():
		var a_pick: Dictionary = advanceds[rng.randi_range(0, advanceds.size() - 1)].duplicate(true)
		var a_fid: StringName = FACTION_IDS[rng.randi_range(0, FACTION_IDS.size() - 1)]
		a_pick["id"] = "b_%d_2" % night
		a_pick["faction_id"] = String(a_fid)
		a_pick["completed"] = false
		a_pick["claimed"] = false
		slots.append(a_pick)
	# 1 faction exclusive
	if not faction_tpls.is_empty():
		var f_pick: Dictionary = faction_tpls[rng.randi_range(0, faction_tpls.size() - 1)].duplicate(true)
		var f_fid: StringName = FACTION_IDS[rng.randi_range(0, FACTION_IDS.size() - 1)]
		f_pick["id"] = "b_%d_3" % night
		f_pick["faction_id"] = String(f_fid)
		f_pick["completed"] = false
		f_pick["claimed"] = false
		slots.append(f_pick)

	GameState.meta["daily_bounties"] = {"night": night, "slots": slots}
	return slots


static func evaluate_run_bounties(run_summary: Dictionary) -> Array[Dictionary]:
	var slots: Array[Dictionary] = refresh_daily_bounties(false)
	var completed_now: Array[Dictionary] = []
	var fc_mods: Dictionary = ForecastDirector.get_active_modifiers()
	var bonus_mult: float = float(fc_mods.get("bounty_bonus_mult", 1.0))
	if (
		str(GameState.meta.get("tonight_forecast_id", "")) == "council_patrol"
		and has_perk(&"perk_council_patrol_pass")
	):
		bonus_mult = maxf(bonus_mult, 2.0)

	for idx: int in range(slots.size()):
		var b: Dictionary = slots[idx]
		if bool(b.get("claimed", false)):
			continue
		var tpl: String = str(b.get("template", ""))
		var target: int = int(b.get("target", 1))
		var ok: bool = false
		match tpl:
			"kill_with_weapon_tag":
				ok = int(run_summary.get("kills", 0)) >= target
			"light_lamps_in_run":
				ok = int(run_summary.get("lamps_lit", 0)) >= target
			"salvage_count":
				ok = int(run_summary.get("salvage_count", 0)) >= target
			"clear_without_potion":
				var outcome_s: String = str(run_summary.get("outcome", ""))
				var surv: float = float(run_summary.get("survival_sec", 0.0))
				ok = (
					int(run_summary.get("potions_used", 0)) == 0
					and (outcome_s == "victory" or outcome_s == "extracted" or surv >= 360.0)
				)
			"beat_miniboss_fast":
				var mb_sec: float = float(run_summary.get("miniboss_kill_sec", -1.0))
				ok = mb_sec > 0.0 and mb_sec <= float(target)
			"extract_midnight_cycle":
				ok = (
					str(run_summary.get("outcome", "")) == "extracted"
					and bool(run_summary.get("beyond_midnight", false))
				)
		if ok:
			b["completed"] = true
			b["claimed"] = true
			var reward_cores: int = int(round(float(int(b.get("cores", 40))) * bonus_mult))
			GameState.add_star_cores(reward_cores)
			var mat_id: StringName = StringName(str(b.get("mat_id", "")))
			var mat_qty: int = int(b.get("mat_qty", 0))
			if mat_id != &"" and mat_qty > 0:
				GameState.add_material(mat_id, mat_qty)
			var fid: StringName = StringName(str(b.get("faction_id", "starfall")))
			adjust_reputation(fid, int(b.get("rep", 10)), true, false)
			StoryDirector.emit_event(&"contract_completed", {"bounty_id": str(b.get("id", ""))})
			completed_now.append(b)
		slots[idx] = b

	if not completed_now.is_empty():
		var night: int = int((GameState.meta.get("daily_bounties", {}) as Dictionary).get("night", 0))
		GameState.meta["daily_bounties"] = {"night": night, "slots": slots}
	return completed_now


static func get_utc_date_key() -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_system(true)
	return "%04d%02d%02d" % [int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1))]


static func get_daily_seed_config(utc_date_key: String = "") -> Dictionary:
	var key: String = utc_date_key if not utc_date_key.is_empty() else get_utc_date_key()
	var rng := RandomNumberGenerator.new()
	var seed_val: int = absi(hash("port_noctis_daily:" + key))
	rng.seed = seed_val
	var chars: Array[StringName] = AssistDirector.PLAYABLE_COMPANIONS
	var regions: Array[StringName] = [&"wisteria_shallows", &"wreckmist_bay", &"sol_crater"]
	var forecasts: Array[Dictionary] = ForecastDirector.get_all_forecasts()
	var chosen_char: StringName = chars[rng.randi_range(0, chars.size() - 1)]
	var chosen_region: StringName = regions[rng.randi_range(0, regions.size() - 1)]
	var chosen_fc: String = "calm_ebbtide"
	if not forecasts.is_empty():
		chosen_fc = str(forecasts[rng.randi_range(0, forecasts.size() - 1)].get("id", "calm_ebbtide"))
	var pact_pool: Array[StringName] = []
	for p: Dictionary in EndgameDirector.NIGHT_PACTS:
		pact_pool.append(p["id"] as StringName)
	var chosen_pacts: Array[StringName] = []
	for _i: int in range(3):
		if pact_pool.is_empty():
			break
		var idx: int = rng.randi_range(0, pact_pool.size() - 1)
		chosen_pacts.append(pact_pool[idx])
		pact_pool.remove_at(idx)
	var recs: Dictionary = GameState.meta.get("daily_seed_records", {}) as Dictionary
	var rec: Dictionary = recs.get(key, {}) as Dictionary
	return {
		"date_key": key,
		"run_seed": seed_val,
		"character_id": chosen_char,
		"region_id": chosen_region,
		"forecast_id": chosen_fc,
		"pacts": chosen_pacts,
		"best_score": int(rec.get("best_score", 0)),
		"reward_claimed": bool(rec.get("reward_claimed", false)),
	}


static func record_daily_seed_finish(date_key: String, score: int, cleared: bool) -> Dictionary:
	if date_key.is_empty():
		return {"ok": false}
	var recs_var: Variant = GameState.meta.get("daily_seed_records", {})
	var recs: Dictionary = (
		(recs_var as Dictionary).duplicate(true) if typeof(recs_var) == TYPE_DICTIONARY else {}
	)
	var entry: Dictionary = (
		(recs.get(date_key, {}) as Dictionary).duplicate(true)
		if typeof(recs.get(date_key, {})) == TYPE_DICTIONARY
		else {}
	)
	var prev_best: int = int(entry.get("best_score", 0))
	entry["best_score"] = maxi(prev_best, score)
	var granted_cores: int = 0
	if cleared and not bool(entry.get("reward_claimed", false)):
		entry["reward_claimed"] = true
		granted_cores = DAILY_SEED_FIRST_CLEAR_CORES
		GameState.add_star_cores(granted_cores)
	recs[date_key] = entry
	GameState.meta["daily_seed_records"] = recs
	GameState.save_meta_profile()
	EventBus.meta_profile_changed.emit()
	return {
		"ok": true,
		"best_score": int(entry["best_score"]),
		"granted_cores": granted_cores,
		"is_new_best": score > prev_best,
	}
