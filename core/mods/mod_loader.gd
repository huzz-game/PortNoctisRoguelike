class_name ModLoader
extends RefCounted
## Pure-data 4-platform identical Mod discovery, security sandbox, precompiler, and registry loader
## (Stage S5).
##
## Constitutional Guarantees (Charter #1, #2, #4, #6):
## - ZERO `.gd/.tscn/.tres/.gdshader/.dll/.so/.dylib/.pck` execution or `ResourceLoader` loading
## from external dirs
##   (100% iOS App Store Guideline 2.5.2 & Android/Steam/TapTap parity).
## - Mandatory 24-byte PNG `IHDR` validation (`badge_16.png` = `16x16`, `icon_48.png` = `48x48`,
## 8-bit, <= 16 KB).
## - Load-time Kahn DAG validation on `StatRegistry` conversions + `POST_CAP_MORE` block on bounded
## channels.
## - Compiles all 8 categories onto the exact same precompiled runtime specs (`WeaponSpec`,
## `CompiledActionGraph`,
##   `CompiledBrainSpec`, `VisualSpec`, `AudioSpec`) as official Port Noctis content.
## - Static `Provenance` isolation: `MOD_ALTERED` is marked ONLY on direct targeted
## overrides/patches/recipes,
##   never via global `StatBlock` modifiers.

const USER_MODS_DIR: String = "user://mods"

const FORBIDDEN_EXTENSIONS: Array[String] = [
	".gd",
	".gdc",
	".tscn",
	".scn",
	".tres",
	".res",
	".gdshader",
	".gdshaderinc",
	".dll",
	".so",
	".dylib",
	".exe",
	".bat",
	".cmd",
	".ps1",
	".sh",
	".py",
	".pck",
	".zip",
]

const ALLOWED_STAGE_SCENES: Array[String] = [
	"res://stages/wisteria_shallows/wisteria_shallows.tscn",
]

const ALLOWED_PATCH_KINDS: Array[String] = [
	"weapon",
	"wick",
	"ace",
	"enemy",
	"region",
]

static var _loaded_manifests: Array[ModManifest] = []
static var _registered_translations: Array[Translation] = []
static var _last_load_report: Dictionary = {
	"loaded_mod_ids": [],
	"rejected_mods": [],
	"warnings": [],
	"conflicts": [],
}


static func get_last_load_report() -> Dictionary:
	return _last_load_report


static func get_loaded_manifests() -> Array[ModManifest]:
	return _loaded_manifests


static func ensure_user_mods_dir() -> void:
	var abs_path: String = ProjectSettings.globalize_path(USER_MODS_DIR)
	if not DirAccess.dir_exists_absolute(abs_path):
		DirAccess.make_dir_recursive_absolute(abs_path)


static func has_any_candidate_folders(search_roots: Array[String]) -> bool:
	for root_raw: String in search_roots:
		var root_abs: String = _to_abs_dir(root_raw)
		if root_abs.is_empty() or not DirAccess.dir_exists_absolute(root_abs):
			continue
		var dir: DirAccess = DirAccess.open(root_abs)
		if dir == null:
			continue
		for sub_name: String in dir.get_directories():
			if not sub_name.begins_with("."):
				return true
	return false


static func unload_all_mods(resync_profile: bool = true) -> void:
	for tr_obj: Translation in _registered_translations:
		if tr_obj != null:
			TranslationServer.remove_translation(tr_obj)
	_registered_translations.clear()
	_loaded_manifests.clear()
	_last_load_report = {
		"loaded_mod_ids": [],
		"rejected_mods": [],
		"warnings": [],
		"conflicts": [],
	}
	EnemyAtlasPacker.clear_cache()
	ShaderWarmup.clear_extra_materials()
	AudioSpec.reset_throttles()
	TagRegistry.reset_for_reload()
	StatRegistry.reset_for_reload()
	StatusRegistry.reset_for_reload()
	ContentRegistry.reset_all()
	BalanceSync.ensure_synced(true)
	if resync_profile and is_instance_valid(GameState):
		GameState.sync_profile_for_mod_state()


static func reload_user_mods() -> Dictionary:
	ensure_user_mods_dir()
	if not Settings.mods_master_enabled:
		unload_all_mods(true)
		return _last_load_report
	return reload_from_roots([USER_MODS_DIR], PackedStringArray(), Settings.disabled_mod_ids, true)


