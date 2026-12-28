class_name StatusRegistry
extends RefCounted
## Declarative status & crowd-control definition registry.
## Supports official channels (`slow`, `vuln`, `burn`, `freeze`, `stun`, `paralysis`, `zone_mark`)
## plus arbitrary Mod statuses, per-tier overrides (`tier_override`), `immune_if`, `exclusive_with`,
## and built-in physics flags (`UNTARGETABLE_PASSTHROUGH`, `PAUSE_DOT`, `BREAKS_FRONT_GUARD`).

enum StackMode {
	MAX = 0,
	SUM_CAP = 1,
	INDEPENDENT_DOT = 2,
}

const FLAG_UNTARGETABLE_PASSTHROUGH: int = 1
const FLAG_PAUSE_DOT: int = 2
const FLAG_BREAKS_FRONT_GUARD: int = 4
const FLAG_INTERRUPTS_CAST: int = 8
const FLAG_IMMOBILIZE: int = 16

static var _initialized: bool = false
static var _status_defs: Dictionary = {}
static var _channel_ids: Array[StringName] = []
static var _channel_to_idx: Dictionary = {}


static func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_status_defs.clear()
	_channel_ids.clear()
	_channel_to_idx.clear()
	for ch: StringName in [&"slow", &"vuln", &"burn", &"freeze", &"stun", &"paralysis", &"zone_mark"]:
		_ensure_channel(ch)
	_register_official_statuses()


static func reset_for_reload() -> void:
	_initialized = false
	ensure_initialized()


static func _ensure_channel(channel_id: StringName) -> int:
	if _channel_to_idx.has(channel_id):
		return int(_channel_to_idx[channel_id])
	var idx: int = _channel_ids.size()
	_channel_ids.append(channel_id)
	_channel_to_idx[channel_id] = idx
	return idx


static func get_channel_count() -> int:
	ensure_initialized()
	return _channel_ids.size()


static func find_channel_index(channel_id: StringName) -> int:
	ensure_initialized()
	if not _channel_to_idx.has(channel_id):
		return -1
	return int(_channel_to_idx[channel_id])


static func get_channel_index(channel_id: StringName) -> int:
	ensure_initialized()
	return _ensure_channel(channel_id)


static func get_channel_name(idx: int) -> StringName:
	ensure_initialized()
	if idx < 0 or idx >= _channel_ids.size():
		return &""
	return _channel_ids[idx]


