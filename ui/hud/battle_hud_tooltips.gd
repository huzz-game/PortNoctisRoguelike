class_name BattleHudTooltips
extends RefCounted
## Tooltip payload builders extracted from BattleHud.


static func build_payload(hud: BattleHud, key: StringName) -> Dictionary:
	match key:
		&"portrait":
			return build_portrait_tooltip(hud)
		&"innate":
			return build_innate_tooltip(hud)
		&"xp":
			return build_xp_tooltip(hud)
		&"energy":
			return build_energy_tooltip(hud)
		&"star_leap":
			return build_star_leap_tooltip(hud)
		&"overload":
			return build_overload_tooltip(hud)
		&"marrows":
			return build_marrow_tray_tooltip(hud)
		&"boss_portrait":
			return build_boss_portrait_tooltip(hud)
		&"kills":
			return {
				"icon": BattleHud.ICON_KILLS,
				"title": "驱散潮兽 · %d" % hud._cached_kills,
				"subtitle": "本夜累计击杀",
				"body": "驱散暗潮与精英潮兽可掉落星屑经验、星核，并为三格聚星环充能。",
				"stats": "按 Esc 查看本夜战报与详细属性",
			}
		&"cores":
			return {
				"icon": BattleHud.ICON_STAR_CORE,
				"title": "星核 · %d" % hud._cached_cores,
				"subtitle": "本夜收集战利品",
				"body": "返港后可在落星酒馆「星核附魔台」用于永久强化角色基础能力。",
				"stats": "00:00 前星印回溯保留全部星核",
			}
		_:
			var key_str: String = String(key)
			if key_str.begins_with("slot_"):
				return build_weapon_slot_tooltip(hud, int(key_str.substr(5)))
	return {}


static func build_portrait_tooltip(hud: BattleHud) -> Dictionary:
	var char_name: String = "阿曜"
	var char_title: String = "零号寻星传人"
	var portrait_tex: Texture2D = BattleHud.PORTRAIT_DEFAULT
	if hud._player_ref != null and hud._player_ref.character_data != null:
		char_name = hud._player_ref.character_data.display_name
		char_title = hud._player_ref.character_data.title
		if hud._player_ref.character_data.portrait_texture != null:
			portrait_tex = hud._player_ref.character_data.portrait_texture

	var body_lines: Array[String] = []
	var stats_lines: Array[String] = []
	if hud._player_ref != null:
		var hc: HealthComponent = hud._player_ref.get_health_component()
		if hc != null:
			var vitals: String = "生命 %d / %d" % [
				int(round(hc.current_hp)), int(round(hc.max_hp))
			]
			if hc.max_shield > 0.0:
				vitals += " · 护盾 %d / %d" % [
					int(round(hc.current_shield)), int(round(hc.max_shield))
				]
			body_lines.append(vitals)

	if not hud._innate_weapon_slot.is_empty():
		var wdata: WeaponData = hud._innate_weapon_slot["data"] as WeaponData
		var lvl: int = int(hud._innate_weapon_slot["level"])
		var awakened: bool = bool(hud._innate_weapon_slot["awakened"])
		var wname: String = (
			wdata.awakened_name if awakened else "%s Lv.%d" % [wdata.display_name, lvl]
		)
		var wdesc: String = wdata.awakened_desc if awakened else wdata.short_desc
		body_lines.append("本命武装：%s（%s）" % [wname, wdesc])
		var st: Dictionary = _resolve_weapon_display_stats(hud, wdata, lvl, awakened)
		stats_lines.append(
			"本命武装不占自由槽 · 倍率 %.2f× · 冷却 %.2fs"
			% [float(st["dmg_mult"]), float(st["cd"])]
		)
		var dealt: int = int(st["dealt"])
		if dealt > 0:
			stats_lines.append("本局累计伤害：%d" % dealt)
	else:
		body_lines.append("本命武装：流萤点星（不占用右侧 4 格自由槽）")

	var artifact_label: String = "旧罗盘"
	if (
		hud._player_ref != null
		and hud._player_ref.character_data != null
		and not hud._player_ref.character_data.artifact_name.is_empty()
	):
		artifact_label = hud._player_ref.character_data.artifact_name

	return {
		"icon": portrait_tex,
		"title": "%s · %s" % [char_name, char_title],
		"subtitle": "Lv.%d · 器物：%s" % [hud._cached_level, artifact_label],
		"body": "\n".join(body_lines),
		"stats": "\n".join(stats_lines),
	}


