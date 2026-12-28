class_name WorldBlackboard
extends RefCounted
## Unified Fact Store (Blackboard) for Port Noctis's StoryDirector.
## All game systems write typed facts into standardized namespaces:
##   stat.*   - cumulative counters (night_count, total_kills, kill.<enemy_id>, awaken_count...)
##   state.*  - current world state (era, bounty_rank, core_stage, active_char, last_run_outcome...)
##   mech.*   - cross-run mechanism & outpost states (g1_1_north_lamp_gate, outpost_h6_lv...)
##   rep.*    - 6 faction reputations (-100..+100) with opposed-faction drift
##   bond.*   - companion & core NPC bond levels (0..5)
##   flag.*   - boolean event flags & rule seen markers
##   clue.*   - Outer-Wilds-style discovered clue booleans
##   unlock.* - unlocked characters, weapon rubbings, aces, hubs, regions, forecasts

const VALID_PREFIXES: PackedStringArray = [
	"stat.", "state.", "mech.", "rep.", "bond.", "flag.", "clue.", "unlock."
]

const OPPOSED_FACTIONS: Dictionary = {
	"starfall": {"council": -0.35},
	"council": {"starfall": -0.35, "black_market": -0.35},
	"harbor_guild": {"black_market": -0.35},
	"black_market": {"council": -0.35, "harbor_guild": -0.35},
	"expedition_kin": {"council": -0.35},
	"old_schools": {},
}

const ARCHIVE_TO_VAULT: Dictionary = {
	"archive_v1_clock_log": "v1_tidal_calibrator",
	"archive_v2_bell_rubbing": "v2_bell_well",
	"archive_v3_flagship_log": "v3_oil_atelier",
	"archive_v4_star_tablet": "v4_armillary_dome",
	"archive_v5_ledger": "v5_core_shaft",
}

var _facts: Dictionary = {}
var _rule_last_night: Dictionary = {}
var _pending_dialogues: Array[Dictionary] = []


func reset() -> void:
	_facts.clear()
	_rule_last_night.clear()
	_pending_dialogues.clear()
	_seed_defaults()


func _seed_defaults() -> void:
	_facts["state.era"] = "era_0_prologue"
	_facts["state.bounty_rank"] = 10
	_facts["state.core_stage"] = 1
	_facts["state.active_char"] = "yao"
	_facts["state.last_run_outcome"] = ""
	_facts["state.last_death_enemy"] = ""
	_facts["state.tonight_forecast"] = "calm_ebbtide"
	_facts["stat.night_count"] = 0
	_facts["stat.total_kills"] = 0
	_facts["stat.awaken_count"] = 0
	_facts["stat.midnight_escapes"] = 0
	_facts["stat.salvage_caught"] = 0
	_facts["stat.fish_caught"] = 0
	_facts["stat.contracts_done"] = 0
	_facts["stat.vaults_cleared"] = 0
	_facts["stat.tide_returns"] = 0
	_facts["stat.primordial_embers"] = 0
	_facts["stat.hidden_relics"] = 0
	_facts["stat.companion_oaths"] = 0
	_facts["stat.companion_oaths_excluding_anchor"] = 0
	_facts["stat.highest_level"] = 1
	_facts["flag.post_ending_a"] = false
	_facts["flag.ending_b_ready"] = false
	_facts["flag.ending_c_ready"] = false
	_facts["flag.ending_b_done"] = false
	_facts["flag.ending_c_done"] = false
	_facts["rep.starfall"] = 10
	_facts["rep.council"] = 0
	_facts["rep.old_schools"] = 0
	_facts["rep.expedition_kin"] = 0
	_facts["rep.harbor_guild"] = 0
	_facts["rep.black_market"] = 0
	_facts["stat.rival_wins"] = 0
	_facts["stat.salvaged_npcs"] = 0
	_facts["stat.minivaults_cleared"] = 0
	_facts["unlock.char.yao"] = true
	_facts["unlock.hub.h1_starfall_tavern"] = true
	_facts["unlock.hub.h2_lower_market"] = true
	_facts["unlock.hub.h3_harbor_dock"] = true
	_facts["unlock.region.wisteria_shallows"] = true


static func is_valid_fact_key(key: String) -> bool:
	for p: String in VALID_PREFIXES:
		if key.begins_with(p) and key.length() > p.length():
			return true
	return false


