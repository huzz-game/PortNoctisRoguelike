class_name AssistDirector
extends RefCounted
## Companion Bond Lv.0..5 & Assist Resonance ("F" / RB) SSOT orchestrator.
## Assist skill director with strict VIEW_SY = 0.62
## elliptical ground-footprint checks and zero coupling to the 3-ring Star Energy bar.

const VIEW_SY: float = 0.62
const BOND_XP_THRESHOLDS: Array[int] = [0, 40, 100, 180, 280, 420]
const GIFT_XP_PREFERRED: int = 25
const GIFT_XP_NORMAL: int = 8
const RUN_COMPLETE_BOND_XP: int = 15
const DIALOGUE_BOND_XP: int = 20
const OATH_BOND_XP: int = 60

const RESONANCE_MAX: float = 100.0
const RESONANCE_COST_BASE: float = 100.0
const RESONANCE_COST_LV5: float = 85.0
const ASSIST_COOLDOWN_BASE_SEC: float = 18.0
const ASSIST_COOLDOWN_LV1_SEC: float = 16.2
const ASSIST_CAST_DURATION_SEC: float = 0.9

const CHARGE_NORMAL_KILL: float = 1.2
const CHARGE_ELITE_KILL: float = 10.0
const CHARGE_BOSS_PHASE: float = 35.0
const CHARGE_PASSIVE_PER_SEC: float = 0.6

const PLAYABLE_COMPANIONS: Array[StringName] = [
	&"yao",
	&"wuzhong",
	&"shuoxing",
	&"aland",
	&"klo",
	&"beryl",
]

const ASSIST_SKILLS: Dictionary = {
	&"yao": {
		"name": "破晓星斩",
		"dmg_mult": 3.20,
		"radius": 210.0,
		"arc_deg": 180.0,
		"knockback": 90.0,
		"lv2_aura_desc": "拾取范围 +10%",
		"lv4_perk_desc": "弧光残留 3s 暖光带，带内移速 +12%",
		"lv4_zone_dur": 3.0,
		"lv4_move_speed_add": 0.12,
		"icon_path": "res://ui/hud/assets/assist_yao_32x32.png",
		"sfx": "assist_yao",
	},
	&"wuzhong": {
		"name": "镇海回澜钟",
		"dmg_mult": 2.20,
		"radius": 240.0,
		"stun_sec": 1.8,
		"clear_projectiles": true,
		"lv2_aura_desc": "受伤减免 +4%",
		"lv4_perk_desc": "震散每枚敌弹回复 1.5 点护盾（上限 30）",
		"lv4_shield_per_proj": 1.5,
		"lv4_shield_cap": 30.0,
		"icon_path": "res://ui/hud/assets/assist_wuzhong_32x32.png",
		"sfx": "assist_wuzhong",
	},
	&"shuoxing": {
		"name": "折光星幕",
		"dmg_mult": 0.95,
		"radius": 140.0,
		"prism_count": 3,
		"duration_sec": 6.0,
		"beam_interval": 0.6,
		"pierce": 2,
		"lv2_aura_desc": "暴击率 +3%",
		"lv4_perk_desc": "光束命中附加 4s 脆弱（所受伤害 +15%）",
		"lv4_vuln_dur": 4.0,
		"lv4_vuln_pct": 0.15,
		"icon_path": "res://ui/hud/assets/assist_shuoxing_32x32.png",
		"sfx": "assist_shuoxing",
	},
	&"aland": {
		"name": "远征横扫阵",
		"dmg_mult": 2.90,
		"length": 280.0,
		"width": 130.0,
		"armor_pierce": true,
		"lv2_aura_desc": "护甲 +6",
		"lv4_perk_desc": "端点落下 4s 远征战旗，旗内攻速 +15%",
		"lv4_zone_dur": 4.0,
		"lv4_atk_spd_add": 0.15,
		"icon_path": "res://ui/hud/assets/assist_aland_32x32.png",
		"sfx": "assist_aland",
	},
	&"klo": {
		"name": "停摆怀表",
		"dmg_mult": 1.80,
		"radius": 260.0,
		"duration_sec": 3.0,
		"slow_normal": 0.85,
		"slow_boss": 0.45,
		"lv2_aura_desc": "冷却缩减 +4%",
		"lv4_perk_desc": "领域结束时对域内敌群结算 180% 延迟时砂爆裂",
		"icon_path": "res://ui/hud/assets/assist_klo_32x32.png",
		"sfx": "assist_klo",
	},
	&"beryl": {
		"name": "星油焚域",
		"dmg_mult": 0.75,
		"radius": 125.0,
		"flask_count": 3,
		"duration_sec": 6.0,
		"slow_pct": 0.30,
		"lv2_aura_desc": "持续时间 +8%",
		"lv4_perk_desc": "灼烧击杀的敌人爆裂溅射 110% 余烬（半径 90px）",
		"lv4_explode_mult": 1.10,
		"lv4_explode_radius": 90.0,
		"icon_path": "res://ui/hud/assets/assist_beryl_32x32.png",
		"sfx": "assist_beryl",
	},
}