static func build_marrow_tray_tooltip(hud: BattleHud) -> Dictionary:
	if hud._weapon_mgr_ref == null or hud._weapon_mgr_ref.unfused_marrows.is_empty():
		return {}
	var first_m: MarrowData = hud._weapon_mgr_ref.unfused_marrows[0]
	var lines: Array[String] = []
	for md: MarrowData in hud._weapon_mgr_ref.unfused_marrows:
		if md != null:
			lines.append("• %s：%s" % [md.display_name, md.short_desc])
	return {
		"icon": first_m.icon if first_m != null else null,
		"title": "待淬星髓（%d 枚）" % hud._weapon_mgr_ref.unfused_marrows.size(),
		"subtitle": "星忆裂隙试炼战利品",
		"body": "\n".join(lines),
		"stats": "当任意武装达 Lv.5 时开启「星核锁匣」即可将星髓永久淬入该武装",
	}


static func build_innate_tooltip(hud: BattleHud) -> Dictionary:
	if hud._innate_weapon_slot.is_empty():
		return {
			"icon": null,
			"title": "本命武装 · 流萤点星",
			"subtitle": "本命武装",
			"body": "角色专属本命武装，嵌于头像右肩，不占用右侧 4 格自由槽。",
			"stats": "升级时可提升武装等级",
		}
	return _build_weapon_entry_tooltip(hud, hud._innate_weapon_slot, true)


static func build_star_leap_tooltip(hud: BattleHud) -> Dictionary:
	var is_ready: bool = hud._cached_energy >= 1.0
	var cdata: CharacterData = hud._player_ref.character_data if hud._player_ref != null else null
	var sp_name: String = cdata.space_name if cdata != null and not cdata.space_name.is_empty() else "星跃"
	var sp_desc: String = cdata.space_desc if cdata != null and not cdata.space_desc.is_empty() else "消耗 1 格聚星环释放角色专属战术技。"
	return {
		"icon": BattleHud.ICON_STAR_LEAP,
		"title": "%s · [Space]" % sp_name,
		"subtitle": "已就绪（消耗 1 格蓄能）" if is_ready else "充能中（需满 1 格）",
		"body": sp_desc,
		"stats": "当前蓄能 %.1f / %.0f · 不缩减基础光域" % [
			hud._cached_energy, hud._cached_max_energy
		],
		"subtitle_color": (
			Color(0.549, 0.878, 0.922, 1.0) if is_ready else Color(0.66, 0.70, 0.80, 1.0)
		),
	}


static func build_overload_tooltip(hud: BattleHud) -> Dictionary:
	var is_ready: bool = hud._cached_energy >= hud._cached_max_energy
	var cdata: CharacterData = hud._player_ref.character_data if hud._player_ref != null else null
	var ov_name: String = cdata.overload_name if cdata != null and not cdata.overload_name.is_empty() else "燃夜超载"
	var ov_desc: String = cdata.overload_desc if cdata != null and not cdata.overload_desc.is_empty() else "消耗 3 格聚星环释放职业终极爆发并震碎周围轻弹。"
	return {
		"icon": BattleHud.ICON_SUN_LIT if is_ready else BattleHud.ICON_SUN_DIM,
		"title": "%s · [Q]" % ov_name,
		"subtitle": (
			"满能就绪！（消耗全部 3 格蓄能）"
			if is_ready
			else "三格聚星环未满（%.1f / %.0f）" % [hud._cached_energy, hud._cached_max_energy]
		),
		"body": ov_desc,
		"stats": "击杀潮兽、拾取星屑或重燃旧港星火台均可为三格聚星环充能",
		"title_color": (
			Color(1.0, 0.90, 0.48, 1.0) if is_ready else Color(0.86, 0.86, 0.90, 1.0)
		),
		"subtitle_color": (
			Color(1.0, 0.88, 0.42, 1.0) if is_ready else Color(0.66, 0.70, 0.80, 1.0)
		),
	}


