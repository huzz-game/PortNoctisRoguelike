class_name UpgradeDirector
extends RefCounted
## Weighted 3-card level-up & Awakening draft generator per docs/playbooks/card.md.
## Uses a seeded local RNG (never global randf/randi).

const ALL_WEAPONS: Array[WeaponData] = [
	preload("res://weapons/data/w01_firefly_bolt.tres"),
	preload("res://weapons/data/w02_star_scatter.tres"),
	preload("res://weapons/data/w03_meteor_rain.tres"),
	preload("res://weapons/data/w04_soul_butterfly.tres"),
	preload("res://weapons/data/w05_thunder_spire.tres"),
	preload("res://weapons/data/w06_orbit_fire.tres"),
	preload("res://weapons/data/w07_lamp_post.tres"),
	preload("res://weapons/data/w08_star_oil_flask.tres"),
	preload("res://weapons/data/w09_hearth_pulse.tres"),
	preload("res://weapons/data/w10_molten_mine.tres"),
	preload("res://weapons/data/w11_star_prism.tres"),
	preload("res://weapons/data/w12_boomerang_star.tres"),
	preload("res://weapons/data/w13_timesand_saw.tres"),
	preload("res://weapons/data/w14_star_swords.tres"),
	preload("res://weapons/data/w15_echo_bell.tres"),
	preload("res://weapons/data/w16_tidebreaker_halberd.tres"),
	preload("res://weapons/data/w17_tidal_harpoon.tres"),
	preload("res://weapons/data/w18_beacon_drone.tres"),
]

const ALL_WICKS: Array[WickData] = [
	preload("res://upgrades/data/p01_stardust_needle.tres"),
	preload("res://upgrades/data/p02_wide_hood.tres"),
	preload("res://upgrades/data/p03_focus_lens.tres"),
	preload("res://upgrades/data/p04_ember_sachet.tres"),
	preload("res://upgrades/data/p05_gold_filament.tres"),
	preload("res://upgrades/data/p07_moon_veil.tres"),
	preload("res://upgrades/data/p08_longlight_resin.tres"),
	preload("res://upgrades/data/p11_dawn_shard.tres"),
	preload("res://upgrades/data/p12_gale_feather.tres"),
	preload("res://upgrades/data/p18_echo_ring.tres"),
	preload("res://upgrades/data/p20_greed_scale.tres"),
]

const ALL_ACES: Array[AceSealData] = [
	preload("res://upgrades/data/a01_refract_mirror.tres"),
	preload("res://upgrades/data/a02_harbor_bell_heart.tres"),
	preload("res://upgrades/data/a03_eternal_oil.tres"),
	preload("res://upgrades/data/a04_expedition_oath.tres"),
	preload("res://upgrades/data/a05_twin_hairspring.tres"),
	preload("res://upgrades/data/a06_zero_star_seal.tres"),
	preload("res://upgrades/data/a07_alchemy_resonator.tres"),
	preload("res://upgrades/data/a08_midnight_pact.tres"),
]

const ICON_FALLBACK: Texture2D = preload("res://assets/icons/icon_passive_lantern_24x24.png")


static func is_exclusive_innate_weapon(weapon_id: StringName) -> bool:
	if weapon_id == &"":
		return false
	for cdata: CharacterData in ContentRegistry.get_playable_characters():
		if cdata != null and cdata.innate_weapon_id == weapon_id:
			return true
	return false


static func _get_catalog_weapons() -> Array[WeaponData]:
	var reg: Array[WeaponData] = ContentRegistry.get_all_weapons()
	return reg if not reg.is_empty() else ALL_WEAPONS


static func _get_catalog_wicks() -> Array[WickData]:
	var reg: Array[WickData] = ContentRegistry.get_all_wicks()
	return reg if not reg.is_empty() else ALL_WICKS


static func _get_catalog_aces() -> Array[AceSealData]:
	var reg: Array[AceSealData] = ContentRegistry.get_all_aces()
	return reg if not reg.is_empty() else ALL_ACES