static func compute_bond_level(xp: int) -> int:
	var lv: int = 0
	for idx: int in range(BOND_XP_THRESHOLDS.size()):
		if xp >= BOND_XP_THRESHOLDS[idx]:
			lv = idx
	return clampi(lv, 0, 5)


static func get_bond_record(npc_id: StringName) -> Dictionary:
	var key: String = String(npc_id)
	var bonds_var: Variant = GameState.meta.get("companion_bonds", {})
	if typeof(bonds_var) == TYPE_DICTIONARY and (bonds_var as Dictionary).has(key):
		var raw: Variant = (bonds_var as Dictionary)[key]
		if typeof(raw) == TYPE_DICTIONARY:
			var d: Dictionary = raw as Dictionary
			var xp: int = maxi(0, int(d.get("xp", 0)))
			return {
				"xp": xp,
				"level": compute_bond_level(xp),
				"gifted_night": int(d.get("gifted_night", -1)),
			}
	return {"xp": 0, "level": 0, "gifted_night": -1}


static func get_bond_level(npc_id: StringName) -> int:
	return int(get_bond_record(npc_id).get("level", 0))


static func get_bond_xp(npc_id: StringName) -> int:
	return int(get_bond_record(npc_id).get("xp", 0))


static func can_gift_tonight(npc_id: StringName) -> bool:
	var rec: Dictionary = get_bond_record(npc_id)
	var cur_night: int = int(GameState.meta.get("night_count", 0))
	return int(rec.get("gifted_night", -1)) < cur_night


static func add_bond_xp(npc_id: StringName, delta_xp: int, save_now: bool = true) -> Dictionary:
	if npc_id == &"" or delta_xp <= 0:
		return {"ok": false, "reason": "invalid_args"}
	var key: String = String(npc_id)
	var rec: Dictionary = get_bond_record(npc_id)
	var old_lv: int = int(rec.get("level", 0))
	var new_xp: int = int(rec.get("xp", 0)) + delta_xp
	var new_lv: int = compute_bond_level(new_xp)
	rec["xp"] = new_xp
	rec["level"] = new_lv
	var bonds_var: Variant = GameState.meta.get("companion_bonds", {})
	var bonds: Dictionary = (
		(bonds_var as Dictionary).duplicate(true) if typeof(bonds_var) == TYPE_DICTIONARY else {}
	)
	bonds[key] = rec
	GameState.meta["companion_bonds"] = bonds
	StoryDirector.sync_from_game_state(false)
	StoryDirector.persist_to_game_state()
	if save_now:
		GameState.save_meta_profile()
	EventBus.meta_profile_changed.emit()
	return {
		"ok": true,
		"npc_id": npc_id,
		"xp_gained": delta_xp,
		"new_xp": new_xp,
		"old_level": old_lv,
		"new_level": new_lv,
		"leveled_up": new_lv > old_lv,
	}


static func give_bond_gift(npc_id: StringName, material_id: StringName) -> Dictionary:
	if npc_id == &"" or material_id == &"":
		return {"ok": false, "reason": "invalid_args"}
	if not ExpeditionDirector.ACT1_MATERIALS.has(material_id):
		return {"ok": false, "reason": "invalid_material"}
	if not can_gift_tonight(npc_id):
		return {"ok": false, "reason": "already_gifted_tonight"}
	if GameState.get_material_count(material_id) < 1:
		return {"ok": false, "reason": "insufficient_material"}
	if not GameState.spend_materials({String(material_id): 1}):
		return {"ok": false, "reason": "spend_failed"}
	var npc_prof: Dictionary = StoryDirector.get_npc_profile(String(npc_id))
	var preferred_mat: String = str(npc_prof.get("bond_gift_material", ""))
	var is_preferred: bool = (not preferred_mat.is_empty() and preferred_mat == String(material_id))
	var gain: int = GIFT_XP_PREFERRED if is_preferred else GIFT_XP_NORMAL
	var cur_night: int = int(GameState.meta.get("night_count", 0))
	var key: String = String(npc_id)
	var rec: Dictionary = get_bond_record(npc_id)
	rec["gifted_night"] = cur_night
	var bonds_var: Variant = GameState.meta.get("companion_bonds", {})
	var bonds: Dictionary = (
		(bonds_var as Dictionary).duplicate(true) if typeof(bonds_var) == TYPE_DICTIONARY else {}
	)
	bonds[key] = rec
	GameState.meta["companion_bonds"] = bonds
	var res: Dictionary = add_bond_xp(npc_id, gain, true)
	res["preferred"] = is_preferred
	return res


