extends Node
## Atomic JSON persistence service for MetaProfile data only.
## Uses integer version checks, migration hooks, .tmp -> .bak -> primary atomic writes,
## and rejects saves written by newer game versions.

signal save_completed(success: bool)

const SAVE_VERSION: int = 6
const DEFAULT_SAVE_PATH: String = "user://meta_profile.json"
const V1_FIXED_ENCHANT_COSTS: Dictionary = {
	"star_hp": 65,
	"star_shield": 65,
	"star_speed": 80,
	"star_regen": 80,
}

var last_error: String = ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if has_node("/root/GameState"):
			var gs: Node = get_node("/root/GameState")
			if gs.has_method("save_meta_profile"):
				gs.call("save_meta_profile")


func save_dict(payload: Dictionary, path: String = DEFAULT_SAVE_PATH) -> bool:
	last_error = ""
	var envelope: Dictionary = {
		"version": SAVE_VERSION,
		"data": payload.duplicate(true),
	}
	var json_text: String = JSON.stringify(envelope, "\t")
	var tmp_path: String = path + ".tmp"
	var bak_path: String = path + ".bak"

	var tmp_file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if tmp_file == null:
		last_error = "Failed to open temporary save file: %s" % tmp_path
		save_completed.emit(false)
		return false
	tmp_file.store_string(json_text)
	tmp_file.flush()
	tmp_file.close()

	if FileAccess.file_exists(path):
		var old_bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if old_bytes.size() > 0:
			var bak_file: FileAccess = FileAccess.open(bak_path, FileAccess.WRITE)
			if bak_file != null:
				bak_file.store_buffer(old_bytes)
				bak_file.flush()
				bak_file.close()

	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_dst: String = ProjectSettings.globalize_path(path)
	var rename_err: int = DirAccess.rename_absolute(abs_tmp, abs_dst)
	if rename_err != OK:
		last_error = "Atomic rename failed (%d): %s -> %s" % [rename_err, tmp_path, path]
		save_completed.emit(false)
		return false

	save_completed.emit(true)
	return true


func load_dict(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	last_error = ""
	var primary_result: Dictionary = _try_read_envelope(path)
	if bool(primary_result.get("ok", false)):
		return primary_result

	var primary_reason: String = str(primary_result.get("reason", "unknown"))
	if primary_reason == "future_version":
		last_error = str(primary_result.get("error", "Save version is newer than supported."))
		return primary_result

	var bak_path: String = path + ".bak"
	if FileAccess.file_exists(bak_path):
		var backup_result: Dictionary = _try_read_envelope(bak_path)
		if bool(backup_result.get("ok", false)):
			backup_result["used_backup"] = true
			return backup_result

	last_error = str(primary_result.get("error", "No valid save file found."))
	return primary_result


func _try_read_envelope(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "reason": "missing", "error": "Save file does not exist.", "data": {}}

	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {"ok": false, "reason": "empty", "error": "Save file is empty.", "data": {}}

	var json_parser := JSON.new()
	var parse_err: int = json_parser.parse(text)
	if parse_err != OK:
		return {
			"ok": false,
			"reason": "corrupt",
			"error": "Save JSON parse error: %s" % json_parser.get_error_message(),
			"data": {},
		}
	var parsed: Variant = json_parser.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "reason": "corrupt", "error": "Save JSON is not a dictionary.", "data": {}}

	var envelope: Dictionary = parsed as Dictionary
	if not envelope.has("version") or not envelope.has("data"):
		return {"ok": false, "reason": "invalid_schema", "error": "Missing version or data.", "data": {}}

	var version: int = int(envelope["version"])
	if version > SAVE_VERSION:
		return {
			"ok": false,
			"reason": "future_version",
			"error": "Save version %d is newer than supported version %d." % [version, SAVE_VERSION],
			"data": {},
		}

	if typeof(envelope["data"]) != TYPE_DICTIONARY:
		return {
			"ok": false, "reason": "invalid_data", "error": "Save data block is not a dictionary.",
			"data": {}
		}

	var raw_data: Dictionary = envelope["data"] as Dictionary
	var migrated: Dictionary = _migrate(raw_data.duplicate(true), version)
	return {
		"ok": true, "reason": "ok", "version": SAVE_VERSION, "used_backup": false, "data": migrated
	}