static func roll_choices(
	weapon_mgr: WeaponManager,
	player_level: int,
	rng: RandomNumberGenerator,
	count: int = DraftEconomyBalance.DRAFT_CHOICE_COUNT,
	is_reliquary: bool = false
) -> Array[Dictionary]:
	BalanceSync.ensure_core_synced()
	var pool: Array[Dictionary] = []

	# 1. Weapons (upgrade owned < Lv.5 or acquire new if < 4 extra skill slots; innate weapon never
	# takes a slot)
	var weapon_weight: float = (
		DraftEconomyBalance.WEAPON_WEIGHT_EARLY
		if player_level <= DraftEconomyBalance.EARLY_LEVEL_THRESHOLD
		else DraftEconomyBalance.WEAPON_WEIGHT_LATE
	)
	var slots_full: bool = weapon_mgr.is_extra_slots_full()
	var banned_ids: Array[StringName] = GameState.get_banned_upgrade_ids()
	var catalog_weapons: Array[WeaponData] = _get_catalog_weapons()
	var non_banned_weapons: int = 0
	for w_chk: WeaponData in catalog_weapons:
		if w_chk != null and not banned_ids.has(w_chk.weapon_id):
			non_banned_weapons += 1
	var apply_weapon_ban: bool = (not banned_ids.is_empty() and non_banned_weapons >= 6)
	for wdata: WeaponData in catalog_weapons:
		var existing: Dictionary = weapon_mgr.get_weapon_slot(wdata.weapon_id)
		if existing.is_empty() and apply_weapon_ban and banned_ids.has(wdata.weapon_id):
			continue
		if not existing.is_empty():
			var cur_lvl: int = int(existing["level"])
			if cur_lvl < SkillBalance.MAX_WEAPON_LEVEL:
				var cur_dmg: float = wdata.base_damage_mult + float(cur_lvl - 1) * wdata.damage_mult_per_level
				var next_dmg: float = wdata.base_damage_mult + float(cur_lvl) * wdata.damage_mult_per_level
				var cur_cd: float = maxf(
					SkillBalance.MIN_BASE_COOLDOWN_SEC,
					wdata.base_cooldown - float(cur_lvl - 1) * wdata.cooldown_reduction_per_level
				)
				var next_cd: float = maxf(
					SkillBalance.MIN_BASE_COOLDOWN_SEC,
					wdata.base_cooldown - float(cur_lvl) * wdata.cooldown_reduction_per_level
				)
				var delta_str: String = _format_weapon_upgrade_delta(
					wdata, cur_lvl, cur_dmg, next_dmg, cur_cd, next_cd
				)
				var invest_mult: float = (
					DraftEconomyBalance.OWNED_WEAPON_WEIGHT_MULT
					+ DraftEconomyBalance.INVESTED_LEVEL_WEIGHT_SLOPE * float(maxi(0, cur_lvl - 1))
				)
				pool.append({
					"kind": &"weapon",
					"id": wdata.weapon_id,
					"weapon": wdata,
					"title": "%s Lv.%d" % [wdata.display_name, cur_lvl + 1],
					"desc": wdata.short_desc,
					"delta": delta_str,
					"tag": "主动武装",
					"is_new": false,
					"icon": wdata.icon,
					"weight": weapon_weight * invest_mult,
				})
		elif not slots_full:
			# 4 playable heroes' innate primary weapons are 100% exclusive and NEVER enter the shared pool.
			if is_exclusive_innate_weapon(wdata.weapon_id):
				continue
			pool.append({
				"kind": &"weapon",
				"id": wdata.weapon_id,
				"weapon": wdata,
				"title": wdata.display_name,
				"desc": wdata.short_desc,
				"delta": _format_weapon_new_delta(wdata),
				"tag": "主动武装",
				"is_new": true,
				"icon": wdata.icon,
				"weight": weapon_weight,
			})

	# 2. Universal Passive Pool: driven by multi-word open tag bitsets (`PackedInt64Array`)
	var wick_weight: float = (
		DraftEconomyBalance.WICK_WEIGHT_EARLY
		if player_level <= DraftEconomyBalance.EARLY_LEVEL_THRESHOLD
		else DraftEconomyBalance.WICK_WEIGHT_LATE
	)
	var has_weapons: bool = not weapon_mgr.weapon_slots.is_empty()
	var owned_bits: PackedInt64Array = weapon_mgr.get_owned_tag_bitset()
	var catalog_wicks: Array[WickData] = _get_catalog_wicks()
	var non_banned_wicks: int = 0
	for wk_chk: WickData in catalog_wicks:
		if wk_chk != null and not banned_ids.has(wk_chk.wick_id):
			non_banned_wicks += 1
	var apply_wick_ban: bool = (not banned_ids.is_empty() and non_banned_wicks >= 6)
	for wick: WickData in catalog_wicks:
		var cur_lvl: int = 0
		if weapon_mgr.owned_wicks.has(wick.wick_id):
			var entry: Dictionary = weapon_mgr.owned_wicks[wick.wick_id] as Dictionary
			cur_lvl = int(entry["level"])
		if cur_lvl == 0 and apply_wick_ban and banned_ids.has(wick.wick_id):
			continue
		if cur_lvl >= wick.max_level:
			continue
		var req_bits: PackedInt64Array = wick.get_required_tag_bitset()
		if (
			cur_lvl == 0
			and has_weapons
			and not TagRegistry.bitset_is_empty(req_bits)
			and not TagRegistry.bitset_has_any(owned_bits, req_bits)
		):
			continue
		var aff_bits: PackedInt64Array = wick.get_affinity_tag_bitset()
		var match_cnt: int = weapon_mgr.count_owned_weapons_matching_bitset(
			aff_bits
		) if has_weapons else 0
		var affinity_mult: float = 1.0 + minf(
			DraftEconomyBalance.TAG_AFFINITY_WEIGHT_CAP,
			float(match_cnt) * DraftEconomyBalance.TAG_AFFINITY_WEIGHT_PER_WEAPON
		)
		var next_lvl: int = cur_lvl + 1
		var delta_text: String = (
			_format_wick_upgrade_delta(wick, cur_lvl, next_lvl)
			if cur_lvl > 0
			else _format_wick_new_delta(wick)
		)
		var step_txt: String = ""
		if (
			not wick.step_curve_hint.is_empty()
			and weapon_mgr.player != null
			and weapon_mgr.player.stats != null
		):
			var h_stat := StringName(str(wick.step_curve_hint.get("stat_id", "")))
			var h_step: float = float(wick.step_curve_hint.get("step_interval", 0.0))
			if h_stat != &"" and h_step > 0.0:
				var cur_v: float = weapon_mgr.player.stats.get_stat_value(h_stat, wick.get_scope_tag_bitset())
				step_txt = InfluenceIndex.format_step_progress(cur_v, h_step)
		pool.append({
			"kind": &"wick",
			"id": wick.wick_id,
			"wick": wick,
			"title": "%s Lv.%d" % [wick.display_name, next_lvl],
			"desc": wick.short_desc,
			"delta": delta_text,
			"step_progress_text": step_txt,
			"tag": "被动加持",
			"is_new": cur_lvl == 0,
			"icon": wick.icon,
			"weight": wick_weight * affinity_mult,
		})

	# 2b. T3 Single-Level Ace Seals
	if (
		DraftEconomyBalance.ACE_WEIGHT > 0.0
		and weapon_mgr.get_owned_ace_count() < DraftEconomyBalance.ACE_SOFT_CAP_PER_RUN
	):
		for ace: AceSealData in _get_catalog_aces():
			if ace == null or weapon_mgr.has_ace(ace.ace_id):
				continue
			if (
				(ace.ace_id == &"a06_zero_star_seal" or ace.ace_id == &"a08_midnight_pact")
				and not EndgameDirector.is_ace_seal_unlocked(ace.ace_id)
			):
				continue
			if player_level < ace.min_level:
				continue
			var ace_req: PackedInt64Array = ace.get_required_any_tag_bitset()
			if (
				has_weapons
				and not TagRegistry.bitset_is_empty(ace_req)
				and not TagRegistry.bitset_has_any(owned_bits, ace_req)
			):
				continue
			pool.append({
				"kind": &"ace",
				"id": ace.ace_id,
				"ace": ace,
				"title": ace.display_name,
				"desc": ace.short_desc,
				"delta": ace.delta_summary,
				"tag": "★ 王牌秘印",
				"is_new": true,
				"icon": ace.icon,
				"weight": DraftEconomyBalance.ACE_WEIGHT,
			})

	# 3. Star-Core Reliquary (is_reliquary == true):
	#    - State A: If >=1 unawakened weapon qualifies (Lv.5, or Lv.4 with A07), Slot 1 100% guarantees
	# Awakening / Marrow Mutation.
	#    - State B: If no weapon qualifies for Awakening yet, Slot 1 100% guarantees an owned <Lv.5
	# weapon upgrade!
	var picked: Array[Dictionary] = []
	var working: Array[Dictionary] = pool.duplicate()
	if is_reliquary and count > 0:
		var awake_min_lvl: int = weapon_mgr.get_awakening_min_level()
		var eligible_weapons: Array[WeaponData] = []
		for slot: Dictionary in weapon_mgr.weapon_slots:
			var wdata: WeaponData = slot["data"] as WeaponData
			if (
				wdata != null
				and int(slot["level"]) >= awake_min_lvl
				and not bool(slot["awakened"])
				and weapon_mgr.can_awaken_weapon(wdata)
			):
				eligible_weapons.append(wdata)
		if not eligible_weapons.is_empty():
			var pick_w_idx: int = rng.randi_range(0, eligible_weapons.size() - 1)
			var target_w: WeaponData = eligible_weapons[pick_w_idx]
			if weapon_mgr.unfused_marrows.is_empty():
				picked.append(_make_awakening_choice(target_w, null))
				for extra_i: int in range(eligible_weapons.size()):
					if extra_i != pick_w_idx:
						working.append(_make_awakening_choice(eligible_weapons[extra_i], null))
			else:
				var m0: MarrowData = weapon_mgr.unfused_marrows[0]
				picked.append(_make_awakening_choice(target_w, m0))
				var second_picked_w_idx: int = -1
				if count >= 2 and weapon_mgr.unfused_marrows.size() >= 2:
					var m1: MarrowData = weapon_mgr.unfused_marrows[1]
					if eligible_weapons.size() >= 2:
						second_picked_w_idx = (pick_w_idx + 1) % eligible_weapons.size()
						picked.append(_make_awakening_choice(eligible_weapons[second_picked_w_idx], m1))
					else:
						picked.append(_make_awakening_choice(target_w, m1))
				for extra_i: int in range(eligible_weapons.size()):
					if extra_i != pick_w_idx and extra_i != second_picked_w_idx:
						var m_pick: MarrowData = weapon_mgr.unfused_marrows[
							extra_i
							% weapon_mgr.unfused_marrows.size()
						]
						working.append(_make_awakening_choice(eligible_weapons[extra_i], m_pick))
		else:
			var owned_upgrade_indices: Array[int] = []
			var owned_total_w: float = 0.0
			for idx: int in range(working.size()):
				var entry_cand: Dictionary = working[idx]
				if (
					entry_cand.get("kind", &"") as StringName
				) == &"weapon" and not bool(entry_cand.get("is_new", true)):
					owned_upgrade_indices.append(idx)
					owned_total_w += float(entry_cand.get("weight", 1.0))
			if not owned_upgrade_indices.is_empty():
				var roll_ow: float = rng.randf() * maxf(owned_total_w, 0.001)
				var acc_ow: float = 0.0
				var sel_work_idx: int = owned_upgrade_indices[0]
				for cand_idx: int in owned_upgrade_indices:
					acc_ow += float(working[cand_idx].get("weight", 1.0))
					if roll_ow <= acc_ow:
						sel_work_idx = cand_idx
						break
				picked.append(working[sel_work_idx])
				working.remove_at(sel_work_idx)

	while picked.size() < count and not working.is_empty():
		var total_w: float = 0.0
		for item: Dictionary in working:
			total_w += float(item["weight"])
		var roll: float = rng.randf() * total_w
		var acc: float = 0.0
		var chosen_idx: int = 0
		for idx: int in range(working.size()):
			acc += float(working[idx]["weight"])
			if roll <= acc:
				chosen_idx = idx
				break
		picked.append(working[chosen_idx])
		working.remove_at(chosen_idx)

	# Late-game fallback if everything maxed: never empty draft!
	var fb_heal_pct: int = int(round(DraftEconomyBalance.FALLBACK_HEAL_PCT * 100.0))
	var fb_cores: int = DraftEconomyBalance.FALLBACK_BONUS_CORES
	while picked.size() < count:
		picked.append({
			"kind": &"bonus_heal_cores",
			"id": &"star_bounty_%d" % picked.size(),
			"title": "星辉余烬",
			"desc": "回复%d%%生命 · +%d星核" % [fb_heal_pct, fb_cores],
			"delta": "即时回复与补给",
			"tag": "星核补给",
			"is_new": false,
			"icon": ICON_FALLBACK,
			"weight": 1.0,
		})

	return picked


