class_name PhaseSpec
extends RefCounted
## Declarative weapon/skill damage phase contract.
## Replaces hardcoded MARROW_WEAPON_PROC_COEFF dictionary and ambiguous implicit crit flags
## with explicit 3-state `crit_mode` and frequency-clamped `proc_coeff`.

enum CritMode {
	ROLL_INDEPENDENT = 0,
	INHERIT_PARENT_NO_CRIT_EVENT = 1,
	NEVER_CRIT = 2,
}

var phase_id: StringName = &"primary"
var damage_mult: float = 1.0
var crit_mode: int = CritMode.ROLL_INDEPENDENT
var proc_coeff: float = 0.75
var is_dot_tick: bool = false
var bypass_front_block: bool = false
var break_guard: bool = false
var is_piercing: bool = false
var surface_fx: int = 0
var tags: PackedInt64Array = PackedInt64Array()


static func clamp_high_freq_proc_coeff(
	raw_coeff: float, tick_interval_sec: float = 0.0, is_dot_or_zone: bool = false
) -> float:
	var clamped: float = clampf(raw_coeff, 0.0, 1.50)
	if is_dot_or_zone and tick_interval_sec > 0.0 and tick_interval_sec < 0.35:
		var freq_cap: float = clampf(tick_interval_sec / 0.35, 0.08, 1.0) * 0.65
		clamped = minf(clamped, freq_cap)
	return clamped


static func from_dict(
	spec: Dictionary, inherited_tags: PackedInt64Array = PackedInt64Array()
) -> PhaseSpec:
	var p := PhaseSpec.new()
	p.phase_id = StringName(str(spec.get("phase_id", "primary")))
	p.damage_mult = float(spec.get("damage_mult", 1.0))
	var cm_raw: Variant = spec.get("crit_mode", CritMode.ROLL_INDEPENDENT)
	if cm_raw is String or cm_raw is StringName:
		var cm_s: String = str(cm_raw).to_lower()
		if cm_s == "inherit_parent_no_crit_event":
			p.crit_mode = CritMode.INHERIT_PARENT_NO_CRIT_EVENT
		elif cm_s == "never_crit":
			p.crit_mode = CritMode.NEVER_CRIT
		else:
			p.crit_mode = CritMode.ROLL_INDEPENDENT
	else:
		p.crit_mode = clampi(int(cm_raw), 0, 2)
	p.is_dot_tick = bool(spec.get("is_dot_tick", false))
	p.bypass_front_block = bool(spec.get("bypass_front_block", false))
	p.break_guard = bool(spec.get("break_guard", false))
	p.is_piercing = bool(spec.get("is_piercing", false))
	p.surface_fx = int(spec.get("surface_fx", 0))
	var tick_iv: float = float(spec.get("tick_interval_sec", 0.0))
	p.proc_coeff = clamp_high_freq_proc_coeff(
		float(spec.get("proc_coeff", 0.75)), tick_iv, p.is_dot_tick
	)
	var extra_tags: Array = spec.get("tags", []) as Array
	if extra_tags.is_empty():
		p.tags = inherited_tags.duplicate()
	else:
		p.tags = TagRegistry.bitset_or(inherited_tags, TagRegistry.make_bitset(extra_tags))
	return p
