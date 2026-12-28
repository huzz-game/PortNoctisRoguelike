class_name ModManifest
extends RefCounted
## Pure-data manifest contract for external Port Noctis Mods (`manifest.json`).
## Enforces snake_case `mod_id`, supported `api_version`, topological `load_after` edges,
## and mandatory fixed-size `16x16` badge / `48x48` icon paths.

const CURRENT_API_VERSION: int = 1
const MIN_SUPPORTED_API_VERSION: int = 1
const MAX_SUPPORTED_API_VERSION: int = 1

var mod_id: StringName = &""
var display_name: String = ""
var version: String = "1.0.0"
var api_version: int = CURRENT_API_VERSION
var author: String = ""
var description: String = ""
var rule_summary: String = ""
var load_after: Array[StringName] = []
var badge_16_rel_path: String = "badge_16.png"
var icon_48_rel_path: String = "icon_48.png"
var root_dir: String = ""
var badge_16_tex: Texture2D = null
var icon_48_tex: Texture2D = null

static var _mod_id_rx: RegEx = null


static func _get_mod_id_regex() -> RegEx:
	if _mod_id_rx == null:
		_mod_id_rx = RegEx.new()
		_mod_id_rx.compile("^[a-z][a-z0-9_]{1,47}$")
	return _mod_id_rx


static func is_valid_mod_id(raw_id: String) -> bool:
	if raw_id.is_empty():
		return false
	return _get_mod_id_regex().search(raw_id) != null


static func is_safe_rel_path(rel_path: String) -> bool:
	if rel_path.is_empty():
		return false
	var norm: String = rel_path.replace("\\", "/")
	if norm.begins_with("/") or norm.find(":") != -1 or norm.find("..") != -1:
		return false
	return true


static func parse_from_dict(raw: Dictionary, p_root_dir: String) -> Dictionary:
	var errors: Array[String] = []
	var m := ModManifest.new()
	m.root_dir = p_root_dir

	var id_str: String = str(raw.get("mod_id", "")).strip_edges()
	if not is_valid_mod_id(id_str):
		errors.append("Invalid or missing mod_id '%s' (must match ^[a-z][a-z0-9_]{1,47}$)." % id_str)
	else:
		m.mod_id = StringName(id_str)

	m.display_name = str(raw.get("name", raw.get("display_name", ""))).strip_edges()
	if m.display_name.is_empty():
		errors.append("manifest.json missing non-empty 'name'.")

	m.version = str(raw.get("version", "1.0.0")).strip_edges()
	if m.version.is_empty():
		errors.append("manifest.json missing 'version'.")

	if not raw.has("api_version"):
		errors.append("manifest.json missing integer 'api_version'.")
	else:
		m.api_version = int(raw.get("api_version", 0))
		if m.api_version < MIN_SUPPORTED_API_VERSION or m.api_version > MAX_SUPPORTED_API_VERSION:
			errors.append(
				"Unsupported api_version %d (supported range: %d..%d)."
				% [m.api_version, MIN_SUPPORTED_API_VERSION, MAX_SUPPORTED_API_VERSION]
			)

	m.author = str(raw.get("author", "Community")).strip_edges()
	m.description = str(raw.get("description", "")).strip_edges()
	m.rule_summary = str(raw.get("rule_summary", m.description)).strip_edges()
	if m.rule_summary.length() > 48:
		m.rule_summary = m.rule_summary.substr(0, 48)

	if raw.has("load_after"):
		if typeof(raw["load_after"]) != TYPE_ARRAY:
			errors.append("'load_after' must be an array of mod_id strings.")
		else:
			for dep_v: Variant in raw["load_after"] as Array:
				var dep_str: String = str(dep_v).strip_edges()
				if dep_str.is_empty():
					continue
				if not is_valid_mod_id(dep_str):
					errors.append("Invalid dependency mod_id '%s' in load_after." % dep_str)
				elif dep_str == id_str:
					errors.append("Mod '%s' cannot list itself in load_after." % id_str)
				else:
					var dep_sn := StringName(dep_str)
					if not m.load_after.has(dep_sn):
						m.load_after.append(dep_sn)

	m.badge_16_rel_path = str(raw.get("badge_16", "badge_16.png")).strip_edges()
	m.icon_48_rel_path = str(raw.get("icon_48", "icon_48.png")).strip_edges()
	if not is_safe_rel_path(m.badge_16_rel_path):
		errors.append("Unsafe badge_16 relative path '%s'." % m.badge_16_rel_path)
	if not is_safe_rel_path(m.icon_48_rel_path):
		errors.append("Unsafe icon_48 relative path '%s'." % m.icon_48_rel_path)

	return {
		"ok": errors.is_empty(),
		"manifest": m,
		"errors": errors,
	}