static func roll_ace_milestone_choices(
	weapon_mgr: WeaponManager,
	rng: RandomNumberGenerator,
	count: int = DraftEconomyBalance.DRAFT_CHOICE_COUNT
) -> Array[Dictionary]:
	BalanceSync.ensure_core_synced()
	var picked: Array[Dictionary] = []
	var working: Array[Dictionary] = []
	if (
		weapon_mgr != null
		and weapon_mgr.get_owned_ace_count() < DraftEconomyBalance.ACE_SOFT_CAP_PER_RUN
	):
		var has_weapons: bool = not weapon_mgr.weapon_slots.is_empty()
		var owned_bits: PackedInt64Array = weapon_mgr.get_owned_tag_bitset()
		var has_shield: bool = (
			weapon_mgr.player != null
			and weapon_mgr.player.stats.get_max_shield() > 0.0
		)
		for ace: AceSealData in _get_catalog_aces():
			if ace == null or weapon_mgr.has_ace(ace.ace_id):
				continue
			if (
				(ace.ace_id == &"a06_zero_star_seal" or ace.ace_id == &"a08_midnight_pact")
				and not EndgameDirector.is_ace_seal_unlocked(ace.ace_id)
			):
				continue
			var ace_req: PackedInt64Array = ace.get_required_any_tag_bitset()
			if (
				has_weapons
				and not TagRegistry.bitset_is_empty(ace_req)
				and not TagRegistry.bitset_has_any(owned_bits, ace_req)
			):
				continue
			var w: float = 1.0
			var aff_bits: PackedInt64Array = ace.get_affinity_tag_bitset()
			if ace.affinity_when_shielded and has_shield:
				w = DraftEconomyBalance.ACE_AFFINITY_WEIGHT_MULT
			elif (
				not TagRegistry.bitset_is_empty(aff_bits)
				and weapon_mgr.count_owned_weapons_matching_bitset(aff_bits) >= 2
			):
				w = DraftEconomyBalance.ACE_AFFINITY_WEIGHT_MULT
			working.append({
				"kind": &"ace",
				"id": ace.ace_id,
				"ace": ace,
				"title": ace.display_name,
				"desc": ace.short_desc,
				"delta": ace.delta_summary,
				"tag": "★ 王牌秘印",
				"is_new": true,
				"icon": ace.icon,
				"weight": w,
			})

	while picked.size() < count and not working.is_empty():
		var total_w: float = 0.0
		for item: Dictionary in working:
			total_w += float(item["weight"])
		var roll: float = rng.randf() * maxf(total_w, 0.001)
		var acc: float = 0.0
		var chosen_idx: int = 0
		for idx: int in range(working.size()):
			acc += float(working[idx]["weight"])
			if roll <= acc:
				chosen_idx = idx
				break
		picked.append(working[chosen_idx])
		working.remove_at(chosen_idx)

	var fb_heal_pct: int = int(round(DraftEconomyBalance.FALLBACK_HEAL_PCT * 100.0))
	var fb_cores: int = DraftEconomyBalance.FALLBACK_BONUS_CORES
	while picked.size() < count:
		picked.append({
			"kind": &"bonus_heal_cores",
			"id": &"star_bounty_%d" % picked.size(),
			"title": "星辉余烬",
			"desc": "回复%d%%生命 · +%d星核" % [fb_heal_pct, fb_cores],
			"delta": "即时回复与补给",
			"tag": "星核补给",
			"is_new": false,
			"icon": ICON_FALLBACK,
			"weight": 1.0,
		})
	return picked


