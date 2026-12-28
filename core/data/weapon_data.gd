class_name WeaponData
extends Resource
## Data-driven definition for an Enchanted Arm (附魔武装) with Lv.1-5 scaling, Core Awakening,
## open multi-word PackedInt64Array tags, explicit per-weapon `proc_coeff`, and declarative UI delta
## metadata.

enum Pattern {
	HOMING_BOLT,
	CONE_SCATTER,
	ORBIT_FIRE,
	LAMP_POST_AOE,
	REFRACT_BEAM,
	BOOMERANG_STAR,
	SONIC_WAVE,
	METEOR_RAIN,
	SOUL_BUTTERFLY,
	THUNDER_SPIRE,
	ALCHEMY_FLASK,
	FURNACE_PULSE,
	STAR_MINE,
	TIMESAND_SAW,
	STAR_SWORDS,
	TIDE_HALBERD,
	TIDAL_HARPOON,
	BEACON_DRONE,
}

const TAG_AMOUNT: int = 1 << 0    # 1: 数量 (飞弹/陨星/星蝶/星针/火球/火瓶/光束/飞轮)
const TAG_AREA: int = 1 << 1      # 2: 范围 (爆/域/池/波/扇/环/轮)
const TAG_DURATION: int = 1 << 2  # 4: 持续 (域/池/坑/持续/留/续燃)
const TAG_COOLDOWN: int = 1 << 3  # 8: 冷却 (全技能冷却 / 环火转速与ICD)
const TAG_PIERCE: int = 1 << 4    # 16: 穿透 (直飞弹道穿透)
const TAG_CRIT: int = 1 << 5      # 32: 暴击

@export var weapon_id: StringName = &"w01_firefly_bolt"
@export var display_name: String = "流萤点星"
@export var short_desc: String = "追踪流萤飞弹"
@export var school_name: String = "寻星流焰"
@export var icon: Texture2D = null
@export var pattern: Pattern = Pattern.HOMING_BOLT
@export_flags(
	"数量:1", "范围:2", "持续:4", "冷却:8", "穿透:16", "暴击:32"
) var scaling_tags: int = TAG_COOLDOWN | TAG_CRIT
@export_flags("数量:1", "范围:2", "持续:4", "冷却:8", "穿透:16", "暴击:32") var awakened_scaling_tags: int = 0
@export var awakened_name: String = "千萤星瀑"
@export var awakened_desc: String = "连潮飞弹极速倾泻"

@export var base_damage_mult: float = 1.0
@export var damage_mult_per_level: float = 0.25
@export var base_cooldown: float = 0.85
@export var cooldown_reduction_per_level: float = 0.06
@export var base_projectiles: int = 1
@export var projectile_speed: float = 420.0
@export var base_pierce: int = 0
@export var base_range: float = 520.0
@export var base_radius: float = 20.0
@export var knockback: float = 90.0
@export var cuts_enemy_light_orbs: bool = false

# Declarative unified-architecture fields (populated by BalanceSync, ModLoader, or promoted vanilla
# .tres)
@export var proc_coeff: float = 0.75
@export var open_tags: Array[StringName] = []
@export var awakened_open_tags: Array[StringName] = []
@export var count_unit: String = "飞弹"
@export var lv5_bonus_count: int = 0
@export var awakening_delta: String = ""
@export var custom_spec: Dictionary = {}
var compiled_spec: WeaponSpec = null

var _cached_base_bitset: PackedInt64Array = PackedInt64Array()


func get_compiled_spec() -> WeaponSpec:
	if compiled_spec == null:
		compiled_spec = WeaponSpec.compile_from_config(custom_spec)
		if (
			compiled_spec.visual_spec == null
			and custom_spec.has("visual")
			and typeof(custom_spec["visual"]) == TYPE_DICTIONARY
		):
			var vdict: Dictionary = (custom_spec["visual"] as Dictionary).duplicate(true)
			vdict["chassis_kind"] = str(custom_spec.get("chassis", vdict.get("chassis_kind", "projectile")))
			var sp_path: String = str(vdict.get("sprite", "")).strip_edges()
			if sp_path.begins_with("res://") and ResourceLoader.exists(sp_path):
				var tex: Texture2D = load(sp_path) as Texture2D
				if tex != null:
					vdict["texture"] = tex
			var v_chk: Dictionary = VisualSpec.compile_from_dict(vdict, true)
			if bool(v_chk.get("ok", false)):
				compiled_spec.visual_spec = v_chk["spec"] as VisualSpec
		if (
			compiled_spec.audio_spec == null
			and custom_spec.has("audio")
			and typeof(custom_spec["audio"]) == TYPE_DICTIONARY
		):
			var adict: Dictionary = (custom_spec["audio"] as Dictionary).duplicate(true)
			var af_path: String = str(adict.get("file", "")).strip_edges()
			if af_path.begins_with("res://") and ResourceLoader.exists(af_path):
				var stm: AudioStream = load(af_path) as AudioStream
				if stm != null:
					adict["stream"] = stm
			var a_chk: Dictionary = AudioSpec.compile_from_dict(adict, AudioSpec.OWNER_PLAYER_WEAPON)
			if bool(a_chk.get("ok", false)):
				compiled_spec.audio_spec = a_chk["spec"] as AudioSpec
	return compiled_spec
var _cached_awk_bitset: PackedInt64Array = PackedInt64Array()
var _tags_dirty: bool = true


func invalidate_tag_cache() -> void:
	_tags_dirty = true


func _rebuild_tag_cache() -> void:
	_tags_dirty = false
	var base_bits: PackedInt64Array = TagRegistry.from_legacy_mask(scaling_tags)
	if cuts_enemy_light_orbs:
		base_bits = TagRegistry.bitset_or(base_bits, TagRegistry.make_bitset([&"mechanic.cuts_orbs"]))
	if not open_tags.is_empty():
		base_bits = TagRegistry.bitset_or(base_bits, TagRegistry.make_bitset(open_tags))
	_cached_base_bitset = base_bits

	var awk_bits: PackedInt64Array = TagRegistry.bitset_or(
		base_bits, TagRegistry.from_legacy_mask(awakened_scaling_tags)
	)
	if not awakened_open_tags.is_empty():
		awk_bits = TagRegistry.bitset_or(awk_bits, TagRegistry.make_bitset(awakened_open_tags))
	_cached_awk_bitset = awk_bits


func get_effective_tag_bitset(awakened: bool = false) -> PackedInt64Array:
	if _tags_dirty or _cached_base_bitset.is_empty():
		_rebuild_tag_cache()
	return _cached_awk_bitset if awakened else _cached_base_bitset


func has_open_tag(tag: StringName, awakened: bool = false) -> bool:
	return TagRegistry.bitset_has(get_effective_tag_bitset(awakened), tag)
