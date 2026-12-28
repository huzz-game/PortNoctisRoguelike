class_name EndgameDirector
extends RefCounted
## Full-game endgame SSOT orchestrator for Port Noctis ($9.99 complete edition):
## - 16 High-Heat Night Pacts (夜行契约, Rank <= 5)
## - 6 Companion Unextinguished Oaths (未熄誓约) & Ace Seal unlocks
## - Main Core Crisis Stage (1..5)
## - Endings A / B / C state machine, 3 Hidden Relics -> Zero Pass, 3 Tide Scale Returns
## - 36-Medal Achievement Evaluator

const NIGHT_PACTS: Array[Dictionary] = [
	{"id": &"pact_01_dense_tide", "name": "黑潮翻涌", "heat": 1, "desc": "潮兽刷新密度 +20%", "mod": {"spawn_mult": 0.20}},
	{"id": &"pact_02_iron_carapace", "name": "硬壳畸变", "heat": 1, "desc": "全敌最大生命 +25%", "mod": {"enemy_hp_mult": 0.25}},
	{"id": &"pact_03_swift_abyss", "name": "急潮猎影", "heat": 1, "desc": "全敌移速 +14%", "mod": {"enemy_speed_mult": 0.14}},
	{"id": &"pact_04_razor_fang", "name": "蚀骨利爪", "heat": 1, "desc": "敌方伤害 +22%", "mod": {"enemy_dmg_mult": 0.22}},
	{"id": &"pact_05_dim_lantern", "name": "晦雾压灯", "heat": 1, "desc": "提灯暖光半径 -18%", "mod": {"light_radius_mult": -0.18}},
	{"id": &"pact_06_elite_vanguard", "name": "旧部先锋", "heat": 2, "desc": "精英出现率 +45%", "mod": {"elite_rate_mult": 0.45}},
	{"id": &"pact_07_brittle_veil", "name": "碎盾潮压", "heat": 2, "desc": "护盾上限 -35%", "mod": {"shield_mult": -0.35}},
	{"id": &"pact_08_sparse_stardust", "name": "星屑稀薄", "heat": 2, "desc": "经验获取 -15%", "mod": {"xp_mult": -0.15}},
	{"id": &"pact_09_bullet_storm", "name": "星瞳弹幕", "heat": 2, "desc": "敌弹速度 +22%", "mod": {"enemy_proj_speed": 0.22}},
	{"id": &"pact_10_short_window", "name": "急退潮窗", "heat": 2, "desc": "首领提前 90 秒降临", "mod": {"boss_early_sec": 90.0}},
	{"id": &"pact_11_armored_boss", "name": "镇域铁壁", "heat": 2, "desc": "首领与小首领生命 +40%", "mod": {"boss_hp_mult": 0.40}},
	{"id": &"pact_12_no_reroll", "name": "命定星轨", "heat": 2, "desc": "本局禁用升级重随", "mod": {"disable_reroll": 1.0}},
	{"id": &"pact_13_healing_blight", "name": "晦渊枯竭", "heat": 2, "desc": "生命回复效率 -40%", "mod": {"heal_mult": -0.40}},
	{"id": &"pact_14_midnight_fury", "name": "子夜狂怒", "heat": 3, "desc": "跨 00:00 后敌伤额外 +35%", "mod": {"midnight_dmg_mult": 0.35}},
	{"id": &"pact_15_no_lethal_guard", "name": "无盾孤行", "heat": 3, "desc": "禁用断楔余辉濒死免死", "mod": {"revive_disabled": 1.0}},
	{"id": &"pact_16_abyssal_crown", "name": "沉暮冠冕", "heat": 3, "desc": "全敌生命 +35%、移速 +12%、伤害 +25%", "mod": {"enemy_hp_mult": 0.35, "enemy_speed_mult": 0.12, "enemy_dmg_mult": 0.25}},
	# Wave 1 新增 8 条夜行契约 (#17–#24，总计 24 条、总热度 45)
	{"id": &"pact_17_solo_oath", "name": "孤行无援", "heat": 2, "desc": "禁用本局副手助战（F 键锁灰）", "mod": {"disable_assist": 1.0}},
	{"id": &"pact_18_dry_rations", "name": "暗潮断粮", "heat": 2, "desc": "禁用局内携带的便携药剂", "mod": {"disable_potion": 1.0}},
	{"id": &"pact_19_compressed_tide", "name": "急潮缩窗", "heat": 2, "desc": "倒计时压缩至 12:00（小首领 06:00、首领 02:00）", "mod": {"compressed_window": 1.0}},
	{"id": &"pact_20_fragile_lamp", "name": "残灯脆壳", "heat": 1, "desc": "古灯桩安全岛半径缩减 -20%（260px → 208px）", "mod": {"lamp_radius_mult": -0.20}},
	{"id": &"pact_21_greed_tax", "name": "贪婪税赋", "heat": 1, "desc": "局内偷渡筏与商舟商品价格翻倍（2.0×）", "mod": {"shop_price_mult": 1.0}},
	{"id": &"pact_22_chaotic_stars", "name": "失衡星象", "heat": 2, "desc": "强制叠加当夜随机高危夜况（risk >= 2）", "mod": {"force_high_risk_forecast": 1.0}},
	{"id": &"pact_23_martyr_surge", "name": "死士潮涌", "heat": 2, "desc": "精英被击杀后 0.9s 原地自爆（半径 95px）", "mod": {"elite_death_explode": 1.0}},
	{"id": &"pact_24_zero_gravity_pressure", "name": "零星重压", "heat": 3, "desc": "镇域首领战期间禁用 Space 星跃无敌帧（保留位移）", "mod": {"boss_disable_dash_invuln": 1.0}},
]