static func apply_choice(
	choice: Dictionary, weapon_mgr: WeaponManager, player: PlayerController
) -> void:
	var kind: StringName = choice.get("kind", &"") as StringName
	match kind:
		&"awakening":
			var wdata: WeaponData = choice.get("weapon") as WeaponData
			var marrow: MarrowData = choice.get("marrow") as MarrowData
			if wdata != null:
				if marrow != null:
					weapon_mgr.consume_unfused_marrow(marrow.marrow_id)
				weapon_mgr.awaken_weapon(wdata.weapon_id, marrow)
		&"weapon":
			var wdata: WeaponData = choice.get("weapon") as WeaponData
			if wdata != null:
				weapon_mgr.add_or_upgrade_weapon(wdata)
		&"wick":
			var wick: WickData = choice.get("wick") as WickData
			if wick != null:
				weapon_mgr.add_or_upgrade_wick(wick)
		&"ace":
			var ace: AceSealData = choice.get("ace") as AceSealData
			if ace != null:
				weapon_mgr.add_ace(ace)
		&"bonus_heal_cores":
			player.heal_percent(DraftEconomyBalance.FALLBACK_HEAL_PCT)
			GameState.run["collected_star_cores"] = int(
				GameState.run.get("collected_star_cores", 0)
			) + DraftEconomyBalance.FALLBACK_BONUS_CORES


