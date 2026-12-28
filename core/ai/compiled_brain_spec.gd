class_name CompiledBrainSpec
extends RefCounted
## Precompiled static-typed integer-opcode enemy state machine & combat brain specification.
## Shared across official monsters/elites/bosses and external Mod JSON `"brain"` definitions
## with zero external `.gd` scripts, zero `GDScript.new()`, and zero runtime dict parsing.

enum MoveMode {
	APPROACH = 0,
	STATIONARY = 1,
	GUARD_MARCH = 2,
	ORBIT_SPIRAL = 3,
	KITE_RETREAT = 4,
	DASH_CONSTANT = 5,
	DASH_CURVE = 6,
	LUNGE_DECAY = 7,
	SKID_RECOVER = 8,
	DASH_WEAVE = 9,
	CHASE_BOOST = 10,
}

enum FrontBlockMode {
	INHERIT = 0,
	FORCE_OFF = 1,
	FORCE_ON = 2,
}

enum TelegraphMode {
	NONE = 0,
	CHARGE_LANE = 1,
	SECTOR = 2,
	TETHER_LINE = 3,
}

enum WallMode {
	NONE = 0,
	HEADON_TO_STATE = 1,
	ANY_TO_STATE = 2,
	BOUNCE_ONCE = 3,
}

enum AimInitMode {
	KEEP = 0,
	TO_PLAYER = 1,
	TO_PLAYER_ALT_SIDE = 2,
	HORIZONTAL_BIAS = 3,
	FACING_FORWARD = 4,
}

enum CondType {
	ALWAYS = 0,
	DIST_RANGE_AND_CD = 1,
	STANDOFF_ACCUM = 2,
	ELAPSED_AND_DIST_GT = 3,
	TETHER_BROKEN = 4,
	HOOK_CONE_CHECK = 5,
}

enum CutMode {
	NONE = 0,
	ALL = 1,
	EVEN = 2,
	ODD = 3,
	CYCLE_ALT = 4,
}

enum OpCode {
	NOP = 0,
	SET_CD = 1,
	INC_CYCLE = 2,
	EMIT_SFX = 3,
	EMIT_TELEGRAPH_SIGNAL = 4,
	EMIT_IMPACT_SIGNAL = 5,
	EMIT_GUARD_BROKEN = 6,
	FLASH_BEHAVIOR = 7,
	FIRE_ORB_FAN = 8,
	FIRE_ORB_RING = 9,
	FIRE_REVERSE_ORB = 10,
	CAST_SIGIL = 11,
	EMIT_HAZARD = 12,
	SPAWN_MINIONS = 13,
	MELEE_SECTOR_HIT = 14,
	MELEE_BOX_HIT = 15,
	DASH_SHIELD_HIT = 16,
	TETHER_PULL_STEP = 17,
	PLAYER_PULL = 18,
	PLAYER_LIGHT_SUPPRESS = 19,
	ALLY_BUFF_AOE = 20,
	SELF_SIPHON_HEAL = 21,
	TEMPO_TOGGLE = 22,
	BLINK_STEP = 23,
	SELF_EXPIRE = 24,
}

var enemy_id: StringName = &""
var handles_boss_casting: bool = false
var allow_threat_sense: bool = false
var non_piercing_dmg_mult: float = 1.0

var ceasefire_relic_id: StringName = &""
var ceasefire_range: float = 200.0

var lethal_intercept_state_idx: int = -1
var stun_interrupt_state_idx: int = -1
var stun_clears_telegraph: bool = false

var hit_accum_threshold: int = 0
var hit_heavy_hp_ratio: float = 0.0
var hit_shell_state_idx: int = -1
var hit_shell_cd_slot: int = -1
var hit_shell_cd_sec: float = 0.0

var phase_locks: PackedFloat32Array = PackedFloat32Array([0.60, 0.30])
var phase_reset_state_idx: int = 0
var phase_cd0_reset: float = 1.2
var phase_anim_clip: StringName = &""
var phase_sfx_key: String = ""
var phase2_light_suppress_pct: float = 0.0
var phase2_light_suppress_dur: float = 0.0
var phase2_diamond_pillars: bool = false
var phase2_spawn_minion_id: StringName = &""
var phase2_spawn_minion_count: int = 0
var phase3_energy_grant: float = 0.0