const COMPANION_OATHS: Dictionary = {
	&"wuzhong": {
		"name": "雾钟 · 沉港钟铭誓约",
		"ace_id": &"a02_harbor_bell_heart",
		"ace_name": "镇港古钟心",
		"req_mech": &"g2_2_bell_towers",
		"req_char": &"wuzhong",
		"brief": "用《司钟共鸣音叉》修复 G2-2 三联航标钟塔并找回故乡钟铭，在后 A 态与雾钟立誓。",
	},
	&"shuoxing": {
		"name": "烁星 · 观星镜轨誓约",
		"ace_id": &"a01_refract_mirror",
		"ace_name": "折跃星镜",
		"req_mech": &"g3_2_star_mirrors",
		"req_char": &"shuoxing",
		"brief": "携《折射校光镜》净化 G3-2 观星折光阵并拼出衰减报告，在后 A 态与烁星立誓。",
	},
	&"aland": {
		"name": "阿兰德 · 远征断帆誓约",
		"ace_id": &"a04_expedition_oath",
		"ace_name": "远征斩潮誓",
		"req_mech": &"g2_1_pontoon_bridge",
		"req_char": &"aland",
		"brief": "稳固 G2-1 浮桥并讨伐《黄金船骸·贪婪号》找回骑士徽章，在后 A 态与阿兰德立誓。",
	},
	&"klo": {
		"name": "克洛 · 停摆时隙誓约",
		"ace_id": &"a05_twin_hairspring",
		"ace_name": "停摆双游丝",
		"req_mech": &"g3_1_chain_bridge",
		"req_char": &"klo",
		"brief": "完成跨 00:00 零号归港信标撤离并稳固 G3-1 断链悬桥，在后 A 态与克洛立誓。",
	},
	&"beryl": {
		"name": "琉璃 · 同源灰烬誓约",
		"ace_id": &"a03_eternal_oil",
		"ace_name": "永昼星油",
		"req_mech": &"g2_3_flagship_bulkhead",
		"req_char": &"beryl",
		"brief": "完成 3 次星核觉醒并净化 G2-3 旗舰底舱见证灰烬同源，在后 A 态与琉璃立誓。",
	},
	&"old_anchor": {
		"name": "老锚 · 死誓余烬",
		"ace_id": &"a07_alchemy_resonator",
		"ace_name": "炼金谐振匣",
		"req_mech": &"",
		"req_char": &"yao",
		"brief": "在星核附魔台点亮至少 10 项永久节点，获老锚亲授炼金巅峰秘印。",
	},
}

