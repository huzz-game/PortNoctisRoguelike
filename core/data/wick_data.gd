class_name WickData
extends Resource
## Data-driven definition for a Starlight Boost / Passive Boost (被动加持 · 星辉加持) upgrade.
## Supports both the 18 official orthogonal stat fields and arbitrary Mod scoped/custom modifiers.

@export var wick_id: StringName = &"p01_stardust_needle"
@export var display_name: String = "寻隙罗针"
@export var short_desc: String = "提高暴击率与暴击伤害"
@export var icon: Texture2D = null
@export var max_level: int = 5
@export_flags("数量:1", "范围:2", "持续:4", "冷却:8", "穿透:16", "暴击:32") var required_scaling_tag: int = 0
@export_flags("数量:1", "范围:2", "持续:4", "冷却:8", "穿透:16", "暴击:32") var affinity_scaling_tags: int = 0

@export var attack_speed_per_lvl: float = 0.0
@export var cdr_per_lvl: float = 0.0
@export var crit_chance_per_lvl: float = 0.0
@export var crit_damage_per_lvl: float = 0.0
@export var attack_pct_per_lvl: float = 0.0
@export var skill_area_per_lvl: float = 0.0
@export var duration_pct_per_lvl: float = 0.0
@export var pierce_per_lvl: int = 0
@export var extra_proj_per_lvl: int = 0
@export var max_shield_per_lvl: float = 0.0
@export var move_speed_pct_per_lvl: float = 0.0
@export var dodge_per_lvl: float = 0.0
@export var charge_rate_per_lvl: float = 0.0
@export var armor_per_lvl: float = 0.0
@export var shard_xp_mult_per_lvl: float = 0.0
@export var pickup_radius_pct_per_lvl: float = 0.0
@export var max_hp_per_lvl: float = 0.0
@export var hp_regen_per_lvl: float = 0.0

# Open tag & scoped modifier extensions for Mods
var required_open_tags: Array[StringName] = []
var affinity_open_tags: Array[StringName] = []
var scope_open_tags: Array[StringName] = []
var scoped_modifiers_per_lvl: Array[Dictionary] = []
var step_curve_hint: Dictionary = {}


func get_required_tag_bitset() -> PackedInt64Array:
	var bits: PackedInt64Array = TagRegistry.from_legacy_mask(required_scaling_tag)
	if not required_open_tags.is_empty():
		bits = TagRegistry.bitset_or(bits, TagRegistry.make_bitset(required_open_tags))
	return bits


func get_affinity_tag_bitset() -> PackedInt64Array:
	var bits: PackedInt64Array = TagRegistry.from_legacy_mask(affinity_scaling_tags)
	if not affinity_open_tags.is_empty():
		bits = TagRegistry.bitset_or(bits, TagRegistry.make_bitset(affinity_open_tags))
	return bits


func get_scope_tag_bitset() -> PackedInt64Array:
	if scope_open_tags.is_empty():
		return TagRegistry.empty_bitset()
	return TagRegistry.make_bitset(scope_open_tags)


func get_modified_stat_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	if absf(attack_speed_per_lvl) > 0.0:
		out.append(&"attack_speed")
	if absf(cdr_per_lvl) > 0.0:
		out.append(&"cdr")
	if absf(crit_chance_per_lvl) > 0.0:
		out.append(&"crit_chance")
	if absf(crit_damage_per_lvl) > 0.0:
		out.append(&"crit_damage")
	if absf(attack_pct_per_lvl) > 0.0:
		out.append(&"attack")
	if absf(skill_area_per_lvl) > 0.0:
		out.append(&"skill_area")
	if absf(duration_pct_per_lvl) > 0.0:
		out.append(&"duration_mult")
	if pierce_per_lvl != 0:
		out.append(&"pierce")
	if extra_proj_per_lvl != 0:
		out.append(&"extra_projectiles")
	if absf(max_shield_per_lvl) > 0.0:
		out.append(&"max_shield")
	if absf(move_speed_pct_per_lvl) > 0.0:
		out.append(&"move_speed")
	if absf(dodge_per_lvl) > 0.0:
		out.append(&"dodge")
	if absf(charge_rate_per_lvl) > 0.0:
		out.append(&"charge_rate")
	if absf(armor_per_lvl) > 0.0:
		out.append(&"armor")
	if absf(shard_xp_mult_per_lvl) > 0.0:
		out.append(&"shard_xp_mult")
	if absf(pickup_radius_pct_per_lvl) > 0.0:
		out.append(&"pickup_radius")
	if absf(max_hp_per_lvl) > 0.0:
		out.append(&"max_hp")
	if absf(hp_regen_per_lvl) > 0.0:
		out.append(&"hp_regen")
	for sm: Dictionary in scoped_modifiers_per_lvl:
		var sid: StringName = StringName(str(sm.get("stat_id", "")))
		if sid != &"" and not out.has(sid):
			out.append(sid)
	return out
