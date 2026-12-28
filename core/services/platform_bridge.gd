class_name PlatformBridge
extends RefCounted
## Wave 4 Steamworks 36-Achievement & Offline Backfill Bridge.
## Strictly obeys ARCH_PLATFORM_BOUNDARY: never touches Engine.get_singleton directly;
## delegates all Steam SDK calls through the PlatformServices autoload.

const SSOT_PATH: String = "res://data/platform/steam_achievements.json"

static var _loaded: bool = false
static var _entries: Array[Dictionary] = []
static var _medal_to_api: Dictionary = {}
static var _api_to_entry: Dictionary = {}
static var _reported_api_names: Dictionary = {}


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_entries.clear()
	_medal_to_api.clear()
	_api_to_entry.clear()
	if not FileAccess.file_exists(SSOT_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SSOT_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for raw_v: Variant in ((parsed as Dictionary).get("achievements", []) as Array):
		if typeof(raw_v) == TYPE_DICTIONARY:
			var d: Dictionary = raw_v as Dictionary
			var mid: String = str(d.get("medal_id", ""))
			var api: String = str(d.get("api_name", ""))
			if not mid.is_empty() and not api.is_empty():
				_entries.append(d)
				_medal_to_api[mid] = api
				_api_to_entry[api] = d


static func get_all_achievements() -> Array[Dictionary]:
	ensure_loaded()
	return _entries.duplicate(true)


static func get_api_name_for_medal(medal_id: StringName) -> String:
	ensure_loaded()
	return str(_medal_to_api.get(String(medal_id), ""))


static func unlock_medal_achievement(medal_id: StringName) -> Dictionary:
	ensure_loaded()
	var api_name: String = get_api_name_for_medal(medal_id)
	if api_name.is_empty():
		return {"ok": false, "reason": "unmapped_medal"}
	if PlatformServices.is_modded_session_active():
		return {"ok": false, "reason": "modded_session_locked", "api_name": api_name}
	PlatformServices.unlock_achievement(StringName(api_name))
	_reported_api_names[api_name] = true
	return {
		"ok": true,
		"api_name": api_name,
		"steam_live": PlatformServices.is_steam_available(),
	}


static func sync_offline_unlocked_medals(medals_override: Array = []) -> Dictionary:
	ensure_loaded()
	if PlatformServices.is_modded_session_active():
		return {"synced": 0, "skipped": true, "reason": "modded_session_locked"}
	var source: Array = medals_override
	if source.is_empty():
		var raw: Variant = GameState.meta.get("unlocked_medals", [])
		if typeof(raw) == TYPE_ARRAY:
			source = raw as Array
	var synced_apis: Array[String] = []
	for m_v: Variant in source:
		var mid: StringName = StringName(str(m_v))
		var api: String = get_api_name_for_medal(mid)
		if not api.is_empty():
			PlatformServices.unlock_achievement(StringName(api))
			_reported_api_names[api] = true
			synced_apis.append(api)
	return {
		"synced": synced_apis.size(),
		"api_names": synced_apis,
		"steam_live": PlatformServices.is_steam_available(),
	}


static func get_reported_api_names() -> Array[String]:
	var out: Array[String] = []
	for k: Variant in _reported_api_names.keys():
		out.append(str(k))
	out.sort()
	return out


static func clear_reported_cache_for_tests() -> void:
	_reported_api_names.clear()
