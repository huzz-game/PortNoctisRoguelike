class_name OutpostDirector
extends RefCounted
## Wave 2 Uninhabited Coastal Outpost Director (H6 / H7 / H8).
## Enforces the dome boundary law: H6/H7/H8 are unmanned ebb-tide bronze sealed
## outposts (0 permanent residents) upgraded Lv.0 -> Lv.3 for 4,200 star cores total.

const OUTPOST_IDS: Array[StringName] = [
	&"h6_wisteria_lighthouse",
	&"h7_driftwood_flotilla",
	&"h8_starwatch_spire",
]

const MAX_LEVEL: int = 3

const OUTPOST_SPECS: Dictionary = {
	&"h6_wisteria_lighthouse": {
		"id": &"h6_wisteria_lighthouse",
		"code": "H6",
		"name": "紫藤古灯塔封舱哨",
		"region_group": "r1",
		"regions": ["wisteria_shallows"],
		"prereq_mechanism": &"g1_1_north_lamp_gate",
		"permanent_residents": false,
		"sprites": [
			"res://stages/common/assets/outposts/h6_wisteria_lighthouse_lv0.png",
			"res://stages/common/assets/outposts/h6_wisteria_lighthouse_lv1.png",
			"res://stages/common/assets/outposts/h6_wisteria_lighthouse_lv2.png",
			"res://stages/common/assets/outposts/h6_wisteria_lighthouse_lv3.png",
		],
		"levels": {
			1: {
				"cores": 200,
				"materials": {&"m_r1_01_phosphor": 8, &"m_r1_02_wisteria_resin": 8},
				"summary": "解锁 R1 出生点旁暖灯补给舱（单局免费领 1 瓶便携回血膏）",
			},
			2: {
				"cores": 450,
				"materials": {&"m_r1_03_bronze_shard": 12, &"m_r1_04_bell_ash": 6},
				"summary": "灯塔旋转光束启动，每 30s 破除周边敌方潜行与护盾 3s",
			},
			3: {
				"cores": 750,
				"materials": {&"m_r1_03_bronze_shard": 18, &"m_r1_04_bell_ash": 10},
				"summary": "R1 全域安全岛打捞必出 Good+；开局自带 1 座已点亮古灯桩",
			},
		},
	},
	&"h7_driftwood_flotilla": {
		"id": &"h7_driftwood_flotilla",
		"code": "H7",
		"name": "雾湾抗潮铁驳哨",
		"region_group": "r2",
		"regions": ["wreckmist_bay"],
		"prereq_mechanism": &"g2_1_pontoon_bridge",
		"permanent_residents": false,
		"sprites": [
			"res://stages/common/assets/outposts/h7_driftwood_flotilla_lv0.png",
			"res://stages/common/assets/outposts/h7_driftwood_flotilla_lv1.png",
			"res://stages/common/assets/outposts/h7_driftwood_flotilla_lv2.png",
			"res://stages/common/assets/outposts/h7_driftwood_flotilla_lv3.png",
		],
		"levels": {
			1: {
				"cores": 200,
				"materials": {&"m_r2_01_wreck_tar": 8, &"m_r2_02_mithril_rivet": 8},
				"summary": "解锁铁驳卸货锚点，局内可中途寄回 1 次已拾取残材",
			},
			2: {
				"cores": 450,
				"materials": {&"m_r2_03_bell_sand": 12, &"m_r2_04_whale_oil_core": 6},
				"summary": "破雾信号炮上线，每 45s 发射照明弹驱雾并造成 250% 范围伤害",
			},
			3: {
				"cores": 750,
				"materials": {&"m_r2_03_bell_sand": 18, &"m_r2_04_whale_oil_core": 10},
				"summary": "R2 浓雾视野压迫降低 -35%；击败小首领额外掉落 1 份稀缺残材",
			},
		},
	},
	&"h8_starwatch_spire": {
		"id": &"h8_starwatch_spire",
		"code": "H8",
		"name": "观星崖残塔校准哨",
		"region_group": "r3",
		"regions": ["sol_crater"],
		"prereq_mechanism": &"g3_1_chain_bridge",
		"permanent_residents": false,
		"sprites": [
			"res://stages/common/assets/outposts/h8_starwatch_spire_lv0.png",
			"res://stages/common/assets/outposts/h8_starwatch_spire_lv1.png",
			"res://stages/common/assets/outposts/h8_starwatch_spire_lv2.png",
			"res://stages/common/assets/outposts/h8_starwatch_spire_lv3.png",
		],
		"levels": {
			1: {
				"cores": 200,
				"materials": {&"m_r3_01_chrono_sand": 8, &"m_r3_02_obsidian_prism": 8},
				"summary": "解锁次夜夜况预报（酒馆可提前查看明夜候选夜况）",
			},
			2: {
				"cores": 450,
				"materials": {&"m_r3_03_siphon_coil": 12, &"m_r3_04_dying_sun_ash": 6},
				"summary": "裂谷棱镜稳压：R3 危红星雷预警延长 +0.5s，圈内 +15% 充能",
			},
			3: {
				"cores": 750,
				"materials": {&"m_r3_03_siphon_coil": 18, &"m_r3_04_dying_sun_ash": 10},
				"summary": "R3 密室倒计时宽限 +6s；跨过 00:00 时立即补满 2 格聚星环",
			},
		},
	},
}


