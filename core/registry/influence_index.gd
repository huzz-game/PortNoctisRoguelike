class_name InfluenceIndex
extends RefCounted
## 100% statically derivable build influence index (Zero "脚本效果，未知" black-box text!).
## Computes which owned/catalog weapons are benefited by any Passive Boost (`WickData`),
## Ace Seal (`AceSealData`), Tempered Marrow (`MarrowData`), or Meta Upgrade, including:
## - Live + standard-active-envelope evaluation (`A02` shielded, `A06` overload, `A08` midnight,
## `A03/A04` vuln)
## - Cap saturation graying (`is_saturated` when player's StatBlock already hit effective cap)
## - Step-curve integer threshold progress (`step_progress_text`, e.g. `"16%/20%"`).


static func query_wick_influence(
	wick: WickData,
	weapon_slots: Array[Dictionary],
	stats: StatBlock
) -> Array[Dictionary]:
	if wick == null:
		return []
	var touched_stats: Array[StringName] = wick.get_modified_stat_ids()
	var scope_bits: PackedInt64Array = wick.get_scope_tag_bitset()
	return _evaluate_weapons_against_stats(touched_stats, scope_bits, weapon_slots, stats, false)


static func query_ace_influence(
	ace: AceSealData,
	weapon_slots: Array[Dictionary],
	stats: StatBlock
) -> Array[Dictionary]:
	if ace == null:
		return []
	var touched_stats: Array[StringName] = ace.get_influenced_stat_ids()
	var req_bits: PackedInt64Array = ace.get_required_any_tag_bitset()
	# Ace Seals use standard-active-envelope preview so conditional seals (`A02/A03/A04/A06/A08`) never
	# read as dead/0!
	return _evaluate_weapons_against_stats(touched_stats, req_bits, weapon_slots, stats, true)


static func format_step_progress(current_value: float, step_interval: float) -> String:
	if step_interval <= 0.0001:
		return ""
	var rem: float = fmod(maxf(0.0, current_value), step_interval)
	var cur_pct: int = int(round(rem * 100.0))
	var step_pct: int = int(round(step_interval * 100.0))
	return "%d%%/%d%%" % [cur_pct, step_pct]


static func is_stat_saturated(stat_id: StringName, stats: StatBlock) -> bool:
	if stats == null:
		return false
	match stat_id:
		&"crit_chance":
			# With A01 or standard crit overflow (>0), crit_chance overflow converts to crit_damage -> NOT
			# wasted!
			if stats.crit_overflow_mult > 0.01:
				return false
			return stats.get_raw_crit_chance() >= stats.get_effective_crit_cap() - 0.0001
		&"cdr":
			return stats.get_cdr() >= stats.get_effective_cdr_cap() - 0.0001
		&"skill_area":
			return stats.get_skill_area() >= stats.get_effective_area_cap() - 0.0001
		&"duration_mult":
			var sm_d: Dictionary = stats._accumulate_stage_mods(&"duration_mult")
			return stats.get_duration_mult() >= (stats.duration_mult_cap + float(sm_d["cap_add"])) - 0.0001
		&"dodge":
			return stats.get_dodge() >= StatRegistry.get_absolute_ceiling(&"dodge") - 0.0001
		&"attack_speed":
			var sm_as: Dictionary = stats._accumulate_stage_mods(&"attack_speed")
			var shield_spd: float = stats.ace_shield_atk_spd_bonus if stats.is_shield_active else 0.0
			var perm_as: float = (
				1.0
				+ stats.bonus_attack_speed
				+ shield_spd
				+ float(sm_as["add_pct"])
				+ float(sm_as["flat"])
			) * float(sm_as["more"])
			return perm_as >= (StatBlock.ATTACK_SPEED_CAP + float(sm_as["cap_add"])) - 0.0001
		&"extra_projectiles":
			var sm_ep: Dictionary = stats._accumulate_stage_mods(&"extra_projectiles")
			var cap_ep: int = PlayerBalance.EXTRA_PROJECTILES_CAP + int(round(float(sm_ep["cap_add"])))
			return stats.get_extra_projectiles() >= cap_ep
	return false