static func build_xp_tooltip(hud: BattleHud) -> Dictionary:
	var ratio: float = clampf(
		float(hud._cached_xp) / maxf(float(hud._cached_req_xp), 1.0), 0.0, 1.0
	)
	var pct: int = int(round(ratio * 100.0))
	var xp_mult_pct: int = 100
	if hud._player_ref != null:
		xp_mult_pct = int(round(hud._player_ref.stats.get_shard_xp_mult() * 100.0))
	return {
		"icon": BattleHud.ICON_STARDUST,
		"title": "星屑经验 · Lv.%d" % hud._cached_level,
		"subtitle": "升级进度 %d / %d (%d%%)" % [hud._cached_xp, hud._cached_req_xp, pct],
		"body": "吸收潮兽析出的星屑提升等级，每次升级触发星辉三选一强化。",
		"stats": "当前经验倍率 %d%% · 余晖共鸣：拾屑蓄能 +20%%" % xp_mult_pct,
		"stats_color": Color(0.549, 0.878, 0.922, 1.0),
	}


static func build_energy_tooltip(hud: BattleHud) -> Dictionary:
	var cdata: CharacterData = hud._player_ref.character_data if hud._player_ref != null else null
	var sp_name: String = cdata.space_name if cdata != null and not cdata.space_name.is_empty() else "星跃"
	var ov_name: String = cdata.overload_name if cdata != null and not cdata.overload_name.is_empty() else "燃夜超载"
	var state_text: String = "未满 1 格 · 击杀潮兽/拾取星屑/重燃星火台充能"
	if hud._cached_energy >= hud._cached_max_energy:
		state_text = "满 3 格！可按 Q 释放 %s" % ov_name
	elif hud._cached_energy >= 1.0:
		state_text = "已蓄满 %d 格 · 可按 Space 释放 %s" % [int(floor(hud._cached_energy)), sp_name]
	var sp_short: String = cdata.space_desc if cdata != null and not cdata.space_desc.is_empty() else "消耗 1 格蓄能"
	var ov_short: String = cdata.overload_desc if cdata != null and not cdata.overload_desc.is_empty() else "消耗 3 格蓄能"
	return {
		"icon": BattleHud.ICON_PASSIVE,
		"title": "三格聚星环 · %.1f / %.0f" % [hud._cached_energy, hud._cached_max_energy],
		"subtitle": state_text,
		"body": "[Space] %s（1格）：%s\n[Q] %s（3格）：%s" % [sp_name, sp_short, ov_name, ov_short],
		"stats": "释放技能不缩减基础光域",
	}


static func build_weapon_slot_tooltip(hud: BattleHud, slot_idx: int) -> Dictionary:
	if slot_idx < 0 or slot_idx >= hud._extra_weapon_slots.size():
		return {
			"icon": null,
			"title": "空武装槽 %d" % (slot_idx + 1),
			"subtitle": "尚未装备主动武装",
			"body": "升级时选择新的主动武装将自动装备至此格。",
			"stats": "本命武装不占此 4 个自由槽（总计 5 把武装）",
			"title_color": Color(0.76, 0.80, 0.88, 1.0),
		}
	return _build_weapon_entry_tooltip(hud, hud._extra_weapon_slots[slot_idx], false)


static func build_boss_portrait_tooltip(hud: BattleHud) -> Dictionary:
	if not hud._boss_bar_box.visible:
		return {}
	var tier_str: String = "镇域小首领" if hud._boss_is_miniboss else "镇域首领"
	var hp_cur_i: int = int(ceil(hud._boss_cached_hp))
	var hp_max_i: int = int(round(hud._boss_cached_max_hp))
	var hp_per_tube: int = maxi(
		1, int(round(hud._boss_cached_max_hp / float(maxi(hud._boss_total_tubes, 1))))
	)
	var body_str: String = "当前生命：%d / %d（每管约 %d）" % [hp_cur_i, hp_max_i, hp_per_tube]
	var stats_str: String = "剩余血管 ×%d / ×%d" % [
		hud._boss_current_tube, hud._boss_total_tubes
	]
	if not hud._boss_is_miniboss:
		stats_str += " · 第 %d 阶段（60%% / 30%% 转阶段锁血）" % hud._boss_cached_phase
	var boss_prov: String = ContentRegistry.format_provenance_tooltip_line(
		&"enemy", hud._boss_cached_enemy_id
	)
	if not boss_prov.is_empty():
		stats_str += "\n" + boss_prov
	return {
		"icon": hud._boss_portrait.texture,
		"title": hud._boss_cached_name,
		"subtitle": tier_str,
		"body": body_str,
		"stats": stats_str,
		"title_color": (
			Color(0.92, 0.84, 1.0, 1.0)
			if hud._boss_is_miniboss
			else Color(1.0, 0.88, 0.56, 1.0)
		),
		"subtitle_color": (
			Color(0.74, 0.58, 0.94, 1.0)
			if hud._boss_is_miniboss
			else Color(1.0, 0.44, 0.50, 1.0)
		),
	}