static func get_assist_damage_mult(bond_level: int) -> float:
	if bond_level >= 5:
		return 1.35
	if bond_level >= 3:
		return 1.20
	return 1.00


static func get_assist_cooldown_sec(bond_level: int) -> float:
	return ASSIST_COOLDOWN_LV1_SEC if bond_level >= 1 else ASSIST_COOLDOWN_BASE_SEC


static func get_assist_resonance_cost(bond_level: int) -> float:
	return RESONANCE_COST_LV5 if bond_level >= 5 else RESONANCE_COST_BASE


static func get_assist_spec(assist_id: StringName) -> Dictionary:
	if ASSIST_SKILLS.has(assist_id):
		return (ASSIST_SKILLS[assist_id] as Dictionary).duplicate(true)
	return {}


static func apply_lv2_passive_aura(
	stat_block: StatBlock, assist_id: StringName, bond_level: int
) -> float:
	## Applies Lv.2+ companion passive aura to StatBlock and returns extra damage reduction (0..0.04).
	if stat_block == null or assist_id == &"" or bond_level < 2:
		return 0.0
	stat_block.remove_modifiers_by_source(&"assist_lv2_aura")
	match assist_id:
		&"yao":
			stat_block.add_scoped_modifier(
				&"assist_lv2_aura", &"pickup_radius", StatRegistry.StageOp.ADD_PCT, 0.10
			)
		&"wuzhong":
			return 0.04
		&"shuoxing":
			stat_block.add_scoped_modifier(
				&"assist_lv2_aura", &"crit_chance", StatRegistry.StageOp.ADD_PCT, 0.03
			)
		&"aland":
			stat_block.add_scoped_modifier(
				&"assist_lv2_aura", &"armor", StatRegistry.StageOp.FLAT, 6.0
			)
		&"klo":
			stat_block.add_scoped_modifier(
				&"assist_lv2_aura", &"cdr", StatRegistry.StageOp.ADD_PCT, 0.04
			)
		&"beryl":
			stat_block.add_scoped_modifier(
				&"assist_lv2_aura", &"duration_mult", StatRegistry.StageOp.ADD_PCT, 0.08
			)
	return 0.0


static func is_in_ground_ellipse(origin: Vector2, target_pos: Vector2, radius: float) -> bool:
	var d: Vector2 = target_pos - origin
	var ell := Vector2(d.x, d.y / VIEW_SY)
	return ell.length() <= radius


static func find_nearest_enemy_dir(origin: Vector2, enemies: Array[EnemyBase], fallback_dir: Vector2) -> Vector2:
	var best_d2: float = INF
	var best_dir: Vector2 = fallback_dir.normalized() if fallback_dir.length_squared() > 0.01 else Vector2.RIGHT
	for e: EnemyBase in enemies:
		if e == null or not is_instance_valid(e) or e.is_dead_fast():
			continue
		var d: Vector2 = e.get_ground_global_position() - origin
		var d2: float = d.length_squared()
		if d2 < best_d2 and d2 > 0.001:
			best_d2 = d2
			best_dir = d.normalized()
	return best_dir


static func _is_enemy_boss(e: EnemyBase) -> bool:
	return e.enemy_data != null and e.enemy_data.tier == EnemyData.Tier.BOSS


