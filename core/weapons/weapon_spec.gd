class_name WeaponSpec
extends RefCounted
## Precompiled static-typed execution contract for any official or Mod weapon.
## Compiles pure-data weapon definitions (`SkillBalance.WEAPONS` or Mod JSON) into
## integer chassis/delivery enums, hard-clamped firing floors (`min_fire_interval >= 0.08s`),
## channel curves, companion visual bindings, and multi-phase `PhaseSpec` tables.

const HARD_MIN_FIRE_INTERVAL_SEC: float = 0.08

enum ChassisKind {
	PROJECTILE = 0,
	BEAM = 1,
	STRIKE = 2,
	ZONE = 3,
	SUMMON = 4,
	ORBIT = 5,
	DEPLOYABLE = 6,
	PULSE = 7,
	MELEE = 8,
	GROUND_RUNNER = 9,
}

enum DeliveryStyle {
	HOMING_VOLLEY = 0,
	CONE_SCATTER = 1,
	BOOMERANG_CHAKRAM = 2,
	RING_RICOCHET = 3,
	STAGGERED_ARCH_SALVO = 4,
	REFRACT_BOUNCE = 5,
	LANTERN_PIERCE_RAY = 6,
	METEOR_CLUSTER = 7,
	DISPERSION_SPIRE = 8,
	PARABOLIC_POOL = 9,
	ESCORT_LATCH = 10,
	ELLIPTICAL_ORBIT = 11,
	POLYGON_CIRCUIT = 12,
	PROXIMITY_MINE = 13,
	OMNI_TRIPLE_WAVE = 14,
	DIRECTIONAL_FISSURE = 15,
	ALTERNATING_SWEEP_THRUST = 16,
	ANCHOR_HARPOON = 17,
	GENERIC_CUSTOM = 18,
}

enum AwakenedCdMode {
	MULTIPLY = 0,
	MIN_LOCK = 1,
	FIXED_BASE = 2,
}

enum CompanionVisualKind {
	NONE = 0,
	ORBIT_ORBS = 1,
	BACK_ARCH_SWORDS = 2,
	MID_RING_LANTERNS = 3,
}

var chassis_kind: int = ChassisKind.PROJECTILE
var delivery_style: int = DeliveryStyle.HOMING_VOLLEY
var view_binding: StringName = &"projectile"
var companion_visual: int = CompanionVisualKind.NONE

# Stat resolution & awakening rules
var awakened_dmg_mult: float = SkillBalance.AWAKENING_DMG_MULT
var awakened_cd_mode: int = AwakenedCdMode.MULTIPLY
var awakened_cd_param: float = SkillBalance.AWAKENING_CD_MULT
var awakened_post_cdr_min_cd: float = SkillBalance.MIN_EFFECTIVE_COOLDOWN_SEC
var dash_cd_floor_sec: float = 0.08
var lv5_bonus_count: int = 0
var awakened_area_mult_override: float = -1.0
var awakened_radius_cap: float = -1.0
var radius_per_level: float = 0.0
var base_duration_sec: float = 1.8
var duration_per_level: float = 0.0
var awakened_duration_sec: float = -1.0

# Firing & anti-meltdown floor rules
var min_fire_interval_sec: float = HARD_MIN_FIRE_INTERVAL_SEC
var prefer_los_aim: bool = false
var require_target_in_range: bool = false
var empty_retry_sec: float = 0.14
var density_accel_per_enemy: float = 0.0
var density_accel_cap: float = 0.0
var max_active_normal: int = 0
var max_active_awakened: int = 0
var pause_fire_during_overload_awakened: bool = false