static func reload_from_roots(
	search_roots: Array[String],
	explicit_allow_ids: PackedStringArray = PackedStringArray(),
	disabled_ids: PackedStringArray = PackedStringArray(),
	resync_profile: bool = true
) -> Dictionary:
	unload_all_mods(false)
	var rejected: Array[Dictionary] = []
	var warnings: Array[String] = []
	var conflicts: Array[Dictionary] = []
	var field_owners: Dictionary = {}
	var candidates_by_id: Dictionary = {}

	for root_raw: String in search_roots:
		var root_abs: String = _to_abs_dir(root_raw)
		if root_abs.is_empty() or not DirAccess.dir_exists_absolute(root_abs):
			continue
		var dir: DirAccess = DirAccess.open(root_abs)
		if dir == null:
			continue
		var subdirs: PackedStringArray = dir.get_directories()
		subdirs.sort()
		for sub_name: String in subdirs:
			if sub_name.begins_with("."):
				continue
			if dir.is_link(sub_name):
				rejected.append({
					"folder": sub_name,
					"mod_id": sub_name,
					"reason": "symlink_forbidden",
					"errors": ["Symbolic link Mod folder '%s' is forbidden." % sub_name],
				})
				continue
			var mod_dir: String = root_abs.path_join(sub_name)
			var sec_chk: Dictionary = _scan_directory_security(mod_dir)
			if not bool(sec_chk.get("ok", false)):
				rejected.append({
					"folder": sub_name,
					"mod_id": sub_name,
					"reason": str(sec_chk.get("reason", "security_violation")),
					"errors": sec_chk.get("errors", []),
				})
				continue
			var manifest_path: String = mod_dir.path_join("manifest.json")
			if not FileAccess.file_exists(manifest_path):
				rejected.append({
					"folder": sub_name,
					"mod_id": sub_name,
					"reason": "missing_manifest",
					"errors": ["Missing manifest.json in '%s'." % sub_name],
				})
				continue
			var man_json: Dictionary = _read_json_dict(manifest_path)
			if not bool(man_json.get("ok", false)):
				rejected.append({
					"folder": sub_name,
					"mod_id": sub_name,
					"reason": "invalid_manifest_json",
					"errors": [str(man_json.get("error", "Malformed manifest.json"))],
				})
				continue
			var parsed_m: Dictionary = ModManifest.parse_from_dict(man_json["data"] as Dictionary, mod_dir)
			if not bool(parsed_m.get("ok", false)):
				rejected.append({
					"folder": sub_name,
					"mod_id": sub_name,
					"reason": "invalid_manifest_schema",
					"errors": parsed_m.get("errors", []),
				})
				continue
			var manifest: ModManifest = parsed_m["manifest"] as ModManifest
			var id_str: String = String(manifest.mod_id)
			if not explicit_allow_ids.is_empty() and not explicit_allow_ids.has(id_str):
				continue
			if disabled_ids.has(id_str):
				continue
			if candidates_by_id.has(manifest.mod_id):
				rejected.append({
					"folder": sub_name,
					"mod_id": id_str,
					"reason": "duplicate_mod_id",
					"errors": ["Duplicate mod_id '%s' across search roots." % id_str],
				})
				continue

			# Mandatory fixed-size PNG IHDR validation for badge_16 (16x16) and icon_48 (48x48)
			var icon_errs: Array[String] = []
			var b16_res: Dictionary = _load_fixed_png_from_mod(mod_dir, manifest.badge_16_rel_path, 16, 16)
			if not bool(b16_res.get("ok", false)):
				icon_errs.append("badge_16: " + str(b16_res.get("error", "invalid 16x16 PNG")))
			else:
				manifest.badge_16_tex = b16_res["texture"] as Texture2D

			var i48_res: Dictionary = _load_fixed_png_from_mod(mod_dir, manifest.icon_48_rel_path, 48, 48)
			if not bool(i48_res.get("ok", false)):
				icon_errs.append("icon_48: " + str(i48_res.get("error", "invalid 48x48 PNG")))
			else:
				manifest.icon_48_tex = i48_res["texture"] as Texture2D

			if not icon_errs.is_empty():
				rejected.append({
					"folder": sub_name,
					"mod_id": id_str,
					"reason": "invalid_manifest_icons",
					"errors": icon_errs,
				})
				continue

			candidates_by_id[manifest.mod_id] = manifest

	var topo_res: Dictionary = _sort_manifests_topologically(candidates_by_id)
	for cyc_item: Variant in topo_res.get("rejected", []) as Array:
		rejected.append(cyc_item as Dictionary)

	var ordered_manifests: Array[ModManifest] = []
	for m_v: Variant in topo_res.get("ordered", []) as Array:
		ordered_manifests.append(m_v as ModManifest)

	var accumulated_conversions: Array[Dictionary] = (
		StatRegistry.get_registered_conversions().duplicate(true)
	)
	var batch_known_stats: Dictionary = {}
	for m_pre: ModManifest in ordered_manifests:
		var pre_errs: Array[String] = []
		for sdoc_pre: Dictionary in _collect_json_dicts_in_subdir(m_pre.root_dir, "stats", pre_errs):
			if sdoc_pre.has("stats") and typeof(sdoc_pre["stats"]) == TYPE_ARRAY:
				for sv_p: Variant in sdoc_pre["stats"] as Array:
					if typeof(sv_p) == TYPE_DICTIONARY:
						var sid_p: String = str((sv_p as Dictionary).get("id", "")).strip_edges()
						if not sid_p.is_empty():
							batch_known_stats[StringName(sid_p)] = true
			elif sdoc_pre.has("id"):
				var sid_p2: String = str(sdoc_pre.get("id", "")).strip_edges()
				if not sid_p2.is_empty():
					batch_known_stats[StringName(sid_p2)] = true

	var loaded_ids: Array[String] = []
	for manifest: ModManifest in ordered_manifests:
		var val_res: Dictionary = _validate_manifest_package_pure(
			manifest, accumulated_conversions, {}, batch_known_stats
		)
		if not bool(val_res.get("ok", false)):
			rejected.append({
				"folder": manifest.root_dir.get_file(),
				"mod_id": String(manifest.mod_id),
				"reason": str(val_res.get("reason", "validation_failed")),
				"errors": val_res.get("errors", []),
			})
			continue
		var commit_res: Dictionary = commit_package_atomic(
			val_res["staged"] as Dictionary, accumulated_conversions, field_owners
		)
		for w_msg: Variant in commit_res.get("warnings", []) as Array:
			warnings.append(str(w_msg))
		for c_item: Variant in commit_res.get("conflicts", []) as Array:
			if typeof(c_item) == TYPE_DICTIONARY:
				conflicts.append(c_item as Dictionary)
		loaded_ids.append(String(manifest.mod_id))

	_last_load_report = {
		"loaded_mod_ids": loaded_ids,
		"rejected_mods": rejected,
		"warnings": warnings,
		"conflicts": conflicts,
	}
	if resync_profile and is_instance_valid(GameState):
		GameState.sync_profile_for_mod_state()
	return _last_load_report


static func _to_abs_dir(path_str: String) -> String:
	if path_str.is_empty():
		return ""
	if path_str.begins_with("res://") or path_str.begins_with("user://"):
		return ProjectSettings.globalize_path(path_str)
	return path_str


static func _scan_directory_security(root_dir: String, rel_prefix: String = "") -> Dictionary:
	var errors: Array[String] = []
	var dir: DirAccess = DirAccess.open(root_dir)
	if dir == null:
		return {
			"ok": false, "reason": "unreadable_dir", "errors": ["Cannot open directory '%s'." % root_dir]
		}

	dir.include_hidden = true
	dir.include_navigational = false
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		var rel_path: String = entry if rel_prefix.is_empty() else (rel_prefix + "/" + entry)
		var full_path: String = root_dir.path_join(entry)
		if dir.is_link(entry):
			errors.append("Symbolic link '%s' is forbidden inside Mod packages." % rel_path)
		elif dir.current_is_dir():
			var sub_res: Dictionary = _scan_directory_security(full_path, rel_path)
			if not bool(sub_res.get("ok", false)):
				for e_str: Variant in sub_res.get("errors", []) as Array:
					errors.append(str(e_str))
		else:
			var lower_name: String = entry.to_lower()
			for bad_ext: String in FORBIDDEN_EXTENSIONS:
				if lower_name.ends_with(bad_ext):
					errors.append(
						"Forbidden executable/engine resource '%s' (%s is blocked by 4-platform sandbox)."
						% [rel_path, bad_ext]
					)
					break
		entry = dir.get_next()
	dir.list_dir_end()

	return {
		"ok": errors.is_empty(),
		"reason": "ok" if errors.is_empty() else "forbidden_executable_or_resource",
		"errors": errors,
	}


static func _sort_manifests_topologically(candidates_by_id: Dictionary) -> Dictionary:
	var adj: Dictionary = {}
	var indegree: Dictionary = {}
	var sorted_ids: Array[String] = []
	for k_v: Variant in candidates_by_id.keys():
		var s: String = String(k_v)
		sorted_ids.append(s)
		adj[StringName(s)] = []
		indegree[StringName(s)] = 0
	sorted_ids.sort()

	for s: String in sorted_ids:
		var mid := StringName(s)
		var m: ModManifest = candidates_by_id[mid] as ModManifest
		for dep: StringName in m.load_after:
			if candidates_by_id.has(dep):
				var edges: Array = adj[dep] as Array
				if not edges.has(mid):
					edges.append(mid)
					indegree[mid] = int(indegree[mid]) + 1

	var queue: Array[StringName] = []
	for s: String in sorted_ids:
		var mid := StringName(s)
		if int(indegree[mid]) == 0:
			queue.append(mid)

	var ordered: Array[ModManifest] = []
	var head: int = 0
	while head < queue.size():
		var u: StringName = queue[head]
		head += 1
		ordered.append(candidates_by_id[u] as ModManifest)
		var next_names: Array[String] = []
		for v_raw: Variant in adj[u] as Array:
			var v: StringName = v_raw as StringName
			indegree[v] = int(indegree[v]) - 1
			if int(indegree[v]) == 0:
				next_names.append(String(v))
		next_names.sort()
		for ns: String in next_names:
			queue.append(StringName(ns))

	var rejected: Array[Dictionary] = []
	if ordered.size() < sorted_ids.size():
		for s: String in sorted_ids:
			var mid := StringName(s)
			if int(indegree[mid]) > 0:
				var m: ModManifest = candidates_by_id[mid] as ModManifest
				rejected.append({
					"folder": m.root_dir.get_file(),
					"mod_id": s,
					"reason": "cyclic_load_after",
					"errors": ["Cyclic load_after dependency involving '%s'." % s],
				})

	return {"ordered": ordered, "rejected": rejected}


static func _read_json_dict(abs_path: String) -> Dictionary:
	if not FileAccess.file_exists(abs_path):
		return {"ok": false, "error": "File not found: " + abs_path}
	var txt: String = FileAccess.get_file_as_string(abs_path)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Expected JSON object in " + abs_path.get_file()}
	return {"ok": true, "data": parsed as Dictionary}