const PRIMORDIAL_EMBERS: Dictionary = {
	&"ember_shallows": {"name": "原初火种·浅滩之芒", "region_id": &"wisteria_shallows"},
	&"ember_bay": {"name": "原初火种·雾湾之钟", "region_id": &"wreckmist_bay"},
	&"ember_crater": {"name": "原初火种·坠坑之针", "region_id": &"sol_crater"},
}

const HIDDEN_RELICS: Dictionary = {
	&"relic_scratched_emblem": {
		"name": "划痕徽记",
		"region_id": &"wisteria_shallows",
		"hint": "8 阶后于紫霜浅滩东北封面悬崖静立 5 秒",
	},
	&"relic_ticket_zero": {
		"name": "未寄出的 0 号船票",
		"region_id": &"wreckmist_bay",
		"hint": "5 阶后于沉舟雾湾旗舰密柜/漂流瓶拾取",
	},
	&"relic_broken_2345_hand": {
		"name": "折断的 23:45 指针",
		"region_id": &"sol_crater",
		"hint": "后 A 态跨 00:00 于星核坠坑深渊密封匣夺回",
	},
}

const MEDAL_IDS: Array[StringName] = [
	# 1. 潮汐征伐类 (9)
	&"m_survive_5m", &"m_kill_haishi", &"m_kill_galleon", &"m_kill_jailer",
	&"m_tide_all3", &"m_eternal_all3", &"m_ending_a", &"m_ending_b", &"m_kills_10k",
	# 2. 构筑极限类 (9)
	&"m_first_awaken", &"m_triple_awaken", &"m_crit_1000", &"m_nohit_boss",
	&"m_cores_1500", &"m_shield_500", &"m_fast_lv5", &"m_heat_10", &"m_midnight_escape",
	# 3. 角色精通类 (9)
	&"m_eternal_yao", &"m_eternal_wuzhong", &"m_eternal_shuoxing",
	&"m_eternal_aland", &"m_eternal_klo", &"m_eternal_beryl",
	&"m_all_6_chars", &"m_all_silver_stars", &"m_solo_weapon_clear",
	# 4. 隐藏考据与彩蛋类 (9)
	&"m_egg_dummy_hat", &"m_egg_bell_counter", &"m_egg_cover_cliff",
	&"m_egg_returner", &"m_egg_zero_scratch", &"m_egg_haishi_stare",
	&"m_egg_close_compass", &"m_ending_c", &"m_lamps_50",
]


static func are_night_pacts_unlocked() -> bool:
	return GameState.get_bounty_rank() <= 5 or GameState.is_region_cleared(&"wreckmist_bay")


static func get_active_pact_ids() -> Array[StringName]:
	var raw: Variant = GameState.meta.get("active_night_pacts", [])
	var out: Array[StringName] = []
	if typeof(raw) == TYPE_ARRAY:
		for item: Variant in (raw as Array):
			var sid: StringName = StringName(str(item))
			if sid != &"" and not out.has(sid):
				out.append(sid)
	return out


static func toggle_night_pact(pact_id: StringName) -> bool:
	if not are_night_pacts_unlocked():
		return false
	var active: Array[StringName] = get_active_pact_ids()
	var enabled: bool = false
	if active.has(pact_id):
		active.erase(pact_id)
		enabled = false
	else:
		active.append(pact_id)
		enabled = true
	var arr: Array[String] = []
	for sid: StringName in active:
		arr.append(String(sid))
	GameState.meta["active_night_pacts"] = arr
	GameState.save_meta_profile()
	EventBus.meta_profile_changed.emit()
	return enabled


static func get_total_pact_heat() -> int:
	var active: Array[StringName] = get_active_pact_ids()
	var total: int = 0
	for p: Dictionary in NIGHT_PACTS:
		if active.has(p["id"] as StringName):
			total += int(p.get("heat", 1))
	return total