var shell_phase_trigger: int = 0
var shell_shatter_phase: int = 3
var shell_duration_sec: float = 0.0
var shell_dmg_mult: float = 1.0
var shell_shave_tag: StringName = &""
var shell_tag_shave_sec: float = 4.0
var shell_normal_shave_sec: float = 0.6
var shell_shatter_sfx: String = ""

var ignite_hp_ratio: float = 0.0
var ignite_state_idx: int = -1
var ignite_anim_clip: StringName = &""
var relay_hp_ratio: float = 0.0
var relay_min_phase: int = 3
var relay_energy_bars: float = 0.0

var death_explosion_radius: float = 0.0
var death_explosion_dmg_mult: float = 0.0
var death_explosion_requires_ignite: bool = false

var trail_interval_sec: float = 0.0
var trail_init_cd: float = 0.0
var trail_hazard_kind: StringName = &""
var trail_radius: float = 0.0
var trail_dmg_mult: float = 0.0
var trail_duration_sec: float = 0.0

var sap_range_px: float = 0.0
var sap_icd_sec: float = 3.2
var sap_amount: float = 0.25

var cooldown_init: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var cooldown_tick_in_all_states: PackedByteArray = PackedByteArray([1, 1, 1, 1])
var cooldown_enrage_rate_in_march: PackedByteArray = PackedByteArray([0, 0, 0, 0])

# Flat state arrays (indexed by state_idx 0..state_count-1)
var state_count: int = 0
var initial_state_idx: int = 0
var state_names: Array[StringName] = []
var state_durations: PackedFloat32Array = PackedFloat32Array()
var state_next_idx: PackedInt32Array = PackedInt32Array()
var state_move_mode: PackedInt32Array = PackedInt32Array()
var state_move_f0: PackedFloat32Array = PackedFloat32Array()
var state_move_f1: PackedFloat32Array = PackedFloat32Array()
var state_move_f2: PackedFloat32Array = PackedFloat32Array()
var state_move_f3: PackedFloat32Array = PackedFloat32Array()
var state_unstoppable: PackedByteArray = PackedByteArray()
var state_allow_overlap: PackedByteArray = PackedByteArray()
var state_lock_facing: PackedByteArray = PackedByteArray()
var state_stance_idle: PackedByteArray = PackedByteArray()
var state_suppress_contact_dist: PackedFloat32Array = PackedFloat32Array()
var state_override_false: PackedByteArray = PackedByteArray()
var state_front_block_mode: PackedInt32Array = PackedInt32Array()
var state_extra_vuln: PackedFloat32Array = PackedFloat32Array()
var state_non_pierce_mult: PackedFloat32Array = PackedFloat32Array()

var state_aim_init_mode: PackedInt32Array = PackedInt32Array()
var state_aim_init_angle: PackedFloat32Array = PackedFloat32Array()
var state_aim_track_sec: PackedFloat32Array = PackedFloat32Array()
var state_aim_track_speed: PackedFloat32Array = PackedFloat32Array()
var state_rot_accum_speed: PackedFloat32Array = PackedFloat32Array()

var state_telegraph_mode: PackedInt32Array = PackedInt32Array()
var state_telegraph_f0: PackedFloat32Array = PackedFloat32Array()
var state_telegraph_f1: PackedFloat32Array = PackedFloat32Array()
var state_pulse_flashes: PackedByteArray = PackedByteArray()
var state_hide_telegraph_on_enter: PackedByteArray = PackedByteArray()
var state_hide_telegraph_on_exit: PackedByteArray = PackedByteArray()

var state_anim_clip: Array[StringName] = []
var state_anim_fps: PackedFloat32Array = PackedFloat32Array()
var state_anim_loop: PackedByteArray = PackedByteArray()
var state_anim_f0: PackedInt32Array = PackedInt32Array()
var state_anim_f1: PackedInt32Array = PackedInt32Array()
var state_clear_anim_on_enter: PackedByteArray = PackedByteArray()
var state_clear_anim_on_exit: PackedByteArray = PackedByteArray()