static func _find_matching_recipe(weapon_id: StringName, marrow: MarrowData) -> Dictionary:
	if weapon_id == &"":
		return {}
	var m_str: String = String(marrow.marrow_id) if marrow != null else ""
	for rec: Dictionary in ContentRegistry.get_awakening_recipes_for(weapon_id):
		var req_m: String = str(rec.get("marrow_id", ""))
		if req_m == m_str or (req_m.is_empty() and marrow == null):
			return rec
	return {}


static func _make_awakening_choice(wdata: WeaponData, marrow: MarrowData) -> Dictionary:
	var base_delta: String = _format_awakening_delta(wdata)
	var recipe: Dictionary = _find_matching_recipe(wdata.weapon_id, marrow)
	if not recipe.is_empty():
		var rec_title: String = str(recipe.get("awakened_title", ""))
		if rec_title.is_empty():
			rec_title = (
				"%s·%s"
				% [wdata.awakened_name, marrow.awaken_suffix]
			) if marrow != null else wdata.awakened_name
		var rec_desc: String = str(recipe.get("awakened_desc", wdata.awakened_desc))
		var rec_delta: String = str(
			recipe.get("delta_line", marrow.card_delta_line if marrow != null else base_delta)
		)
		return {
			"kind": &"awakening",
			"id": wdata.weapon_id,
			"weapon": wdata,
			"marrow": marrow,
			"title": rec_title,
			"desc": rec_desc,
			"delta": "%s\n%s" % [rec_delta, base_delta.split("\n")[0]] if marrow != null else rec_delta,
			"tag": "★ 星髓共鸣" if marrow != null else "★ 星核觉醒",
			"is_new": false,
			"icon": wdata.icon,
			"weight": DraftEconomyBalance.AWAKENING_WEIGHT,
		}
	if marrow != null:
		return {
			"kind": &"awakening",
			"id": wdata.weapon_id,
			"weapon": wdata,
			"marrow": marrow,
			"title": "%s·%s" % [wdata.awakened_name, marrow.awaken_suffix],
			"desc": wdata.awakened_desc,
			"delta": "%s\n%s" % [marrow.card_delta_line, base_delta.split("\n")[0]],
			"tag": "★ 星髓淬变",
			"is_new": false,
			"icon": wdata.icon,
			"weight": DraftEconomyBalance.AWAKENING_WEIGHT,
		}
	return {
		"kind": &"awakening",
		"id": wdata.weapon_id,
		"weapon": wdata,
		"marrow": null,
		"title": wdata.awakened_name,
		"desc": wdata.awakened_desc,
		"delta": base_delta,
		"tag": "★ 星核觉醒",
		"is_new": false,
		"icon": wdata.icon,
		"weight": DraftEconomyBalance.AWAKENING_WEIGHT,
	}