static func get_active_pact_modifiers() -> Dictionary:
	var active: Array[StringName] = get_active_pact_ids()
	var totals: Dictionary = {
		"heat": 0,
		"core_reward_mult": 1.0,
		"spawn_mult": 1.0,
		"enemy_hp_mult": 1.0,
		"enemy_speed_mult": 1.0,
		"enemy_dmg_mult": 1.0,
		"light_radius_mult": 1.0,
		"elite_rate_mult": 1.0,
		"shield_mult": 1.0,
		"xp_mult": 1.0,
		"enemy_proj_speed": 1.0,
		"boss_early_sec": 0.0,
		"boss_hp_mult": 1.0,
		"disable_reroll": false,
		"heal_mult": 1.0,
		"midnight_dmg_mult": 1.0,
		"revive_disabled": false,
		"disable_assist": false,
		"disable_potion": false,
		"compressed_window": false,
		"lamp_radius_mult": 1.0,
		"shop_price_mult": 1.0,
		"force_high_risk_forecast": false,
		"elite_death_explode": false,
		"boss_disable_dash_invuln": false,
	}
	const BOOL_KEYS: PackedStringArray = [
		"disable_reroll",
		"revive_disabled",
		"disable_assist",
		"disable_potion",
		"compressed_window",
		"force_high_risk_forecast",
		"elite_death_explode",
		"boss_disable_dash_invuln",
	]
	for p: Dictionary in NIGHT_PACTS:
		if not active.has(p["id"] as StringName):
			continue
		var h: int = int(p.get("heat", 1))
		totals["heat"] = int(totals["heat"]) + h
		var m: Dictionary = p.get("mod", {}) as Dictionary
		for mk: Variant in m.keys():
			var k: String = str(mk)
			var val: float = float(m[mk])
			if BOOL_KEYS.has(k):
				totals[k] = true
			elif k == "boss_early_sec":
				totals[k] = float(totals[k]) + val
			else:
				totals[k] = maxf(0.25, float(totals.get(k, 1.0)) + val)
	totals["core_reward_mult"] = 1.0 + float(int(totals["heat"])) * 0.06
	return totals


static func get_main_core_crisis_stage() -> int:
	var endings: Array = GameState.meta.get("unlocked_endings", []) as Array
	if endings.has("ending_c") or endings.has("ending_b"):
		return 5
	if bool(GameState.meta.get("post_ending_a", false)):
		return 4
	if GameState.is_region_cleared(&"wreckmist_bay") or GameState.get_bounty_rank() <= 5:
		return 3
	if GameState.is_region_cleared(&"wisteria_shallows") or GameState.get_bounty_rank() <= 7:
		return 2
	return 1


static func get_main_core_stage_label() -> String:
	match get_main_core_crisis_stage():
		1:
			return "阶段 1 · 黯金稳态"
		2:
			return "阶段 2 · 雾潮告警"
		3:
			return "阶段 3 · 掘核失衡"
		4:
			return "阶段 4 · 猩红裂穹"
		_:
			return "阶段 5 · 破晓之晨"


static func get_completed_companion_oaths() -> Array[StringName]:
	var raw: Variant = GameState.meta.get("companion_oaths", [])
	var out: Array[StringName] = []
	if typeof(raw) == TYPE_ARRAY:
		for item: Variant in (raw as Array):
			var sid: StringName = StringName(str(item))
			if sid != &"" and not out.has(sid):
				out.append(sid)
	return out


static func can_complete_companion_oath(companion_id: StringName) -> bool:
	if not COMPANION_OATHS.has(companion_id):
		return false
	if get_completed_companion_oaths().has(companion_id):
		return false
	var cfg: Dictionary = COMPANION_OATHS[companion_id] as Dictionary
	if companion_id == &"old_anchor":
		var ench: Dictionary = GameState.meta.get("enchant_levels", {}) as Dictionary
		var lit_count: int = 0
		for k: Variant in ench.keys():
			if int(ench.get(k, 0)) > 0:
				lit_count += 1
		return lit_count >= 10
	if not bool(GameState.meta.get("post_ending_a", false)):
		return false
	var req_char: StringName = cfg.get("req_char", &"") as StringName
	if req_char != &"" and not GameState.is_character_unlocked(req_char):
		return false
	var req_mech: StringName = cfg.get("req_mech", &"") as StringName
	if req_mech != &"":
		var st: StringName = GameState.get_mechanism_state(req_mech)
		if st != WorldMechanismData.STATE_PURIFIED and st != WorldMechanismData.STATE_OPEN:
			return false
	return true


