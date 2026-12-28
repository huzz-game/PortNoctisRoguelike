class_name StoryDirector
extends RefCounted
## Unified total orchestration facade for Port Noctis Narrative & World Engine.
## Combines WorldBlackboard + MacroWorldFSM + StoryRuleEngine + pure-data catalogs
## without adding an extra Autoload singleton.

const PATH_NPCS: String = "res://data/story/npcs_catalog.json"
const PATH_LOCATIONS: String = "res://data/story/world_locations.json"
const PATH_CLUES: String = "res://data/story/clues_catalog.json"

static var _initialized: bool = false
static var _bb: WorldBlackboard = WorldBlackboard.new()
static var _engine: StoryRuleEngine = StoryRuleEngine.new()
static var _npcs: Array[Dictionary] = []
static var _npc_by_id: Dictionary = {}
static var _locations: Dictionary = {}
static var _clues: Array[Dictionary] = []
static var _clue_by_id: Dictionary = {}


static func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_bb.reset()
	_load_catalogs()
	_engine.load_official_rules()
	sync_from_game_state(true)


static func reset_for_new_profile() -> void:
	_initialized = false
	ensure_initialized()
	_bb.reset()
	_engine.load_official_rules()
	sync_from_game_state(true)


static func get_blackboard() -> WorldBlackboard:
	ensure_initialized()
	return _bb


static func get_rule_engine() -> StoryRuleEngine:
	ensure_initialized()
	return _engine


static func sync_from_game_state(force_reload_from_meta: bool = false) -> void:
	ensure_initialized()
	var saved_bb: Variant = GameState.meta.get("story_blackboard", {})
	var has_saved: bool = (
		typeof(saved_bb) == TYPE_DICTIONARY and not (saved_bb as Dictionary).is_empty()
	)
	if has_saved:
		_bb.import_from_dict(saved_bb as Dictionary)
	elif force_reload_from_meta:
		_bb.reset()
	_bb.sync_from_game_state(GameState.meta)
	_refresh_era_facts()


static func _refresh_era_facts() -> void:
	var era: int = MacroWorldFSM.evaluate_era(_bb)
	_bb.set_fact("state.era", String(MacroWorldFSM.get_era_id(era)))
	_bb.set_fact("state.core_stage", int(MacroWorldFSM.get_era_spec(era).get("core_stage", 1)))


static func persist_to_game_state() -> void:
	ensure_initialized()
	GameState.meta["story_blackboard"] = _bb.export_to_dict()


static func get_current_era() -> int:
	ensure_initialized()
	return MacroWorldFSM.evaluate_era(_bb)


static func get_current_era_spec() -> Dictionary:
	return MacroWorldFSM.get_era_spec(get_current_era())


static func get_pending_dialogues() -> Array[Dictionary]:
	ensure_initialized()
	return _bb.get_pending_dialogues()


static func consume_dialogue(rule_id: String) -> bool:
	ensure_initialized()
	var ok: bool = _bb.consume_dialogue(rule_id)
	if ok:
		persist_to_game_state()
	return ok


static func emit_event(trigger_event: StringName, payload: Dictionary = {}) -> Array[String]:
	ensure_initialized()
	_bb.sync_from_game_state(GameState.meta)
	_apply_event_payload(trigger_event, payload)
	_refresh_era_facts()
	var fired: Array[String] = _engine.evaluate_trigger(trigger_event, _bb)
	_bb.sync_from_game_state(GameState.meta)
	_refresh_era_facts()
	persist_to_game_state()
	return fired