static func format_wick_level_stats(wick: WickData, lvl: int) -> String:
	if wick == null or lvl <= 0:
		return ""
	var lines: Array[String] = []
	var lf: float = float(lvl)
	if wick.attack_speed_per_lvl > 0.0:
		lines.append("攻速 +%d%%" % int(round(wick.attack_speed_per_lvl * lf * 100.0)))
	if wick.cdr_per_lvl > 0.0:
		lines.append("冷却 -%d%%" % int(round(wick.cdr_per_lvl * lf * 100.0)))
	if wick.crit_chance_per_lvl > 0.0:
		lines.append("暴击 +%d%%" % int(round(wick.crit_chance_per_lvl * lf * 100.0)))
	if wick.crit_damage_per_lvl > 0.0:
		lines.append("暴伤 +%d%%" % int(round(wick.crit_damage_per_lvl * lf * 100.0)))
	if wick.attack_pct_per_lvl > 0.0:
		lines.append("攻击 +%d%%" % int(round(wick.attack_pct_per_lvl * lf * 100.0)))
	if wick.skill_area_per_lvl > 0.0:
		lines.append("范围 +%d%%" % int(round(wick.skill_area_per_lvl * lf * 100.0)))
	if wick.duration_pct_per_lvl > 0.0:
		lines.append("持续 +%d%%" % int(round(wick.duration_pct_per_lvl * lf * 100.0)))
	if wick.pierce_per_lvl > 0:
		lines.append("穿透 +%d" % (wick.pierce_per_lvl * lvl))
	if wick.extra_proj_per_lvl > 0:
		lines.append("数量 +%d" % (wick.extra_proj_per_lvl * lvl))
	if wick.max_shield_per_lvl > 0.0:
		lines.append("护盾 +%d" % int(round(wick.max_shield_per_lvl * lf)))
	if wick.move_speed_pct_per_lvl > 0.0:
		lines.append("移速 +%d%%" % int(round(wick.move_speed_pct_per_lvl * lf * 100.0)))
	if wick.dodge_per_lvl > 0.0:
		lines.append("闪避 +%d%%" % int(round(wick.dodge_per_lvl * lf * 100.0)))
	if wick.charge_rate_per_lvl > 0.0:
		lines.append("蓄能 +%d%%" % int(round(wick.charge_rate_per_lvl * lf * 100.0)))
	if wick.armor_per_lvl > 0.0:
		lines.append("护甲 +%d" % int(round(wick.armor_per_lvl * lf)))
	if wick.shard_xp_mult_per_lvl > 0.0:
		lines.append("经验星核 +%d%%" % int(round(wick.shard_xp_mult_per_lvl * lf * 100.0)))
	if wick.pickup_radius_pct_per_lvl > 0.0:
		lines.append("拾取 +%d%%" % int(round(wick.pickup_radius_pct_per_lvl * lf * 100.0)))
	if wick.hp_regen_per_lvl > 0.0:
		lines.append("回复 +%.1f/s" % (wick.hp_regen_per_lvl * lf))
	if wick.max_hp_per_lvl > 0.0:
		lines.append("生命 +%d" % int(round(wick.max_hp_per_lvl * lf)))
	for sm: Dictionary in wick.scoped_modifiers_per_lvl:
		var sid := StringName(str(sm.get("stat_id", "")))
		var sdef: Dictionary = StatRegistry.get_stat_def(sid)
		var lbl: String = str(sdef.get("label", String(sid)))
		var v_tot: float = float(sm.get("value", 0.0)) * lf
		if bool(sdef.get("is_int", false)):
			lines.append("%s +%d" % [lbl, int(round(v_tot))])
		else:
			lines.append("%s +%d%%" % [lbl, int(round(v_tot * 100.0))])
	return "\n".join(lines)


