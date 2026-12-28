class_name StoryRuleEngine
extends RefCounted
## Pure-data Hades/Storylet rule evaluator for Port Noctis.
## Evaluates declarative JSON rules against WorldBlackboard on gameplay triggers,
## enforces priority ordering (P0..P4), once/cooldown pacing, and executes atomic actions.

const RULE_PACK_PATHS: PackedStringArray = [
	"res://data/story/rules_main_arc.json",
	"res://data/story/rules_companions_and_unlocks.json",
	"res://data/story/rules_factions_and_towns.json",
]

var _rules: Array[Dictionary] = []
var _pending_chronicles: Array[StringName] = []
var _recent_fired_rule_ids: Array[String] = []


func load_official_rules() -> void:
	_rules.clear()
	_pending_chronicles.clear()
	_recent_fired_rule_ids.clear()
	for path: String in RULE_PACK_PATHS:
		_load_rules_from_json(path, &"official")
	_sort_rules_by_priority()


func register_external_rules(source_id: StringName, rules_arr: Array) -> int:
	var added: int = 0
	for raw: Variant in rules_arr:
		if typeof(raw) == TYPE_DICTIONARY:
			var r: Dictionary = (raw as Dictionary).duplicate(true)
			r["_source"] = String(source_id)
			_rules.append(r)
			added += 1
	if added > 0:
		_sort_rules_by_priority()
	return added


func get_rule_count() -> int:
	return _rules.size()


func get_all_rules() -> Array[Dictionary]:
	return _rules


func get_pending_dialogues(bb: WorldBlackboard = null) -> Array[Dictionary]:
	if bb != null:
		return bb.get_pending_dialogues()
	return StoryDirector.get_blackboard().get_pending_dialogues()


func consume_dialogue(rule_id: String, bb: WorldBlackboard = null) -> bool:
	if bb != null:
		return bb.consume_dialogue(rule_id)
	return StoryDirector.get_blackboard().consume_dialogue(rule_id)


func pop_next_chronicle() -> StringName:
	if _pending_chronicles.is_empty():
		return &""
	return _pending_chronicles.pop_front() as StringName


func get_recent_fired_rules() -> Array[String]:
	return _recent_fired_rule_ids


func evaluate_trigger(
	trigger_event: StringName,
	bb: WorldBlackboard,
	max_dialogue_burst: int = 2
) -> Array[String]:
	var fired: Array[String] = []
	if bb == null:
		return fired
	var trig_str: String = String(trigger_event)
	var cur_night: int = int(bb.get_fact("stat.night_count", 0))
	var dialogues_queued_this_pass: int = 0

	for rule: Dictionary in _rules:
		var r_trig: String = str(rule.get("trigger_event", ""))
		if r_trig != trig_str and r_trig != "any":
			continue
		var rid: String = str(rule.get("rule_id", ""))
		if rid.is_empty():
			continue
		if bool(rule.get("once", true)) and bool(bb.get_fact("flag.seen." + rid, false)):
			continue
		var cd: int = int(rule.get("cooldown_nights", 0))
		if cd > 0 and (cur_night - bb.get_rule_last_night(rid)) < cd:
			continue
		if not _all_conditions_met(rule.get("when", []) as Array, bb):
			continue
		var prio: int = int(rule.get("priority", 50))
		if (
			_rule_queues_dialogue(rule)
			and prio < 90
			and dialogues_queued_this_pass >= max_dialogue_burst
		):
			continue

		var queued_dlg: bool = _execute_actions(rule.get("then", []) as Array, bb, rid)
		if queued_dlg:
			dialogues_queued_this_pass += 1
		bb.mark_rule_fired(rid, cur_night)
		fired.append(rid)
		_recent_fired_rule_ids.append(rid)
		if _recent_fired_rule_ids.size() > 32:
			_recent_fired_rule_ids.pop_front()
	return fired


func _all_conditions_met(conds: Array, bb: WorldBlackboard) -> bool:
	for c_raw: Variant in conds:
		if typeof(c_raw) == TYPE_DICTIONARY:
			if not bb.evaluate_condition(c_raw as Dictionary):
				return false
	return true


func _rule_queues_dialogue(rule: Dictionary) -> bool:
	for a_raw: Variant in (rule.get("then", []) as Array):
		if typeof(a_raw) == TYPE_DICTIONARY:
			if str((a_raw as Dictionary).get("action", "")) == "queue_npc_dialogue":
				return true
	return false