static func _evaluate_weapons_against_stats(
	touched_stats: Array[StringName],
	scope_bits: PackedInt64Array,
	weapon_slots: Array[Dictionary],
	stats: StatBlock,
	standard_envelope: bool
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if touched_stats.is_empty() and TagRegistry.bitset_is_empty(scope_bits):
		return results

	# Non-weapon defensive/economy stats return empty weapon list cleanly (no false "unknown" warning)
	# Expand transitive downstream stats reachable through registered StatRegistry DAG conversions
	var expanded_stats: Array[StringName] = touched_stats.duplicate()
	var conv_list: Array[Dictionary] = StatRegistry.get_registered_conversions()
	if not conv_list.is_empty():
		var head_c: int = 0
		while head_c < expanded_stats.size():
			var cur_s: StringName = expanded_stats[head_c]
			head_c += 1
			for cv: Dictionary in conv_list:
				if (cv.get("from", &"") as StringName) == cur_s:
					var dst_s: StringName = cv.get("to", &"") as StringName
					if dst_s != &"" and not expanded_stats.has(dst_s):
						expanded_stats.append(dst_s)

	var has_weapon_stat: bool = standard_envelope
	var required_tag_union: PackedInt64Array = TagRegistry.empty_bitset()
	var affects_all_weapons: bool = false
	var all_saturated: bool = not expanded_stats.is_empty()

	for sid: StringName in expanded_stats:
		if not is_stat_saturated(sid, stats):
			all_saturated = false
		if sid == &"attack" or sid == &"vuln":
			has_weapon_stat = true
			affects_all_weapons = true
		elif sid == &"attack_speed" or sid == &"cdr":
			has_weapon_stat = true
			required_tag_union = TagRegistry.bitset_or(
				required_tag_union, TagRegistry.make_bitset([&"cooldown"])
			)
		elif sid == &"crit_chance" or sid == &"crit_damage":
			has_weapon_stat = true
			required_tag_union = TagRegistry.bitset_or(
				required_tag_union, TagRegistry.make_bitset([&"crit"])
			)
		elif sid == &"skill_area":
			has_weapon_stat = true
			required_tag_union = TagRegistry.bitset_or(
				required_tag_union, TagRegistry.make_bitset([&"area"])
			)
		elif sid == &"duration_mult":
			has_weapon_stat = true
			required_tag_union = TagRegistry.bitset_or(
				required_tag_union, TagRegistry.make_bitset([&"duration"])
			)
		elif sid == &"pierce":
			has_weapon_stat = true
			required_tag_union = TagRegistry.bitset_or(
				required_tag_union, TagRegistry.make_bitset([&"pierce"])
			)
		elif sid == &"extra_projectiles":
			has_weapon_stat = true
			required_tag_union = TagRegistry.bitset_or(
				required_tag_union, TagRegistry.make_bitset([&"amount"])
			)
		else:
			var sdef: Dictionary = StatRegistry.get_stat_def(sid)
			var st_tag: StringName = sdef.get("scaling_tag", &"") as StringName
			if st_tag != &"":
				has_weapon_stat = true
				required_tag_union = TagRegistry.bitset_or(
					required_tag_union, TagRegistry.make_bitset([st_tag])
				)

	if not has_weapon_stat and TagRegistry.bitset_is_empty(scope_bits):
		return results

	for slot: Dictionary in weapon_slots:
		var wdata: WeaponData = slot.get("data") as WeaponData
		if wdata == null:
			continue
		var is_awk: bool = bool(slot.get("awakened", false))
		var w_bits: PackedInt64Array = wdata.get_effective_tag_bitset(is_awk)
		var future_awk_bits: PackedInt64Array = wdata.get_effective_tag_bitset(true)
		if (
			not TagRegistry.bitset_is_empty(scope_bits)
			and not TagRegistry.bitset_has_any(future_awk_bits, scope_bits)
		):
			continue
		var matched_now: bool = affects_all_weapons or TagRegistry.bitset_is_empty(
			required_tag_union
		) or TagRegistry.bitset_has_any(
			w_bits, required_tag_union
		)
		var matched_on_awaken: bool = (not matched_now) and TagRegistry.bitset_has_any(
			future_awk_bits, required_tag_union
		)
		if not matched_now and not matched_on_awaken:
			continue
		results.append({
			"weapon_id": wdata.weapon_id,
			"display_name": wdata.awakened_name if is_awk else wdata.display_name,
			"icon": wdata.icon,
			"active_now": matched_now,
			"unlocks_on_awaken": matched_on_awaken,
			"is_saturated": all_saturated,
			"standard_envelope": standard_envelope,
		})
	return results