static func _format_wick_upgrade_delta(wick: WickData, cur_lvl: int, next_lvl: int) -> String:
	if wick == null:
		return ""
	if cur_lvl <= 0:
		return format_wick_level_stats(wick, next_lvl)
	var lines: Array[String] = []
	var cf: float = float(cur_lvl)
	var nf: float = float(next_lvl)
	if wick.attack_speed_per_lvl > 0.0:
		lines.append(
			"攻速 +%d%% → +%d%%"
			% [
				int(round(wick.attack_speed_per_lvl * cf * 100.0)),
				int(round(wick.attack_speed_per_lvl * nf * 100.0))
			]
		)
	if wick.cdr_per_lvl > 0.0:
		lines.append(
			"冷却 -%d%% → -%d%%"
			% [int(round(wick.cdr_per_lvl * cf * 100.0)), int(round(wick.cdr_per_lvl * nf * 100.0))]
		)
	if wick.crit_chance_per_lvl > 0.0:
		lines.append(
			"暴击 +%d%% → +%d%%"
			% [
				int(round(wick.crit_chance_per_lvl * cf * 100.0)),
				int(round(wick.crit_chance_per_lvl * nf * 100.0))
			]
		)
	if wick.crit_damage_per_lvl > 0.0:
		lines.append(
			"暴伤 +%d%% → +%d%%"
			% [
				int(round(wick.crit_damage_per_lvl * cf * 100.0)),
				int(round(wick.crit_damage_per_lvl * nf * 100.0))
			]
		)
	if wick.attack_pct_per_lvl > 0.0:
		lines.append(
			"攻击 +%d%% → +%d%%"
			% [
				int(round(wick.attack_pct_per_lvl * cf * 100.0)),
				int(round(wick.attack_pct_per_lvl * nf * 100.0))
			]
		)
	if wick.skill_area_per_lvl > 0.0:
		lines.append(
			"范围 +%d%% → +%d%%"
			% [
				int(round(wick.skill_area_per_lvl * cf * 100.0)),
				int(round(wick.skill_area_per_lvl * nf * 100.0))
			]
		)
	if wick.duration_pct_per_lvl > 0.0:
		lines.append(
			"持续 +%d%% → +%d%%"
			% [
				int(round(wick.duration_pct_per_lvl * cf * 100.0)),
				int(round(wick.duration_pct_per_lvl * nf * 100.0))
			]
		)
	if wick.pierce_per_lvl > 0:
		lines.append("穿透 +%d → +%d" % [wick.pierce_per_lvl * cur_lvl, wick.pierce_per_lvl * next_lvl])
	if wick.extra_proj_per_lvl > 0:
		lines.append(
			"数量 +%d → +%d"
			% [wick.extra_proj_per_lvl * cur_lvl, wick.extra_proj_per_lvl * next_lvl]
		)
	if wick.max_shield_per_lvl > 0.0:
		lines.append(
			"护盾 +%d → +%d"
			% [int(round(wick.max_shield_per_lvl * cf)), int(round(wick.max_shield_per_lvl * nf))]
		)
	if wick.move_speed_pct_per_lvl > 0.0:
		lines.append(
			"移速 +%d%% → +%d%%"
			% [
				int(round(wick.move_speed_pct_per_lvl * cf * 100.0)),
				int(round(wick.move_speed_pct_per_lvl * nf * 100.0))
			]
		)
	if wick.dodge_per_lvl > 0.0:
		lines.append(
			"闪避 +%d%% → +%d%%"
			% [int(round(wick.dodge_per_lvl * cf * 100.0)), int(round(wick.dodge_per_lvl * nf * 100.0))]
		)
	if wick.charge_rate_per_lvl > 0.0:
		lines.append(
			"蓄能 +%d%% → +%d%%"
			% [
				int(round(wick.charge_rate_per_lvl * cf * 100.0)),
				int(round(wick.charge_rate_per_lvl * nf * 100.0))
			]
		)
	if wick.armor_per_lvl > 0.0:
		lines.append(
			"护甲 +%d → +%d"
			% [int(round(wick.armor_per_lvl * cf)), int(round(wick.armor_per_lvl * nf))]
		)
	if wick.shard_xp_mult_per_lvl > 0.0:
		lines.append(
			"经验星核 +%d%% → +%d%%"
			% [
				int(round(wick.shard_xp_mult_per_lvl * cf * 100.0)),
				int(round(wick.shard_xp_mult_per_lvl * nf * 100.0))
			]
		)
	if wick.pickup_radius_pct_per_lvl > 0.0:
		lines.append(
			"拾取 +%d%% → +%d%%"
			% [
				int(round(wick.pickup_radius_pct_per_lvl * cf * 100.0)),
				int(round(wick.pickup_radius_pct_per_lvl * nf * 100.0))
			]
		)
	if wick.hp_regen_per_lvl > 0.0:
		lines.append("回复 +%.1f/s → +%.1f/s" % [wick.hp_regen_per_lvl * cf, wick.hp_regen_per_lvl * nf])
	if wick.max_hp_per_lvl > 0.0:
		lines.append(
			"生命 +%d → +%d"
			% [int(round(wick.max_hp_per_lvl * cf)), int(round(wick.max_hp_per_lvl * nf))]
		)
	for sm2: Dictionary in wick.scoped_modifiers_per_lvl:
		var sid2 := StringName(str(sm2.get("stat_id", "")))
		var sdef2: Dictionary = StatRegistry.get_stat_def(sid2)
		var lbl2: String = str(sdef2.get("label", String(sid2)))
		var val_step: float = float(sm2.get("value", 0.0))
		if bool(sdef2.get("is_int", false)):
			lines.append("%s +%d → +%d" % [lbl2, int(round(val_step * cf)), int(round(val_step * nf))])
		else:
			lines.append(
				"%s +%d%% → +%d%%"
				% [lbl2, int(round(val_step * cf * 100.0)), int(round(val_step * nf * 100.0))]
			)
	return "\n".join(lines)