func set_fact(key: String, value: Variant) -> void:
	if key.is_empty():
		return
	_facts[key] = value


func add_fact(key: String, delta: float) -> float:
	var cur: float = float(_facts.get(key, 0.0))
	var next_val: float = cur + delta
	if is_equal_approx(next_val, round(next_val)):
		_facts[key] = int(round(next_val))
	else:
		_facts[key] = next_val
	return next_val


func adjust_rep(faction: String, delta: float, apply_opposition: bool = true) -> int:
	if faction.is_empty() or is_zero_approx(delta):
		return int(_facts.get("rep." + faction, 0))
	var fk: String = "rep." + faction
	var clamped: int = int(round(clampf(float(_facts.get(fk, 0.0)) + delta, -100.0, 100.0)))
	_facts[fk] = clamped
	if apply_opposition and delta > 0.0 and OPPOSED_FACTIONS.has(faction):
		var opp_map: Dictionary = OPPOSED_FACTIONS[faction] as Dictionary
		for opp_fac: Variant in opp_map.keys():
			var coeff: float = absf(float(opp_map[opp_fac]))
			var penalty: int = int(floor(delta * coeff))
			if penalty > 0:
				var ok: String = "rep." + str(opp_fac)
				var ov: int = clampi(int(_facts.get(ok, 0)) - penalty, -100, 100)
				_facts[ok] = ov
	return clamped


func get_fact(key: String, default_val: Variant = null) -> Variant:
	return _facts.get(key, default_val)


func has_fact(key: String) -> bool:
	return _facts.has(key)


func mark_rule_fired(rule_id: String, night_num: int) -> void:
	_facts["flag.seen." + rule_id] = true
	_rule_last_night[rule_id] = night_num


func get_rule_last_night(rule_id: String) -> int:
	return int(_rule_last_night.get(rule_id, -9999))


func queue_dialogue(entry: Dictionary) -> void:
	var rid: String = str(entry.get("rule_id", ""))
	if not rid.is_empty():
		for existing: Dictionary in _pending_dialogues:
			if str(existing.get("rule_id", "")) == rid:
				return
	_pending_dialogues.append(entry.duplicate(true))
	_pending_dialogues.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("priority", 50)) > int(b.get("priority", 50))
	)


func get_pending_dialogues() -> Array[Dictionary]:
	return _pending_dialogues


func consume_dialogue(rule_id: String) -> bool:
	for idx: int in range(_pending_dialogues.size()):
		if str(_pending_dialogues[idx].get("rule_id", "")) == rule_id:
			_pending_dialogues.remove_at(idx)
			return true
	return false


func evaluate_condition(cond: Dictionary) -> bool:
	var key: String = str(cond.get("fact", ""))
	var op: String = str(cond.get("op", "=="))
	var expected: Variant = cond.get("value", true)
	var actual: Variant = _facts.get(key, null)

	match op:
		"==":
			if actual == null:
				return _default_for_expected(expected) == expected
			return _values_equal(actual, expected)
		"!=":
			if actual == null:
				return _default_for_expected(expected) != expected
			return not _values_equal(actual, expected)
		"<":
			return float(actual if actual != null else 0.0) < float(expected)
		"<=":
			return float(actual if actual != null else 0.0) <= float(expected)
		">":
			return float(actual if actual != null else 0.0) > float(expected)
		">=":
			return float(actual if actual != null else 0.0) >= float(expected)
		"in":
			if typeof(expected) == TYPE_ARRAY:
				return (expected as Array).has(actual)
			return false
		"not_in":
			if typeof(expected) == TYPE_ARRAY:
				return not (expected as Array).has(actual)
			return true
		_:
			return false


func _default_for_expected(expected: Variant) -> Variant:
	match typeof(expected):
		TYPE_BOOL:
			return false
		TYPE_INT:
			return 0
		TYPE_FLOAT:
			return 0.0
		TYPE_STRING, TYPE_STRING_NAME:
			return ""
		_:
			return null


func _values_equal(a: Variant, b: Variant) -> bool:
	if (typeof(a) == TYPE_INT or typeof(a) == TYPE_FLOAT) and (
		typeof(b) == TYPE_INT or typeof(b) == TYPE_FLOAT
	):
		return is_equal_approx(float(a), float(b))
	if (typeof(a) == TYPE_STRING or typeof(a) == TYPE_STRING_NAME) and (
		typeof(b) == TYPE_STRING or typeof(b) == TYPE_STRING_NAME
	):
		return str(a) == str(b)
	return a == b