# Volley & projectile/delivery parameters
var max_volley: int = 0
var overflow_dmg_bonus: float = 0.18
var min_pellets: int = 0
var extra_pellets: int = 0
var spread_rad_normal: float = 0.36
var spread_rad_awakened: float = 0.36
var stagger_sec: float = 0.0
var flight_sec: float = 0.50
var base_bounces: int = 0
var awakened_bonus_bounces: int = 0
var awakened_bonus_pierce: int = 0
var infinite_pierce: bool = false
var speed_mult_awakened: float = 1.0
var scale_normal: float = 1.0
var scale_awakened: float = 1.15
var speed_decay_profile: bool = false
var tint_color: Color = Color(1.0, 0.96, 0.72, 0.95)
var sfx_key: String = ""
var sfx_pitch_rand: float = 0.05
var sfx_volume_db: float = -4.5
var sfx_base_pitch: float = 1.0
var apply_status_id: StringName = &""
var apply_status_duration: float = 0.0
var apply_status_magnitude: float = 0.0
var secondary_phase_mult: float = 0.0
var secondary_phase_radius: float = 64.0
var custom_curves: Dictionary = {}
var visual_spec: VisualSpec = null
var audio_spec: AudioSpec = null

# Discrete tables (e.g. deployable circuit burst/count display & execution)
var burst_mult_table: PackedFloat32Array = PackedFloat32Array()
var deploy_count_table: PackedInt32Array = PackedInt32Array()


static func _parse_color(raw: Variant, fallback: Color) -> Color:
	if raw is Color:
		return raw as Color
	if raw is Array:
		var arr: Array = raw as Array
		if arr.size() >= 4:
			return Color(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))
		if arr.size() == 3:
			return Color(float(arr[0]), float(arr[1]), float(arr[2]), 1.0)
	if raw is String:
		return Color.from_string(raw as String, fallback)
	return fallback


static func _parse_chassis(name_str: String) -> int:
	match name_str.strip_edges().to_lower():
		"beam":
			return ChassisKind.BEAM
		"strike":
			return ChassisKind.STRIKE
		"zone":
			return ChassisKind.ZONE
		"summon":
			return ChassisKind.SUMMON
		"orbit":
			return ChassisKind.ORBIT
		"deployable":
			return ChassisKind.DEPLOYABLE
		"pulse":
			return ChassisKind.PULSE
		"melee":
			return ChassisKind.MELEE
		"ground_runner":
			return ChassisKind.GROUND_RUNNER
		_:
			return ChassisKind.PROJECTILE


static func _parse_delivery(name_str: String) -> int:
	match name_str.strip_edges().to_lower():
		"homing_volley":
			return DeliveryStyle.HOMING_VOLLEY
		"cone_scatter":
			return DeliveryStyle.CONE_SCATTER
		"boomerang_chakram":
			return DeliveryStyle.BOOMERANG_CHAKRAM
		"ring_ricochet":
			return DeliveryStyle.RING_RICOCHET
		"staggered_arch_salvo":
			return DeliveryStyle.STAGGERED_ARCH_SALVO
		"refract_bounce":
			return DeliveryStyle.REFRACT_BOUNCE
		"lantern_pierce_ray":
			return DeliveryStyle.LANTERN_PIERCE_RAY
		"meteor_cluster":
			return DeliveryStyle.METEOR_CLUSTER
		"dispersion_spire":
			return DeliveryStyle.DISPERSION_SPIRE
		"parabolic_pool":
			return DeliveryStyle.PARABOLIC_POOL
		"escort_latch":
			return DeliveryStyle.ESCORT_LATCH
		"elliptical_orbit":
			return DeliveryStyle.ELLIPTICAL_ORBIT
		"polygon_circuit":
			return DeliveryStyle.POLYGON_CIRCUIT
		"proximity_mine":
			return DeliveryStyle.PROXIMITY_MINE
		"omni_triple_wave":
			return DeliveryStyle.OMNI_TRIPLE_WAVE
		"directional_fissure":
			return DeliveryStyle.DIRECTIONAL_FISSURE
		"alternating_sweep_thrust":
			return DeliveryStyle.ALTERNATING_SWEEP_THRUST
		"anchor_harpoon":
			return DeliveryStyle.ANCHOR_HARPOON
		_:
			return DeliveryStyle.GENERIC_CUSTOM