var state_wall_mode: PackedInt32Array = PackedInt32Array()
var state_wall_target_idx: PackedInt32Array = PackedInt32Array()
var state_rear_interrupt_ratio: PackedFloat32Array = PackedFloat32Array()
var state_rear_interrupt_crit: PackedByteArray = PackedByteArray()
var state_rear_interrupt_idx: PackedInt32Array = PackedInt32Array()

var state_block_rage_stacks: PackedInt32Array = PackedInt32Array()
var state_block_rage_icd: PackedFloat32Array = PackedFloat32Array()
var state_block_rage_cd_slot: PackedInt32Array = PackedInt32Array()
var state_block_rage_cd_target: PackedFloat32Array = PackedFloat32Array()

var state_reflect_active: PackedByteArray = PackedByteArray()
var state_reflect_icd: PackedFloat32Array = PackedFloat32Array()
var state_reflect_orb_speed: PackedFloat32Array = PackedFloat32Array()
var state_reflect_dmg_mult: PackedFloat32Array = PackedFloat32Array()
var state_reflect_taken_mult: PackedFloat32Array = PackedFloat32Array()

# State -> slice into flat op tables
var state_enter_op_start: PackedInt32Array = PackedInt32Array()
var state_enter_op_count: PackedInt32Array = PackedInt32Array()
var state_tick_op_start: PackedInt32Array = PackedInt32Array()
var state_tick_op_count: PackedInt32Array = PackedInt32Array()
var state_exit_op_start: PackedInt32Array = PackedInt32Array()
var state_exit_op_count: PackedInt32Array = PackedInt32Array()

# State -> slice into flat transition tables
var state_trans_start: PackedInt32Array = PackedInt32Array()
var state_trans_count: PackedInt32Array = PackedInt32Array()
var state_end_hook_cone_target_idx: PackedInt32Array = PackedInt32Array()
var state_end_hook_max_dist: PackedFloat32Array = PackedFloat32Array()
var state_end_hook_min_dot: PackedFloat32Array = PackedFloat32Array()

# Flat op arrays
var op_codes: PackedInt32Array = PackedInt32Array()
var op_period_sec: PackedFloat32Array = PackedFloat32Array()
var op_init_delay_sec: PackedFloat32Array = PackedFloat32Array()
var op_i0: PackedInt32Array = PackedInt32Array()
var op_i1: PackedInt32Array = PackedInt32Array()
var op_i2: PackedInt32Array = PackedInt32Array()
var op_i3: PackedInt32Array = PackedInt32Array()
var op_f0: PackedFloat32Array = PackedFloat32Array()
var op_f1: PackedFloat32Array = PackedFloat32Array()
var op_f2: PackedFloat32Array = PackedFloat32Array()
var op_f3: PackedFloat32Array = PackedFloat32Array()
var op_f4: PackedFloat32Array = PackedFloat32Array()
var op_f5: PackedFloat32Array = PackedFloat32Array()
var op_s0: Array[StringName] = []
var op_str: PackedStringArray = PackedStringArray()

# Flat transition arrays
var trans_cond: PackedInt32Array = PackedInt32Array()
var trans_target_idx: PackedInt32Array = PackedInt32Array()
var trans_cd_slot: PackedInt32Array = PackedInt32Array()
var trans_min_dist: PackedFloat32Array = PackedFloat32Array()
var trans_max_dist: PackedFloat32Array = PackedFloat32Array()
var trans_use_ellip: PackedByteArray = PackedByteArray()
var trans_req_ground_los: PackedByteArray = PackedByteArray()
var trans_phase_min: PackedInt32Array = PackedInt32Array()
var trans_phase_max: PackedInt32Array = PackedInt32Array()
var trans_cycle_mod: PackedInt32Array = PackedInt32Array()
var trans_cycle_rem: PackedInt32Array = PackedInt32Array()
var trans_wait_sec: PackedFloat32Array = PackedFloat32Array()
var trans_stop_px: PackedFloat32Array = PackedFloat32Array()
var trans_pre_inc_cycle: PackedByteArray = PackedByteArray()

var compile_warnings: PackedStringArray = PackedStringArray()
