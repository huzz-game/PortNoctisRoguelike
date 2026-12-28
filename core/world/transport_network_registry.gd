class_name TransportNetworkRegistry
extends RefCounted
## Data-driven Physical Transport Network Registry (Ferry / Carriage / Ancient Star-Disk).
## Decoupled from scene pipelines & autoloads: loads canonical station routes from
## data/world/transport_network.json, persists attuned/discovered stations atomically in a
## versioned JSON file, validates legal departures, and generates exact payloads for
## WorldMapOverlay.open_transport_picker() (MODE_TRANSPORT).

const DEFAULT_DATA_PATH: String = "res://data/world/transport_network.json"
const DEFAULT_SAVE_PATH: String = "user://transport_stations_v1.json"
const SAVE_SCHEMA_VERSION: int = 1

static var _loaded_path: String = ""
static var _networks: Dictionary = {}
static var _stations_by_id: Dictionary = {}
static var _stations_order: Array[StringName] = []
static var _unlocked_override: Dictionary = {}
static var _save_loaded: bool = false


static func ensure_loaded(data_path: String = DEFAULT_DATA_PATH) -> bool:
	if _loaded_path == data_path and not _stations_by_id.is_empty():
		return true
	return load_network(data_path)


static func load_network(data_path: String = DEFAULT_DATA_PATH) -> bool:
	if not FileAccess.file_exists(data_path):
		return false
	var raw_text: String = FileAccess.get_file_as_string(data_path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return false
	var doc: Dictionary = parsed as Dictionary
	_networks = (doc.get("networks", {}) as Dictionary).duplicate(true)
	_stations_by_id.clear()
	_stations_order.clear()
	for item: Variant in (doc.get("stations", []) as Array):
		if item is Dictionary:
			var st: Dictionary = (item as Dictionary).duplicate(true)
			var sid: StringName = StringName(str(st.get("station_id", "")))
			if sid == &"":
				continue
			_stations_by_id[sid] = st
			_stations_order.append(sid)
	_loaded_path = data_path
	return not _stations_by_id.is_empty()


static func reset_runtime_state() -> void:
	_unlocked_override.clear()
	_save_loaded = false


static func get_network_meta(network_type: StringName) -> Dictionary:
	ensure_loaded()
	return (_networks.get(String(network_type), {}) as Dictionary).duplicate(true)


static func get_station(station_id: StringName) -> Dictionary:
	ensure_loaded()
	if not _stations_by_id.has(station_id):
		return {}
	return (_stations_by_id[station_id] as Dictionary).duplicate(true)


static func get_all_stations() -> Array[Dictionary]:
	ensure_loaded()
	var out: Array[Dictionary] = []
	for sid: StringName in _stations_order:
		out.append((_stations_by_id[sid] as Dictionary).duplicate(true))
	return out


static func get_stations_by_type(network_type: StringName) -> Array[Dictionary]:
	ensure_loaded()
	var out: Array[Dictionary] = []
	var nt_str: String = String(network_type)
	for sid: StringName in _stations_order:
		var st: Dictionary = _stations_by_id[sid] as Dictionary
		if str(st.get("network_type", "")) == nt_str:
			out.append(st.duplicate(true))
	return out


static func is_station_unlocked(station_id: StringName, tree: SceneTree = null) -> bool:
	ensure_loaded()
	if not _stations_by_id.has(station_id):
		return false
	if _unlocked_override.has(station_id):
		return bool(_unlocked_override[station_id])
	var st: Dictionary = _stations_by_id[station_id] as Dictionary
	if bool(st.get("default_unlocked", false)):
		return true
	var unlock_reg: String = str(st.get("unlock_region", ""))
	if not unlock_reg.is_empty() and tree != null:
		var gs: Node = tree.root.get_node_or_null("GameState")
		if gs != null and gs.has_method("is_region_unlocked"):
			var rdata: RegionData = ContentRegistry.get_region(StringName(unlock_reg))
			if rdata != null and bool(gs.call("is_region_unlocked", rdata)):
				return true
	return false


static func unlock_station(
	station_id: StringName,
	persist: bool = true,
	save_path: String = DEFAULT_SAVE_PATH
) -> bool:
	ensure_loaded()
	if not _stations_by_id.has(station_id):
		return false
	var already: bool = bool(_unlocked_override.get(station_id, false))
	_unlocked_override[station_id] = true
	if persist and not already:
		save_to_disk(save_path)
	return not already


static func are_stations_connected(origin_id: StringName, dest_id: StringName) -> bool:
	ensure_loaded()
	if origin_id == dest_id or not _stations_by_id.has(origin_id) or not _stations_by_id.has(dest_id):
		return false
	var orig: Dictionary = _stations_by_id[origin_id] as Dictionary
	var dest: Dictionary = _stations_by_id[dest_id] as Dictionary
	if str(orig.get("network_type", "")) != str(dest.get("network_type", "")):
		return false
	var adj: Array = orig.get("connected_stations", []) as Array
	for item: Variant in adj:
		if StringName(str(item)) == dest_id:
			return true
	return false


static func can_travel(
	origin_id: StringName,
	dest_id: StringName,
	tree: SceneTree = null
) -> Dictionary:
	ensure_loaded()
	if not _stations_by_id.has(origin_id):
		return {"ok": false, "reason": "invalid_origin", "cost_star_cores": 0}
	if not _stations_by_id.has(dest_id):
		return {"ok": false, "reason": "invalid_destination", "cost_star_cores": 0}
	if origin_id == dest_id:
		return {"ok": false, "reason": "same_station", "cost_star_cores": 0}
	if not are_stations_connected(origin_id, dest_id):
		return {"ok": false, "reason": "not_connected", "cost_star_cores": 0}
	if not is_station_unlocked(dest_id, tree):
		return {"ok": false, "reason": "destination_locked", "cost_star_cores": 0}
	var dest: Dictionary = _stations_by_id[dest_id] as Dictionary
	var cost: int = maxi(0, int(dest.get("cost_star_cores", 0)))
	if cost > 0 and tree != null:
		var gs: Node = tree.root.get_node_or_null("GameState")
		if gs != null and gs.has_method("get_star_cores"):
			var have: int = int(gs.call("get_star_cores"))
			if have < cost:
				return {"ok": false, "reason": "insufficient_currency", "cost_star_cores": cost}
	return {"ok": true, "reason": "", "cost_star_cores": cost}


static func build_picker_payload(
	network_type: StringName,
	origin_id: StringName,
	tree: SceneTree = null
) -> Array[Dictionary]:
	## Builds exact station dictionary array for WorldMapOverlay.open_transport_picker().
	ensure_loaded()
	var out: Array[Dictionary] = []
	var candidates: Array[Dictionary] = get_stations_by_type(network_type)
	var orig_dict: Dictionary = get_station(origin_id)
	var connected_set: Dictionary = {}
	if not orig_dict.is_empty():
		for c: Variant in (orig_dict.get("connected_stations", []) as Array):
			connected_set[StringName(str(c))] = true

	for st: Dictionary in candidates:
		var sid: StringName = StringName(str(st.get("station_id", "")))
		var is_origin: bool = (sid == origin_id)
		var is_direct: bool = orig_dict.is_empty() or connected_set.has(sid)
		var unlocked: bool = is_origin or (is_direct and is_station_unlocked(sid, tree))
		var row: Dictionary = st.duplicate(true)
		row["unlocked"] = unlocked
		row["is_origin"] = is_origin
		if not is_direct and not is_origin:
			row["cost_label"] = "需经转站"
		out.append(row)
	return out


static func export_save_dict() -> Dictionary:
	var unlocked_list: Array[String] = []
	for sid_v: Variant in _unlocked_override.keys():
		if bool(_unlocked_override[sid_v]):
			unlocked_list.append(String(sid_v))
	unlocked_list.sort()
	return {
		"version": SAVE_SCHEMA_VERSION,
		"unlocked_stations": unlocked_list,
	}


static func import_save_dict(data: Dictionary) -> bool:
	if int(data.get("version", 0)) != SAVE_SCHEMA_VERSION:
		return false
	_unlocked_override.clear()
	for s_v: Variant in (data.get("unlocked_stations", []) as Array):
		var sid: StringName = StringName(str(s_v))
		if sid != &"":
			_unlocked_override[sid] = true
	_save_loaded = true
	return true


static func save_to_disk(save_path: String = DEFAULT_SAVE_PATH) -> bool:
	var tmp_path: String = save_path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(export_save_dict(), "\t") + "\n")
	f.flush()
	f.close()
	var err: Error = DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path),
		ProjectSettings.globalize_path(save_path)
	)
	return err == OK


static func load_from_disk(save_path: String = DEFAULT_SAVE_PATH) -> bool:
	if not FileAccess.file_exists(save_path):
		_save_loaded = true
		return false
	var raw: String = FileAccess.get_file_as_string(save_path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return false
	return import_save_dict(parsed as Dictionary)


static func ensure_save_loaded(save_path: String = DEFAULT_SAVE_PATH) -> void:
	if not _save_loaded:
		load_from_disk(save_path)