static func get_spec(outpost_id: StringName) -> Dictionary:
	return (OUTPOST_SPECS.get(outpost_id, {}) as Dictionary).duplicate(true)


static func get_all_specs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for oid: StringName in OUTPOST_IDS:
		out.append(get_spec(oid))
	return out


static func get_level(outpost_id: StringName) -> int:
	return clampi(GameState.get_outpost_level(outpost_id), 0, MAX_LEVEL)


static func get_sprite_path(outpost_id: StringName, level: int = -1) -> String:
	var spec: Dictionary = OUTPOST_SPECS.get(outpost_id, {}) as Dictionary
	if spec.is_empty():
		return ""
	var lv: int = level if level >= 0 else get_level(outpost_id)
	lv = clampi(lv, 0, MAX_LEVEL)
	var sprites: Array = spec.get("sprites", []) as Array
	if lv < sprites.size():
		return str(sprites[lv])
	return ""


static func get_total_core_budget() -> int:
	var total: int = 0
	for oid: StringName in OUTPOST_IDS:
		var spec: Dictionary = OUTPOST_SPECS.get(oid, {}) as Dictionary
		var levels: Dictionary = spec.get("levels", {}) as Dictionary
		for lv: int in range(1, MAX_LEVEL + 1):
			var lspec: Dictionary = levels.get(lv, {}) as Dictionary
			total += int(lspec.get("cores", 0))
	return total


static func is_prereq_met(outpost_id: StringName) -> bool:
	var spec: Dictionary = OUTPOST_SPECS.get(outpost_id, {}) as Dictionary
	if spec.is_empty():
		return false
	var mech_id: StringName = spec.get("prereq_mechanism", &"") as StringName
	if mech_id == &"":
		return true
	var st: StringName = GameState.get_mechanism_state(mech_id)
	return st == &"open" or st == &"purified" or st == &"resealed"


static func get_next_upgrade_cost(outpost_id: StringName) -> Dictionary:
	var cur: int = get_level(outpost_id)
	if cur >= MAX_LEVEL:
		return {}
	var spec: Dictionary = OUTPOST_SPECS.get(outpost_id, {}) as Dictionary
	var levels: Dictionary = spec.get("levels", {}) as Dictionary
	return (levels.get(cur + 1, {}) as Dictionary).duplicate(true)


static func can_upgrade(outpost_id: StringName) -> Dictionary:
	if not OUTPOST_SPECS.has(outpost_id):
		return {"ok": false, "reason": "unknown_outpost"}
	var cur: int = get_level(outpost_id)
	if cur >= MAX_LEVEL:
		return {"ok": false, "reason": "max_level"}
	if not is_prereq_met(outpost_id):
		return {"ok": false, "reason": "prereq_mechanism_locked"}
	var cost: Dictionary = get_next_upgrade_cost(outpost_id)
	var cores_needed: int = int(cost.get("cores", 0))
	if GameState.get_star_cores() < cores_needed:
		return {"ok": false, "reason": "insufficient_cores", "cores_needed": cores_needed}
	var mats: Dictionary = cost.get("materials", {}) as Dictionary
	for mid_v: Variant in mats.keys():
		var mid: StringName = StringName(str(mid_v))
		var need: int = int(mats.get(mid_v, 0))
		if GameState.get_material_count(mid) < need:
			return {"ok": false, "reason": "insufficient_materials", "missing": str(mid)}
	return {"ok": true, "next_level": cur + 1, "cost": cost}