func sync_from_game_state(meta: Dictionary) -> void:
	if _facts.is_empty():
		_seed_defaults()
	_facts["state.bounty_rank"] = int(meta.get("bounty_rank", 10))
	_facts["state.core_stage"] = int(meta.get("spire_pressure_stage", 1))
	_facts["state.active_char"] = str(meta.get("active_character_id", "yao"))
	_facts["stat.night_count"] = int(meta.get("night_count", 0))
	_facts["stat.total_kills"] = maxi(
		int(_facts.get("stat.total_kills", 0)), int(meta.get("total_kills", 0))
	)
	var awak_arr: Array = meta.get("unlocked_awakenings", []) as Array
	_facts["stat.awaken_count"] = maxi(
		int(meta.get("total_awakenings", 0)), awak_arr.size()
	)
	_facts["stat.midnight_escapes"] = int(meta.get("midnight_extractions", 0))
	_facts["flag.post_ending_a"] = bool(meta.get("post_ending_a", false))
	var endings: Array = meta.get("unlocked_endings", []) as Array
	_facts["flag.ending_b_done"] = endings.has("ending_b")
	_facts["flag.ending_c_done"] = endings.has("ending_c")

	var chars: Array = meta.get("unlocked_characters", ["yao"]) as Array
	for cid: Variant in chars:
		_facts["unlock.char." + str(cid)] = true

	var mechs: Dictionary = meta.get("world_mechanisms", {}) as Dictionary
	for mk: Variant in mechs.keys():
		_facts["mech." + str(mk)] = str(mechs[mk])

	var mats: Dictionary = meta.get("materials", {}) as Dictionary
	for mat_k: Variant in mats.keys():
		_facts["stat.material." + str(mat_k)] = int(mats[mat_k])

	var items: Array = meta.get("adventure_items", []) as Array
	for it: Variant in items:
		_facts["unlock.item." + str(it)] = true

	var clears: Dictionary = meta.get("region_clears", {}) as Dictionary
	for rk: Variant in clears.keys():
		var diffs: Array = clears[rk] as Array
		if not diffs.is_empty():
			_facts["flag.cleared." + str(rk)] = true
	if bool(meta.get("haishi_defeated", false)):
		_facts["flag.cleared.wisteria_shallows"] = true
		_facts["stat.kill.haishi_boss"] = maxi(1, int(_facts.get("stat.kill.haishi_boss", 0)))

	var embers: Array = meta.get("primal_embers", []) as Array
	_facts["stat.primordial_embers"] = embers.size()
	for emb: Variant in embers:
		_facts["flag.ember." + str(emb)] = true

	var relics_raw: Array = meta.get("relics_found", []) as Array
	var norm_relics: Dictionary = {}
	for r: Variant in relics_raw:
		var r_key: String = str(r)
		if r_key == "scratched_emblem":
			r_key = "relic_scratched_emblem"
		norm_relics[r_key] = true
		_facts["flag.relic." + r_key] = true
	_facts["stat.hidden_relics"] = norm_relics.size()

	var returns: Array = meta.get("tide_scale_returns", []) as Array
	_facts["stat.tide_returns"] = returns.size()

	var oaths: Array = meta.get("companion_oaths", []) as Array
	_facts["stat.companion_oaths"] = oaths.size()
	var comp_oaths_no_anchor: int = 0
	for o: Variant in oaths:
		if str(o) != "old_anchor":
			comp_oaths_no_anchor += 1
	_facts["stat.companion_oaths_excluding_anchor"] = comp_oaths_no_anchor

	# Single-Source-of-Truth mirrors of EndgameDirector readiness gates
	_facts["flag.ending_b_ready"] = (
		bool(_facts["flag.post_ending_a"])
		and embers.size() >= 3
		and comp_oaths_no_anchor >= 2
	)
	_facts["flag.ending_c_ready"] = (
		bool(_facts["flag.post_ending_a"])
		and items.has("item_zero_pass")
		and returns.size() >= 3
	)

	var vaults: Array = meta.get("vault_archives", []) as Array
	_facts["stat.vaults_cleared"] = vaults.size()
	for v: Variant in vaults:
		var vk: String = str(v)
		_facts["flag.vault." + vk] = true
		if ARCHIVE_TO_VAULT.has(vk):
			_facts["flag.vault." + str(ARCHIVE_TO_VAULT[vk])] = true

	# Save v5 Wave 1-3 single-point mirrors: bonds, faction rep, forecast, outposts, world memory
	var bonds_var: Variant = meta.get("companion_bonds", {})
	if typeof(bonds_var) == TYPE_DICTIONARY:
		for npc_k: Variant in (bonds_var as Dictionary).keys():
			var b_entry: Variant = (bonds_var as Dictionary)[npc_k]
			var blv: int = (
				int((b_entry as Dictionary).get("level", 0))
				if typeof(b_entry) == TYPE_DICTIONARY
				else int(b_entry)
			)
			_facts["bond." + str(npc_k)] = clampi(blv, 0, 5)

	var rep_var: Variant = meta.get("faction_rep", {})
	if typeof(rep_var) == TYPE_DICTIONARY:
		for fk: Variant in (rep_var as Dictionary).keys():
			_facts["rep." + str(fk)] = clampi(int((rep_var as Dictionary)[fk]), -100, 100)

	var fc_id: String = str(meta.get("tonight_forecast_id", "calm_ebbtide"))
	if not fc_id.is_empty():
		_facts["state.tonight_forecast"] = fc_id

	var outposts_var: Variant = meta.get("outpost_levels", {})
	if typeof(outposts_var) == TYPE_DICTIONARY:
		for ok: Variant in (outposts_var as Dictionary).keys():
			var olv: int = clampi(int((outposts_var as Dictionary)[ok]), 0, 3)
			var ok_str: String = str(ok)
			_facts["mech." + ok_str + "_lv"] = olv
			if ok_str.begins_with("h6"):
				_facts["mech.outpost_h6_lv"] = olv
			elif ok_str.begins_with("h7"):
				_facts["mech.outpost_h7_lv"] = olv
			elif ok_str.begins_with("h8"):
				_facts["mech.outpost_h8_lv"] = olv

	var branches_var: Variant = meta.get("unlocked_branch_routes", [])
	if typeof(branches_var) == TYPE_ARRAY:
		for br: Variant in (branches_var as Array):
			_facts["unlock.region." + str(br)] = true

	var mvs_var: Variant = meta.get("minivaults_cleared", [])
	if typeof(mvs_var) == TYPE_ARRAY:
		_facts["stat.minivaults_cleared"] = (mvs_var as Array).size()
		for mv: Variant in (mvs_var as Array):
			_facts["flag.minivault." + str(mv)] = true

	var wmem_var: Variant = meta.get("world_memory", {})
	if typeof(wmem_var) == TYPE_DICTIONARY:
		var wmem: Dictionary = wmem_var as Dictionary
		_facts["stat.rival_wins"] = int(wmem.get("rival_wins", 0))
		var salv_var: Variant = wmem.get("salvaged_npc_ids", [])
		if typeof(salv_var) == TYPE_ARRAY:
			_facts["stat.salvaged_npcs"] = (salv_var as Array).size()


func export_to_dict() -> Dictionary:
	return {
		"facts": _facts.duplicate(true),
		"rule_last_night": _rule_last_night.duplicate(true),
		"pending_dialogues": _pending_dialogues.duplicate(true),
	}


func import_from_dict(data: Dictionary) -> void:
	reset()
	var f_var: Variant = data.get("facts", {})
	if typeof(f_var) == TYPE_DICTIONARY:
		for k: Variant in (f_var as Dictionary).keys():
			_facts[str(k)] = (f_var as Dictionary)[k]
	var r_var: Variant = data.get("rule_last_night", {})
	if typeof(r_var) == TYPE_DICTIONARY:
		for rk: Variant in (r_var as Dictionary).keys():
			_rule_last_night[str(rk)] = int((r_var as Dictionary)[rk])
	var pd_var: Variant = data.get("pending_dialogues", [])
	if typeof(pd_var) == TYPE_ARRAY:
		for raw_d: Variant in (pd_var as Array):
			if typeof(raw_d) == TYPE_DICTIONARY:
				queue_dialogue(raw_d as Dictionary)
