class_name BackpackInventory
extends RefCounted
## Isolated Diegetic RPG Slot-Based Backpack / Inventory Store (Track 3 v2).
## - Supports TRUE RPG Stackable (stackable=true, splits across multiple slots at max_stack, bottom-right count shown)
##   vs Non-Stackable (stackable=false, each individual instance occupies its own slot with NO count badge!).
## - Loads Quest/Key Items and Exploration Tools/Relics from data/world/backpack_items.json.
## - Bridges all 12 stackable Alchemy Materials transparently to GameState without touching autoloads/game_state.gd.
## - Atomic versioned JSON persistence (user://backpack_inventory_v1.json, version = 1).

const DEFAULT_CATALOG_PATH: String = "res://data/world/backpack_items.json"
const DEFAULT_SAVE_PATH: String = "user://backpack_inventory_v1.json"
const SAVE_SCHEMA_VERSION: int = 1
const MATERIAL_MAX_STACK: int = 99

static var _loaded_path: String = ""
static var _items_by_id: Dictionary = {}
static var _items_order: Array[StringName] = []
static var _owned_counts: Dictionary = {}
static var _save_loaded: bool = false


static func ensure_loaded(catalog_path: String = DEFAULT_CATALOG_PATH) -> bool:
	if _loaded_path == catalog_path and not _items_by_id.is_empty():
		return true
	return load_catalog(catalog_path)