static func execute_assist_cast(
	assist_id: StringName,
	bond_level: int,
	origin: Vector2,
	facing_dir: Vector2,
	player_attack: float,
	enemies: Array[EnemyBase],
	enemy_projectiles: Array[CombatProjectile]
) -> Dictionary:
	## Deterministic execution of all 6 companion assists using VIEW_SY = 0.62 elliptical ground checks.
	var spec: Dictionary = get_assist_spec(assist_id)
	if spec.is_empty():
		return {"ok": false, "reason": "unknown_assist"}
	var dmg_scale: float = get_assist_damage_mult(bond_level)
	var base_atk: float = maxf(1.0, player_attack)
	var lv4_active: bool = bond_level >= 4
	var hit_count: int = 0
	var total_damage: float = 0.0
	var cleared_proj: int = 0
	var shield_restored: float = 0.0
	var aim_dir: Vector2 = find_nearest_enemy_dir(origin, enemies, facing_dir)
	var active_field: Dictionary = {}
	var assist_wid: StringName = StringName("assist_" + String(assist_id))

	match assist_id:
		&"yao":
			var radius: float = float(spec.get("radius", 210.0))
			var dmg: float = base_atk * float(spec.get("dmg_mult", 3.20)) * dmg_scale
			var kb: float = float(spec.get("knockback", 90.0))
			for e: EnemyBase in enemies:
				if e == null or not is_instance_valid(e) or e.is_dead_fast():
					continue
				var gpos: Vector2 = e.get_ground_global_position()
				if not is_in_ground_ellipse(origin, gpos, radius):
					continue
				var to_e: Vector2 = gpos - origin
				if to_e.length_squared() > 1.0 and to_e.normalized().dot(aim_dir) < 0.0:
					continue
				var push_v: Vector2 = (to_e.normalized() if to_e.length_squared() > 1.0 else aim_dir) * kb
				if _is_enemy_boss(e):
					push_v = Vector2.ZERO
				var hres: Dictionary = e.receive_combat_hit(dmg, false, push_v, origin, assist_wid, true)
				if bool(hres.get("landed", false)):
					hit_count += 1
					total_damage += dmg
			if lv4_active:
				active_field = {
					"kind": &"yao_warm_band",
					"origin": origin,
					"radius": radius,
					"remaining": float(spec.get("lv4_zone_dur", 3.0)),
					"move_speed_add": float(spec.get("lv4_move_speed_add", 0.12)),
				}
		&"wuzhong":
			var radius: float = float(spec.get("radius", 240.0))
			var dmg: float = base_atk * float(spec.get("dmg_mult", 2.20)) * dmg_scale
			var stun_s: float = float(spec.get("stun_sec", 1.8))
			for e: EnemyBase in enemies:
				if e == null or not is_instance_valid(e) or e.is_dead_fast():
					continue
				if not is_in_ground_ellipse(origin, e.get_ground_global_position(), radius):
					continue
				var hres: Dictionary = e.receive_combat_hit(dmg, false, Vector2.ZERO, origin, assist_wid, true)
				if bool(hres.get("landed", false)):
					hit_count += 1
					total_damage += dmg
				if not _is_enemy_boss(e):
					if e.has_method("apply_stun"):
						e.call("apply_stun", stun_s)
					elif e.has_method("apply_slow"):
						e.call("apply_slow", 0.95, stun_s)
			for p: CombatProjectile in enemy_projectiles:
				if p == null or not is_instance_valid(p) or not p.visible:
					continue
				if not p.is_enemy:
					continue
				if is_in_ground_ellipse(origin, p.global_position, radius):
					p.force_despawn()
					cleared_proj += 1
			if lv4_active and cleared_proj > 0:
				shield_restored = minf(
					float(spec.get("lv4_shield_cap", 30.0)),
					float(cleared_proj) * float(spec.get("lv4_shield_per_proj", 1.5))
				)
		&"shuoxing":
			var radius: float = float(spec.get("radius", 140.0))
			var dmg: float = base_atk * float(spec.get("dmg_mult", 0.95)) * dmg_scale
			var sorted_targets: Array[EnemyBase] = []
			for e: EnemyBase in enemies:
				if e != null and is_instance_valid(e) and not e.is_dead_fast():
					if is_in_ground_ellipse(origin, e.get_ground_global_position(), radius * 2.2):
						sorted_targets.append(e)
			for idx: int in range(mini(3, sorted_targets.size())):
				var tgt: EnemyBase = sorted_targets[idx]
				var hres: Dictionary = tgt.receive_combat_hit(dmg, false, Vector2.ZERO, origin, assist_wid, true)
				if bool(hres.get("landed", false)):
					hit_count += 1
					total_damage += dmg
				if lv4_active:
					tgt.apply_bell_resonance(4.0, 0.15)
			active_field = {
				"kind": &"shuoxing_prisms",
				"origin": origin,
				"radius": radius,
				"remaining": float(spec.get("duration_sec", 6.0)),
				"tick_cd": float(spec.get("beam_interval", 0.6)),
				"tick_interval": float(spec.get("beam_interval", 0.6)),
				"beam_dmg": dmg,
				"lv4_vuln": lv4_active,
			}
		&"aland":
			var length_px: float = float(spec.get("length", 280.0))
			var half_w: float = float(spec.get("width", 130.0)) * 0.5
			var dmg: float = base_atk * float(spec.get("dmg_mult", 2.90)) * dmg_scale
			var endpoint: Vector2 = origin + aim_dir * length_px
			var perp := Vector2(-aim_dir.y, aim_dir.x)
			for e: EnemyBase in enemies:
				if e == null or not is_instance_valid(e) or e.is_dead_fast():
					continue
				var rel: Vector2 = e.get_ground_global_position() - origin
				var rel_ell := Vector2(rel.x, rel.y / VIEW_SY)
				var along: float = rel_ell.dot(aim_dir)
				var lateral: float = absf(rel_ell.dot(perp))
				if along < -24.0 or along > length_px or lateral > half_w:
					continue
				if not _is_enemy_boss(e):
					e.global_position = e.global_position.lerp(endpoint, 0.72)
				var hres: Dictionary = e.receive_combat_hit(dmg, false, Vector2.ZERO, origin, assist_wid, true)
				if bool(hres.get("landed", false)):
					hit_count += 1
					total_damage += dmg
			if lv4_active:
				active_field = {
					"kind": &"aland_banner",
					"origin": endpoint,
					"radius": 140.0,
					"remaining": float(spec.get("lv4_zone_dur", 4.0)),
					"atk_spd_add": float(spec.get("lv4_atk_spd_add", 0.15)),
				}
		&"klo":
			var radius: float = float(spec.get("radius", 260.0))
			var dur: float = float(spec.get("duration_sec", 3.0))
			var slow_norm: float = float(spec.get("slow_normal", 0.85))
			var slow_boss: float = float(spec.get("slow_boss", 0.45))
			for e: EnemyBase in enemies:
				if e == null or not is_instance_valid(e) or e.is_dead_fast():
					continue
				if not is_in_ground_ellipse(origin, e.get_ground_global_position(), radius):
					continue
				var is_b: bool = _is_enemy_boss(e)
				if e.has_method("apply_slow"):
					e.call("apply_slow", slow_boss if is_b else slow_norm, dur)
				hit_count += 1
			for p: CombatProjectile in enemy_projectiles:
				if p == null or not is_instance_valid(p) or not p.visible:
					continue
				if not p.is_enemy:
					continue
				if is_in_ground_ellipse(origin, p.global_position, radius):
					p.velocity *= (1.0 - slow_norm)
			active_field = {
				"kind": &"klo_time_dial",
				"origin": origin,
				"radius": radius,
				"remaining": dur,
				"lv4_detonate": lv4_active,
				"detonate_dmg": base_atk * float(spec.get("dmg_mult", 1.80)) * dmg_scale,
			}
		&"beryl":
			var radius: float = float(spec.get("radius", 125.0))
			var tick_dmg: float = base_atk * float(spec.get("dmg_mult", 0.75)) * dmg_scale
			var dur: float = float(spec.get("duration_sec", 6.0))
			var centers: Array[Vector2] = [
				origin + aim_dir * 92.0,
				origin + aim_dir.rotated(2.094) * 86.0,
				origin + aim_dir.rotated(-2.094) * 86.0,
			]
			for e: EnemyBase in enemies:
				if e == null or not is_instance_valid(e) or e.is_dead_fast():
					continue
				var gpos: Vector2 = e.get_ground_global_position()
				var inside: bool = false
				for c: Vector2 in centers:
					if is_in_ground_ellipse(c, gpos, radius):
						inside = true
						break
				if not inside:
					continue
				var hres: Dictionary = e.receive_combat_hit(tick_dmg, false, Vector2.ZERO, origin, assist_wid, true)
				if bool(hres.get("landed", false)):
					hit_count += 1
					total_damage += tick_dmg
				if e.has_method("apply_slow"):
					e.call("apply_slow", float(spec.get("slow_pct", 0.30)), 1.5)
			active_field = {
				"kind": &"beryl_oil_zones",
				"centers": centers,
				"radius": radius,
				"remaining": dur,
				"tick_cd": 1.0,
				"tick_interval": 1.0,
				"tick_dmg": tick_dmg,
				"lv4_explode": lv4_active,
				"explode_dmg": base_atk * float(spec.get("lv4_explode_mult", 1.10)) * dmg_scale,
				"explode_radius": float(spec.get("lv4_explode_radius", 90.0)),
			}

	return {
		"ok": true,
		"assist_id": assist_id,
		"skill_name": str(spec.get("name", "")),
		"bond_level": bond_level,
		"hit_count": hit_count,
		"total_damage": total_damage,
		"cleared_projectiles": cleared_proj,
		"shield_restored": shield_restored,
		"aim_dir": aim_dir,
		"active_field": active_field,
		"sfx": str(spec.get("sfx", "ui_click")),
	}