static func complete_companion_oath(companion_id: StringName) -> Dictionary:
	if not can_complete_companion_oath(companion_id):
		return {"ok": false, "reason": "oath_requirements_not_met"}
	var cfg: Dictionary = COMPANION_OATHS[companion_id] as Dictionary
	var oaths: Array[StringName] = get_completed_companion_oaths()
	oaths.append(companion_id)
	var out_arr: Array[String] = []
	for s: StringName in oaths:
		out_arr.append(String(s))
	GameState.meta["companion_oaths"] = out_arr
	var ace_id: StringName = cfg.get("ace_id", &"") as StringName
	if ace_id != &"":
		unlock_ace_seal(ace_id)
	AssistDirector.add_bond_xp(companion_id, AssistDirector.OATH_BOND_XP, false)
	GameState.save_meta_profile()
	StoryDirector.emit_event(&"oath_completed", {"companion_id": String(companion_id)})
	EventBus.meta_profile_changed.emit()
	return {
		"ok": true,
		"companion_id": companion_id,
		"oath_name": str(cfg.get("name", "")),
		"ace_id": ace_id,
		"ace_name": str(cfg.get("ace_name", "")),
	}


static func is_ace_seal_unlocked(ace_id: StringName) -> bool:
	var raw: Variant = GameState.meta.get("unlocked_aces", [])
	if typeof(raw) != TYPE_ARRAY:
		return false
	return (raw as Array).has(String(ace_id))


static func unlock_ace_seal(ace_id: StringName) -> bool:
	var raw: Variant = GameState.meta.get("unlocked_aces", [])
	var arr: Array = (raw as Array).duplicate() if typeof(raw) == TYPE_ARRAY else []
	var key: String = String(ace_id)
	if arr.has(key):
		return false
	arr.append(key)
	GameState.meta["unlocked_aces"] = arr
	return true


static func grant_primordial_ember(ember_id: StringName) -> bool:
	if not PRIMORDIAL_EMBERS.has(ember_id):
		return false
	var raw: Variant = GameState.meta.get("primal_embers", [])
	var arr: Array = (raw as Array).duplicate() if typeof(raw) == TYPE_ARRAY else []
	var key: String = String(ember_id)
	if arr.has(key):
		return false
	arr.append(key)
	GameState.meta["primal_embers"] = arr
	GameState.save_meta_profile()
	StoryDirector.emit_event(&"ember_secured", {"ember_id": key})
	EventBus.meta_profile_changed.emit()
	return true


static func get_primordial_ember_count() -> int:
	var raw: Variant = GameState.meta.get("primal_embers", [])
	return (raw as Array).size() if typeof(raw) == TYPE_ARRAY else 0


static func grant_hidden_relic(relic_id: StringName) -> bool:
	if not HIDDEN_RELICS.has(relic_id):
		return false
	var raw: Variant = GameState.meta.get("relics_found", [])
	var arr: Array = (raw as Array).duplicate() if typeof(raw) == TYPE_ARRAY else []
	var key: String = String(relic_id)
	if arr.has(key):
		return false
	arr.append(key)
	GameState.meta["relics_found"] = arr
	GameState.save_meta_profile()
	StoryDirector.emit_event(&"relic_found", {"relic_id": key})
	EventBus.meta_profile_changed.emit()
	return true


static func has_hidden_relic(relic_id: StringName) -> bool:
	var raw: Variant = GameState.meta.get("relics_found", [])
	if typeof(raw) != TYPE_ARRAY:
		return false
	var arr: Array = raw as Array
	if arr.has(String(relic_id)):
		return true
	if relic_id == &"relic_scratched_emblem" and arr.has("scratched_emblem"):
		return true
	return false


static func can_synthesize_zero_pass() -> bool:
	if GameState.has_adventure_item(&"item_zero_pass"):
		return false
	for relic_id: StringName in HIDDEN_RELICS.keys():
		if not has_hidden_relic(relic_id):
			return false
	return true