static func load_catalog(catalog_path: String = DEFAULT_CATALOG_PATH) -> bool:
	if not FileAccess.file_exists(catalog_path):
		return false
	var raw_text: String = FileAccess.get_file_as_string(catalog_path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return false
	var doc: Dictionary = parsed as Dictionary
	_items_by_id.clear()
	_items_order.clear()
	for entry_v: Variant in (doc.get("items", []) as Array):
		if entry_v is Dictionary:
			var it: Dictionary = (entry_v as Dictionary).duplicate(true)
			var iid: StringName = StringName(str(it.get("item_id", "")))
			if iid == &"":
				continue
			_items_by_id[iid] = it
			_items_order.append(iid)
	_loaded_path = catalog_path
	return not _items_by_id.is_empty()


static func reset_runtime_state() -> void:
	_owned_counts.clear()
	_save_loaded = false


static func get_item_def(item_id: StringName) -> Dictionary:
	ensure_loaded()
	if not _items_by_id.has(item_id):
		return {}
	return (_items_by_id[item_id] as Dictionary).duplicate(true)


static func get_items_by_category(category: StringName) -> Array[Dictionary]:
	ensure_loaded()
	var out: Array[Dictionary] = []
	var cat_str: String = String(category)
	for iid: StringName in _items_order:
		var it: Dictionary = _items_by_id[iid] as Dictionary
		if cat_str == "all" or str(it.get("category", "")) == cat_str:
			out.append(it.duplicate(true))
	return out


static func is_item_stackable(item_id: StringName) -> bool:
	ensure_loaded()
	if not _items_by_id.has(item_id):
		return true
	var it: Dictionary = _items_by_id[item_id] as Dictionary
	return bool(it.get("stackable", false))


static func get_item_max_stack(item_id: StringName) -> int:
	ensure_loaded()
	if not _items_by_id.has(item_id):
		return MATERIAL_MAX_STACK
	var it: Dictionary = _items_by_id[item_id] as Dictionary
	if not bool(it.get("stackable", false)):
		return 1
	return maxi(1, int(it.get("max_stack", 99)))


static func get_item_count(item_id: StringName) -> int:
	ensure_loaded()
	if not _items_by_id.has(item_id):
		return 0
	if _owned_counts.has(item_id):
		return maxi(0, int(_owned_counts[item_id]))
	var it: Dictionary = _items_by_id[item_id] as Dictionary
	return maxi(0, int(it.get("default_owned", 0)))


static func add_item(
	item_id: StringName,
	amount: int = 1,
	persist: bool = true,
	save_path: String = DEFAULT_SAVE_PATH
) -> int:
	ensure_loaded()
	if amount <= 0 or not _items_by_id.has(item_id):
		return get_item_count(item_id)
	var next_cnt: int = get_item_count(item_id) + amount
	_owned_counts[item_id] = next_cnt
	if persist:
		save_to_disk(save_path)
	return next_cnt


static func consume_item(
	item_id: StringName,
	amount: int = 1,
	persist: bool = true,
	save_path: String = DEFAULT_SAVE_PATH
) -> bool:
	ensure_loaded()
	if amount <= 0 or not _items_by_id.has(item_id):
		return false
	var it: Dictionary = _items_by_id[item_id] as Dictionary
	if str(it.get("category", "")) == "quest" or not bool(it.get("consumable", false)):
		return false
	var cur: int = get_item_count(item_id)
	if cur < amount:
		return false
	_owned_counts[item_id] = cur - amount
	if persist:
		save_to_disk(save_path)
	return true


static func can_use_item(item_id: StringName) -> Dictionary:
	ensure_loaded()
	if not _items_by_id.has(item_id):
		return {"ok": false, "reason": "unknown_item", "action": &""}
	var it: Dictionary = _items_by_id[item_id] as Dictionary
	if not bool(it.get("usable", false)):
		return {"ok": false, "reason": "not_usable", "action": &""}
	if get_item_count(item_id) <= 0:
		return {"ok": false, "reason": "not_owned", "action": &""}
	var act: StringName = StringName(str(it.get("action_id", "")))
	if act == &"":
		return {"ok": false, "reason": "no_action", "action": &""}
	return {"ok": true, "reason": "", "action": act}


static func use_item(
	item_id: StringName,
	persist: bool = true,
	save_path: String = DEFAULT_SAVE_PATH
) -> Dictionary:
	var chk: Dictionary = can_use_item(item_id)
	if not bool(chk.get("ok", false)):
		return {
			"ok": false,
			"reason": str(chk.get("reason", "cannot_use")),
			"action": &"",
			"remaining": get_item_count(item_id),
		}
	var it: Dictionary = _items_by_id[item_id] as Dictionary
	if bool(it.get("consumable", false)):
		if not consume_item(item_id, 1, persist, save_path):
			return {
				"ok": false,
				"reason": "consume_failed",
				"action": &"",
				"remaining": get_item_count(item_id),
			}
	return {
		"ok": true,
		"reason": "",
		"action": chk.get("action", &"") as StringName,
		"remaining": get_item_count(item_id),
	}


static func expand_entry_into_slots(entry: Dictionary, out_slots: Array[Dictionary], max_slots: int) -> void:
	## Converts one owned item entry into 1+ real RPG inventory slots obeying stackable & max_stack rules:
	## - Non-stackable (stackable=false): each unit occupies its own slot with show_count=false.
	## - Stackable (stackable=true): packs up to max_stack per slot with show_count=true.
	var total: int = int(entry.get("total_count", entry.get("count", 0)))
	if total <= 0:
		return
	var stackable: bool = bool(entry.get("stackable", false))
	var max_stack: int = maxi(1, int(entry.get("max_stack", 99 if stackable else 1)))
	if not stackable:
		for _inst: int in range(total):
			if out_slots.size() >= max_slots:
				return
			var slot_d: Dictionary = entry.duplicate(true)
			slot_d["stack_count"] = 1
			slot_d["show_count"] = false
			slot_d["max_stack"] = 1
			out_slots.append(slot_d)
	else:
		var rem: int = total
		while rem > 0 and out_slots.size() < max_slots:
			var chunk: int = mini(rem, max_stack)
			var slot_d: Dictionary = entry.duplicate(true)
			slot_d["stack_count"] = chunk
			slot_d["show_count"] = true
			slot_d["max_stack"] = max_stack
			out_slots.append(slot_d)
			rem -= chunk


static func export_save_dict() -> Dictionary:
	var out_counts: Dictionary = {}
	var keys: Array = _owned_counts.keys()
	keys.sort()
	for k_v: Variant in keys:
		out_counts[String(k_v)] = maxi(0, int(_owned_counts[k_v]))
	return {
		"version": SAVE_SCHEMA_VERSION,
		"owned_counts": out_counts,
	}


static func import_save_dict(data: Dictionary) -> bool:
	if int(data.get("version", 0)) != SAVE_SCHEMA_VERSION:
		return false
	_owned_counts.clear()
	var raw_counts: Variant = data.get("owned_counts", {})
	if raw_counts is Dictionary:
		for k_v: Variant in (raw_counts as Dictionary).keys():
			var iid: StringName = StringName(str(k_v))
			if iid != &"":
				_owned_counts[iid] = maxi(0, int((raw_counts as Dictionary)[k_v]))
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