static func upgrade_outpost(outpost_id: StringName) -> Dictionary:
	var check: Dictionary = can_upgrade(outpost_id)
	if not bool(check.get("ok", false)):
		return check
	var cost: Dictionary = check.get("cost", {}) as Dictionary
	var cores_needed: int = int(cost.get("cores", 0))
	var mats: Dictionary = cost.get("materials", {}) as Dictionary
	if not GameState.spend_star_cores(cores_needed):
		return {"ok": false, "reason": "spend_cores_failed"}
	if not GameState.spend_materials(mats):
		GameState.add_star_cores(cores_needed)
		return {"ok": false, "reason": "spend_materials_failed"}
	var next_lv: int = int(check.get("next_level", 1))
	GameState.set_outpost_level(outpost_id, next_lv)
	StoryDirector.sync_from_game_state(false)
	AudioManager.play_sfx_named("outpost_build", "SFX_Priority", 0.03, -2.0)
	return {
		"ok": true,
		"outpost_id": str(outpost_id),
		"level": next_lv,
		"summary": str(cost.get("summary", "")),
	}


static func get_outpost_id_for_region(region_id: String) -> StringName:
	for oid: StringName in OUTPOST_IDS:
		var spec: Dictionary = OUTPOST_SPECS.get(oid, {}) as Dictionary
		var regs: Array = spec.get("regions", []) as Array
		if regs.has(region_id):
			return oid
	return &""


static func get_region_outpost_bonuses(region_id: String) -> Dictionary:
	var h6_lv: int = get_level(&"h6_wisteria_lighthouse")
	var h7_lv: int = get_level(&"h7_driftwood_flotilla")
	var h8_lv: int = get_level(&"h8_starwatch_spire")
	var oid: StringName = get_outpost_id_for_region(region_id)
	return {
		"outpost_id": str(oid),
		"outpost_level": get_level(oid) if oid != &"" else 0,
		# H6 (R1 family)
		"r1_free_heal_balm": oid == &"h6_wisteria_lighthouse" and h6_lv >= 1,
		"r1_beacon_sweep_interval": 30.0 if (oid == &"h6_wisteria_lighthouse" and h6_lv >= 2) else 0.0,
		"r1_salvage_good_floor": oid == &"h6_wisteria_lighthouse" and h6_lv >= 3,
		"r1_start_lit_lamps": 1 if (oid == &"h6_wisteria_lighthouse" and h6_lv >= 3) else 0,
		# H7 (R2 family)
		"r2_material_mailback_charges": 1 if (oid == &"h7_driftwood_flotilla" and h7_lv >= 1) else 0,
		"r2_flare_cannon_interval": 45.0 if (oid == &"h7_driftwood_flotilla" and h7_lv >= 2) else 0.0,
		"r2_fog_reduction": 0.35 if (oid == &"h7_driftwood_flotilla" and h7_lv >= 3) else 0.0,
		"r2_miniboss_bonus_material": 1 if (oid == &"h7_driftwood_flotilla" and h7_lv >= 3) else 0,
		# H8 (R3 family + global forecast peek)
		"forecast_next_night_peek": h8_lv >= 1,
		"r3_lightning_warning_bonus_sec": 0.5 if (oid == &"h8_starwatch_spire" and h8_lv >= 2) else 0.0,
		"r3_prism_charge_bonus": 0.15 if (oid == &"h8_starwatch_spire" and h8_lv >= 2) else 0.0,
		"r3_vault_grace_bonus_sec": 6.0 if (oid == &"h8_starwatch_spire" and h8_lv >= 3) else 0.0,
		"r3_midnight_charge_grant": 2 if (oid == &"h8_starwatch_spire" and h8_lv >= 3) else 0,
	}