static func synthesize_zero_pass() -> Dictionary:
	if not can_synthesize_zero_pass():
		return {"ok": false, "reason": "missing_hidden_relics"}
	GameState.grant_adventure_item(&"item_zero_pass")
	ExpeditionDirector.grant_quest_token(&"item_zero_pass")
	GameState.save_meta_profile()
	StoryDirector.emit_event(&"relic_found", {"relic_id": "item_zero_pass"})
	return {"ok": true, "item_id": &"item_zero_pass", "name": "第零号通行证"}


static func record_tide_scale_return(region_id: StringName) -> bool:
	var raw: Variant = GameState.meta.get("tide_scale_returns", [])
	var arr: Array = (raw as Array).duplicate() if typeof(raw) == TYPE_ARRAY else []
	var key: String = String(region_id)
	if arr.has(key):
		return false
	arr.append(key)
	GameState.meta["tide_scale_returns"] = arr
	if arr.size() >= 3:
		GameState.unlock_easter_egg(&"egg_returner_all3")
	GameState.save_meta_profile()
	StoryDirector.emit_event(&"tide_returned", {"region_id": String(region_id)})
	EventBus.meta_profile_changed.emit()
	return true


static func get_tide_scale_return_count() -> int:
	var raw: Variant = GameState.meta.get("tide_scale_returns", [])
	return (raw as Array).size() if typeof(raw) == TYPE_ARRAY else 0


static func trigger_ending_a() -> Dictionary:
	var first_time: bool = not bool(GameState.meta.get("post_ending_a", false))
	GameState.meta["post_ending_a"] = true
	GameState.meta["bounty_rank"] = mini(GameState.get_bounty_rank(), 1)
	var endings: Array = (GameState.meta.get("unlocked_endings", []) as Array).duplicate()
	if not endings.has("ending_a"):
		endings.append("ending_a")
	GameState.meta["unlocked_endings"] = endings
	# Corrupt 3 region key mechanisms into Post-A CORRUPTED state
	for mid: StringName in [
		&"g1_3_abyss_wellhead",
		&"g2_3_flagship_bulkhead",
		&"g3_2_star_mirrors",
	]:
		if GameState.get_mechanism_state(mid) != WorldMechanismData.STATE_PURIFIED:
			GameState.set_mechanism_state(mid, WorldMechanismData.STATE_CORRUPTED)
	unlock_ace_seal(&"a06_zero_star_seal")
	GameState.unlock_easter_egg(&"egg_post_a_cracks_unlocked")
	if Settings.selected_title_cover == &"default":
		Settings.selected_title_cover = &"ending_a"
		Settings.save_settings()
	evaluate_medals()
	GameState.save_meta_profile()
	StoryDirector.emit_event(&"ending_completed", {"ending_id": "ending_a"})
	EventBus.meta_profile_changed.emit()
	return {"ok": true, "ending": &"ending_a", "first_time": first_time}


static func can_trigger_ending_b() -> bool:
	if not bool(GameState.meta.get("post_ending_a", false)):
		return false
	if get_primordial_ember_count() < 3:
		return false
	var companion_count: int = 0
	for cid: StringName in get_completed_companion_oaths():
		if cid != &"old_anchor":
			companion_count += 1
	return companion_count >= 2


static func complete_ending_b() -> Dictionary:
	var endings: Array = (GameState.meta.get("unlocked_endings", []) as Array).duplicate()
	if not endings.has("ending_b"):
		endings.append("ending_b")
	GameState.meta["unlocked_endings"] = endings
	GameState.meta["endless_midnight_unlocked"] = true
	Settings.selected_title_cover = &"ending_b"
	Settings.save_settings()
	evaluate_medals()
	GameState.save_meta_profile()
	StoryDirector.emit_event(&"ending_completed", {"ending_id": "ending_b"})
	EventBus.meta_profile_changed.emit()
	return {"ok": true, "ending": &"ending_b", "cover": &"ending_b"}