static func _resolve_weapon_display_stats(
	hud: BattleHud,
	wdata: WeaponData,
	lvl: int,
	awakened: bool
) -> Dictionary:
	var r: Dictionary = (
		hud._weapon_mgr_ref.resolve_weapon_stats(wdata, lvl, awakened)
		if hud._weapon_mgr_ref != null
		else {}
	)
	var fallback_dmg: float = (
		(wdata.base_damage_mult + float(lvl - 1) * wdata.damage_mult_per_level)
		* (SkillBalance.AWAKENING_DMG_MULT if awakened else 1.0)
	)
	var fallback_cd: float = maxf(
		SkillBalance.MIN_BASE_COOLDOWN_SEC,
		wdata.base_cooldown - float(lvl - 1) * wdata.cooldown_reduction_per_level
	)
	var dealt: int = (
		hud._weapon_mgr_ref.get_weapon_damage(wdata.weapon_id)
		if hud._weapon_mgr_ref != null
		else 0
	)
	return {
		"dmg_mult": float(r.get("dmg_mult", fallback_dmg)),
		"cd": float(r.get("cooldown", fallback_cd)),
		"dealt": dealt,
	}


static func _build_weapon_entry_tooltip(
	hud: BattleHud,
	entry: Dictionary,
	is_innate: bool
) -> Dictionary:
	var wdata: WeaponData = entry["data"] as WeaponData
	var lvl: int = int(entry["level"])
	var awakened: bool = bool(entry["awakened"])
	var marrow: MarrowData = entry.get("marrow") as MarrowData
	var need_resonance: bool = (lvl >= 5 and not awakened)
	var st: Dictionary = _resolve_weapon_display_stats(hud, wdata, lvl, awakened)
	var dmg_mult: float = float(st["dmg_mult"])
	var cd: float = float(st["cd"])
	var dealt: int = int(st["dealt"])
	var disp_name: String = (
		"%s·%s" % [wdata.awakened_name, marrow.awaken_suffix]
		if (awakened and marrow != null)
		else wdata.awakened_name
	)
	var title_str: String = (
		"★ %s" % disp_name if awakened else "%s Lv.%d" % [wdata.display_name, lvl]
	)
	var awaken_lbl: String = "本命星核觉醒" if is_innate else "星核觉醒"
	var base_lbl: String = "本命武装" if is_innate else "主动武装"
	var sub_str: String = (
		("星髓淬变 · %s" % marrow.display_name if marrow != null else awaken_lbl)
		if awakened
		else ("星核待启封" if need_resonance else base_lbl)
	)
	var sub_col: Color = (
		Color(0.957, 0.678, 0.988, 1.0)
		if awakened
		else (
			Color(1.0, 0.88, 0.48, 1.0)
			if need_resonance
			else Color(0.549, 0.878, 0.922, 1.0)
		)
	)
	var desc_str: String = wdata.short_desc
	if awakened:
		desc_str = (
			"%s\n%s" % [wdata.awakened_desc, marrow.short_desc]
			if marrow != null
			else wdata.awakened_desc
		)
	elif need_resonance:
		desc_str = (
			"%s\n开启「星核锁匣」即可完成终阶蜕变（携淬火星髓可异变进化）"
			% wdata.short_desc
		)
	var stats_str: String = (
		"倍率 %.1f× · 常驻护身环绕" % dmg_mult
		if wdata.has_open_tag(&"delivery.orbit")
		else "倍率 %.1f× · 冷却 %.2fs" % [dmg_mult, cd]
	)
	if dealt > 0:
		stats_str += " · 累计输出 %d" % dealt
	var prov: String = ContentRegistry.format_provenance_tooltip_line(
		&"weapon", wdata.weapon_id
	)
	if not prov.is_empty():
		stats_str += "\n" + prov
	return {
		"icon": wdata.icon,
		"title": title_str,
		"subtitle": sub_str,
		"body": desc_str,
		"stats": stats_str,
		"title_color": (
			Color(1.0, 0.90, 0.52, 1.0) if awakened else Color(1.0, 0.941, 0.659, 1.0)
		),
		"subtitle_color": sub_col,
	}