static func _collect_json_dicts_in_subdir(
	mod_dir: String, subdir_name: String, errors: Array[String]
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var single_file: String = mod_dir.path_join(subdir_name + ".json")
	if FileAccess.file_exists(single_file):
		var res_s: Dictionary = _read_json_dict(single_file)
		if not bool(res_s.get("ok", false)):
			errors.append(str(res_s.get("error", "Invalid JSON")))
		else:
			var d_s: Dictionary = res_s["data"] as Dictionary
			if d_s.has("items"):
				if typeof(d_s["items"]) != TYPE_ARRAY:
					errors.append("%s.json: 'items' must be an array of objects." % subdir_name)
				else:
					for item_v: Variant in d_s["items"] as Array:
						if typeof(item_v) == TYPE_DICTIONARY:
							out.append(item_v as Dictionary)
						else:
							errors.append("%s.json: non-object entry inside 'items' array." % subdir_name)
			else:
				out.append(d_s)

	var sub_path: String = mod_dir.path_join(subdir_name)
	if DirAccess.dir_exists_absolute(sub_path):
		var d: DirAccess = DirAccess.open(sub_path)
		if d != null:
			var files: PackedStringArray = d.get_files()
			files.sort()
			for fname: String in files:
				if not fname.to_lower().ends_with(".json"):
					continue
				var res_f: Dictionary = _read_json_dict(sub_path.path_join(fname))
				if not bool(res_f.get("ok", false)):
					errors.append("%s/%s: %s" % [subdir_name, fname, str(res_f.get("error", "Invalid JSON"))])
				else:
					var df: Dictionary = res_f["data"] as Dictionary
					if df.has("items"):
						if typeof(df["items"]) != TYPE_ARRAY:
							errors.append("%s/%s: 'items' must be an array of objects." % [subdir_name, fname])
						else:
							for item_v2: Variant in df["items"] as Array:
								if typeof(item_v2) == TYPE_DICTIONARY:
									out.append(item_v2 as Dictionary)
								else:
									errors.append("%s/%s: non-object entry inside 'items' array." % [subdir_name, fname])
					else:
						out.append(df)
	return out


static func _load_fixed_png_from_mod(
	mod_dir: String,
	rel_path: String,
	expected_w: int,
	expected_h: int,
	max_bytes: int = PngValidator.MAX_ICON_BYTES
) -> Dictionary:
	if not ModManifest.is_safe_rel_path(rel_path):
		return {"ok": false, "error": "Unsafe relative PNG path '%s'." % rel_path}
	var full_path: String = mod_dir.path_join(rel_path)
	if not FileAccess.file_exists(full_path):
		return {"ok": false, "error": "Missing PNG file '%s'." % rel_path}
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(full_path)
	return PngValidator.validate_and_load_fixed_png(bytes, expected_w, expected_h, max_bytes)


static func _load_any_png_from_mod(
	mod_dir: String,
	rel_path: String,
	max_bytes: int = PngValidator.MAX_SPRITE_SHEET_BYTES,
	max_dim: int = PngValidator.MAX_MOD_SPRITE_DIM
) -> Dictionary:
	if not ModManifest.is_safe_rel_path(rel_path):
		return {"ok": false, "error": "Unsafe relative PNG path '%s'." % rel_path}
	var full_path: String = mod_dir.path_join(rel_path)
	if not FileAccess.file_exists(full_path):
		return {"ok": false, "error": "Missing PNG file '%s'." % rel_path}
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(full_path)
	return PngValidator.validate_and_load_fixed_png(bytes, 0, 0, max_bytes, max_dim)


static func _check_high_freq_graph_icds(
	owner_label: String, ag: Dictionary, errors: Array[String]
) -> void:
	const HI_EVENTS: Array[String] = [
		"on_hit", "on_crit", "on_dot_tick", "on_orb_cut", "on_status_applied", "on_hit_blocked"
	]
	const SPAWN_OPS: Array[String] = [
		"spawn_split_projectiles", "spawn_counter_projectile", "deal_area_damage"
	]
	for evt_k_v: Variant in ag.keys():
		var evt_k: String = str(evt_k_v).strip_edges().to_lower()
		if not (evt_k in HI_EVENTS):
			continue
		var raw_acts: Variant = ag[evt_k_v]
		var act_list: Array = raw_acts as Array if typeof(raw_acts) == TYPE_ARRAY else (
			[raw_acts]
			if typeof(raw_acts) == TYPE_DICTIONARY
			else []
		)
		for item_v: Variant in act_list:
			if typeof(item_v) != TYPE_DICTIONARY:
				continue
			var item: Dictionary = item_v as Dictionary
			var op_nm: String = str(item.get("op", "")).strip_edges().to_lower()
			if op_nm in SPAWN_OPS and float(item.get("icd", -1.0)) < 0.10:
				errors.append(
					"%s high-freq event '%s' -> '%s' requires icd >= 0.10s."
					% [owner_label, evt_k, op_nm]
				)


static func _record_owner_or_conflict(
	field_owners: Dictionary,
	kind: StringName,
	item_id: StringName,
	field_name: String,
	mod_id: StringName,
	conflicts: Array[Dictionary],
	warnings: Array[String]
) -> void:
	if item_id == &"" or mod_id == &"":
		return
	var key: String = "%s::%s::%s" % [String(kind), String(item_id), field_name]
	var def_key: String = "%s::%s::__def__" % [String(kind), String(item_id)]
	var prev_mod_v: Variant = field_owners.get(key, field_owners.get(def_key, &""))
	var prev_mod := StringName(str(prev_mod_v))
	if prev_mod != &"" and prev_mod != mod_id:
		conflicts.append({
			"target_kind": String(kind),
			"target_id": String(item_id),
			"field": field_name,
			"previous_mod_id": String(prev_mod),
			"winner_mod_id": String(mod_id),
		})
		warnings.append(
			"Mod conflict on %s '%s.%s': '%s' overrides '%s'."
			% [String(kind), String(item_id), field_name, String(mod_id), String(prev_mod)]
		)
	field_owners[key] = mod_id


static func _validate_status_def_pure(
	owner_label: String,
	s_doc: Dictionary,
	errors: Array[String],
	new_channels: Dictionary,
	extra_status_channels: Dictionary
) -> void:
	var sid: String = str(s_doc.get("id", s_doc.get("status_id", ""))).strip_edges()
	if sid.is_empty():
		errors.append("%s missing required 'id' (or 'status_id')." % owner_label)
		return
	var ch_nm := StringName(str(s_doc.get("channel", sid)).strip_edges())
	if (
		ch_nm != &""
		and StatusRegistry.find_channel_index(ch_nm) < 0
		and not extra_status_channels.has(ch_nm)
	):
		new_channels[ch_nm] = true
	if s_doc.has("tick_sec"):
		var t_raw: Variant = s_doc["tick_sec"]
		if typeof(t_raw) != TYPE_INT and typeof(t_raw) != TYPE_FLOAT:
			errors.append("%s '%s' tick_sec must be numeric." % [owner_label, sid])
		else:
			var t_val: float = float(t_raw)
			if t_val < 0.0 or (t_val > 0.0 and t_val + 1e-6 < StatusTable.MIN_DOT_TICK_SEC):
				errors.append(
					"%s '%s' tick_sec=%.4fs violates DoT anti-freeze floor (must be 0 or >= %.2fs)."
					% [owner_label, sid, t_val, StatusTable.MIN_DOT_TICK_SEC]
				)


static func _check_enemy_brain_audio_rules(
	eid: String,
	tier: EnemyData.Tier,
	brain: Dictionary,
	errors: Array[String]
) -> void:
	var states_v: Variant = brain.get("states", [])
	if typeof(states_v) != TYPE_ARRAY:
		return
	for st_v: Variant in states_v as Array:
		if typeof(st_v) != TYPE_DICTIONARY:
			continue
		var st: Dictionary = st_v as Dictionary
		var st_nm: String = str(st.get("name", ""))
		for list_key: String in ["on_enter", "on_tick", "on_exit"]:
			var ops_v: Variant = st.get(list_key, [])
			if typeof(ops_v) != TYPE_ARRAY:
				continue
			for op_v: Variant in ops_v as Array:
				if typeof(op_v) != TYPE_DICTIONARY:
					continue
				var op_d: Dictionary = op_v as Dictionary
				if str(op_d.get("op", "")).strip_edges().to_lower() == "emit_sfx":
					var sfx_nm: String = str(op_d.get("sfx", "")).strip_edges()
					if tier == EnemyData.Tier.NORMAL:
						errors.append(
							"Normal mob '%s' state '%s' is forbidden from emit_sfx '%s'."
							% [eid, st_nm, sfx_nm]
						)
					if sfx_nm in AudioSpec.HERO_RESERVED_SFX_KEYS:
						errors.append("Enemy '%s' state '%s' cannot borrow hero SFX '%s'." % [eid, st_nm, sfx_nm])


static func validate_package_pure(
	mod_dir_raw: String,
	accumulated_conversions: Array[Dictionary] = [],
	extra_status_channels: Dictionary = {},
	extra_known_stats: Dictionary = {}
) -> Dictionary:
	## Phase 1 (Pure Transaction Validation): ZERO mutation of global registries,
	## ShaderWarmup, TranslationServer, or field_owners. Any single violation rejects the entire
	## package.
	BalanceSync.ensure_synced(false)
	var mod_dir: String = _to_abs_dir(mod_dir_raw)
	if mod_dir.is_empty() or not DirAccess.dir_exists_absolute(mod_dir):
		return {
			"ok": false, "reason": "missing_dir",
			"errors": ["Mod directory does not exist: %s" % mod_dir_raw]
		}
	var parent_dir: DirAccess = DirAccess.open(mod_dir.get_base_dir())
	if parent_dir != null and parent_dir.is_link(mod_dir.get_file()):
		return {
			"ok": false, "reason": "symlink_forbidden",
			"errors": ["Symbolic link Mod folder '%s' is forbidden." % mod_dir.get_file()]
		}
	var sec_chk: Dictionary = _scan_directory_security(mod_dir)
	if not bool(sec_chk.get("ok", false)):
		return {
			"ok": false,
			"reason": str(sec_chk.get("reason", "security_violation")),
			"errors": sec_chk.get("errors", []),
		}
	var manifest_path: String = mod_dir.path_join("manifest.json")
	if not FileAccess.file_exists(manifest_path):
		return {
			"ok": false, "reason": "missing_manifest",
			"errors": ["Missing manifest.json in '%s'." % mod_dir.get_file()]
		}
	var man_json: Dictionary = _read_json_dict(manifest_path)
	if not bool(man_json.get("ok", false)):
		return {
			"ok": false, "reason": "invalid_manifest_json",
			"errors": [str(man_json.get("error", "Malformed manifest.json"))]
		}
	var parsed_m: Dictionary = ModManifest.parse_from_dict(man_json["data"] as Dictionary, mod_dir)
	if not bool(parsed_m.get("ok", false)):
		return {"ok": false, "reason": "invalid_manifest_schema", "errors": parsed_m.get("errors", [])}
	var manifest: ModManifest = parsed_m["manifest"] as ModManifest
	var icon_errs: Array[String] = []
	var b16_res: Dictionary = _load_fixed_png_from_mod(mod_dir, manifest.badge_16_rel_path, 16, 16)
	if not bool(b16_res.get("ok", false)):
		icon_errs.append("badge_16: " + str(b16_res.get("error", "invalid 16x16 PNG")))
	else:
		manifest.badge_16_tex = b16_res["texture"] as Texture2D
	var i48_res: Dictionary = _load_fixed_png_from_mod(mod_dir, manifest.icon_48_rel_path, 48, 48)
	if not bool(i48_res.get("ok", false)):
		icon_errs.append("icon_48: " + str(i48_res.get("error", "invalid 48x48 PNG")))
	else:
		manifest.icon_48_tex = i48_res["texture"] as Texture2D
	if not icon_errs.is_empty():
		return {
			"ok": false, "reason": "invalid_manifest_icons", "errors": icon_errs,
			"mod_id": String(manifest.mod_id)
		}
	return _validate_manifest_package_pure(
		manifest, accumulated_conversions, extra_status_channels, extra_known_stats
	)


static func _validate_manifest_package_pure(
	manifest: ModManifest,
	accumulated_conversions: Array[Dictionary],
	extra_status_channels: Dictionary = {},
	extra_known_stats: Dictionary = {}
) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var mod_dir: String = manifest.root_dir
	var mod_id: StringName = manifest.mod_id
	var total_mod_texels: Array[int] = [16 * 16 + 48 * 48]

	var tag_docs: Array[Dictionary] = _collect_json_dicts_in_subdir(mod_dir, "tags", errors)
	var stat_docs: Array[Dictionary] = _collect_json_dicts_in_subdir(mod_dir, "stats", errors)
	var status_docs: Array[Dictionary] = _collect_json_dicts_in_subdir(mod_dir, "statuses", errors)
	var weapon_docs: Array[Dictionary] = _collect_json_dicts_in_subdir(mod_dir, "weapons", errors)
	var wick_docs: Array[Dictionary] = _collect_json_dicts_in_subdir(mod_dir, "wicks", errors)
	var ace_docs: Array[Dictionary] = _collect_json_dicts_in_subdir(mod_dir, "aces", errors)
	var marrow_docs: Array[Dictionary] = _collect_json_dicts_in_subdir(mod_dir, "marrows", errors)
	var character_docs: Array[Dictionary] = _collect_json_dicts_in_subdir(
		mod_dir, "characters", errors
	)
	var enemy_docs: Array[Dictionary] = _collect_json_dicts_in_subdir(mod_dir, "enemies", errors)
	var region_docs: Array[Dictionary] = _collect_json_dicts_in_subdir(mod_dir, "regions", errors)
	var meta_docs: Array[Dictionary] = _collect_json_dicts_in_subdir(mod_dir, "meta_upgrades", errors)
	var patch_docs: Array[Dictionary] = _collect_json_dicts_in_subdir(mod_dir, "patches", errors)
	var locale_docs: Array[Dictionary] = _collect_json_dicts_in_subdir(mod_dir, "locales", errors)

	if not errors.is_empty():
		return {"ok": false, "reason": "malformed_json", "errors": errors, "mod_id": String(mod_id)}

	# 1. Tags validation
	var staged_tags: Array[StringName] = []
	for tdoc: Dictionary in tag_docs:
		if not tdoc.has("tags") or typeof(tdoc["tags"]) != TYPE_ARRAY:
			errors.append("Tags entry must define array field 'tags'.")
			continue
		for t_v: Variant in tdoc["tags"] as Array:
			var ts: String = str(t_v).strip_edges()
			if typeof(t_v) != TYPE_STRING or ts.is_empty():
				errors.append("Tags array contains empty or non-string entry.")
			else:
				staged_tags.append(StringName(ts))

	# 2. Stats & Conversions DAG validation (pure)
	var candidate_convs: Array[Dictionary] = accumulated_conversions.duplicate(true)
	var pending_stats: Array[Dictionary] = []
	var pending_bounded_ids: Dictionary = {}
	var known_stats: Dictionary = extra_known_stats.duplicate()
	for sdoc: Dictionary in stat_docs:
		var had_any_stat_section: bool = false
		if sdoc.has("stats"):
			had_any_stat_section = true
			if typeof(sdoc["stats"]) != TYPE_ARRAY:
				errors.append("Stats entry 'stats' field must be an array.")
			else:
				for st_v: Variant in sdoc["stats"] as Array:
					if typeof(st_v) != TYPE_DICTIONARY:
						errors.append("Stats array contains non-object entry.")
						continue
					var st_d: Dictionary = st_v as Dictionary
					var st_id_s: String = str(st_d.get("id", "")).strip_edges()
					if st_id_s.is_empty():
						errors.append("Stat definition missing required 'id'.")
						continue
					if StatRegistry.has_stat(StringName(st_id_s)):
						errors.append(
							"Stat '%s' collides with reserved official ID; direct overwrite is forbidden."
							% st_id_s
						)
						continue
					pending_stats.append(st_d)
					known_stats[StringName(st_id_s)] = true
					if bool(st_d.get("bounded", false)):
						pending_bounded_ids[StringName(st_id_s)] = true
		elif sdoc.has("id"):
			had_any_stat_section = true
			var st_id_s2: String = str(sdoc.get("id", "")).strip_edges()
			if st_id_s2.is_empty():
				errors.append("Stat definition has empty 'id'.")
			elif StatRegistry.has_stat(StringName(st_id_s2)):
				errors.append(
					"Stat '%s' collides with reserved official ID; direct overwrite is forbidden."
					% st_id_s2
				)
			else:
				pending_stats.append(sdoc)
				known_stats[StringName(st_id_s2)] = true
				if bool(sdoc.get("bounded", false)):
					pending_bounded_ids[StringName(st_id_s2)] = true
		if sdoc.has("conversions"):
			had_any_stat_section = true
			if typeof(sdoc["conversions"]) != TYPE_ARRAY:
				errors.append("Stats entry 'conversions' field must be an array.")
			else:
				for cv_v: Variant in sdoc["conversions"] as Array:
					if typeof(cv_v) != TYPE_DICTIONARY:
						errors.append("Stats conversions array contains non-object entry.")
						continue
					var cv: Dictionary = (cv_v as Dictionary).duplicate(true)
					var dst_id := StringName(str(cv.get("to", "")).strip_edges())
					var op_code: int = StatBlock.parse_modifier_op(cv.get("op", "add_pct"))
					if (
						not StatRegistry.is_stage_allowed(dst_id, op_code)
						or (op_code == StatRegistry.StageOp.POST_CAP_MORE and pending_bounded_ids.has(dst_id))
					):
						errors.append("Conversion into bounded stat '%s' forbids post_cap_more." % String(dst_id))
					candidate_convs.append(cv)
		if not had_any_stat_section:
			errors.append("Stats entry must define 'id', 'stats', or 'conversions'.")

	if not candidate_convs.is_empty():
		var dag_chk: Dictionary = StatRegistry.validate_conversion_dag(candidate_convs)
		if not bool(dag_chk.get("ok", false)):
			errors.append(str(dag_chk.get("error", "Cyclic stat conversion DAG.")))

	# 3. Statuses & StatusTable.MAX_CHANNELS capacity + DoT tick_sec floor + official ID collision
	# guard
	var new_channels: Dictionary = {}
	for s_doc_chk: Dictionary in status_docs:
		var st_id_chk: String = str(s_doc_chk.get("id", s_doc_chk.get("status_id", ""))).strip_edges()
		if not st_id_chk.is_empty() and StatusRegistry.has_status(StringName(st_id_chk)):
			errors.append(
				"Status '%s' collides with reserved official ID; direct overwrite is forbidden."
				% st_id_chk
			)
		_validate_status_def_pure("Status", s_doc_chk, errors, new_channels, extra_status_channels)
	for mr_chk: Dictionary in marrow_docs:
		if mr_chk.has("status_def"):
			if typeof(mr_chk["status_def"]) != TYPE_DICTIONARY:
				errors.append(
					"Marrow '%s' status_def must be an object."
					% str(mr_chk.get("marrow_id", mr_chk.get("id", "")))
				)
			else:
				var msd: Dictionary = mr_chk["status_def"] as Dictionary
				var msd_id: String = str(msd.get("id", msd.get("status_id", ""))).strip_edges()
				if not msd_id.is_empty() and StatusRegistry.has_status(StringName(msd_id)):
					errors.append(
						"Marrow status_def '%s' collides with reserved official ID; direct overwrite is forbidden."
						% msd_id
					)
				_validate_status_def_pure("Marrow status_def", msd, errors, new_channels, extra_status_channels)
	if (
		StatusRegistry.get_channel_count()
		+ extra_status_channels.size()
		+ new_channels.size() > StatusTable.MAX_CHANNELS
	):
		errors.append(
			"Status channel count exceeds StatusTable.MAX_CHANNELS (%d)."
			% StatusTable.MAX_CHANNELS
		)

	# 4. Wicks
	var built_wicks: Array[WickData] = []
	for wk_doc: Dictionary in wick_docs:
		var wkid_chk := StringName(str(wk_doc.get("wick_id", wk_doc.get("id", ""))).strip_edges())
		if wkid_chk != &"" and ContentRegistry.is_official_id(&"wick", wkid_chk):
			errors.append(
				(
					"Wick '%s' collides with reserved official ID; direct overwrite is forbidden "
					+ "(use patches/ to modify official content)."
				) % String(wkid_chk)
			)
		for sm_v: Variant in wk_doc.get("scoped_modifiers_per_lvl", []) as Array:
			if typeof(sm_v) == TYPE_DICTIONARY:
				var sm: Dictionary = sm_v as Dictionary
				var sid := StringName(str(sm.get("stat_id", "")))
				var op_i: int = StatBlock.parse_modifier_op(sm.get("op", "add_pct"))
				if (
					not StatRegistry.is_stage_allowed(sid, op_i)
					or (op_i == StatRegistry.StageOp.POST_CAP_MORE and pending_bounded_ids.has(sid))
				):
					errors.append(
						"Wick '%s' uses forbidden post_cap_more on bounded stat '%s'."
						% [str(wk_doc.get("wick_id", "")), String(sid)]
					)
		var wk_obj: WickData = ModDataBuilder.build_wick_data(wk_doc, manifest, errors, total_mod_texels)
		if wk_obj != null:
			built_wicks.append(wk_obj)

	# 5. Aces
	var built_aces: Array[AceSealData] = []
	for ac_doc: Dictionary in ace_docs:
		var aid_s: String = str(ac_doc.get("ace_id", ac_doc.get("id", ""))).strip_edges()
		if not aid_s.is_empty() and ContentRegistry.is_official_id(&"ace", StringName(aid_s)):
			errors.append(
				(
					"Ace '%s' collides with reserved official ID; direct overwrite is forbidden "
					+ "(use patches/ to modify official content)."
				) % aid_s
			)
		if ac_doc.has("influenced_stat_ids") and typeof(ac_doc["influenced_stat_ids"]) == TYPE_ARRAY:
			for inf_v: Variant in ac_doc["influenced_stat_ids"] as Array:
				var inf_s: String = str(inf_v).strip_edges()
				if not inf_s.is_empty():
					var inf_sn := StringName(inf_s)
					if not StatRegistry.has_stat(inf_sn) and not known_stats.has(inf_sn):
						errors.append("Ace '%s' influenced_stat_ids references unknown stat '%s'." % [aid_s, inf_s])
		for sm_v2: Variant in ac_doc.get("stat_modifiers", []) as Array:
			if typeof(sm_v2) == TYPE_DICTIONARY:
				var sm2: Dictionary = sm_v2 as Dictionary
				var sid2 := StringName(str(sm2.get("stat_id", "")))
				var op_i2: int = StatBlock.parse_modifier_op(sm2.get("op", "add_pct"))
				if (
					not StatRegistry.is_stage_allowed(sid2, op_i2)
					or (op_i2 == StatRegistry.StageOp.POST_CAP_MORE and pending_bounded_ids.has(sid2))
				):
					errors.append(
						"Ace '%s' uses forbidden post_cap_more on bounded stat '%s'."
						% [aid_s, String(sid2)]
					)
		if typeof(ac_doc.get("action_graph")) == TYPE_DICTIONARY:
			_check_high_freq_graph_icds("Ace '%s'" % aid_s, ac_doc["action_graph"] as Dictionary, errors)
		var ace_obj: AceSealData = ModDataBuilder.build_ace_data(
			ac_doc, manifest, errors, total_mod_texels
		)
		if ace_obj != null:
			built_aces.append(ace_obj)

	# 6. Marrows
	var built_marrows: Array[Dictionary] = []
	for mr_doc: Dictionary in marrow_docs:
		var mid_chk := StringName(str(mr_doc.get("marrow_id", mr_doc.get("id", ""))).strip_edges())
		if mid_chk != &"" and ContentRegistry.is_official_id(&"marrow", mid_chk):
			errors.append(
				"Marrow '%s' collides with reserved official ID; direct overwrite is forbidden."
				% String(mid_chk)
			)
		var m_obj: MarrowData = ModDataBuilder.build_marrow_data(
			mr_doc, manifest, errors, total_mod_texels
		)
		if m_obj != null:
			built_marrows.append({"doc": mr_doc, "marrow": m_obj})

	# 7. Characters
	var built_chars: Array[CharacterData] = []
	for ch_doc: Dictionary in character_docs:
		var cid_s: String = str(ch_doc.get("character_id", ch_doc.get("id", ""))).strip_edges()
		if not cid_s.is_empty() and ContentRegistry.is_official_id(&"character", StringName(cid_s)):
			errors.append(
				"Character '%s' collides with reserved official ID; direct overwrite is forbidden."
				% cid_s
			)
		for sm_vc: Variant in ch_doc.get("starting_stat_modifiers", []) as Array:
			if typeof(sm_vc) == TYPE_DICTIONARY:
				var smc: Dictionary = sm_vc as Dictionary
				var sidc := StringName(str(smc.get("stat_id", "")))
				var op_ic: int = StatBlock.parse_modifier_op(smc.get("op", "add_pct"))
				if (
					not StatRegistry.is_stage_allowed(sidc, op_ic)
					or (op_ic == StatRegistry.StageOp.POST_CAP_MORE and pending_bounded_ids.has(sidc))
				):
					errors.append(
						"Character '%s' uses forbidden post_cap_more on bounded stat '%s'."
						% [cid_s, String(sidc)]
					)
		var ch_obj: CharacterData = ModDataBuilder.build_character_data(
			ch_doc, manifest, errors, total_mod_texels
		)
		if ch_obj != null:
			built_chars.append(ch_obj)

	# 8. Meta Upgrades
	var built_metas: Array[Dictionary] = []
	for mu_doc: Dictionary in meta_docs:
		var uid_m := StringName(str(mu_doc.get("id", mu_doc.get("upgrade_id", ""))).strip_edges())
		if uid_m == &"":
			errors.append("MetaUpgrade entry missing required 'id'.")
			continue
		if ContentRegistry.is_official_id(&"meta_upgrade", uid_m):
			errors.append(
				"MetaUpgrade '%s' collides with reserved official ID; direct overwrite is forbidden."
				% String(uid_m)
			)
			continue
		var m_sid := StringName(str(mu_doc.get("stat_id", "attack")))
		var m_op: int = StatBlock.parse_modifier_op(mu_doc.get("op", "add_pct"))
		if (
			not StatRegistry.is_stage_allowed(m_sid, m_op)
			or (m_op == StatRegistry.StageOp.POST_CAP_MORE and pending_bounded_ids.has(m_sid))
		):
			errors.append(
				"MetaUpgrade '%s' uses forbidden post_cap_more on bounded stat '%s'."
				% [String(uid_m), String(m_sid)]
			)
		var spec_copy: Dictionary = mu_doc.duplicate(true)
		spec_copy["title"] = str(mu_doc.get("title", mu_doc.get("name", String(uid_m))))
		spec_copy["name"] = spec_copy["title"]
		spec_copy["op"] = m_op
		if mu_doc.has("icon") and not str(mu_doc["icon"]).is_empty():
			var ic_res: Dictionary = _load_fixed_png_from_mod(mod_dir, str(mu_doc["icon"]), 48, 48)
			if not bool(ic_res.get("ok", false)):
				errors.append(
					"MetaUpgrade '%s' icon: %s"
					% [String(uid_m), str(ic_res.get("error", "invalid 48x48 PNG"))]
				)
			else:
				spec_copy["icon_tex"] = ic_res["texture"]
				total_mod_texels[0] += 48 * 48
		elif manifest.icon_48_tex != null:
			spec_copy["icon_tex"] = manifest.icon_48_tex
		built_metas.append({"id": uid_m, "spec": spec_copy})

	# 9. Regions
	var built_regions: Array[Dictionary] = []
	for rg_doc: Dictionary in region_docs:
		if bool(rg_doc.get("is_injection", false)) or rg_doc.has("inject_into_region_id"):
			var target_reg_s: String = str(
				rg_doc.get("inject_into_region_id", rg_doc.get("region_id", ""))
			).strip_edges()
			if target_reg_s.is_empty():
				errors.append("Region injection entry missing required 'inject_into_region_id'.")
			else:
				built_regions.append({"is_injection": true, "doc": rg_doc})
		else:
			var rid_chk := StringName(str(rg_doc.get("region_id", rg_doc.get("id", ""))).strip_edges())
			if rid_chk != &"" and ContentRegistry.is_official_id(&"region", rid_chk):
				errors.append(
					(
						"Region '%s' collides with reserved official ID; "
						+ "use inject_into_region_id or patches/ instead."
					) % String(rid_chk)
				)
			var rdata_pre: RegionData = ModDataBuilder.build_region_data(
				rg_doc, manifest, errors, total_mod_texels
			)
			if rdata_pre != null:
				built_regions.append({"is_injection": false, "region": rdata_pre})

	# 10. Weapons (pure build — collects pending_materials without touching ShaderWarmup!)
	var compiled_weapons: Array[WeaponData] = []
	var pending_materials: Array[Material] = []
	for wdoc: Dictionary in weapon_docs:
		var wid_chk_s: String = str(wdoc.get("weapon_id", wdoc.get("id", ""))).strip_edges()
		if not wid_chk_s.is_empty() and ContentRegistry.is_official_id(&"weapon", StringName(wid_chk_s)):
			errors.append(
				(
					"Weapon '%s' collides with reserved official ID; direct overwrite is forbidden "
					+ "(use patches/ to modify official content)."
				) % wid_chk_s
			)
		if typeof(wdoc.get("action_graph")) == TYPE_DICTIONARY:
			_check_high_freq_graph_icds(
				"Weapon '%s'" % wid_chk_s, wdoc["action_graph"] as Dictionary, errors
			)
		var w_res: Dictionary = ModDataBuilder.build_weapon_data(
			wdoc, manifest, total_mod_texels, pending_materials
		)
		if not bool(w_res.get("ok", false)):
			for err_w: Variant in w_res.get("errors", []) as Array:
				errors.append(str(err_w))
		else:
			compiled_weapons.append(w_res["weapon"] as WeaponData)

	# 11. Enemies (pure build — enforce_reaction_floor=false for external Mods; audio rules remain
	# hard)
	var compiled_enemies: Array[EnemyData] = []
	for edoc: Dictionary in enemy_docs:
		var eid_chk_s: String = str(edoc.get("enemy_id", edoc.get("id", ""))).strip_edges()
		if not eid_chk_s.is_empty() and ContentRegistry.is_official_id(&"enemy", StringName(eid_chk_s)):
			errors.append(
				(
					"Enemy '%s' collides with reserved official ID; direct overwrite is forbidden "
					+ "(use patches/ to modify official content)."
				) % eid_chk_s
			)
		var e_res: Dictionary = ModDataBuilder.build_enemy_data(edoc, manifest, total_mod_texels)
		if not bool(e_res.get("ok", false)):
			for err_e: Variant in e_res.get("errors", []) as Array:
				errors.append(str(err_e))
		else:
			compiled_enemies.append(e_res["enemy"] as EnemyData)
			for w_e: Variant in e_res.get("warnings", []) as Array:
				warnings.append(str(w_e))

	# 12. Targeted Patches schema, VisualSpec & hard-floor validation
	var staged_patch_visuals: Dictionary = {}
	for p_idx: int in range(patch_docs.size()):
		var p_doc: Dictionary = patch_docs[p_idx]
		var p_kind: String = str(p_doc.get("target_kind", "")).strip_edges().to_lower()
		var p_tid: String = str(p_doc.get("target_id", "")).strip_edges()
		var p_chgs: Variant = p_doc.get("changes")
		if not (p_kind in ALLOWED_PATCH_KINDS):
			errors.append(
				"Patch has invalid or missing target_kind '%s' (allowed: %s)."
				% [p_kind, str(ALLOWED_PATCH_KINDS)]
			)
			continue
		if p_tid.is_empty():
			errors.append("Patch for '%s' missing required 'target_id'." % p_kind)
			continue
		if typeof(p_chgs) != TYPE_DICTIONARY:
			errors.append("Patch '%s:%s' missing object field 'changes'." % [p_kind, p_tid])
			continue
		var ch_d: Dictionary = p_chgs as Dictionary
		if p_kind == "weapon":
			if (
				ch_d.has("base_cooldown")
				and float(ch_d["base_cooldown"]) + 1e-6 < WeaponSpec.HARD_MIN_FIRE_INTERVAL_SEC
			):
				errors.append(
					"Patch on weapon '%s' violates >= %.2fs base_cooldown hard floor."
					% [p_tid, WeaponSpec.HARD_MIN_FIRE_INTERVAL_SEC]
				)
			if (
				ch_d.has("min_fire_interval_sec")
				and float(ch_d["min_fire_interval_sec"]) + 1e-6 < WeaponSpec.HARD_MIN_FIRE_INTERVAL_SEC
			):
				errors.append(
					"Patch on weapon '%s' violates >= %.2fs min_fire_interval_sec hard floor."
					% [p_tid, WeaponSpec.HARD_MIN_FIRE_INTERVAL_SEC]
				)
			if ch_d.has("visual"):
				if typeof(ch_d["visual"]) != TYPE_DICTIONARY:
					errors.append("Patch on weapon '%s' visual must be an object." % p_tid)
				else:
					var pv_dict: Dictionary = (ch_d["visual"] as Dictionary).duplicate(true)
					if pv_dict.has("sprite") and not str(pv_dict["sprite"]).is_empty():
						var pv_png: Dictionary = _load_any_png_from_mod(manifest.root_dir, str(pv_dict["sprite"]))
						if not bool(pv_png.get("ok", false)):
							errors.append(
								"Patch weapon '%s' visual sprite: %s"
								% [p_tid, str(pv_png.get("error", "invalid PNG"))]
							)
						else:
							pv_dict["texture"] = pv_png["texture"]
							pv_dict["image"] = pv_png["image"]
							total_mod_texels[0] += int(pv_png.get("width", 0)) * int(pv_png.get("height", 0))
					var pv_chk: Dictionary = VisualSpec.compile_from_dict(pv_dict, true)
					if not bool(pv_chk.get("ok", false)):
						for pve: Variant in pv_chk.get("errors", []) as Array:
							errors.append("Patch weapon '%s' VisualSpec: %s" % [p_tid, str(pve)])
					else:
						var compiled_pv: VisualSpec = pv_chk["spec"] as VisualSpec
						staged_patch_visuals[p_idx] = compiled_pv
						if compiled_pv.shared_material != null:
							pending_materials.append(compiled_pv.shared_material)
		elif p_kind == "enemy" and ch_d.has("brain"):
			if typeof(ch_d["brain"]) != TYPE_DICTIONARY:
				errors.append("Patch on enemy '%s' brain must be an object." % p_tid)
			else:
				var exist_e: EnemyData = ContentRegistry.get_enemy(StringName(p_tid))
				var e_tier_chk: EnemyData.Tier = exist_e.tier if exist_e != null else EnemyData.Tier.ELITE
				_check_enemy_brain_audio_rules(p_tid, e_tier_chk, ch_d["brain"] as Dictionary, errors)

	# 13. Locales schema validation
	for loc_doc: Dictionary in locale_docs:
		var lc: String = str(loc_doc.get("locale", "")).strip_edges()
		if lc.is_empty():
			errors.append("Locale entry missing non-empty 'locale' code.")
		if not loc_doc.has("messages") or typeof(loc_doc["messages"]) != TYPE_DICTIONARY:
			errors.append("Locale '%s' missing object field 'messages'." % lc)

	if total_mod_texels[0] > PngValidator.MAX_MOD_TOTAL_TEXELS:
		errors.append(
			"Mod '%s' decoded PNG texels (%d) exceed %d-texel VRAM budget."
			% [String(mod_id), total_mod_texels[0], PngValidator.MAX_MOD_TOTAL_TEXELS]
		)

	if not errors.is_empty():
		return {
			"ok": false,
			"reason": "validation_failed",
			"errors": errors,
			"warnings": warnings,
			"mod_id": String(mod_id),
		}

	var staged: Dictionary = {
		"manifest": manifest,
		"tags": staged_tags,
		"pending_stats": pending_stats,
		"candidate_convs": candidate_convs,
		"status_docs": status_docs,
		"weapons": compiled_weapons,
		"wicks": built_wicks,
		"aces": built_aces,
		"marrows": built_marrows,
		"characters": built_chars,
		"enemies": compiled_enemies,
		"regions": built_regions,
		"metas": built_metas,
		"patches": patch_docs,
		"patch_visuals": staged_patch_visuals,
		"locales": locale_docs,
		"pending_materials": pending_materials,
		"warnings": warnings,
		"total_texels": total_mod_texels[0],
	}
	return {
		"ok": true,
		"reason": "ok",
		"errors": [],
		"warnings": warnings,
		"mod_id": String(mod_id),
		"total_texels": total_mod_texels[0],
		"staged": staged,
	}


static func commit_package_atomic(
	staged: Dictionary,
	accumulated_conversions: Array[Dictionary],
	field_owners: Dictionary = {}
) -> Dictionary:
	## Phase 2 (Atomic Commit): Invoked ONLY after Phase 1 `validate_package_pure` passes with 0
	## errors.
	var manifest: ModManifest = staged["manifest"] as ModManifest
	var mod_id: StringName = manifest.mod_id
	var warnings: Array[String] = []
	for w_v: Variant in staged.get("warnings", []) as Array:
		warnings.append(str(w_v))
	var conflicts: Array[Dictionary] = []

	# Commit 0: Extra ShaderWarmup materials (only after whole package validated!)
	for mat_v: Variant in staged.get("pending_materials", []) as Array:
		if mat_v is Material:
			ShaderWarmup.register_extra_material(&"battle", mat_v as Material)

	# Commit 1: Open Tags
	for t_sn: Variant in staged.get("tags", []) as Array:
		TagRegistry.intern(t_sn as StringName)

	# Commit 2: Custom Stats & Validated DAG Conversions
	for st_spec_v: Variant in staged.get("pending_stats", []) as Array:
		var st_spec: Dictionary = st_spec_v as Dictionary
		var st_id := StringName(str(st_spec.get("id", "")))
		if st_id != &"":
			StatRegistry.register_custom_stat(st_id, st_spec)
	var candidate_convs: Array = staged.get("candidate_convs", []) as Array
	if candidate_convs.size() > accumulated_conversions.size():
		var typed_convs: Array[Dictionary] = []
		for c_v: Variant in candidate_convs:
			typed_convs.append(c_v as Dictionary)
		StatRegistry.register_conversions(typed_convs)
		accumulated_conversions.clear()
		for c_item: Dictionary in typed_convs:
			accumulated_conversions.append(c_item)

	# Commit 3: Custom Statuses
	for s_doc_v: Variant in staged.get("status_docs", []) as Array:
		ModDataBuilder.register_status_from_dict(s_doc_v as Dictionary)

	# Commit 4: Weapons
	for wdata_v: Variant in staged.get("weapons", []) as Array:
		var wdata: WeaponData = wdata_v as WeaponData
		_record_owner_or_conflict(
			field_owners, &"weapon", wdata.weapon_id, "__def__", mod_id, conflicts, warnings
		)
		ContentRegistry.register_weapon(wdata, mod_id)

	# Commit 5: Wicks (Passive Boosts)
	for wk_v: Variant in staged.get("wicks", []) as Array:
		var wk: WickData = wk_v as WickData
		_record_owner_or_conflict(
			field_owners, &"wick", wk.wick_id, "__def__", mod_id, conflicts, warnings
		)
		ContentRegistry.register_wick(wk, mod_id)

	# Commit 6: Ace Seals + Precompiled ActionGraphs
	for ace_v: Variant in staged.get("aces", []) as Array:
		var ace: AceSealData = ace_v as AceSealData
		_record_owner_or_conflict(
			field_owners, &"ace", ace.ace_id, "__def__", mod_id, conflicts, warnings
		)
		ContentRegistry.register_ace(ace, mod_id)

	# Commit 7: Tempered Marrows + Cross-Mod Awakening Recipes
	for mr_pack_v: Variant in staged.get("marrows", []) as Array:
		var mr_pack: Dictionary = mr_pack_v as Dictionary
		var mr_doc: Dictionary = mr_pack["doc"] as Dictionary
		var marrow: MarrowData = mr_pack.get("marrow") as MarrowData
		if mr_doc.has("status_def") and typeof(mr_doc["status_def"]) == TYPE_DICTIONARY:
			ModDataBuilder.register_status_from_dict(mr_doc["status_def"] as Dictionary)
		if marrow != null:
			_record_owner_or_conflict(
				field_owners, &"marrow", marrow.marrow_id, "__def__", mod_id, conflicts, warnings
			)
			ContentRegistry.register_marrow(marrow, mod_id)
		if mr_doc.has("awakening_recipes") and typeof(mr_doc["awakening_recipes"]) == TYPE_ARRAY:
			for rec_v: Variant in mr_doc["awakening_recipes"] as Array:
				if typeof(rec_v) == TYPE_DICTIONARY:
					var rec: Dictionary = (rec_v as Dictionary).duplicate(true)
					if not rec.has("marrow_id") and marrow != null:
						rec["marrow_id"] = String(marrow.marrow_id)
					ContentRegistry.register_awakening_recipe(rec, mod_id)

	# Commit 8: Playable Characters
	for cdata_v: Variant in staged.get("characters", []) as Array:
		var cdata: CharacterData = cdata_v as CharacterData
		_record_owner_or_conflict(
			field_owners, &"character", cdata.character_id, "__def__", mod_id, conflicts, warnings
		)
		ContentRegistry.register_character(cdata, mod_id)

	# Commit 9: Enemies, Elites & Multi-Phase Bosses
	for edata_v: Variant in staged.get("enemies", []) as Array:
		var edata: EnemyData = edata_v as EnemyData
		_record_owner_or_conflict(
			field_owners, &"enemy", edata.enemy_id, "__def__", mod_id, conflicts, warnings
		)
		ContentRegistry.register_enemy(edata, mod_id)

	# Commit 10: Regions & Wave Pool Injections
	for rg_pack_v: Variant in staged.get("regions", []) as Array:
		var rg_pack: Dictionary = rg_pack_v as Dictionary
		if bool(rg_pack.get("is_injection", false)):
			var rg_doc: Dictionary = rg_pack["doc"] as Dictionary
			var target_reg := StringName(
				str(rg_doc.get("inject_into_region_id", rg_doc.get("region_id", "")))
			)
			var inj_normals: Array[StringName] = ModDataBuilder.to_string_name_array(
				rg_doc.get("normal_pool", [])
			)
			var inj_elites: Array[StringName] = ModDataBuilder.to_string_name_array(
				rg_doc.get("elite_pool", [])
			)
			var ov_mini := StringName(str(rg_doc.get("override_miniboss_id", "")))
			var ov_boss := StringName(str(rg_doc.get("override_boss_id", "")))
			if ov_mini != &"":
				_record_owner_or_conflict(
					field_owners, &"region", target_reg, "miniboss_id", mod_id, conflicts, warnings
				)
			if ov_boss != &"":
				_record_owner_or_conflict(
					field_owners, &"region", target_reg, "boss_id", mod_id, conflicts, warnings
				)
			ContentRegistry.inject_region_enemies(
				target_reg, inj_normals, inj_elites, ov_mini, ov_boss, mod_id
			)
		else:
			var rdata: RegionData = rg_pack["region"] as RegionData
			_record_owner_or_conflict(
				field_owners, &"region", rdata.region_id, "__def__", mod_id, conflicts, warnings
			)
			ContentRegistry.register_region(rdata, mod_id)

	# Commit 11: Meta Upgrades (Forge Page 2+)
	for mu_pack_v: Variant in staged.get("metas", []) as Array:
		var mu_pack: Dictionary = mu_pack_v as Dictionary
		var muid := mu_pack["id"] as StringName
		_record_owner_or_conflict(
			field_owners, &"meta_upgrade", muid, "__def__", mod_id, conflicts, warnings
		)
		ContentRegistry.register_meta_upgrade(muid, mu_pack["spec"] as Dictionary, mod_id)

	# Commit 12: Targeted Patches (`MOD 改` static provenance on patched target ONLY)
	var patch_list: Array = staged.get("patches", []) as Array
	var patch_visuals: Dictionary = staged.get("patch_visuals", {}) as Dictionary
	for pi: int in range(patch_list.size()):
		var p_vis: VisualSpec = patch_visuals.get(pi) as VisualSpec
		ModDataBuilder.apply_targeted_patch(
			patch_list[pi] as Dictionary, mod_id, field_owners, conflicts, warnings, p_vis
		)

	# Commit 13: Locales (`TranslationServer`)
	for loc_doc_v: Variant in staged.get("locales", []) as Array:
		_register_locale_dict(loc_doc_v as Dictionary)

	# Commit 14: Manifest icons & active Mod summary
	_loaded_manifests.append(manifest)
	ContentRegistry.register_mod_manifest_icons(
		manifest.mod_id,
		manifest.badge_16_tex,
		manifest.icon_48_tex,
		manifest.display_name
	)
	ContentRegistry.register_active_mod_summary(
		manifest.mod_id,
		manifest.display_name,
		manifest.rule_summary if not manifest.rule_summary.is_empty() else manifest.display_name
	)

	return {"ok": true, "warnings": warnings, "conflicts": conflicts}


static func _register_locale_dict(raw: Dictionary) -> void:
	var locale_code: String = str(raw.get("locale", "zh_CN")).strip_edges()
	var msgs_v: Variant = raw.get("messages", {})
	if locale_code.is_empty() or typeof(msgs_v) != TYPE_DICTIONARY:
		return
	var tr_obj := Translation.new()
	tr_obj.locale = locale_code
	var msgs: Dictionary = msgs_v as Dictionary
	for k_v: Variant in msgs.keys():
		tr_obj.add_message(StringName(str(k_v)), str(msgs[k_v]))
	TranslationServer.add_translation(tr_obj)
	_registered_translations.append(tr_obj)