static func can_trigger_ending_c() -> bool:
	if not bool(GameState.meta.get("post_ending_a", false)):
		return false
	if not GameState.has_adventure_item(&"item_zero_pass"):
		return false
	return get_tide_scale_return_count() >= 3


static func complete_ending_c(choice_id: StringName = &"shatter_watch") -> Dictionary:
	var endings: Array = (GameState.meta.get("unlocked_endings", []) as Array).duplicate()
	if not endings.has("ending_c"):
		endings.append("ending_c")
	GameState.meta["unlocked_endings"] = endings
	GameState.meta["bounty_rank"] = 0
	GameState.meta["ending_c_choice"] = String(choice_id)
	GameState.meta["zero_trial_unlocked"] = true
	GameState.unlock_easter_egg(&"egg_close_compass")
	Settings.selected_title_cover = &"ending_c_dawn"
	Settings.save_settings()
	evaluate_medals()
	GameState.save_meta_profile()
	StoryDirector.emit_event(
		&"ending_completed", {"ending_id": "ending_c", "choice_id": String(choice_id)}
	)
	EventBus.meta_profile_changed.emit()
	return {"ok": true, "ending": &"ending_c", "choice": choice_id, "cover": &"ending_c_dawn"}


static func evaluate_medals() -> Array[StringName]:
	var raw: Variant = GameState.meta.get("unlocked_medals", [])
	var owned: Array = (raw as Array).duplicate() if typeof(raw) == TYPE_ARRAY else []
	var newly: Array[StringName] = []
	var endings: Array = GameState.meta.get("unlocked_endings", []) as Array
	var checks: Dictionary = {
		&"m_kill_haishi": GameState.is_region_cleared(&"wisteria_shallows"),
		&"m_kill_galleon": GameState.is_region_cleared(&"wreckmist_bay"),
		&"m_kill_jailer": GameState.is_region_cleared(&"sol_crater"),
		&"m_tide_all3": (
			GameState.is_region_difficulty_cleared(&"wisteria_shallows", &"tide")
			and GameState.is_region_difficulty_cleared(&"wreckmist_bay", &"tide")
			and GameState.is_region_difficulty_cleared(&"sol_crater", &"tide")
		),
		&"m_eternal_all3": (
			GameState.is_region_difficulty_cleared(&"wisteria_shallows", &"eternal")
			and GameState.is_region_difficulty_cleared(&"wreckmist_bay", &"eternal")
			and GameState.is_region_difficulty_cleared(&"sol_crater", &"eternal")
		),
		&"m_ending_a": endings.has("ending_a"),
		&"m_ending_b": endings.has("ending_b"),
		&"m_ending_c": endings.has("ending_c"),
		&"m_kills_10k": int(GameState.meta.get("total_kills", 0)) >= 10000,
		&"m_first_awaken": int(GameState.meta.get("total_awakenings", 0)) >= 1,
		&"m_midnight_escape": int(GameState.meta.get("midnight_extractions", 0)) >= 1,
		&"m_heat_10": int(GameState.meta.get("max_heat_cleared", 0)) >= 10,
		&"m_all_6_chars": (GameState.meta.get("unlocked_characters", []) as Array).size() >= 6,
		&"m_egg_dummy_hat": bool(GameState.meta.get("dummy_hat_unlocked", false)),
		&"m_egg_cover_cliff": has_hidden_relic(&"relic_scratched_emblem"),
		&"m_egg_returner": get_tide_scale_return_count() >= 3,
		&"m_egg_zero_scratch": GameState.has_easter_egg(&"egg_zero_scratch_unlocked"),
		&"m_egg_haishi_stare": GameState.has_easter_egg(&"egg_haishi_stare"),
		&"m_egg_close_compass": GameState.has_easter_egg(&"egg_close_compass"),
	}
	for mid: StringName in checks.keys():
		if bool(checks[mid]) and not owned.has(String(mid)):
			owned.append(String(mid))
			newly.append(mid)
	if not newly.is_empty():
		GameState.meta["unlocked_medals"] = owned
		for new_mid: StringName in newly:
			PlatformBridge.unlock_medal_achievement(new_mid)
	return newly