func _migrate(data: Dictionary, from_version: int) -> Dictionary:
	var current: Dictionary = data
	var v: int = from_version
	while v < SAVE_VERSION:
		if v == 1:
			current = _migrate_v1_to_v2(current)
		elif v == 2:
			current = _migrate_v2_to_v3(current)
		elif v == 3:
			current = _migrate_v3_to_v4(current)
		elif v == 4:
			current = _migrate_v4_to_v5(current)
		elif v == 5:
			current = _migrate_v5_to_v6(current)
		v += 1
	current["save_version"] = SAVE_VERSION
	return current


func _migrate_v5_to_v6(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	out["save_version"] = 6
	# 1. Remap legacy fragmented hub IDs (H2/H3/H4) into unified Port Noctis Harbor + spawn anchor
	var old_hub: String = str(out.get("last_hub_id", "h1_starfall_tavern"))
	var legacy_hub_map: Dictionary = {
		"h2_lower_market": "from_tavern",
		"h2_port_street": "from_tavern",
		"h3_harbor_dock": "star_disk_dock",
		"h4_sanctum_terrace": "star_disk_sanctum",
	}
	if legacy_hub_map.has(old_hub):
		out["last_hub_id"] = "port_noctis_harbor"
		out["last_hub_spawn_tag"] = str(legacy_hub_map[old_hub])
	else:
		if not out.has("last_hub_id"):
			out["last_hub_id"] = "h1_starfall_tavern"
		if not out.has("last_hub_spawn_tag"):
			out["last_hub_spawn_tag"] = ""

	# 2. Archive frozen branch routes & purge removed hollow MiniVaultHost records
	var old_branches_var: Variant = out.get("unlocked_branch_routes", [])
	var archived_branches: Array = []
	if typeof(old_branches_var) == TYPE_ARRAY:
		archived_branches = (old_branches_var as Array).duplicate()
	out["archived_branch_routes"] = archived_branches
	out["unlocked_branch_routes"] = []
	out["minivaults_cleared"] = []

	# 3. Validate vault_archives keeps only genuine V1-V5 archive IDs
	var valid_vault_prefixes: Array[String] = [
		"v1_", "v2_", "v3_", "v4_", "v5_",
		"archive_v1_", "archive_v2_", "archive_v3_", "archive_v4_", "archive_v5_",
	]
	var va_var: Variant = out.get("vault_archives", [])
	var clean_va: Array = []
	if typeof(va_var) == TYPE_ARRAY:
		for raw_v: Variant in (va_var as Array):
			var sv: String = str(raw_v)
			var is_valid_v: bool = false
			for pref: String in valid_vault_prefixes:
				if sv.begins_with(pref):
					is_valid_v = true
					break
			if is_valid_v and not clean_va.has(sv):
				clean_va.append(sv)
	out["vault_archives"] = clean_va

	# 4. Scrub stale legacy h2/h3/h4 teleport / minivault flags from story_blackboard
	var bb_var: Variant = out.get("story_blackboard", {})
	if typeof(bb_var) == TYPE_DICTIONARY:
		var bb_dict: Dictionary = (bb_var as Dictionary).duplicate(true)
		var facts_var: Variant = bb_dict.get("facts", {})
		if typeof(facts_var) == TYPE_DICTIONARY:
			var facts: Dictionary = (facts_var as Dictionary).duplicate(true)
			var stale_keys: Array[String] = []
			for fk_v: Variant in facts.keys():
				var fk: String = str(fk_v)
				if (
					fk.begins_with("flag.minivault.")
					or fk == "stat.minivaults_cleared"
					or fk.contains("h3_harbor_dock_tp")
					or fk.contains("h4_sanctum_terrace_tp")
					or fk.contains("h2_port_street")
				):
					stale_keys.append(fk)
			for sk: String in stale_keys:
				facts.erase(sk)
			bb_dict["facts"] = facts
		out["story_blackboard"] = bb_dict

	# 5. Ensure canonical world_mechanisms dictionary & V2.1 harbor exploration tracking
	var mechs_var: Variant = out.get("world_mechanisms", {})
	var mechs: Dictionary = (
		(mechs_var as Dictionary).duplicate(true) if typeof(mechs_var) == TYPE_DICTIONARY else {}
	)
	if not mechs.has("g1_1_north_lamp_gate"):
		mechs["g1_1_north_lamp_gate"] = "locked"
	out["world_mechanisms"] = mechs
	if not out.has("visited_harbor_zones") or typeof(out["visited_harbor_zones"]) != TYPE_ARRAY:
		out["visited_harbor_zones"] = ["Z1"]
	if not out.has("harbor_hooks_seen") or typeof(out["harbor_hooks_seen"]) != TYPE_ARRAY:
		out["harbor_hooks_seen"] = []
	if not out.has("cold_open_completed"):
		out["cold_open_completed"] = int(out.get("night_count", 0)) > 0
	return out


func _migrate_v3_to_v4(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	if not out.has("potion_inventory") or typeof(out["potion_inventory"]) != TYPE_DICTIONARY:
		out["potion_inventory"] = {}
	if not out.has("active_night_pacts") or typeof(out["active_night_pacts"]) != TYPE_ARRAY:
		out["active_night_pacts"] = []
	if not out.has("companion_oaths") or typeof(out["companion_oaths"]) != TYPE_ARRAY:
		out["companion_oaths"] = []
	if not out.has("tide_scale_returns") or typeof(out["tide_scale_returns"]) != TYPE_ARRAY:
		out["tide_scale_returns"] = []
	if not out.has("unlocked_aces") or typeof(out["unlocked_aces"]) != TYPE_ARRAY:
		out["unlocked_aces"] = []
	if not out.has("unlocked_medals") or typeof(out["unlocked_medals"]) != TYPE_ARRAY:
		out["unlocked_medals"] = []
	if not out.has("vault_archives") or typeof(out["vault_archives"]) != TYPE_ARRAY:
		out["vault_archives"] = []
	if not out.has("story_blackboard") or typeof(out["story_blackboard"]) != TYPE_DICTIONARY:
		out["story_blackboard"] = {}
	if not out.has("mod_custom_data") or typeof(out["mod_custom_data"]) != TYPE_DICTIONARY:
		out["mod_custom_data"] = {}
	return out


func _migrate_v4_to_v5(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	out["save_version"] = 5
	if not out.has("companion_bonds") or typeof(out["companion_bonds"]) != TYPE_DICTIONARY:
		out["companion_bonds"] = {}
	if not out.has("selected_assist_id"):
		out["selected_assist_id"] = ""
	if not out.has("faction_rep") or typeof(out["faction_rep"]) != TYPE_DICTIONARY:
		out["faction_rep"] = {
			"starfall": 10,
			"council": 0,
			"old_schools": 0,
			"expedition_kin": 0,
			"harbor_guild": 0,
			"black_market": 0,
		}
	if (
		not out.has("faction_donated_night")
		or typeof(out["faction_donated_night"]) != TYPE_DICTIONARY
	):
		out["faction_donated_night"] = {}
	if not out.has("faction_perks_purchased") or typeof(out["faction_perks_purchased"]) != TYPE_ARRAY:
		out["faction_perks_purchased"] = []
	if not out.has("tonight_forecast_id") or str(out["tonight_forecast_id"]).is_empty():
		out["tonight_forecast_id"] = "calm_ebbtide"
	if not out.has("last_forecast_risk"):
		out["last_forecast_risk"] = 0
	if not out.has("banned_upgrade_ids") or typeof(out["banned_upgrade_ids"]) != TYPE_ARRAY:
		out["banned_upgrade_ids"] = []
	if not out.has("daily_bounties") or typeof(out["daily_bounties"]) != TYPE_DICTIONARY:
		out["daily_bounties"] = {"night": 0, "slots": []}
	if not out.has("daily_seed_records") or typeof(out["daily_seed_records"]) != TYPE_DICTIONARY:
		out["daily_seed_records"] = {}
	if not out.has("outpost_levels") or typeof(out["outpost_levels"]) != TYPE_DICTIONARY:
		out["outpost_levels"] = {
			"h6_wisteria_lighthouse": 0,
			"h7_driftwood_flotilla": 0,
			"h8_starwatch_spire": 0,
		}
	if not out.has("unlocked_branch_routes") or typeof(out["unlocked_branch_routes"]) != TYPE_ARRAY:
		out["unlocked_branch_routes"] = []
	if not out.has("minivaults_cleared") or typeof(out["minivaults_cleared"]) != TYPE_ARRAY:
		out["minivaults_cleared"] = []
	if not out.has("world_memory") or typeof(out["world_memory"]) != TYPE_DICTIONARY:
		out["world_memory"] = {
			"salvaged_npc_ids": [],
			"region_elite_heat": {},
			"rival_wins": 0,
			"rival_losses": 0,
		}
	return out


func _migrate_v2_to_v3(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	var post_a: bool = bool(out.get("post_ending_a", false))
	var haishi_cleared: bool = bool(out.get("haishi_defeated", false))
	if not out.has("story_act"):
		out["story_act"] = 4 if post_a else (1 if haishi_cleared else 0)
	if not out.has("story_flags") or typeof(out["story_flags"]) != TYPE_ARRAY:
		out["story_flags"] = []
	if not out.has("spire_pressure_stage"):
		out["spire_pressure_stage"] = 4 if post_a else (2 if haishi_cleared else 1)
	if not out.has("active_rank_quest") or typeof(out["active_rank_quest"]) != TYPE_DICTIONARY:
		out["active_rank_quest"] = {
			"quest_id": "rank_10_to_9",
			"accepted": false,
			"kill_progress": {},
			"token_acquired": false,
		}
	if (
		not out.has("unlocked_easter_eggs")
		or typeof(out["unlocked_easter_eggs"]) != TYPE_ARRAY
	):
		out["unlocked_easter_eggs"] = []
	if not out.has("materials") or typeof(out["materials"]) != TYPE_DICTIONARY:
		out["materials"] = {}
	if not out.has("adventure_items") or typeof(out["adventure_items"]) != TYPE_ARRAY:
		out["adventure_items"] = ["old_compass"]
	if not out.has("equipped_potions") or typeof(out["equipped_potions"]) != TYPE_ARRAY:
		out["equipped_potions"] = []
	if not out.has("world_mechanisms") or typeof(out["world_mechanisms"]) != TYPE_DICTIONARY:
		out["world_mechanisms"] = {"g1_1_north_lamp_gate": "locked"}
	if not out.has("map_fog_explored") or typeof(out["map_fog_explored"]) != TYPE_DICTIONARY:
		out["map_fog_explored"] = {"wisteria_shallows": ""}
	if not out.has("active_objective_id"):
		out["active_objective_id"] = "act0_light_first_lamp"
	return out


func _migrate_v1_to_v2(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	var old_levels_var: Variant = out.get("enchant_levels", {})
	var old_levels: Dictionary = old_levels_var as Dictionary if typeof(
		old_levels_var
	) == TYPE_DICTIONARY else {}
	var refund: int = 0
	for raw_key: Variant in old_levels.keys():
		var node_id: String = str(raw_key)
		var lvl: int = maxi(0, int(old_levels.get(raw_key, 0)))
		var unit_cost: int = int(V1_FIXED_ENCHANT_COSTS.get(node_id, 0))
		refund += lvl * unit_cost
	if refund > 0 or out.has("star_cores") or not old_levels.is_empty():
		var base_cores: int = int(out.get("star_cores", DraftEconomyBalance.STARTING_META_STAR_CORES))
		out["star_cores"] = base_cores + refund
	out["enchant_levels"] = {}
	out["enchant_spent"] = {}
	if not old_levels.is_empty():
		out["migration_notice"] = "forge_v2_refund"
	return out