static func _format_weapon_new_delta(wdata: WeaponData) -> String:
	if wdata == null:
		return ""
	if wdata.has_open_tag(&"delivery.orbit"):
		return "倍率 %.1f×\n护身%s %d 颗" % [
			wdata.base_damage_mult, wdata.count_unit if not wdata.count_unit.is_empty() else "火球",
			wdata.base_projectiles
		]
	var spec: WeaponSpec = wdata.get_compiled_spec()
	if not spec.burst_mult_table.is_empty():
		return "爆破 %.1f×\n冷却 %.2fs" % [spec.burst_mult_table[0], wdata.base_cooldown]
	return "倍率 %.1f×\n冷却 %.2fs" % [wdata.base_damage_mult, wdata.base_cooldown]


static func _format_weapon_upgrade_delta(
	wdata: WeaponData,
	cur_lvl: int,
	cur_dmg: float,
	next_dmg: float,
	cur_cd: float,
	next_cd: float
) -> String:
	var next_lvl: int = cur_lvl + 1
	if wdata.has_open_tag(&"delivery.orbit"):
		var cur_orbs: int = wdata.base_projectiles + int(floor(float(cur_lvl) * 0.5))
		var next_orbs: int = wdata.base_projectiles + int(floor(float(next_lvl) * 0.5))
		var unit_lbl: String = wdata.count_unit if not wdata.count_unit.is_empty() else "火球"
		if next_orbs > cur_orbs:
			return "倍率 %.1f× → %.1f×\n%s %d → %d 颗" % [cur_dmg, next_dmg, unit_lbl, cur_orbs, next_orbs]
		return "倍率 %.1f× → %.1f×\n常驻护身环绕" % [cur_dmg, next_dmg]
	var spec: WeaponSpec = wdata.get_compiled_spec()
	if not spec.burst_mult_table.is_empty():
		var c_idx: int = clampi(cur_lvl - 1, 0, spec.burst_mult_table.size() - 1)
		var n_idx: int = clampi(next_lvl - 1, 0, spec.burst_mult_table.size() - 1)
		var w_tag: String = ""
		if not spec.deploy_count_table.is_empty():
			var cur_w: int = spec.deploy_count_table[
				clampi(cur_lvl - 1, 0, spec.deploy_count_table.size() - 1)
			]
			var next_w: int = spec.deploy_count_table[
				clampi(next_lvl - 1, 0, spec.deploy_count_table.size() - 1)
			]
			if next_w > cur_w:
				w_tag = " · %s+1" % (wdata.count_unit if not wdata.count_unit.is_empty() else "阵楔")
		return "爆破 %.1f× → %.1f×\n冷却 %.2fs → %.2fs%s" % [
			spec.burst_mult_table[c_idx],
			spec.burst_mult_table[n_idx],
			cur_cd,
			next_cd,
			w_tag,
		]
	var extra_tag: String = ""
	if wdata.has_open_tag(&"amount") and not wdata.count_unit.is_empty():
		if (
			next_lvl == SkillBalance.LEVEL_BONUS_PROJ_THRESHOLD
			or (wdata.lv5_bonus_count > 0 and next_lvl == SkillBalance.MAX_WEAPON_LEVEL)
		):
			extra_tag = " · %s+1" % wdata.count_unit
	return "倍率 %.1f× → %.1f×\n冷却 %.2fs → %.2fs%s" % [cur_dmg, next_dmg, cur_cd, next_cd, extra_tag]


static func _format_awakening_delta(wdata: WeaponData) -> String:
	if wdata != null and not wdata.awakening_delta.is_empty():
		return wdata.awakening_delta
	return SkillBalance.AWAKENING_CARD_DELTA_TEXT


static func _format_wick_new_delta(wick: WickData) -> String:
	return format_wick_level_stats(wick, 1)