static func compile_from_config(cfg: Dictionary) -> WeaponSpec:
	var s := WeaponSpec.new()
	s.chassis_kind = _parse_chassis(str(cfg.get("chassis", "projectile")))
	s.delivery_style = _parse_delivery(str(cfg.get("delivery_style", "generic_custom")))
	s.view_binding = StringName(str(cfg.get("view_binding", "projectile")))

	var comp_str: String = str(cfg.get("companion_visual", "none")).strip_edges().to_lower()
	match comp_str:
		"orbit_orbs":
			s.companion_visual = CompanionVisualKind.ORBIT_ORBS
		"back_arch_swords":
			s.companion_visual = CompanionVisualKind.BACK_ARCH_SWORDS
		"mid_ring_lanterns":
			s.companion_visual = CompanionVisualKind.MID_RING_LANTERNS
		_:
			s.companion_visual = CompanionVisualKind.NONE

	s.awakened_dmg_mult = float(cfg.get("awakened_dmg_mult", SkillBalance.AWAKENING_DMG_MULT))
	var cd_mode_str: String = str(cfg.get("awakened_cd_mode", "multiply")).strip_edges().to_lower()
	match cd_mode_str:
		"min_lock":
			s.awakened_cd_mode = AwakenedCdMode.MIN_LOCK
			s.awakened_cd_param = float(cfg.get("awakened_cd_param", SkillBalance.SONIC_AWAKENED_MIN_CD_SEC))
		"fixed_base":
			s.awakened_cd_mode = AwakenedCdMode.FIXED_BASE
			s.awakened_cd_param = float(
				cfg.get("awakened_cd_param", SkillBalance.THUNDER_AWAKENED_BASE_CD_SEC)
			)
		_:
			s.awakened_cd_mode = AwakenedCdMode.MULTIPLY
			s.awakened_cd_param = float(cfg.get("awakened_cd_param", SkillBalance.AWAKENING_CD_MULT))

	s.awakened_post_cdr_min_cd = float(
		cfg.get("awakened_post_cdr_min_cd", SkillBalance.MIN_EFFECTIVE_COOLDOWN_SEC)
	)
	s.dash_cd_floor_sec = maxf(HARD_MIN_FIRE_INTERVAL_SEC, float(cfg.get("dash_cd_floor_sec", 0.08)))
	s.lv5_bonus_count = int(cfg.get("lv5_bonus_count", 0))
	s.awakened_area_mult_override = float(cfg.get("awakened_area_mult_override", -1.0))
	s.awakened_radius_cap = float(cfg.get("awakened_radius_cap", -1.0))
	s.radius_per_level = float(cfg.get("radius_per_level", 0.0))
	s.base_duration_sec = float(cfg.get("base_duration_sec", 1.8))
	s.duration_per_level = float(cfg.get("duration_per_level", 0.0))
	s.awakened_duration_sec = float(cfg.get("awakened_duration_sec", -1.0))

	# Enforce mandatory >= 0.08s fire interval floor at compile time!
	s.min_fire_interval_sec = maxf(
		HARD_MIN_FIRE_INTERVAL_SEC, float(cfg.get("min_fire_interval_sec", HARD_MIN_FIRE_INTERVAL_SEC))
	)
	s.prefer_los_aim = bool(cfg.get("prefer_los_aim", false))
	s.require_target_in_range = bool(cfg.get("require_target_in_range", false))
	s.empty_retry_sec = maxf(0.05, float(cfg.get("empty_retry_sec", 0.14)))
	s.density_accel_per_enemy = float(cfg.get("density_accel_per_enemy", 0.0))
	s.density_accel_cap = float(cfg.get("density_accel_cap", 0.0))
	s.max_active_normal = int(cfg.get("max_active_normal", 0))
	s.max_active_awakened = int(cfg.get("max_active_awakened", s.max_active_normal))
	s.pause_fire_during_overload_awakened = bool(cfg.get("pause_fire_during_overload_awakened", false))

	s.max_volley = int(cfg.get("max_volley", 0))
	s.overflow_dmg_bonus = float(cfg.get("overflow_dmg_bonus", 0.18))
	s.min_pellets = int(cfg.get("min_pellets", 0))
	s.extra_pellets = int(cfg.get("extra_pellets", 0))
	s.spread_rad_normal = float(cfg.get("spread_rad_normal", 0.36))
	s.spread_rad_awakened = float(cfg.get("spread_rad_awakened", s.spread_rad_normal))
	s.stagger_sec = maxf(0.0, float(cfg.get("stagger_sec", 0.0)))
	s.flight_sec = maxf(0.05, float(cfg.get("flight_sec", 0.50)))
	s.base_bounces = int(cfg.get("base_bounces", 0))
	s.awakened_bonus_bounces = int(cfg.get("awakened_bonus_bounces", 0))
	s.awakened_bonus_pierce = int(cfg.get("awakened_bonus_pierce", 0))
	s.infinite_pierce = bool(cfg.get("infinite_pierce", false))
	s.speed_mult_awakened = float(cfg.get("speed_mult_awakened", 1.0))
	s.scale_normal = float(cfg.get("scale_normal", 1.0))
	s.scale_awakened = float(cfg.get("scale_awakened", s.scale_normal))
	s.speed_decay_profile = bool(cfg.get("speed_decay_profile", false))
	var raw_tint: Variant = cfg.get("tint", cfg.get("tint_color", null))
	s.tint_color = _parse_color(raw_tint, Color(1.0, 0.96, 0.72, 0.95))
	s.sfx_key = str(cfg.get("sfx_key", ""))
	s.sfx_pitch_rand = clampf(float(cfg.get("sfx_pitch_rand", 0.05)), 0.0, 0.25)
	s.sfx_volume_db = clampf(
		float(cfg.get("sfx_volume_db", -4.5)), AudioSpec.MIN_VOLUME_DB, AudioSpec.MAX_VOLUME_DB
	)
	s.sfx_base_pitch = clampf(float(cfg.get("sfx_base_pitch", 1.0)), 0.50, 1.80)
	s.apply_status_id = StringName(str(cfg.get("apply_status_id", "")))
	s.apply_status_duration = float(cfg.get("apply_status_duration", 2.0))
	s.apply_status_magnitude = float(cfg.get("apply_status_magnitude", 0.20))
	s.secondary_phase_mult = float(cfg.get("secondary_phase_mult", 0.0))
	s.secondary_phase_radius = float(cfg.get("secondary_phase_radius", 64.0))

	if cfg.has("burst_mult_table") and typeof(cfg["burst_mult_table"]) == TYPE_ARRAY:
		var bt: Array = cfg["burst_mult_table"] as Array
		s.burst_mult_table.resize(bt.size())
		for i: int in range(bt.size()):
			s.burst_mult_table[i] = float(bt[i])
	if cfg.has("deploy_count_table") and typeof(cfg["deploy_count_table"]) == TYPE_ARRAY:
		var ct: Array = cfg["deploy_count_table"] as Array
		s.deploy_count_table.resize(ct.size())
		for i: int in range(ct.size()):
			s.deploy_count_table[i] = int(ct[i])
	if cfg.has("curves") and typeof(cfg["curves"]) == TYPE_DICTIONARY:
		var raw_curves: Dictionary = cfg["curves"] as Dictionary
		for ck: Variant in raw_curves.keys():
			if typeof(raw_curves[ck]) == TYPE_DICTIONARY:
				s.custom_curves[StringName(str(ck))] = ChannelCurve.compile_from_dict(
					raw_curves[ck] as Dictionary
				)
	return s