func _execute_actions(actions: Array, bb: WorldBlackboard, rule_id: String) -> bool:
	var queued_dlg: bool = false
	for a_raw: Variant in actions:
		if typeof(a_raw) != TYPE_DICTIONARY:
			continue
		var act: Dictionary = a_raw as Dictionary
		var kind: String = str(act.get("action", ""))
		match kind:
			"set_flag":
				bb.set_fact(str(act.get("flag", "")), bool(act.get("value", true)))
			"set_fact":
				bb.set_fact(str(act.get("fact", "")), act.get("value", null))
			"add_fact":
				bb.add_fact(str(act.get("fact", "")), float(act.get("delta", 1.0)))
			"add_rep":
				bb.adjust_rep(str(act.get("faction", "starfall")), float(act.get("delta", 0.0)))
			"add_bond":
				var bk: String = "bond." + str(act.get("npc", ""))
				var bv: int = clampi(
					int(bb.get_fact(bk, 0)) + int(act.get("delta", 1)), 0, 5
				)
				bb.set_fact(bk, bv)
			"discover_clue":
				var cid: String = str(act.get("clue_id", ""))
				if not cid.is_empty():
					bb.set_fact("clue." + cid, true)
			"unlock_character":
				var ch_id: String = str(act.get("character_id", ""))
				if not ch_id.is_empty():
					bb.set_fact("unlock.char." + ch_id, true)
					GameState.unlock_character(StringName(ch_id))
			"unlock_weapon_rubbing":
				var wid: String = str(act.get("weapon_id", ""))
				if not wid.is_empty():
					bb.set_fact("unlock.weapon." + wid, true)
			"unlock_ace_seal":
				var aid: String = str(act.get("ace_id", ""))
				if not aid.is_empty():
					bb.set_fact("unlock.ace." + aid, true)
					EndgameDirector.unlock_ace_seal(StringName(aid))
			"unlock_hub":
				var hid: String = str(act.get("hub_id", ""))
				if not hid.is_empty():
					bb.set_fact("unlock.hub." + hid, true)
			"unlock_region":
				var reg_id: String = str(act.get("region_id", ""))
				if not reg_id.is_empty():
					bb.set_fact("unlock.region." + reg_id, true)
			"set_mechanism":
				var mid: String = str(act.get("mechanism_id", ""))
				var mstate: String = str(act.get("state", "open"))
				if not mid.is_empty():
					bb.set_fact("mech." + mid, mstate)
					GameState.set_mechanism_state(StringName(mid), StringName(mstate))
			"advance_outpost":
				var ok_key: String = "mech.outpost_" + str(act.get("outpost_id", "")) + "_lv"
				var next_lv: int = clampi(int(bb.get_fact(ok_key, 0)) + 1, 0, 3)
				bb.set_fact(ok_key, next_lv)
			"grant_item":
				var item_id: String = str(act.get("item_id", ""))
				if not item_id.is_empty():
					bb.set_fact("unlock.item." + item_id, true)
					GameState.grant_adventure_item(StringName(item_id))
			"grant_relic":
				var rel_id: String = str(act.get("relic_id", ""))
				if not rel_id.is_empty():
					EndgameDirector.grant_hidden_relic(StringName(rel_id))
					bb.set_fact(
						"stat.hidden_relics",
						(GameState.meta.get("relics_found", []) as Array).size()
					)
			"grant_ember":
				var emb_id: String = str(act.get("ember_id", ""))
				if not emb_id.is_empty():
					EndgameDirector.grant_primordial_ember(StringName(emb_id))
					bb.set_fact(
						"stat.primordial_embers", EndgameDirector.get_primordial_ember_count()
					)
			"queue_npc_dialogue":
				bb.queue_dialogue({
					"rule_id": rule_id,
					"npc": str(act.get("npc", "old_anchor")),
					"speaker": str(act.get("speaker", "老锚")),
					"text": str(act.get("text", "")),
					"priority": int(act.get("priority", 50)),
				})
				queued_dlg = true
			"queue_chronicle":
				var seq_id: StringName = StringName(str(act.get("sequence_id", "")))
				if seq_id != &"" and not _pending_chronicles.has(seq_id):
					_pending_chronicles.append(seq_id)
	return queued_dlg


func _load_rules_from_json(res_path: String, source_id: StringName) -> void:
	if not FileAccess.file_exists(res_path):
		return
	var txt: String = FileAccess.get_file_as_string(res_path)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed as Dictionary
	var arr_var: Variant = d.get("rules", [])
	if typeof(arr_var) == TYPE_ARRAY:
		register_external_rules(source_id, arr_var as Array)


func _sort_rules_by_priority() -> void:
	_rules.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			var pa: int = int(a.get("priority", 50))
			var pb: int = int(b.get("priority", 50))
			if pa != pb:
				return pa > pb
			return str(a.get("rule_id", "")) < str(b.get("rule_id", ""))
	)