static func _apply_event_payload(trigger_event: StringName, payload: Dictionary) -> void:
	match trigger_event:
		&"enemy_killed":
			var eid: String = str(payload.get("enemy_id", ""))
			if not eid.is_empty():
				_bb.add_fact("stat.kill." + eid, 1.0)
			var reg: String = str(payload.get("region_id", ""))
			if not reg.is_empty():
				_bb.set_fact("state.active_region", reg)
			_bb.add_fact("stat.total_kills", 1.0)
		&"level_up":
			var lv: int = int(payload.get("level", 1))
			if lv > int(_bb.get_fact("stat.highest_level", 1)):
				_bb.set_fact("stat.highest_level", lv)
		&"npc_talked":
			var nid: String = str(payload.get("npc_id", ""))
			if not nid.is_empty():
				_bb.set_fact("flag.talked." + nid, true)
				_bb.add_fact("stat.talk_count." + nid, 1.0)
		&"night_ended":
			var outcome: String = str(payload.get("outcome", ""))
			_bb.set_fact("state.last_run_outcome", outcome)
			var killer: String = str(payload.get("killer_enemy_id", ""))
			if not killer.is_empty():
				_bb.set_fact("state.last_death_enemy", killer)
		&"mechanism_changed":
			var mid: String = str(payload.get("mechanism_id", ""))
			var mstate: String = str(payload.get("state", ""))
			if not mid.is_empty() and not mstate.is_empty():
				_bb.set_fact("mech." + mid, mstate)
		&"vault_cleared":
			var vid: String = str(payload.get("vault_id", ""))
			if not vid.is_empty():
				_bb.set_fact("flag.vault." + vid, true)
				if WorldBlackboard.ARCHIVE_TO_VAULT.has(vid):
					_bb.set_fact(
						"flag.vault." + str(WorldBlackboard.ARCHIVE_TO_VAULT[vid]), true
					)
		&"relic_found":
			var rid: String = str(payload.get("relic_id", ""))
			if not rid.is_empty():
				_bb.set_fact("flag.relic." + rid, true)
		&"ember_secured":
			var emb_id: String = str(payload.get("ember_id", ""))
			if not emb_id.is_empty():
				_bb.set_fact("flag.ember." + emb_id, true)
		&"tide_returned":
			var treg: String = str(payload.get("region_id", ""))
			if not treg.is_empty():
				_bb.set_fact("flag.tide_return." + treg, true)
		&"oath_completed":
			var comp_id: String = str(payload.get("companion_id", ""))
			if not comp_id.is_empty():
				_bb.set_fact("flag.oath." + comp_id, true)
		&"ending_completed":
			var end_id: String = str(payload.get("ending_id", ""))
			if not end_id.is_empty():
				_bb.set_fact("flag." + end_id + "_done", true)
			var choice_id: String = str(payload.get("choice_id", ""))
			if not choice_id.is_empty():
				_bb.set_fact("state.ending_c_choice", choice_id)
		&"faction_choice":
			var fac: String = str(payload.get("faction", ""))
			var delta: float = float(payload.get("delta", 0.0))
			if not fac.is_empty() and not is_zero_approx(delta):
				_bb.adjust_rep(fac, delta)
		&"salvage_caught", &"fish_caught":
			_bb.add_fact("stat.salvage_caught", 1.0)
			_bb.add_fact("stat.fish_caught", 1.0)
		&"contract_completed":
			_bb.add_fact("stat.contracts_done", 1.0)


static func get_all_npcs() -> Array[Dictionary]:
	ensure_initialized()
	return _npcs


static func get_codex_npcs() -> Array[Dictionary]:
	ensure_initialized()
	var out: Array[Dictionary] = []
	for npc: Dictionary in _npcs:
		if bool(npc.get("show_in_codex", true)):
			out.append(npc)
	return out


static func get_npc_profile(npc_id: String) -> Dictionary:
	ensure_initialized()
	return (_npc_by_id.get(npc_id, {}) as Dictionary).duplicate(true)


static func get_npcs_in_hub(hub_id: String) -> Array[Dictionary]:
	ensure_initialized()
	var out: Array[Dictionary] = []
	for npc: Dictionary in _npcs:
		if str(npc.get("hub_id", "")) == hub_id:
			out.append(npc)
	return out


static func get_world_locations() -> Dictionary:
	ensure_initialized()
	return _locations


static func get_all_clues() -> Array[Dictionary]:
	ensure_initialized()
	return _clues


static func get_discovered_clue_count() -> int:
	ensure_initialized()
	var cnt: int = 0
	for c: Dictionary in _clues:
		var cid: String = str(c.get("id", ""))
		if bool(_bb.get_fact("clue." + cid, false)):
			cnt += 1
	return cnt


static func roll_tonight_forecast(night_num: int) -> Dictionary:
	ensure_initialized()
	var forecasts: Array = _locations.get("night_forecasts", []) as Array
	if forecasts.is_empty():
		return {"id": "calm_ebbtide", "name": "平潮微风", "desc": "常规退潮窗，无额外异象。"}
	var idx: int = posmod(night_num - 1, forecasts.size())
	var chosen: Dictionary = (forecasts[idx] as Dictionary).duplicate(true)
	_bb.set_fact("state.tonight_forecast", str(chosen.get("id", "calm_ebbtide")))
	return chosen


static func register_mod_rules(mod_id: StringName, rules_arr: Array) -> int:
	ensure_initialized()
	return _engine.register_external_rules(mod_id, rules_arr)


static func _load_catalogs() -> void:
	_npcs.clear()
	_npc_by_id.clear()
	if FileAccess.file_exists(PATH_NPCS):
		var np: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH_NPCS))
		if typeof(np) == TYPE_DICTIONARY:
			for raw_n: Variant in ((np as Dictionary).get("npcs", []) as Array):
				if typeof(raw_n) == TYPE_DICTIONARY:
					var nd: Dictionary = raw_n as Dictionary
					_npcs.append(nd)
					_npc_by_id[str(nd.get("id", ""))] = nd

	_locations.clear()
	if FileAccess.file_exists(PATH_LOCATIONS):
		var lp: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH_LOCATIONS))
		if typeof(lp) == TYPE_DICTIONARY:
			_locations = lp as Dictionary

	_clues.clear()
	_clue_by_id.clear()
	if FileAccess.file_exists(PATH_CLUES):
		var cp: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH_CLUES))
		if typeof(cp) == TYPE_DICTIONARY:
			for raw_c: Variant in ((cp as Dictionary).get("clues", []) as Array):
				if typeof(raw_c) == TYPE_DICTIONARY:
					var cd: Dictionary = raw_c as Dictionary
					_clues.append(cd)
					_clue_by_id[str(cd.get("id", ""))] = cd