static func _register_official_statuses() -> void:
	register_status(&"marrow_slow", {
		"channel": &"slow",
		"label": "霜露",
		"stack_mode": StackMode.MAX,
		"cap": 0.80,
		"default_duration": 2.6,
		"default_magnitude": 0.35,
		"elite_magnitude": SkillBalance.MARROW_SLOW_ELITE_PCT,
		"boss_magnitude": SkillBalance.MARROW_SLOW_BOSS_PCT,
		"immune_if": [&"unstoppable"],
		"horde_code": 2,
	})
	register_status(&"oil_slow", {
		"channel": &"slow",
		"label": "",
		"stack_mode": StackMode.MAX,
		"cap": 0.80,
		"default_duration": 0.70,
		"default_magnitude": 0.25,
		"immune_if": [&"unstoppable"],
		"horde_code": 0,
	})
	register_status(&"thunder_slow", {
		"channel": &"slow",
		"label": "",
		"stack_mode": StackMode.MAX,
		"cap": 0.80,
		"default_duration": 0.35,
		"default_magnitude": 0.35,
		"immune_if": [&"unstoppable"],
		"horde_code": 0,
	})
	register_status(&"boss_chill", {
		"channel": &"slow",
		"label": "寒缓",
		"stack_mode": StackMode.MAX,
		"cap": 0.80,
		"default_duration": SkillBalance.MARROW_FREEZE_BOSS_CHILL_SEC,
		"default_magnitude": SkillBalance.MARROW_FREEZE_BOSS_SLOW_PCT,
		"horde_code": 2,
	})
	register_status(&"boss_shock_slow", {
		"channel": &"slow",
		"label": "",
		"stack_mode": StackMode.MAX,
		"cap": 0.80,
		"default_duration": SkillBalance.THUNDER_PARA_BOSS_SLOW_SEC,
		"default_magnitude": SkillBalance.THUNDER_PARA_BOSS_SLOW_PCT,
		"horde_code": 2,
	})
	register_status(&"bell_vuln", {
		"channel": &"vuln",
		"label": "",
		"stack_mode": StackMode.SUM_CAP,
		"cap": WickBalance.GLOBAL_VULN_CAP,
		"default_duration": SkillBalance.BELL_ELITE_VULN_DURATION_SEC,
		"default_magnitude": SkillBalance.BELL_ELITE_VULN_BONUS_PCT,
		"show_vuln_mark": true,
	})
	register_status(&"marrow_vuln", {
		"channel": &"vuln",
		"label": "裂音",
		"stack_mode": StackMode.SUM_CAP,
		"cap": WickBalance.GLOBAL_VULN_CAP,
		"max_stacks": 2,
		"stack2_override_total": SkillBalance.MARROW_VULN_STACK2_BONUS,
		"default_duration": 3.5,
		"default_magnitude": 0.22,
		"show_vuln_mark": true,
	})
	register_status(&"marrow_burn", {
		"channel": &"burn",
		"label": "星焰",
		"stack_mode": StackMode.INDEPENDENT_DOT,
		"max_stacks": SkillBalance.MARROW_BURN_MAX_STACKS,
		"tick_sec": SkillBalance.MARROW_BURN_TICK_SEC,
		"default_duration": 3.0,
		"default_magnitude": 0.22,
		"min_dps_per_stack": 2.0,
		"horde_code": 3,
	})
	register_status(&"ace_burn", {
		"channel": &"burn",
		"label": "",
		"stack_mode": StackMode.INDEPENDENT_DOT,
		"max_stacks": 1,
		"tick_sec": WickBalance.ACE_A03_BURN_TICK_SEC,
		"default_duration": WickBalance.ACE_A03_BURN_DURATION_SEC,
		"default_magnitude": WickBalance.ACE_A03_BURN_ATK_MULT,
		"is_per_tick_flat": true,
	})
	register_status(&"marrow_freeze", {
		"channel": &"freeze",
		"label": "霜封",
		"stack_mode": StackMode.MAX,
		"flags": FLAG_UNTARGETABLE_PASSTHROUGH | FLAG_PAUSE_DOT | FLAG_IMMOBILIZE,
		"default_duration": 1.4,
		"elite_duration": SkillBalance.MARROW_FREEZE_ELITE_DUR_SEC,
		"reapply_icd": SkillBalance.MARROW_FREEZE_IMMUNE_ICD_SEC,
		"boss_override_status": &"boss_chill",
		"miniboss_override_status": &"boss_chill",
		"horde_code": 5,
	})
	register_status(&"marrow_stun", {
		"channel": &"stun",
		"label": "星殛!",
		"stack_mode": StackMode.MAX,
		"flags": FLAG_BREAKS_FRONT_GUARD | FLAG_INTERRUPTS_CAST | FLAG_IMMOBILIZE,
		"default_duration": 1.1,
		"elite_duration": SkillBalance.MARROW_STUN_ELITE_DUR_SEC,
		"boss_duration": SkillBalance.MARROW_STUN_BOSS_DUR_SEC,
		"reapply_icd": SkillBalance.MARROW_STUN_ICD_SEC,
		"boss_reapply_icd": SkillBalance.MARROW_STUN_BOSS_ICD_SEC,
		"immune_if": [&"freeze"],
		"horde_code": 4,
	})
	register_status(&"micro_paralysis", {
		"channel": &"paralysis",
		"label": "",
		"stack_mode": StackMode.MAX,
		"flags": FLAG_IMMOBILIZE,
		"default_duration": SkillBalance.THUNDER_PARA_DUR_NORMAL,
		"elite_duration": SkillBalance.THUNDER_PARA_DUR_ELITE,
		"reapply_icd": SkillBalance.THUNDER_PARA_ICD_NORMAL,
		"elite_reapply_icd": SkillBalance.THUNDER_PARA_ICD_ELITE,
		"boss_reapply_icd": SkillBalance.THUNDER_PARA_ICD_BOSS,
		"boss_override_status": &"boss_shock_slow",
		"miniboss_override_status": &"boss_shock_slow",
		"immune_if": [&"unstoppable", &"freeze", &"stun"],
		"horde_code": 4,
	})
	register_status(&"friendly_zone_mark", {
		"channel": &"zone_mark",
		"label": "",
		"stack_mode": StackMode.MAX,
		"default_duration": 0.85,
		"default_magnitude": 1.0,
	})


static func register_status(status_id: StringName, spec: Dictionary) -> bool:
	ensure_initialized()
	if status_id == &"":
		return false
	var ch: StringName = StringName(str(spec.get("channel", status_id)))
	var ch_idx: int = _ensure_channel(ch)
	var copy: Dictionary = spec.duplicate(true)
	copy["id"] = status_id
	copy["channel"] = ch
	copy["channel_idx"] = ch_idx
	_status_defs[status_id] = copy
	return true


static func has_status(status_id: StringName) -> bool:
	ensure_initialized()
	return _status_defs.has(status_id)


static func get_status_def(status_id: StringName) -> Dictionary:
	ensure_initialized()
	return _status_defs.get(status_id, {}) as Dictionary


static func get_all_status_ids() -> Array[String]:
	ensure_initialized()
	var out: Array[String] = []
	for k: Variant in _status_defs.keys():
		out.append(String(k as StringName))
	out.sort()
	return out


static func get_all_channel_ids() -> Array[String]:
	ensure_initialized()
	var out: Array[String] = []
	for ch: StringName in _channel_ids:
		out.append(String(ch))
	return out
