class_name PlayerController
extends WorldActor25D
## Playable character controller for Port Noctis (64x64 right-facing + horizontal mirror MVP).
## Integrates 18-stat StatBlock, Scheme A 3-ring energy (Space Dash / Q Overload),
## strict dual-collider separation, overhead HP+Shield bar, and differentiated hit feedback.

signal dashed(direction: Vector2)
signal space_skill_activated(character_id: StringName, direction: Vector2, start_pos: Vector2, end_pos: Vector2)
signal aland_parry_triggered(world_pos: Vector2, attacker_pos: Vector2)
signal star_leap_wall_clipped(world_pos: Vector2, normal: Vector2)
signal overload_activated(duration: float)
signal overload_ended()
signal player_hit_feedback(shield_only: bool, hp_lost: float, world_pos: Vector2)
signal player_dodged(world_pos: Vector2)
signal lethal_guard_burst(world_pos: Vector2)
signal player_died()
signal trial_poise_hit(world_pos: Vector2)
signal xp_changed(current_xp: int, required_xp: int, level: int)
signal energy_changed(current_energy: float, max_energy: float)
signal assist_triggered(assist_id: StringName, bond_level: int)
signal assist_changed(resonance: float, cost: float, cooldown: float, assist_id: StringName)

const MAX_ENERGY_BARS: float = PlayerBalance.MAX_ENERGY_BARS
const DASH_COOLDOWN_SEC: float = PlayerBalance.DASH_COOLDOWN_SEC
const OVERLOAD_DURATION: float = PlayerBalance.OVERLOAD_DURATION_SEC
const HIT_FLASH_MAT: ShaderMaterial = preload("res://entities/player/mat_player_hit_flash.tres")
const PIXEL_DISSOLVE_MAT: ShaderMaterial = preload("res://assets/shaders/mat_pixel_dissolve.tres")
const SPRITE_BASE_Y: float = -24.0
const SPRITE_BASE_Y_96: float = -34.0
const BODY_CENTER_Y_64: float = -22.0
const BODY_CENTER_Y_96: float = -30.0
const HAND_CAST_HEIGHT_Y_64: float = -18.0
const HAND_CAST_HEIGHT_Y_96: float = -29.0
const HAND_CAST_ORBIT_RX: float = 18.0
const HAND_CAST_ORBIT_RY: float = 11.2
const HP_BAR_TOP_64: float = -56.0
const HP_BAR_TOP_96: float = -74.0
const HP_BAR_HEIGHT: float = 6.0
const BAR_TRAIL_HOLD_SEC: float = 0.14
const BAR_TRAIL_DRAIN_SEC: float = 0.30

enum UpperActionPriority { LOCOMOTION = 0, PRIMARY_ATTACK = 1, SKILL_CAST = 2 }

@export var character_data: CharacterData = null
@export var hub_mode: bool = false
@export var weapon_anchor_base_offset: Vector2 = Vector2(18.0, -16.0)

var stats: StatBlock = StatBlock.new()
var movement_locked: bool = false
var tutorial_lock_leap: bool = false
var tutorial_lock_overload: bool = false
var tutorial_xp_cap_enabled: bool = false
var trial_poise_mode: bool = false
var current_energy: float = PlayerBalance.INITIAL_ENERGY_BARS
var current_xp: int = 0
var xp_to_next_level: int = int(round(PlayerBalance.XP_BASE))
var level: int = 1
var overload_timer: float = 0.0
var _overload_retrigger_cd: float = 0.0
var midnight_sustain_mult: float = 1.0
var midnight_xp_mult: float = 1.0
var assist_id: StringName = &""
var assist_bond_level: int = 0
var assist_resonance: float = 0.0
var assist_cooldown: float = 0.0
var assist_disabled: bool = false
var assist_damage_reduction: float = 0.0
var dash_invuln_suppressed: bool = false
var _external_pull_vel: Vector2 = Vector2.ZERO
var _external_pull_timer: float = 0.0
var _tether_anchor_pos: Vector2 = Vector2.ZERO
var _tether_pull_speed: float = 0.0
var _tether_timer: float = 0.0
var _terrain_slow_pct: float = 0.0
var _terrain_slow_timer: float = 0.0
var _light_suppress_mult: float = 1.0
var _light_suppress_timer: float = 0.0
var _energy_sap_icd_timer: float = 0.0

var _dash_timer: float = 0.0
var _dash_total_dur: float = 0.18
var _dash_cooldown: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _last_move_dir: Vector2 = Vector2.RIGHT
var _actual_move_speed_px: float = 0.0
var facing_cardinal: StringName = &"south"
var _is_4dir_sprite: bool = false
var _cast_anim_timer: float = 0.0
var _cast_anim_prefix: StringName = &"cast"
var _sprite_base_y: float = SPRITE_BASE_Y
var _hand_cast_height_y: float = HAND_CAST_HEIGHT_Y_96

# === Unified Single-Layer Move-Attack / Backpedal Kite / Full-Body Override State ===
var _weapon_stance: StringName = &""
var _upper_facing_cardinal: StringName = &"south"
var _upper_action_anim_prefix: StringName = &""
var _upper_action_timer: float = 0.0
var _upper_action_duration: float = 0.0
var _upper_action_priority: int = UpperActionPriority.LOCOMOTION
var _upper_action_flip_h: bool = false
var _upper_action_resolved_full: StringName = &""
var _full_body_override_active: bool = false
var _full_body_override_anim: StringName = &""
var _full_body_override_phase: float = -1.0
var _last_move_input_vec: Vector2 = Vector2.ZERO
var _saved_walk_frame: int = 0
var _saved_walk_progress: float = 0.0
var _has_saved_walk_phase: bool = false
var _attack_lean_timer: float = 0.0
var _attack_lean_duration: float = 0.14
var _attack_lean_dir: Vector2 = Vector2.RIGHT

# === v5 4-Hero Role Passives & Active Space/Q Runtime State ===
# Yao (ADC): 「寻星校准」 hit/shard stacking + gradual decay + 「罗盘震星」 shockwave & agile kite
var yao_focus_stacks: int = 0
var _yao_hit_accum: int = 0
var _yao_shard_accum: int = 0
var _yao_focus_idle_timer: float = 0.0
var _yao_focus_decay_accum: float = 0.0
var yao_lockon_timer: float = 0.0
var _yao_compass_fx_timer: float = 0.0
var yao_agile_timer: float = 0.0
# Aland (Tank): 「重甲镇潮」 armor->area/atk + kill scaling + 「破渊圣盾斩」 aegis VFX
var aland_kill_count: int = 0
var aland_guard_timer: float = 0.0
var aland_guard_parried: bool = false
var _aland_aegis_fx_timer: float = 0.0
# Beryl (Combat Support): 「星露调和」 regen->area/atk + overheal->shield + HoT/Sanctuary
var beryl_heal_accum: float = 0.0
var beryl_hot_timer: float = 0.0
var beryl_hot_rate_per_sec: float = 0.0
var beryl_sanctuary_buff_timer: float = 0.0
var _beryl_aura_fx_timer: float = 0.0
var _beryl_heal_ring_cd: float = 0.0
# Shuoxing (High-Burst Mage): 「奥术折爆」 every-3rd empowered beam + crit scaling
var shuoxing_crit_count: int = 0
var shuoxing_beam_shot_counter: int = 0
var shuoxing_empowered_ready: bool = false
var _hero_vfx_frames_cache: Dictionary = {}
var _dash_start_pos: Vector2 = Vector2.ZERO
var _dash_target_pos: Vector2 = Vector2.ZERO
var _dash_actual_dist: float = 144.0
var _dash_wall_clipped: bool = false
var _dash_wall_normal: Vector2 = Vector2.LEFT
var _dash_wall_hit_pos: Vector2 = Vector2.ZERO
var _dash_skimmed_ids: Dictionary = {}
var _star_trail_fade_timer: float = 0.0
var _dash_landing_flash_timer: float = 0.0
var _last_leap_sfx_msec: int = -9999
var _leap_foot_shape: CircleShape2D = CircleShape2D.new()
var _trial_stun_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _hit_flash_duration: float = 0.16
var _hit_flash_shield: bool = false
var _hit_knockback_vel: Vector2 = Vector2.ZERO
var _hit_jitter_timer: float = 0.0
var _hit_jitter_dir: Vector2 = Vector2.LEFT
var _time_since_damage: float = 10.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _has_click_target: bool = false
var _click_target_world: Vector2 = Vector2.ZERO
var _mouse_move_holding: bool = false
var _empower_ring_timer: float = 0.0
var _empower_ring_duration: float = 0.52
var _active_stair_zones: Array[StairZone25D] = []
var _stair_step_accum_px: float = 0.0
var _stair_sfx_accum_px: float = 0.0
var _stair_bob_offset_y: int = 0
var _stair_last_climb_dot: float = 0.0
var _stair_last_speed_mult: float = 1.0
var _compass_flare_timer: float = 0.0
var _empower_light_boost: float = 0.0
var _brief_invuln_timer: float = 0.0
var _level_up_fx_timer: float = 0.0
var _level_up_fx_duration: float = 0.72
var _is_warping: bool = false
var _warp_tween: Tween = null
var _hp_trail_val: float = 0.0
var _hp_trail_hold: float = 0.0
var _hp_trail_speed: float = 120.0
var _last_observed_hp: float = 0.0
var _shield_trail_val: float = 0.0
var _shield_trail_hold: float = 0.0
var _shield_trail_speed: float = 120.0
var _last_observed_shield: float = 0.0
var _default_sprite_frames: SpriteFrames = null

@onready var _shadow_sprite: Sprite2D = $ShadowSprite
@onready var _teleport_circle: Sprite2D = $TeleportCircle
@onready var _hero_ground_aura_fx: AnimatedSprite2D = get_node_or_null("HeroGroundAuraFx") as AnimatedSprite2D
@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _overload_fx_back: AnimatedSprite2D = $OverloadFxBack
@onready var _overload_fx_front: AnimatedSprite2D = $OverloadFxFront
@onready var _hero_overlay_skill_fx: AnimatedSprite2D = get_node_or_null("HeroOverlaySkillFx") as AnimatedSprite2D
@onready var _body_center: Marker2D = $BodyCenter
@onready var _weapon_anchor: Marker2D = $WeaponAnchor
@onready var _compass_flare: Sprite2D = $WeaponAnchor/CompassFlare
@onready var _empower_ring_pivot: Node2D = $EmpowerRingPivot
@onready var _empower_ring: ColorRect = $EmpowerRingPivot/EmpowerRing
@onready var _empower_particles: CPUParticles2D = $EmpowerParticles
@onready var _sanctuary_heal_particles: CPUParticles2D = get_node_or_null("SanctuaryHealParticles") as CPUParticles2D
@onready var _charge_gauge_pivot: Node2D = $ChargeGaugePivot
@onready var _charge_ring: ColorRect = $ChargeGaugePivot/ChargeRing
@onready var _level_up_pillar: ColorRect = $LevelUpPillar
@onready var _level_up_crest: Node2D = $LevelUpCrestPivot
@onready var _level_up_crest_fx: ColorRect = $LevelUpCrestPivot/CrestFx
@onready var _level_up_text: Label = $LevelUpCrestPivot/LevelText
@onready var _health: HealthComponent = $Health
@onready var _hurtbox: HurtboxComponent = $Hurtbox
@onready var _camera: Camera2D = $Camera2D
@onready var _hp_bar_bg: ColorRect = $OverheadBarBg
@onready var _hp_trail: ColorRect = $OverheadBarBg/HpTrail
@onready var _hp_fill: ColorRect = $OverheadBarBg/HpFill
@onready var _shield_trail: ColorRect = $OverheadBarBg/ShieldTrail
@onready var _shield_fill: ColorRect = $OverheadBarBg/ShieldFill
@onready var _star_leap_root: Node2D = get_node_or_null("StarLeapTrailRoot") as Node2D
@onready var _star_leap_start_ring: Sprite2D = get_node_or_null(
	"StarLeapTrailRoot/StartGroundRing"
) as Sprite2D
@onready var _star_leap_end_ring: Sprite2D = get_node_or_null(
	"StarLeapTrailRoot/EndGroundRing"
) as Sprite2D
@onready var _star_leap_start_dust: Sprite2D = get_node_or_null(
	"StarLeapTrailRoot/StartDustBurst"
) as Sprite2D
@onready var _star_leap_end_dust: Sprite2D = get_node_or_null(
	"StarLeapTrailRoot/EndDustBurst"
) as Sprite2D
@onready var _star_leap_line: Line2D = get_node_or_null("StarLeapTrailRoot/StarTrailLine") as Line2D
@onready var _star_node_0: Sprite2D = get_node_or_null("StarLeapTrailRoot/StarNode0") as Sprite2D
@onready var _star_node_1: Sprite2D = get_node_or_null("StarLeapTrailRoot/StarNode1") as Sprite2D
@onready var _star_node_2: Sprite2D = get_node_or_null("StarLeapTrailRoot/StarNode2") as Sprite2D
@onready var _star_node_3: Sprite2D = get_node_or_null("StarLeapTrailRoot/StarNode3") as Sprite2D


func _ready() -> void:
	_enforce_actor_ysort_contract()
	_rng.seed = int(GameState.run.get("run_seed", 2345)) + 17
	if _sprite != null and _default_sprite_frames == null:
		_default_sprite_frames = _sprite.sprite_frames
	_apply_character_visuals()
	stats.configure_from_character(character_data)
	stats.apply_meta_enchants(GameState.meta)
	refresh_hero_passive_modifiers(false)
	_health.reset(stats.get_max_hp(), stats.get_max_shield())
	if not hub_mode and not bool(GameState.run.get("revive_disabled", false)):
		_health.lethal_guard_charges = GameState.get_enchant_level(&"star_revive")
	else:
		_health.lethal_guard_charges = 0
	_apply_facing(1.0)
	_play_state_animation(false)
	_hp_bar_bg.visible = not hub_mode
	_sync_bar_trails_immediate()
	_update_overhead_bar()
	energy_changed.emit(current_energy, MAX_ENERGY_BARS)
	xp_changed.emit(current_xp, xp_to_next_level, level)


func _unhandled_input(event: InputEvent) -> void:
	if movement_locked or _health.is_dead:
		_mouse_move_holding = false
		_has_click_target = false
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mouse_move_holding = true
				_has_click_target = true
				_click_target_world = get_global_mouse_position()
			else:
				_mouse_move_holding = false


func _physics_process(delta: float) -> void:
	if _dash_cooldown > 0.0:
		_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	if _cast_anim_timer > 0.0:
		_cast_anim_timer = maxf(0.0, _cast_anim_timer - delta)
	if _upper_action_timer > 0.0:
		_upper_action_timer = maxf(0.0, _upper_action_timer - delta)
		if _upper_action_timer <= 0.0:
			_upper_action_anim_prefix = &""
			_upper_action_resolved_full = &""
			_upper_action_priority = UpperActionPriority.LOCOMOTION
			_upper_action_flip_h = false
	if _attack_lean_timer > 0.0:
		_attack_lean_timer = maxf(0.0, _attack_lean_timer - delta)

	if not hub_mode and not _health.is_dead:
		_tick_combat_timers(delta)
	if not hub_mode:
		_tick_overhead_bar_trails(delta)

	if _trial_stun_timer > 0.0:
		_trial_stun_timer = maxf(0.0, _trial_stun_timer - delta)
		_mouse_move_holding = false
		_has_click_target = false
		velocity = Vector2.ZERO
		_play_state_animation(false)
		var stun_vib: float = 2.0 if int(floor(_trial_stun_timer * 50.0)) % 2 == 0 else -2.0
		_set_body_position(Vector2(stun_vib, _sprite_base_y))
		_update_visual_tint()
		return

	if movement_locked or _health.is_dead:
		_mouse_move_holding = false
		_has_click_target = false
		velocity = Vector2.ZERO
		_play_state_animation(false)
		return

	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_vec.length_squared() > 0.01:
		# Keyboard / gamepad takes instant priority over click-to-move
		_has_click_target = false
		_mouse_move_holding = false
	else:
		if _mouse_move_holding:
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				_click_target_world = get_global_mouse_position()
				_has_click_target = true
			else:
				_mouse_move_holding = false
		if _has_click_target:
			var to_target: Vector2 = _click_target_world - global_position
			if to_target.length() <= 10.0:
				_has_click_target = false
			else:
				input_vec = to_target.normalized()

	if input_vec.length_squared() > 0.01:
		_last_move_dir = input_vec.normalized()
		set_facing_cardinal(input_vec)
	elif absf(input_vec.x) > 0.05:
		_apply_facing(1.0 if input_vec.x > 0.0 else -1.0)

	# Space: 星跃 (costs dash_energy_cost in combat; free preview dash in hub, trial poise, or emergency
	# tether break!)
	var dash_cost: float = (
		character_data.dash_energy_cost
		if character_data != null
		else PlayerBalance.DASH_ENERGY_COST
	)
	if (
		not tutorial_lock_leap
		and Input.is_action_just_pressed("flare")
		and _dash_timer <= 0.0
		and _dash_cooldown <= 0.0
	):
		var emergency_tether_escape: bool = (_tether_timer > 0.0 and current_energy < dash_cost)
		if hub_mode or trial_poise_mode or emergency_tether_escape or current_energy >= dash_cost:
			if not hub_mode and not trial_poise_mode and not emergency_tether_escape:
				_consume_energy(dash_cost)
			break_tether()
			_activate_space_skill(input_vec)

	# Q: 燃夜超载 (costs 3 full energy bars; respects re-trigger cooldown)
	if (
		not hub_mode
		and not tutorial_lock_overload
		and Input.is_action_just_pressed("ultimate")
		and current_energy >= MAX_ENERGY_BARS
		and overload_timer <= 0.0
		and _overload_retrigger_cd <= 0.0
	):
		_activate_overload()

	# F / RB: 副手助战 (independent Resonance gauge 0..100, decoupled from Tri-Star Ring)
	if not hub_mode and assist_id != &"" and not assist_disabled:
		if assist_cooldown > 0.0:
			assist_cooldown = maxf(0.0, assist_cooldown - delta)
		var req_cost: float = AssistDirector.get_assist_resonance_cost(assist_bond_level)
		if assist_resonance < req_cost:
			assist_resonance = minf(
				AssistDirector.RESONANCE_MAX,
				assist_resonance + AssistDirector.CHARGE_PASSIVE_PER_SEC * delta
			)
		if Input.is_action_just_pressed("assist"):
			try_trigger_assist()

	var kb_decel: float = 740.0 if _hit_knockback_vel.length_squared() > 57600.0 else 680.0
	_hit_knockback_vel = _hit_knockback_vel.move_toward(Vector2.ZERO, kb_decel * delta)
	var jitter_off := Vector2.ZERO
	if _hit_jitter_timer > 0.0:
		_hit_jitter_timer = maxf(0.0, _hit_jitter_timer - delta)
		var amp: float = (_hit_jitter_timer / 0.12) * 3.0
		var wave: float = 1.0 if int(floor(_hit_jitter_timer * 60.0)) % 2 == 0 else -0.6
		jitter_off = Vector2(
			round(_hit_jitter_dir.x * amp * wave), round(_hit_jitter_dir.y * amp * wave * 0.5)
		)
	var lean_off: Vector2 = _compute_attack_lean_offset_and_scale()
	_set_body_position(Vector2(
		jitter_off.x + lean_off.x,
		_sprite_base_y + jitter_off.y + lean_off.y + float(_stair_bob_offset_y)
	))

	var prev_pos: Vector2 = global_position
	var active_stair: StairZone25D = get_active_stair_zone()
	var stair_climb_dot: float = 0.0
	var stair_speed_mult: float = 1.0
	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		if has_meta("sap_elevation_mask"):
			var sap_m: int = int(get_meta("sap_elevation_mask"))
			collision_mask = (sap_m & (~StageBalance.LAYER_WORLD_LOW)) if (sap_m & StageBalance.LAYER_WORLD) != 0 else sap_m
		else:
			collision_mask = StageBalance.LAYER_WORLD | (StageBalance.LAYER_STAIR_RAILS if active_stair != null else 0)
		var dash_speed: float = _dash_actual_dist / maxf(_dash_total_dur, 0.05)
		velocity = _dash_dir * dash_speed
		_update_star_leap_flight_visuals()
		if _dash_timer <= 0.0:
			_finish_star_leap()
	else:
		# Per-level elevation regions own the exact elevation collision mask via metadata (L0=257, L1=4096, L2=8192);
		# never overwrite it with legacy harbor LAYER_STAIR_BACK_SEAL (1024)!
		if has_meta("sap_elevation_mask"):
			collision_mask = int(get_meta("sap_elevation_mask"))
			z_index = int(get_meta("sap_elevation_level", 0)) * 2
		elif active_stair != null:
			collision_mask = StageBalance.MASK_GROUND_WALKER | StageBalance.LAYER_STAIR_RAILS
			z_index = 1 if active_stair.elevates_player_z_index else 0
		else:
			collision_mask = StageBalance.MASK_GROUND_WALKER | StageBalance.LAYER_STAIR_BACK_SEAL
			z_index = 0
		var slow_mult: float = 1.0 - clampf(
			_terrain_slow_pct if _terrain_slow_timer > 0.0 else 0.0, 0.0, 0.35
		)
		var move_vec: Vector2 = input_vec
		if active_stair != null and move_vec.length_squared() > 0.01:
			move_vec = active_stair.compute_adjusted_direction(move_vec)
			stair_climb_dot = active_stair.compute_climb_dot(move_vec)
			stair_speed_mult = active_stair.compute_speed_multiplier(stair_climb_dot)
		var ext_v: Vector2 = Vector2.ZERO
		if _external_pull_timer > 0.0:
			ext_v += _external_pull_vel
		if _tether_timer > 0.0:
			var to_anc: Vector2 = _tether_anchor_pos - global_position
			if to_anc.length_squared() > 16.0:
				ext_v += to_anc.normalized() * _tether_pull_speed
		velocity = move_vec * (_get_move_speed() * slow_mult * stair_speed_mult) + _hit_knockback_vel + ext_v

	move_and_slide()
	var actual_step_dist: float = global_position.distance_to(prev_pos)
	var inst_speed_px: float = actual_step_dist / maxf(delta, 0.001)
	_actual_move_speed_px = lerpf(_actual_move_speed_px, inst_speed_px, clampf(delta * 16.0, 0.0, 1.0)) if input_vec.length_squared() > 0.01 else 0.0
	_update_stair_feedback(active_stair, actual_step_dist, stair_climb_dot, stair_speed_mult, input_vec.length_squared() > 0.01)
	if _dash_timer > 0.0:
		_update_star_leap_constellation_trail(global_position)
		_check_live_starlight_skim()
	elif _star_trail_fade_timer > 0.0:
		_tick_star_leap_trail_fade(delta)
	if _dash_landing_flash_timer > 0.0:
		_dash_landing_flash_timer = maxf(0.0, _dash_landing_flash_timer - delta)
	_update_animation(input_vec)
	_update_visual_tint()


func enter_stair_zone(zone: StairZone25D) -> void:
	if zone == null:
		return
	if not _active_stair_zones.has(zone):
		_active_stair_zones.append(zone)


func exit_stair_zone(zone: StairZone25D) -> void:
	if zone == null:
		return
	_active_stair_zones.erase(zone)
	if _active_stair_zones.is_empty():
		_reset_stair_feedback()


func get_active_stair_zone() -> StairZone25D:
	for i: int in range(_active_stair_zones.size() - 1, -1, -1):
		var z: StairZone25D = _active_stair_zones[i]
		if is_instance_valid(z):
			return z
		_active_stair_zones.remove_at(i)
	return null


func get_stair_motion_state() -> Dictionary:
	var z: StairZone25D = get_active_stair_zone()
	return {
		"on_stairs": z != null,
		"stair_id": String(z.stair_id) if z != null else "",
		"climb_dot": _stair_last_climb_dot,
		"speed_mult": _stair_last_speed_mult,
		"bob_offset_y": _stair_bob_offset_y,
		"step_accum_px": _stair_step_accum_px,
	}


func _reset_stair_feedback() -> void:
	_stair_step_accum_px = 0.0
	_stair_sfx_accum_px = 0.0
	_stair_bob_offset_y = 0
	_stair_last_climb_dot = 0.0
	_stair_last_speed_mult = 1.0
	if _shadow_sprite != null:
		_shadow_sprite.scale = Vector2.ONE


func _update_stair_feedback(
	zone: StairZone25D,
	moved_px: float,
	climb_dot: float,
	speed_mult: float,
	is_moving: bool
) -> void:
	_stair_last_climb_dot = climb_dot
	_stair_last_speed_mult = speed_mult
	if zone == null or _dash_timer > 0.0 or not is_moving or moved_px <= 0.05:
		_stair_bob_offset_y = 0
		if _shadow_sprite != null and _dash_timer <= 0.0:
			_shadow_sprite.scale = Vector2.ONE
		if zone == null:
			_stair_step_accum_px = 0.0
			_stair_sfx_accum_px = 0.0
		return

	var step_len: float = maxf(zone.step_distance_px, 6.0)
	_stair_step_accum_px += moved_px
	_stair_sfx_accum_px += moved_px

	# Strict integer-snapped vertical tread hop (0 .. -bob_height_px) + subtle shadow pulse
	if zone.bob_height_px > 0 and absf(climb_dot) > 0.12:
		var phase: float = fposmod(_stair_step_accum_px, step_len) / step_len
		var hop: float = sin(phase * PI)
		_stair_bob_offset_y = -int(round(hop * float(zone.bob_height_px)))
		if _shadow_sprite != null:
			var sh_scale: float = 1.0 - hop * 0.10
			_shadow_sprite.scale = Vector2(sh_scale, sh_scale)
	else:
		_stair_bob_offset_y = 0
		if _shadow_sprite != null:
			_shadow_sprite.scale = Vector2.ONE

	# StairZone25D handles pure 2.5D kinematics & tread bob only; footstep audio is resolved
	# generically from baked SurfaceClass attributes x dynamic weather overlays.


func apply_hub_mode(enabled: bool) -> void:
	hub_mode = enabled
	if _hp_bar_bg != null:
		_hp_bar_bg.visible = not hub_mode


func _apply_character_visuals() -> void:
	if _sprite == null:
		return
	if character_data != null and character_data.custom_sprite_frames != null:
		_sprite.sprite_frames = character_data.custom_sprite_frames
	elif _default_sprite_frames != null:
		_sprite.sprite_frames = _default_sprite_frames
	var tint: Color = character_data.sprite_tint if character_data != null else Color.WHITE
	_sprite.self_modulate = tint

	_full_body_override_active = false
	_full_body_override_anim = &""
	_full_body_override_phase = -1.0
	_upper_action_timer = 0.0
	_upper_action_duration = 0.0
	_upper_action_anim_prefix = &""
	_upper_action_resolved_full = &""
	_upper_action_priority = UpperActionPriority.LOCOMOTION
	_upper_action_flip_h = false
	_has_saved_walk_phase = false
	_attack_lean_timer = 0.0
	_sprite.scale = Vector2.ONE
	_weapon_stance = character_data.default_weapon_stance if character_data != null else &""
	_refresh_4dir_sprite_metrics()
	_sync_rig_mode_visibility(true)
	_play_state_animation(false)


func supports_upper_action() -> bool:
	if _sprite == null or _sprite.sprite_frames == null:
		return false
	var sf: SpriteFrames = _sprite.sprite_frames
	return sf.has_animation(&"axe_slash_south") or sf.has_animation(&"run_axe_slash_east")


func set_weapon_stance(stance: StringName) -> void:
	if _weapon_stance == stance:
		return
	_weapon_stance = stance
	if not _full_body_override_active and not _is_warping:
		_play_state_animation(_last_move_input_vec.length_squared() > 0.01)


func get_weapon_stance() -> StringName:
	return _weapon_stance


func clear_upper_action() -> void:
	_upper_action_timer = 0.0
	_upper_action_duration = 0.0
	_upper_action_anim_prefix = &""
	_upper_action_resolved_full = &""
	_upper_action_priority = UpperActionPriority.LOCOMOTION
	_upper_action_flip_h = false


func trigger_upper_action(
	anim_prefix: StringName,
	aim_dir: Vector2,
	duration_sec: float = 0.30,
	priority: int = UpperActionPriority.PRIMARY_ATTACK,
	mirror_h: bool = false
) -> bool:
	if _health != null and _health.is_dead:
		return false
	if _full_body_override_active or _is_warping:
		return false
	if not supports_upper_action():
		if priority >= UpperActionPriority.SKILL_CAST:
			if aim_dir.length_squared() > 0.0025:
				set_facing_cardinal(aim_dir)
			trigger_cast_animation(duration_sec, anim_prefix)
			return true
		return false
	if _upper_action_timer > 0.0 and priority < _upper_action_priority:
		return false
	var aim_norm: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.0025 else get_facing_vector()
	var target_dir: StringName = _vec_to_cardinal(aim_norm)
	var dur: float = maxf(0.10, duration_sec)
	var is_moving_now: bool = _last_move_input_vec.length_squared() > 0.01
	var move_mode: StringName = &""
	if is_moving_now and priority < UpperActionPriority.SKILL_CAST:
		var move_dot: float = _last_move_input_vec.normalized().dot(aim_norm)
		move_mode = &"kite" if move_dot < -0.25 else &"run"
	var full_act: StringName = _resolve_full_body_action_anim(anim_prefix, target_dir, move_mode)
	if full_act == &"":
		return false
	var act_str: String = String(full_act)
	if act_str.begins_with("run_") or act_str.begins_with("kite_"):
		_saved_walk_frame = 5
		_saved_walk_progress = 0.0
		_has_saved_walk_phase = true
	elif _sprite != null and String(_sprite.animation).contains("walk"):
		_saved_walk_frame = _sprite.frame
		_saved_walk_progress = _sprite.frame_progress
		_has_saved_walk_phase = true
	_upper_facing_cardinal = target_dir
	_upper_action_anim_prefix = anim_prefix
	_upper_action_resolved_full = full_act
	_upper_action_duration = clampf(dur, 0.24, 0.30) if priority < UpperActionPriority.SKILL_CAST else dur
	_upper_action_timer = _upper_action_duration
	_upper_action_priority = priority
	_upper_action_flip_h = mirror_h and (target_dir == &"south" or target_dir == &"north")
	_sync_rig_mode_visibility(true)
	if _sprite != null and _sprite.sprite_frames != null:
		var f_fc: int = maxi(1, _sprite.sprite_frames.get_frame_count(full_act))
		var f_fps: float = maxf(1.0, _sprite.sprite_frames.get_animation_speed(full_act))
		_sprite.flip_h = _upper_action_flip_h
		_sprite.speed_scale = clampf((float(f_fc) / f_fps) / _upper_action_duration, 0.65, 2.80)
		_sprite.play(full_act)
		_sprite.frame = 0
		_sprite.frame_progress = 0.0
	if priority < UpperActionPriority.SKILL_CAST:
		_start_attack_lean(aim_norm, 0.14)
	return true


func _start_attack_lean(dir_norm: Vector2, dur: float) -> void:
	_attack_lean_dir = dir_norm
	_attack_lean_duration = maxf(0.06, dur)
	_attack_lean_timer = _attack_lean_duration


func _compute_attack_lean_offset_and_scale() -> Vector2:
	if _sprite == null:
		return Vector2.ZERO
	if _attack_lean_timer <= 0.0 or _full_body_override_active or _is_warping or _dash_timer > 0.0:
		if _sprite.scale != Vector2.ONE:
			_sprite.scale = Vector2.ONE
		return Vector2.ZERO
	var t: float = clampf(_attack_lean_timer / maxf(_attack_lean_duration, 0.05), 0.0, 1.0)
	var pulse: float = sin(t * PI)
	_sprite.scale = Vector2(1.0 + 0.06 * pulse, 1.0 - 0.05 * pulse)
	return Vector2(roundf(_attack_lean_dir.x * 2.2 * pulse), roundf(_attack_lean_dir.y * 1.4 * pulse))


func begin_full_body_override(anim_name: StringName, initial_phase: float = -1.0) -> bool:
	if _sprite == null or _sprite.sprite_frames == null:
		return false
	if not _sprite.sprite_frames.has_animation(anim_name):
		return false
	_full_body_override_active = true
	_full_body_override_anim = anim_name
	_full_body_override_phase = initial_phase
	_sync_rig_mode_visibility(true)
	_sprite.flip_h = false
	if initial_phase >= 0.0:
		_sprite.animation = anim_name
		_sprite.stop()
		set_full_body_override_phase(initial_phase)
	else:
		_sprite.speed_scale = 1.0
		_sprite.play(anim_name)
	return true


func set_full_body_override_phase(phase_01: float) -> void:
	if not _full_body_override_active or _sprite == null or _sprite.sprite_frames == null:
		return
	_full_body_override_phase = fposmod(phase_01, 1.0)
	if _sprite.animation != _full_body_override_anim:
		_sprite.animation = _full_body_override_anim
	var fc: int = _sprite.sprite_frames.get_frame_count(_full_body_override_anim)
	if fc > 0:
		_sprite.stop()
		_sprite.frame = clampi(int(floor(_full_body_override_phase * float(fc))), 0, fc - 1)
		_sprite.frame_progress = 0.0


func end_full_body_override() -> void:
	if not _full_body_override_active:
		return
	_full_body_override_active = false
	_full_body_override_anim = &""
	_full_body_override_phase = -1.0
	_sync_rig_mode_visibility(true)
	_play_state_animation(_last_move_input_vec.length_squared() > 0.01)


func _vec_to_cardinal(dir_vec: Vector2) -> StringName:
	if absf(dir_vec.x) >= absf(dir_vec.y):
		return &"east" if dir_vec.x >= 0.0 else &"west"
	return &"south" if dir_vec.y >= 0.0 else &"north"


func _set_body_position(pos: Vector2) -> void:
	if _sprite != null:
		_sprite.position = pos


func _sync_rig_mode_visibility(body_visible: bool) -> void:
	if _sprite != null:
		_sprite.visible = body_visible


func _set_body_modulate(col: Color) -> void:
	if _sprite != null:
		_sprite.modulate = col


func _set_body_hit_flash(val: float) -> void:
	if _sprite != null:
		_sprite.set_instance_shader_parameter(&"hit_flash", val)


func _resolve_full_body_action_anim(
	prefix: StringName, dir_card: StringName, move_mode: StringName = &""
) -> StringName:
	if _sprite == null or _sprite.sprite_frames == null:
		return &""
	var sf: SpriteFrames = _sprite.sprite_frames
	var pfx: String = String(prefix)
	var d_str: String = String(dir_card)
	var cands: Array[StringName] = []
	if move_mode == &"kite":
		cands.append(StringName("kite_%s_%s" % [pfx, d_str]))
		cands.append(StringName("run_%s_%s" % [pfx, d_str]))
	elif move_mode == &"run":
		cands.append(StringName("run_%s_%s" % [pfx, d_str]))
	cands.append(StringName("%s_%s" % [pfx, d_str]))
	cands.append(prefix)
	for cand: StringName in cands:
		if sf.has_animation(cand):
			return cand
	return &""


func _refresh_4dir_sprite_metrics() -> void:
	_is_4dir_sprite = false
	_sprite_base_y = SPRITE_BASE_Y
	_hand_cast_height_y = HAND_CAST_HEIGHT_Y_64
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var sf: SpriteFrames = _sprite.sprite_frames
	_is_4dir_sprite = sf.has_animation(&"idle_south") and sf.has_animation(&"walk_south")
	var sample_anim: StringName = &"idle_south" if _is_4dir_sprite else (&"idle" if sf.has_animation(&"idle") else &"")
	var is_96_sprite: bool = false
	if sample_anim != &"" and sf.get_frame_count(sample_anim) > 0:
		var tex: Texture2D = sf.get_frame_texture(sample_anim, 0)
		if tex != null and tex.get_height() >= 92:
			is_96_sprite = true
			_sprite_base_y = SPRITE_BASE_Y_96
			_hand_cast_height_y = HAND_CAST_HEIGHT_Y_96
	_set_body_position(Vector2(0.0, _sprite_base_y))
	if _body_center != null:
		_body_center.position = Vector2(0.0, BODY_CENTER_Y_96 if is_96_sprite else BODY_CENTER_Y_64)
	if _hp_bar_bg != null:
		var bar_top: float = HP_BAR_TOP_96 if is_96_sprite else HP_BAR_TOP_64
		_hp_bar_bg.offset_top = bar_top
		_hp_bar_bg.offset_bottom = bar_top + HP_BAR_HEIGHT
	if _is_4dir_sprite:
		_sprite.flip_h = false
	_sync_weapon_anchor_for_dir(get_facing_vector())


func is_4dir_animated() -> bool:
	return _is_4dir_sprite


func get_facing_cardinal() -> StringName:
	return facing_cardinal


func set_facing_cardinal_name(dir_name: StringName) -> void:
	var key: String = String(dir_name).strip_edges().to_lower()
	var vec: Vector2 = Vector2.ZERO
	if key == "north" or key == "n":
		vec = Vector2(0.0, -1.0)
	elif key == "south" or key == "s":
		vec = Vector2(0.0, 1.0)
	elif key == "east" or key == "e":
		vec = Vector2(1.0, 0.0)
	elif key == "west" or key == "w":
		vec = Vector2(-1.0, 0.0)
	if vec == Vector2.ZERO:
		return
	set_facing_cardinal(vec)
	_play_state_animation(false)


func set_facing_cardinal(dir_vec: Vector2) -> void:
	if dir_vec.length_squared() < 0.0025:
		return
	if absf(dir_vec.x) >= absf(dir_vec.y):
		facing_cardinal = &"east" if dir_vec.x >= 0.0 else &"west"
	else:
		facing_cardinal = &"south" if dir_vec.y >= 0.0 else &"north"
	if absf(dir_vec.x) > 0.05:
		_apply_facing(1.0 if dir_vec.x > 0.0 else -1.0)
	elif _is_4dir_sprite and _sprite != null:
		_sprite.flip_h = false
	_sync_weapon_anchor_for_dir(get_facing_vector())
	if _cast_anim_timer > 0.0 and _dash_timer <= 0.0 and not _is_warping:
		_sync_cast_animation_direction()


func _resolve_cast_anim_name() -> StringName:
	if _sprite != null and _sprite.sprite_frames != null:
		var sf: SpriteFrames = _sprite.sprite_frames
		var pfx: String = String(_cast_anim_prefix) if _cast_anim_prefix != &"" else "cast"
		if _is_4dir_sprite:
			var pref_anim: StringName = StringName("%s_%s" % [pfx, String(facing_cardinal)])
			if sf.has_animation(pref_anim):
				return pref_anim
			var dir_anim: StringName = StringName("cast_%s" % String(facing_cardinal))
			if sf.has_animation(dir_anim):
				return dir_anim
		if sf.has_animation(_cast_anim_prefix):
			return _cast_anim_prefix
		if sf.has_animation(&"cast"):
			return &"cast"
	return &""


func _sync_cast_animation_direction() -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var cast_anim: StringName = _resolve_cast_anim_name()
	if cast_anim == &"":
		return
	if _is_4dir_sprite:
		_sprite.flip_h = false
	if _sprite.animation != cast_anim:
		var cur_s: String = String(_sprite.animation)
		var preserve: bool = cur_s.begins_with("cast") or cur_s.begins_with("guard") or cur_s.begins_with("skill")
		var prev_frame: int = _sprite.frame
		var prev_prog: float = _sprite.frame_progress
		_sprite.play(cast_anim)
		if preserve:
			var max_f: int = maxi(0, _sprite.sprite_frames.get_frame_count(cast_anim) - 1)
			_sprite.frame = clampi(prev_frame, 0, max_f)
			_sprite.frame_progress = prev_prog


func trigger_cast_animation(duration_sec: float = 0.48, anim_prefix: StringName = &"cast") -> void:
	# Non-blocking skill-release animation: plays 4-dir cast/guard/skill clip while preserving movement.
	if _health != null and _health.is_dead:
		return
	# Do not downgrade an active guard or skill animation to generic primary cast
	if _cast_anim_timer > 0.0 and anim_prefix == &"cast" and _cast_anim_prefix != &"cast":
		return
	_cast_anim_prefix = anim_prefix
	var cast_anim: StringName = _resolve_cast_anim_name()
	if cast_anim == &"":
		return
	_cast_anim_timer = maxf(_cast_anim_timer, maxf(0.12, duration_sec))
	if _sprite != null and _sprite.sprite_frames != null:
		if _is_4dir_sprite:
			_sprite.flip_h = false
		_sprite.play(cast_anim)
		_sprite.frame = 0
		_sprite.frame_progress = 0.0


func is_casting_animation() -> bool:
	return _cast_anim_timer > 0.0


func _resolve_anim_name(is_walking: bool) -> StringName:
	if _sprite != null and _sprite.sprite_frames != null:
		var sf: SpriteFrames = _sprite.sprite_frames
		var base: String = "walk" if is_walking else "idle"
		var st: String = String(_weapon_stance)
		if _is_4dir_sprite:
			if st != "" and st != "unarmed":
				var stance_anim: StringName = StringName("%s_%s_%s" % [st, base, String(facing_cardinal)])
				if sf.has_animation(stance_anim):
					return stance_anim
			var dir_anim: StringName = StringName("%s_%s" % [base, String(facing_cardinal)])
			if sf.has_animation(dir_anim):
				return dir_anim
		var fallback: StringName = &"walk" if is_walking else &"idle"
		if sf.has_animation(fallback):
			return fallback
	return &"walk" if is_walking else &"idle"


func _play_state_animation(is_walking: bool) -> void:
	if _full_body_override_active:
		if _full_body_override_phase < 0.0 and _sprite != null and _full_body_override_anim != &"":
			if _sprite.animation != _full_body_override_anim or not _sprite.is_playing():
				_sprite.play(_full_body_override_anim)
		return
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if (
		not _is_warping
		and _dash_timer <= 0.0
		and _upper_action_timer > 0.0
		and _upper_action_anim_prefix != &""
	):
		var full_act_a: StringName = (
			_upper_action_resolved_full
			if _upper_action_resolved_full != &"" and _sprite.sprite_frames.has_animation(_upper_action_resolved_full)
			else _resolve_full_body_action_anim(_upper_action_anim_prefix, _upper_facing_cardinal, &"run" if is_walking else &"")
		)
		if full_act_a != &"":
			var fc_a: int = maxi(1, _sprite.sprite_frames.get_frame_count(full_act_a))
			var fps_a: float = maxf(1.0, _sprite.sprite_frames.get_animation_speed(full_act_a))
			_sprite.flip_h = _upper_action_flip_h
			_sprite.speed_scale = clampf((float(fc_a) / fps_a) / maxf(_upper_action_duration, 0.10), 0.65, 2.80)
			if _sprite.animation != full_act_a:
				_sprite.play(full_act_a)
			return
	var base_spd: float = character_data.base_move_speed if character_data != null else 140.0
	var drive_spd: float = _actual_move_speed_px if _actual_move_speed_px > 8.0 else _get_move_speed()
	_sprite.speed_scale = clampf(drive_spd / maxf(base_spd, 60.0), 0.55, 1.60) if is_walking else 1.0
	if (
		_cast_anim_timer > 0.0
		and _dash_timer <= 0.0
		and not _is_warping
		and not movement_locked
		and (_health == null or not _health.is_dead)
	):
		var cast_anim: StringName = _resolve_cast_anim_name()
		if cast_anim != &"":
			_sync_cast_animation_direction()
			return
	var target_anim: StringName = _resolve_anim_name(is_walking)
	if _is_4dir_sprite:
		_sprite.flip_h = false
	if _sprite.sprite_frames.has_animation(target_anim) and (_sprite.animation != target_anim or not _sprite.is_playing()):
		var restore_phase: bool = _has_saved_walk_phase and is_walking
		_sprite.play(target_anim)
		if restore_phase:
			var w_fc: int = maxi(1, _sprite.sprite_frames.get_frame_count(target_anim))
			_sprite.frame = (_saved_walk_frame + 1) % w_fc
			_sprite.frame_progress = _saved_walk_progress
			_has_saved_walk_phase = false
		elif not is_walking:
			_has_saved_walk_phase = false


func reload_meta_stats() -> void:
	var preserved_level: int = stats.level
	stats = StatBlock.new()
	stats.level = preserved_level
	reset_hero_passive_runtime()
	_apply_character_visuals()
	stats.configure_from_character(character_data)
	stats.apply_meta_enchants(GameState.meta)
	refresh_hero_passive_modifiers(false)
	if _health != null:
		_health.reset(stats.get_max_hp(), stats.get_max_shield())
		_sync_bar_trails_immediate()
		_update_overhead_bar()


func reset_hero_passive_runtime() -> void:
	yao_focus_stacks = 0
	_yao_hit_accum = 0
	_yao_shard_accum = 0
	_yao_focus_idle_timer = 0.0
	_yao_focus_decay_accum = 0.0
	yao_lockon_timer = 0.0
	_yao_compass_fx_timer = 0.0
	yao_agile_timer = 0.0
	overload_timer = 0.0
	aland_kill_count = 0
	aland_guard_timer = 0.0
	aland_guard_parried = false
	_aland_aegis_fx_timer = 0.0
	beryl_heal_accum = 0.0
	beryl_hot_timer = 0.0
	beryl_hot_rate_per_sec = 0.0
	beryl_sanctuary_buff_timer = 0.0
	_beryl_aura_fx_timer = 0.0
	_beryl_heal_ring_cd = 0.0
	shuoxing_crit_count = 0
	shuoxing_beam_shot_counter = 0
	shuoxing_empowered_ready = false
	_sync_hero_vfx_layers()


func _load_hero_vfx_frames(res_path: String) -> SpriteFrames:
	if _hero_vfx_frames_cache.has(res_path):
		return _hero_vfx_frames_cache[res_path] as SpriteFrames
	if ResourceLoader.exists(res_path):
		var sf: SpriteFrames = load(res_path) as SpriteFrames
		_hero_vfx_frames_cache[res_path] = sf
		return sf
	return null


func refresh_hero_passive_modifiers(sync_vitals: bool = true) -> void:
	if stats == null:
		return
	stats.remove_modifiers_by_source(&"hero_passive")
	var cid: StringName = get_character_id()
	match cid:
		&"yao":
			# ADC「寻星校准」: 10 stacks (+2% atk_spd, +1.5% move_spd each) + per-level (+1.5% atk, +1% crit)
			if yao_focus_stacks > 0:
				stats.add_scoped_modifier(&"hero_passive", &"attack_speed", StatRegistry.StageOp.ADD_PCT, float(yao_focus_stacks) * 0.02)
				stats.add_scoped_modifier(&"hero_passive", &"move_speed", StatRegistry.StageOp.ADD_PCT, float(yao_focus_stacks) * 0.015)
			var lvl_bonus: int = maxi(0, stats.level - 1)
			if lvl_bonus > 0:
				stats.add_scoped_modifier(&"hero_passive", &"attack", StatRegistry.StageOp.ADD_PCT, float(lvl_bonus) * 0.015)
				stats.add_scoped_modifier(&"hero_passive", &"crit_chance", StatRegistry.StageOp.FLAT, float(lvl_bonus) * 0.01)
			if yao_agile_timer > 0.0:
				stats.add_scoped_modifier(&"hero_passive", &"move_speed", StatRegistry.StageOp.ADD_PCT, 0.25)
			if overload_timer > 0.0:
				stats.add_scoped_modifier(&"hero_passive", &"pickup_radius", StatRegistry.StageOp.ADD_PCT, 1.0)
		&"aland":
			# Tank「重甲镇潮」: every 25 kills -> +1 armor & +4 max_hp; Q adds +50% armor/+35% area/+20% move_spd;
			# every 1 armor -> +1.5% area & +0.6 base atk
			var kill_stacks: int = int(floorf(float(aland_kill_count) / 25.0))
			if kill_stacks > 0:
				stats.add_scoped_modifier(&"hero_passive", &"armor", StatRegistry.StageOp.FLAT, float(kill_stacks))
				stats.add_scoped_modifier(&"hero_passive", &"max_hp", StatRegistry.StageOp.FLAT, float(kill_stacks) * 4.0)
			if overload_timer > 0.0:
				stats.add_scoped_modifier(&"hero_passive", &"armor", StatRegistry.StageOp.ADD_PCT, 0.50)
				stats.add_scoped_modifier(&"hero_passive", &"skill_area", StatRegistry.StageOp.ADD_PCT, 0.25)
				stats.add_scoped_modifier(&"hero_passive", &"move_speed", StatRegistry.StageOp.ADD_PCT, 0.25)
			var eff_armor: float = maxf(0.0, stats.get_armor())
			if eff_armor > 0.0:
				stats.add_scoped_modifier(&"hero_passive", &"skill_area", StatRegistry.StageOp.ADD_PCT, eff_armor * 0.015)
				stats.add_scoped_modifier(&"hero_passive", &"attack", StatRegistry.StageOp.FLAT, eff_armor * 0.6)
		&"beryl":
			# Combat Support「星露调和」: every 100 healed or 2 levels -> +0.3/s regen & +5 max_hp;
			# every 1/s regen -> +3% skill_area & +4% attack; while shielded -> +10% cdr;
			# inside Sanctuary Spring -> +20% atk_spd & +20% move_speed
			var growth_stacks: int = int(floor(beryl_heal_accum / 100.0)) + int(floorf(float(maxi(0, stats.level - 1)) / 2.0))
			if growth_stacks > 0:
				stats.add_scoped_modifier(&"hero_passive", &"hp_regen", StatRegistry.StageOp.FLAT, float(growth_stacks) * 0.3)
				stats.add_scoped_modifier(&"hero_passive", &"max_hp", StatRegistry.StageOp.FLAT, float(growth_stacks) * 5.0)
			var eff_regen: float = maxf(0.0, stats.get_hp_regen())
			if eff_regen > 0.0:
				stats.add_scoped_modifier(&"hero_passive", &"skill_area", StatRegistry.StageOp.ADD_PCT, eff_regen * 0.03)
				stats.add_scoped_modifier(&"hero_passive", &"attack", StatRegistry.StageOp.ADD_PCT, eff_regen * 0.04)
			stats.add_scoped_modifier(&"hero_passive", &"cdr", StatRegistry.StageOp.FLAT, 0.10, PackedInt64Array(), &"while_shielded")
			if beryl_sanctuary_buff_timer > 0.0:
				stats.add_scoped_modifier(&"hero_passive", &"attack_speed", StatRegistry.StageOp.ADD_PCT, 0.20)
				stats.add_scoped_modifier(&"hero_passive", &"move_speed", StatRegistry.StageOp.ADD_PCT, 0.20)
		&"shuoxing":
			# High-Burst Mage「奥术折爆」: every 25 crits -> +2% crit_dmg & +1% cdr (max 20 stacks);
			# during Q「浑天星阵」 -> +35% crit_chance (feeds straight into 1:2.5 overflow!)
			var crit_stacks: int = mini(20, int(floorf(float(shuoxing_crit_count) / 25.0)))
			if crit_stacks > 0:
				stats.add_scoped_modifier(&"hero_passive", &"crit_damage", StatRegistry.StageOp.FLAT, float(crit_stacks) * 0.02)
				stats.add_scoped_modifier(&"hero_passive", &"cdr", StatRegistry.StageOp.FLAT, float(crit_stacks) * 0.01)
			if overload_timer > 0.0:
				stats.add_scoped_modifier(&"hero_passive", &"crit_chance", StatRegistry.StageOp.FLAT, 0.35)
	if sync_vitals and _health != null:
		refresh_stats_and_vitals(true)


func notify_combat_hit(weapon_id: StringName, is_crit: bool) -> void:
	var cid: StringName = get_character_id()
	if cid == &"yao" and weapon_id == &"w01_firefly_bolt":
		_yao_focus_idle_timer = 3.0
		_yao_focus_decay_accum = 0.0
		_yao_hit_accum += 1
		if _yao_hit_accum >= 12:
			_yao_hit_accum -= 12
			if yao_focus_stacks < 10:
				yao_focus_stacks += 1
				refresh_hero_passive_modifiers(false)
	elif cid == &"shuoxing" and is_crit:
		var prev_stacks: int = mini(20, int(floorf(float(shuoxing_crit_count) / 25.0)))
		shuoxing_crit_count += 1
		var new_stacks: int = mini(20, int(floorf(float(shuoxing_crit_count) / 25.0)))
		if new_stacks > prev_stacks:
			refresh_hero_passive_modifiers(false)


func notify_enemy_killed() -> void:
	if get_character_id() == &"aland":
		var prev_stacks: int = int(floorf(float(aland_kill_count) / 25.0))
		aland_kill_count += 1
		if int(floorf(float(aland_kill_count) / 25.0)) > prev_stacks:
			refresh_hero_passive_modifiers(true)


func consume_shuoxing_beam_empower() -> bool:
	if get_character_id() != &"shuoxing":
		return false
	shuoxing_beam_shot_counter += 1
	if shuoxing_empowered_ready:
		shuoxing_empowered_ready = false
		return true
	return (shuoxing_beam_shot_counter % 3) == 0


func is_yao_lockon_active() -> bool:
	return get_character_id() == &"yao" and _yao_compass_fx_timer > 0.0


func _sync_hero_vfx_layers() -> void:
	var cid: StringName = get_character_id()
	if _hero_ground_aura_fx != null:
		var want_ground: bool = (
			(cid == &"yao" and _yao_compass_fx_timer > 0.0)
			or (cid == &"beryl" and _beryl_aura_fx_timer > 0.0)
		)
		if not want_ground:
			if _hero_ground_aura_fx.visible:
				_hero_ground_aura_fx.visible = false
			if _hero_ground_aura_fx.is_playing():
				_hero_ground_aura_fx.stop()
	if _hero_overlay_skill_fx != null:
		var want_overlay: bool = (cid == &"aland" and (aland_guard_timer > 0.0 or _aland_aegis_fx_timer > 0.0))
		if not want_overlay:
			if _hero_overlay_skill_fx.visible:
				_hero_overlay_skill_fx.visible = false
			if _hero_overlay_skill_fx.is_playing():
				_hero_overlay_skill_fx.stop()
	if _sanctuary_heal_particles != null:
		var want_heal_vfx: bool = (beryl_sanctuary_buff_timer > 0.0)
		if _sanctuary_heal_particles.emitting != want_heal_vfx:
			_sanctuary_heal_particles.emitting = want_heal_vfx


func is_aland_guarding() -> bool:
	return get_character_id() == &"aland" and aland_guard_timer > 0.0


func apply_heal_with_overheal(amount: float) -> float:
	if _health == null or _health.is_dead or amount <= 0.0:
		return 0.0
	var hp_gained: float = _health.heal(amount)
	var overflow: float = maxf(0.0, amount - hp_gained)
	var shield_gained: float = 0.0
	if get_character_id() == &"beryl":
		if overflow > 0.01:
			var star_dew_cap: float = maxf(stats.get_max_shield(), _health.max_hp * 0.35)
			shield_gained = _health.add_shield(overflow, true, star_dew_cap)
		var total_restored: float = hp_gained + shield_gained
		if total_restored > 0.0:
			var prev_stacks: int = int(floor(beryl_heal_accum / 100.0))
			beryl_heal_accum += total_restored
			if int(floor(beryl_heal_accum / 100.0)) > prev_stacks:
				refresh_hero_passive_modifiers(true)
	return hp_gained + shield_gained


func grant_beryl_sanctuary_pulse(duration_sec: float = 0.65) -> void:
	if get_character_id() != &"beryl":
		return
	var was_active: bool = beryl_sanctuary_buff_timer > 0.0
	beryl_sanctuary_buff_timer = maxf(beryl_sanctuary_buff_timer, duration_sec)
	if not was_active:
		refresh_hero_passive_modifiers(false)
	if _sanctuary_heal_particles != null and not _sanctuary_heal_particles.emitting:
		_sanctuary_heal_particles.emitting = true
	if _beryl_heal_ring_cd <= 0.0:
		_beryl_heal_ring_cd = 0.80
		play_empower_absorb_feedback(Color(0.36, 1.0, 0.62, 1.0))


func refresh_stats_and_vitals(heal_delta: bool = true) -> void:
	refresh_hero_passive_modifiers(false)
	var prev_max_hp: float = _health.max_hp
	var new_max_hp: float = stats.get_max_hp()
	var new_max_shield: float = stats.get_max_shield()
	if get_character_id() == &"beryl":
		new_max_shield = maxf(new_max_shield, new_max_hp * 0.35)
	_health.max_hp = new_max_hp
	_health.max_shield = new_max_shield
	if heal_delta and new_max_hp > prev_max_hp:
		_health.heal(new_max_hp - prev_max_hp)
	_update_overhead_bar()
	EventBus.player_health_changed.emit(_health.current_hp, _health.max_hp, _health.current_shield)


func add_stardust(raw_amount: int, min_packets: int = 1) -> bool:
	var floor_xp: int = maxi(1, min_packets)
	var scaled: int = maxi(
		floor_xp, int(round(float(raw_amount) * stats.get_shard_xp_mult() * midnight_xp_mult))
	)
	if tutorial_xp_cap_enabled:
		current_xp = mini(current_xp + scaled, maxi(0, xp_to_next_level - 1))
		xp_changed.emit(current_xp, xp_to_next_level, level)
		return false
	current_xp += scaled
	# Per-character Tri-Star Ring charging passive (Yao default 1.2x)
	var charge_mult: float = (
		character_data.charge_passive_mult
		if character_data != null
		else PlayerBalance.YAO_CHARGE_PASSIVE_MULT
	)
	add_energy(float(scaled) * PlayerBalance.STARDUST_TO_ENERGY_BASE * charge_mult)
	# Yao ADC passive「寻星校准」: every 8 XP shards picked up grants +1 focus stack (max 10)
	if get_character_id() == &"yao":
		_yao_focus_idle_timer = 3.0
		_yao_focus_decay_accum = 0.0
		_yao_shard_accum += maxi(1, min_packets)
		var gained_any: bool = false
		while _yao_shard_accum >= 8:
			_yao_shard_accum -= 8
			if yao_focus_stacks < 10:
				yao_focus_stacks += 1
				gained_any = true
		if gained_any:
			refresh_hero_passive_modifiers(false)
	var leveled: bool = false
	while current_xp >= xp_to_next_level:
		current_xp -= xp_to_next_level
		level += 1
		stats.level = level
		xp_to_next_level = int(round(
			PlayerBalance.XP_BASE
			+ float(level - 1) * PlayerBalance.XP_LINEAR
			+ float(level - 1) * float(level - 1) * PlayerBalance.XP_QUAD
		))
		refresh_stats_and_vitals(true)
		leveled = true
		GameState.run["level"] = level
		EventBus.player_leveled_up.emit(level)
	xp_changed.emit(current_xp, xp_to_next_level, level)
	return leveled


func configure_assist(new_assist_id: StringName, bond_lv: int) -> void:
	assist_id = new_assist_id
	assist_bond_level = clampi(bond_lv, 0, 5)
	assist_resonance = 0.0
	assist_cooldown = 0.0
	assist_damage_reduction = AssistDirector.apply_lv2_passive_aura(
		stats, assist_id, assist_bond_level
	)
	assist_changed.emit(
		assist_resonance,
		AssistDirector.get_assist_resonance_cost(assist_bond_level),
		assist_cooldown,
		assist_id
	)


func add_assist_resonance(amount: float) -> void:
	if hub_mode or assist_id == &"" or assist_disabled or amount <= 0.0:
		return
	assist_resonance = clampf(assist_resonance + amount, 0.0, AssistDirector.RESONANCE_MAX)
	assist_changed.emit(
		assist_resonance,
		AssistDirector.get_assist_resonance_cost(assist_bond_level),
		assist_cooldown,
		assist_id
	)


func try_trigger_assist() -> bool:
	if hub_mode or assist_id == &"" or assist_disabled or _health.is_dead:
		return false
	var req_cost: float = AssistDirector.get_assist_resonance_cost(assist_bond_level)
	if assist_cooldown > 0.0 or assist_resonance < req_cost:
		return false
	assist_resonance = maxf(0.0, assist_resonance - req_cost)
	assist_cooldown = AssistDirector.get_assist_cooldown_sec(assist_bond_level)
	trigger_cast_animation(0.32)
	assist_triggered.emit(assist_id, assist_bond_level)
	assist_changed.emit(assist_resonance, req_cost, assist_cooldown, assist_id)
	return true


func get_character_id() -> StringName:
	return character_data.character_id if character_data != null else &"yao"


func add_energy(raw_amount: float, bypass_overload_lock: bool = false) -> void:
	# Anti-infinite-Q contract: natural energy gain is locked while Q Overload is active
	if overload_timer > 0.0 and not bypass_overload_lock:
		return
	var prev_energy: float = current_energy
	var gain: float = raw_amount if bypass_overload_lock else (raw_amount * stats.get_charge_rate())
	current_energy = clampf(current_energy + gain, 0.0, MAX_ENERGY_BARS)
	if is_equal_approx(current_energy, prev_energy):
		return
	# Wuzhong passive「月鸣护壁」: crossing a full star-ring bar condenses +10 shield
	if (
		not hub_mode
		and get_character_id() == &"wuzhong"
		and int(floor(current_energy)) > int(floor(prev_energy))
		and _health != null
	):
		_health.add_shield(10.0)
		_update_overhead_bar()
		play_empower_absorb_feedback(Color(0.68, 0.92, 1.0, 1.0))
	energy_changed.emit(current_energy, MAX_ENERGY_BARS)
	EventBus.player_energy_changed.emit(current_energy, MAX_ENERGY_BARS)


func apply_external_pull(vel: Vector2, duration: float = 0.14) -> void:
	if _dash_timer > 0.0 or _health.is_dead:
		return
	_external_pull_vel = vel
	_external_pull_timer = maxf(_external_pull_timer, duration)


func apply_external_tether_pull(
	anchor_pos: Vector2, pull_speed: float, duration: float = 0.25
) -> void:
	if _dash_timer > 0.0 or _health.is_dead:
		return
	_tether_anchor_pos = anchor_pos
	_tether_pull_speed = minf(pull_speed, 130.0)
	_tether_timer = maxf(_tether_timer, duration)


func break_tether() -> void:
	_tether_timer = 0.0
	_tether_pull_speed = 0.0
	_external_pull_timer = 0.0
	_external_pull_vel = Vector2.ZERO


func apply_terrain_slow(pct: float, duration: float = 0.35) -> void:
	_terrain_slow_pct = clampf(maxf(_terrain_slow_pct, pct), 0.0, 0.35)
	_terrain_slow_timer = maxf(_terrain_slow_timer, duration)


func apply_light_suppression(mult: float, duration: float = 0.45) -> void:
	_light_suppress_mult = clampf(minf(_light_suppress_mult, mult), 0.55, 1.0)
	_light_suppress_timer = maxf(_light_suppress_timer, duration)


func try_sap_energy(amount: float = MonsterBalance.PLAYER_ENERGY_SAP_AMOUNT) -> bool:
	if _dash_timer > 0.0 or _health.is_dead or _energy_sap_icd_timer > 0.0:
		return false
	_energy_sap_icd_timer = MonsterBalance.PLAYER_ENERGY_SAP_GLOBAL_ICD_SEC
	if current_energy <= 0.0:
		return false
	_consume_energy(maxf(0.0, amount))
	return true


func is_dashing() -> bool:
	return _dash_timer > 0.0


func heal_percent(pct: float) -> void:
	apply_heal_with_overheal(_health.max_hp * clampf(pct * midnight_sustain_mult, 0.0, 1.0))
	_update_overhead_bar()


func apply_sanctuary_monolith_tick(delta: float) -> void:
	if _health == null or _health.is_dead:
		return
	# M-03 Steadfast Monolith: reset out-of-combat, 2.0x shield regen, 3% MaxHP/s heal, +0.18 energy/s
	_time_since_damage = maxf(_time_since_damage, PlayerBalance.SHIELD_REGEN_DELAY_SEC)
	var heal_amt: float = (
		_health.max_hp * StageBalance.M03_MONOLITH_HEAL_PCT_PER_SEC * midnight_sustain_mult * delta
	)
	if heal_amt > 0.0 and _health.current_hp < _health.max_hp:
		_health.heal(heal_amt)
	if stats.get_max_shield() > 0.0 and _health.current_shield < stats.get_max_shield():
		var base_sh_rate: float = maxf(
			PlayerBalance.SHIELD_REGEN_MIN_PER_SEC,
			stats.get_max_shield() * PlayerBalance.SHIELD_REGEN_PCT_PER_SEC
		) * midnight_sustain_mult
		var bonus_mult: float = maxf(0.0, StageBalance.M03_MONOLITH_SHIELD_REGEN_MULT - 1.0)
		_health.add_shield(base_sh_rate * bonus_mult * delta)
	var e_gain: float = StageBalance.M03_MONOLITH_ENERGY_PER_SEC * delta
	if e_gain > 0.0 and current_energy < MAX_ENERGY_BARS:
		current_energy = clampf(current_energy + e_gain, 0.0, MAX_ENERGY_BARS)
		energy_changed.emit(current_energy, MAX_ENERGY_BARS)
		EventBus.player_energy_changed.emit(current_energy, MAX_ENERGY_BARS)
	_update_overhead_bar()


func set_camera_limits(left_px: int, top_px: int, right_px: int, bottom_px: int) -> void:
	if _camera == null:
		return
	_camera.limit_left = left_px
	_camera.limit_top = top_px
	_camera.limit_right = right_px
	_camera.limit_bottom = bottom_px


func set_camera_offset(offset: Vector2) -> void:
	if _camera != null:
		_camera.offset = offset


func teleport_to(world_pos: Vector2, snap_camera: bool = true) -> void:
	global_position = world_pos
	reset_physics_interpolation()
	if snap_camera and _camera != null:
		_camera.reset_smoothing()
		_camera.force_update_scroll()


func get_body_center_global() -> Vector2:
	return _body_center.global_position


func get_facing_vector() -> Vector2:
	if _is_4dir_sprite:
		match facing_cardinal:
			&"east":
				return Vector2.RIGHT
			&"west":
				return Vector2.LEFT
			&"north":
				return Vector2.UP
			_:
				return Vector2.DOWN
	return Vector2(facing_sign, 0.0)


func get_hand_cast_height_y() -> float:
	return _hand_cast_height_y


func get_hand_cast_center_global() -> Vector2:
	return global_position + Vector2(0.0, _hand_cast_height_y)


func get_hand_cast_origin_global(aim_dir: Vector2 = Vector2.ZERO) -> Vector2:
	# Ranged cast point: orbits around 3/5 character height in the 2.5D combat ellipse along aim_dir.
	var dir: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.0001 else get_facing_vector()
	return get_hand_cast_center_global() + Vector2(dir.x * HAND_CAST_ORBIT_RX, dir.y * HAND_CAST_ORBIT_RY)


func _sync_weapon_anchor_for_dir(dir: Vector2) -> void:
	if _weapon_anchor == null:
		return
	var d: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.DOWN
	_weapon_anchor.position = Vector2(
		d.x * HAND_CAST_ORBIT_RX,
		_hand_cast_height_y + d.y * HAND_CAST_ORBIT_RY
	)


func get_weapon_anchor_global() -> Vector2:
	return _weapon_anchor.global_position


func get_light_radius() -> float:
	var base_r: float = stats.get_light_radius() + _empower_light_boost
	if _light_suppress_timer > 0.0:
		return maxf(135.0, base_r * _light_suppress_mult)
	return base_r


func get_world_charge_ring_global() -> Vector2:
	if _charge_gauge_pivot != null:
		return _charge_gauge_pivot.global_position
	return global_position + Vector2(0.0, -74.0)


func set_world_charge_ring(active: bool, progress: float, imploding: float = 0.0) -> void:
	if _charge_gauge_pivot == null or _charge_ring == null:
		return
	_charge_gauge_pivot.visible = active
	if not active:
		return
	var p: float = clampf(progress, 0.0, 1.0)
	var imp: float = clampf(imploding, 0.0, 1.0)
	var ring_scale: float = maxf(0.18, 1.0 - imp * 0.72)
	_charge_gauge_pivot.scale = Vector2(ring_scale, ring_scale)
	var mat: ShaderMaterial = _charge_ring.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("fill_ratio", p)
		mat.set_shader_parameter("pulse_time", float(Time.get_ticks_msec()) * 0.001)


func play_empower_absorb_feedback(tint: Color = Color(1.0, 0.94, 0.62, 1.0)) -> void:
	# Pure positive empowerment VFX (ascending golden dotted RPG buff ring + hand compass flare + light
	# breath; NEVER hurt white-flash or knockback!)
	_empower_ring_timer = _empower_ring_duration
	_compass_flare_timer = 0.28
	_empower_light_boost = minf(40.0, _empower_light_boost + 14.0)
	if _empower_ring_pivot != null and _empower_ring != null:
		_empower_ring_pivot.visible = true
		_empower_ring_pivot.position = Vector2(0.0, 2.0)
		var emat: ShaderMaterial = _empower_ring.material as ShaderMaterial
		if emat != null:
			emat.set_shader_parameter("ring_tint", Color(tint.r, tint.g, tint.b, 1.0))
	if _compass_flare != null:
		_compass_flare.visible = true
		_compass_flare.modulate = Color(tint.r, tint.g, tint.b, 0.98)
	if _empower_particles != null:
		_empower_particles.color = Color(tint.r, tint.g, tint.b, 0.95)
		_empower_particles.restart()
		_empower_particles.emitting = true


func grant_brief_invulnerability(duration: float) -> void:
	_brief_invuln_timer = maxf(_brief_invuln_timer, duration)
	if _hurtbox != null:
		_hurtbox.set_forced_invulnerable(true)


func play_level_up_celebration(new_level: int) -> void:
	# Foot-plane-originating ascension light wave + gilded winged crest emblem + compact "LV.X"
	grant_brief_invulnerability(PlayerBalance.LEVEL_UP_BRIEF_INVULN_SEC)
	play_empower_absorb_feedback(Color(1.0, 0.94, 0.56, 1.0))
	_empower_light_boost = maxf(_empower_light_boost, 54.0)
	_level_up_fx_timer = _level_up_fx_duration
	if _level_up_pillar != null:
		_level_up_pillar.visible = true
		var pmat: ShaderMaterial = _level_up_pillar.material as ShaderMaterial
		if pmat != null:
			pmat.set_shader_parameter("progress", 0.0)
	if _level_up_crest != null:
		_level_up_crest.visible = true
		_level_up_crest.position = Vector2(0.0, -74.0)
		_level_up_crest.scale = Vector2(0.65, 0.85)
		_level_up_crest.modulate = Color(1.0, 1.0, 1.0, 1.0)
	if _level_up_crest_fx != null:
		var cmat: ShaderMaterial = _level_up_crest_fx.material as ShaderMaterial
		if cmat != null:
			cmat.set_shader_parameter("progress", 0.0)
	if _level_up_text != null:
		_level_up_text.text = "LV.%d" % new_level


func get_health_component() -> HealthComponent:
	return _health


func _tick_combat_timers(delta: float) -> void:
	_time_since_damage += delta
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)

	if _brief_invuln_timer > 0.0:
		_brief_invuln_timer = maxf(0.0, _brief_invuln_timer - delta)
		if _brief_invuln_timer <= 0.0 and _dash_timer <= 0.0:
			_hurtbox.set_forced_invulnerable(false)

	if _empower_ring_timer > 0.0:
		_empower_ring_timer = maxf(0.0, _empower_ring_timer - delta)
		var rp: float = 1.0 - (_empower_ring_timer / maxf(_empower_ring_duration, 0.05))
		if _empower_ring_pivot != null and _empower_ring != null:
			# Rise cleanly starting from exact ground foot plane (y=+2) upward past head (y=-52)
			_empower_ring_pivot.position = Vector2(0.0, round(lerpf(2.0, -52.0, rp)))
			var env: float = sin(rp * PI)
			_empower_ring.modulate.a = clampf(env * 1.15, 0.0, 1.0)
			var emat: ShaderMaterial = _empower_ring.material as ShaderMaterial
			if emat != null:
				emat.set_shader_parameter("phase", rp * 3.0)
			if _empower_ring_timer <= 0.0:
				_empower_ring_pivot.visible = false

	if _compass_flare_timer > 0.0:
		_compass_flare_timer = maxf(0.0, _compass_flare_timer - delta)
		if _compass_flare != null:
			var fp: float = clampf(_compass_flare_timer / 0.24, 0.0, 1.0)
			var f_scale: float = 1.1 + 1.4 * fp
			_compass_flare.scale = Vector2(f_scale, f_scale)
			_compass_flare.modulate.a = fp
			if _compass_flare_timer <= 0.0:
				_compass_flare.visible = false

	if _empower_light_boost > 0.0:
		_empower_light_boost = maxf(0.0, _empower_light_boost - delta * 24.0)

	if _level_up_fx_timer > 0.0:
		_level_up_fx_timer = maxf(0.0, _level_up_fx_timer - delta)
		var lp: float = 1.0 - (_level_up_fx_timer / maxf(_level_up_fx_duration, 0.05))
		if _level_up_pillar != null:
			var p_prog: float = clampf(lp / 0.78, 0.0, 1.0)
			_level_up_pillar.visible = p_prog < 1.0
			var pmat: ShaderMaterial = _level_up_pillar.material as ShaderMaterial
			if pmat != null:
				pmat.set_shader_parameter("progress", p_prog)
		if _level_up_crest != null:
			var sx: float = 1.0
			var sy: float = 1.0
			if lp < 0.18:
				var u: float = lp / 0.18
				sx = lerpf(0.45, 1.14, u)
				sy = lerpf(0.85, 1.08, u)
			elif lp < 0.34:
				var u2: float = (lp - 0.18) / 0.16
				sx = lerpf(1.14, 1.0, u2)
				sy = lerpf(1.08, 1.0, u2)
			_level_up_crest.scale = Vector2(sx, sy)
			_level_up_crest.position = Vector2(0.0, round(lerpf(-74.0, -90.0, lp)))
			var fade_a: float = clampf((1.0 - lp) / 0.28, 0.0, 1.0) if lp > 0.72 else 1.0
			_level_up_crest.modulate = Color(1.0, 1.0, 1.0, fade_a)
			if _level_up_crest_fx != null:
				var cmat: ShaderMaterial = _level_up_crest_fx.material as ShaderMaterial
				if cmat != null:
					cmat.set_shader_parameter("progress", lp)
			if _level_up_fx_timer <= 0.0:
				_level_up_crest.visible = false
				if _level_up_pillar != null:
					_level_up_pillar.visible = false

	if _overload_retrigger_cd > 0.0:
		_overload_retrigger_cd = maxf(0.0, _overload_retrigger_cd - delta)
	if _external_pull_timer > 0.0:
		_external_pull_timer = maxf(0.0, _external_pull_timer - delta)
		if _external_pull_timer <= 0.0:
			_external_pull_vel = Vector2.ZERO
	if _tether_timer > 0.0:
		_tether_timer = maxf(0.0, _tether_timer - delta)
	if _terrain_slow_timer > 0.0:
		_terrain_slow_timer = maxf(0.0, _terrain_slow_timer - delta)
		if _terrain_slow_timer <= 0.0:
			_terrain_slow_pct = 0.0
	if _light_suppress_timer > 0.0:
		_light_suppress_timer = maxf(0.0, _light_suppress_timer - delta)
		if _light_suppress_timer <= 0.0:
			_light_suppress_mult = 1.0
	if _energy_sap_icd_timer > 0.0:
		_energy_sap_icd_timer = maxf(0.0, _energy_sap_icd_timer - delta)

	if stats != null and _health != null:
		stats.is_shield_active = (_health.current_shield > 0.5)

	if overload_timer > 0.0:
		overload_timer = maxf(0.0, overload_timer - delta)
		if overload_timer <= 0.0:
			stats.overload_attack_speed_mult = 1.0
			stats.overload_light_radius_mult = 1.0
			_overload_retrigger_cd = WickBalance.ACE_A06_OVERLOAD_RETRIGGER_CD_SEC
			refresh_hero_passive_modifiers(false)
			overload_ended.emit()

	_tick_hero_passive_and_skill_timers(delta)

	var regen: float = stats.get_hp_regen() * midnight_sustain_mult
	if regen > 0.0 and (_health.current_hp < _health.max_hp or get_character_id() == &"beryl"):
		apply_heal_with_overheal(regen * delta)

	# Out-of-combat shield regeneration (5s after last hit, scaled by midnight sustain decay)
	if (
		stats.get_max_shield() > 0.0
		and _time_since_damage >= PlayerBalance.SHIELD_REGEN_DELAY_SEC
		and _health.current_shield < stats.get_max_shield()
	):
		var sh_rate: float = maxf(
			PlayerBalance.SHIELD_REGEN_MIN_PER_SEC,
			stats.get_max_shield() * PlayerBalance.SHIELD_REGEN_PCT_PER_SEC
		) * midnight_sustain_mult
		_health.add_shield(sh_rate * delta)


func _consume_energy(amount: float) -> void:
	current_energy = maxf(0.0, current_energy - amount)
	energy_changed.emit(current_energy, MAX_ENERGY_BARS)
	EventBus.player_energy_changed.emit(current_energy, MAX_ENERGY_BARS)


func _tick_hero_passive_and_skill_timers(delta: float) -> void:
	var cid: StringName = get_character_id()
	if cid == &"yao":
		if _yao_compass_fx_timer > 0.0:
			_yao_compass_fx_timer = maxf(0.0, _yao_compass_fx_timer - delta)
			yao_lockon_timer = _yao_compass_fx_timer
		if yao_agile_timer > 0.0:
			yao_agile_timer = maxf(0.0, yao_agile_timer - delta)
			if yao_agile_timer <= 0.0:
				refresh_hero_passive_modifiers(false)
		if yao_focus_stacks > 0 and overload_timer <= 0.0:
			if _yao_focus_idle_timer > 0.0:
				_yao_focus_idle_timer = maxf(0.0, _yao_focus_idle_timer - delta)
			else:
				_yao_focus_decay_accum += delta
				if _yao_focus_decay_accum >= 1.5:
					_yao_focus_decay_accum -= 1.5
					yao_focus_stacks = maxi(0, yao_focus_stacks - 1)
					refresh_hero_passive_modifiers(false)
	elif cid == &"aland":
		if aland_guard_timer > 0.0:
			aland_guard_timer = maxf(0.0, aland_guard_timer - delta)
		if _aland_aegis_fx_timer > 0.0:
			_aland_aegis_fx_timer = maxf(0.0, _aland_aegis_fx_timer - delta)
	elif cid == &"beryl":
		if beryl_hot_timer > 0.0:
			beryl_hot_timer = maxf(0.0, beryl_hot_timer - delta)
			apply_heal_with_overheal(beryl_hot_rate_per_sec * delta * midnight_sustain_mult)
		if beryl_sanctuary_buff_timer > 0.0:
			beryl_sanctuary_buff_timer = maxf(0.0, beryl_sanctuary_buff_timer - delta)
			if beryl_sanctuary_buff_timer <= 0.0:
				refresh_hero_passive_modifiers(false)
		if _beryl_heal_ring_cd > 0.0:
			_beryl_heal_ring_cd = maxf(0.0, _beryl_heal_ring_cd - delta)
		if _beryl_aura_fx_timer > 0.0:
			_beryl_aura_fx_timer = maxf(0.0, _beryl_aura_fx_timer - delta)
	_sync_hero_vfx_layers()


func _play_hero_vfx_layer(target_node: AnimatedSprite2D, res_path: String, tint: Color = Color.WHITE) -> void:
	if target_node == null:
		return
	var sf: SpriteFrames = _load_hero_vfx_frames(res_path)
	if sf != null:
		target_node.sprite_frames = sf
		target_node.modulate = tint
		target_node.visible = true
		target_node.play(&"default")
	else:
		target_node.visible = false


func _activate_overload() -> void:
	_consume_energy(MAX_ENERGY_BARS)
	var cid: StringName = get_character_id()
	var ov_dur: float = (
		character_data.overload_duration_sec
		if character_data != null
		else OVERLOAD_DURATION
	)
	if cid == &"shuoxing":
		ov_dur = 5.0
	overload_timer = ov_dur
	match cid:
		&"yao":
			# ADC Q「耀阳星雨」: full 10 stacks + 1.85x atk_spd + 2x pickup + 0.55s opening compass flash + Solar Star-Rain barrage
			stats.overload_attack_speed_mult = 1.85
			stats.overload_light_radius_mult = 1.45
			yao_focus_stacks = 10
			_yao_focus_idle_timer = ov_dur
			_yao_compass_fx_timer = 0.55
			_play_hero_vfx_layer(_hero_ground_aura_fx, "res://assets/vfx/heroes/yao_compass_lock_frames.tres", Color(1.0, 0.96, 0.78, 0.90))
		&"aland":
			# Tank Q「破渊旋风掷」: 5.0s Hammer-Throw Empowered Battleaxe Whirlwind -> Throw -> 0.5s Charge -> Mega Explosion!
			stats.overload_attack_speed_mult = 1.45
			stats.overload_light_radius_mult = 1.45
			_aland_aegis_fx_timer = 0.0
			if _hero_overlay_skill_fx != null:
				_hero_overlay_skill_fx.stop()
				_hero_overlay_skill_fx.visible = false
			if _health != null:
				var q_sh: float = _health.max_hp * 0.45
				_health.add_shield(q_sh, true, maxf(_health.max_shield, _health.max_hp * 0.65))
		&"beryl":
			stats.overload_attack_speed_mult = 1.0
			stats.overload_light_radius_mult = 1.45
		&"shuoxing":
			stats.overload_attack_speed_mult = 1.15
			stats.overload_light_radius_mult = 1.45
			shuoxing_empowered_ready = true
		_:
			stats.overload_attack_speed_mult = (
				character_data.overload_atk_spd_mult
				if character_data != null
				else PlayerBalance.OVERLOAD_ATTACK_SPEED_MULT
			)
			stats.overload_light_radius_mult = (
				character_data.overload_light_mult
				if character_data != null
				else PlayerBalance.OVERLOAD_LIGHT_RADIUS_MULT
			)
	refresh_hero_passive_modifiers(false)
	play_overload_vfx()
	trigger_cast_animation(0.54, &"guard" if cid == &"aland" else &"skill")
	AudioManager.play_sfx_named("overload", "SFX_Priority", 0.0, 1.0)
	overload_activated.emit(ov_dur)


func play_overload_vfx() -> void:
	if _overload_fx_back != null:
		_overload_fx_back.visible = true
		_overload_fx_back.stop()
		_overload_fx_back.frame = 0
		_overload_fx_back.play(&"behind")
	if _overload_fx_front != null:
		_overload_fx_front.visible = true
		_overload_fx_front.stop()
		_overload_fx_front.frame = 0
		_overload_fx_front.play(&"front")


func _on_overload_fx_back_finished() -> void:
	if _overload_fx_back != null:
		_overload_fx_back.visible = false


func _on_overload_fx_front_finished() -> void:
	if _overload_fx_front != null:
		_overload_fx_front.visible = false


func get_dash_cooldown_remaining() -> float:
	return _dash_cooldown


func _activate_space_skill(input_vec: Vector2) -> void:
	var cid: StringName = get_character_id()
	# Plan A: Universal Star-Leap Blink on Space for ALL 4 heroes + 1 crisp role-flavored bonus!
	_start_dash(input_vec)
	if hub_mode or trial_poise_mode:
		return
	match cid:
		&"yao":
			# ADC「星轨闪烁」: blink + landing stardust magnet & +2 calibration stacks
			yao_focus_stacks = mini(10, yao_focus_stacks + 2)
			_yao_focus_idle_timer = 3.0
			_yao_focus_decay_accum = 0.0
			refresh_hero_passive_modifiers(false)
			trigger_cast_animation(0.32, &"skill")
			play_empower_absorb_feedback(Color(1.0, 0.92, 0.56, 1.0))
			space_skill_activated.emit(cid, _dash_dir, _dash_start_pos, _dash_target_pos)
		&"aland":
			# Tank「重甲冲跃」: blink + 12% max_hp shield + landing knockback shockwave
			if _health != null:
				var dash_sh: float = _health.max_hp * 0.12
				_health.add_shield(dash_sh, true, maxf(_health.max_shield, _health.max_hp * 0.60))
			trigger_cast_animation(0.34, &"cast")
			play_empower_absorb_feedback(Color(1.0, 0.88, 0.44, 1.0))
			space_skill_activated.emit(cid, _dash_dir, _dash_start_pos, _dash_target_pos)
		&"beryl":
			# Support「药雾闪烁」: blink + instant 12% max_hp heal (overheal->shield) + nearby oil-pool detonate
			var inst_heal: float = _health.max_hp * 0.12 if _health != null else 12.0
			apply_heal_with_overheal(inst_heal)
			_beryl_aura_fx_timer = 0.72
			trigger_cast_animation(0.34, &"skill")
			play_empower_absorb_feedback(Color(0.52, 0.98, 0.74, 1.0))
			_play_hero_vfx_layer(_hero_ground_aura_fx, "res://assets/vfx/heroes/beryl_healing_mist_frames.tres", Color(0.62, 1.0, 0.80, 0.92))
			space_skill_activated.emit(cid, _dash_dir, _dash_start_pos, _dash_target_pos)
		&"shuoxing":
			# Mage「星轨闪烁」: blink + guaranteed-crit cutting laser along blink path + prime empowered beam
			shuoxing_empowered_ready = true
			trigger_cast_animation(0.32, &"skill")
			space_skill_activated.emit(cid, _dash_dir, _dash_start_pos, _dash_target_pos)


func try_aland_parry_intercept(attacker_pos: Vector2) -> bool:
	if not is_aland_guarding():
		return false
	aland_guard_parried = true
	aland_guard_timer = 0.0
	if _hero_overlay_skill_fx != null:
		_hero_overlay_skill_fx.visible = false
	grant_brief_invulnerability(0.38)
	add_energy(0.5)
	play_empower_absorb_feedback(Color(1.0, 0.86, 0.34, 1.0))
	trigger_cast_animation(0.36, &"cast")
	AudioManager.play_sfx_named("shield_block", "SFX_Priority", 0.04, 1.5)
	aland_parry_triggered.emit(global_position, attacker_pos)
	return true


func _start_dash(input_vec: Vector2) -> void:
	if input_vec.length_squared() > 0.01:
		_dash_dir = input_vec.normalized()
		_last_move_dir = _dash_dir
	elif _last_move_dir.length_squared() > 0.01:
		_dash_dir = _last_move_dir.normalized()
	else:
		_dash_dir = Vector2(facing_sign, 0.0)
	var dash_dur: float = _get_dash_duration()
	var base_dist: float = _get_dash_distance()
	_dash_start_pos = global_position
	var leap_plan: Dictionary = compute_star_leap_endpoint(_dash_start_pos, _dash_dir, base_dist)
	_dash_target_pos = leap_plan["end_pos"] as Vector2
	_dash_actual_dist = _dash_start_pos.distance_to(_dash_target_pos)
	_dash_wall_clipped = bool(leap_plan["wall_clipped"])
	_dash_wall_normal = leap_plan["wall_normal"] as Vector2
	_dash_wall_hit_pos = leap_plan.get("wall_hit_pos", _dash_target_pos) as Vector2
	_dash_skimmed_ids.clear()
	_dash_total_dur = maxf(
		0.06, dash_dur * clampf(_dash_actual_dist / maxf(base_dist, 1.0), 0.35, 1.35)
	)
	_dash_timer = _dash_total_dur
	collision_mask = StageBalance.LAYER_WORLD
	var cdr: float = stats.get_cdr() if stats != null and not hub_mode else 0.0
	var base_dash_cd: float = (
		character_data.dash_cooldown_sec
		if character_data != null
		else DASH_COOLDOWN_SEC
	)
	_dash_cooldown = maxf(dash_dur + 0.06, base_dash_cd * (1.0 - cdr))
	if not dash_invuln_suppressed:
		_hurtbox.set_forced_invulnerable(true)
	_begin_star_leap_visuals()
	_play_throttled_leap_sfx(true)
	dashed.emit(_dash_dir)


func compute_star_leap_endpoint(
	start_pos: Vector2, dir_vec: Vector2, base_dist: float
) -> Dictionary:
	var dir_n: Vector2 = dir_vec.normalized() if dir_vec.length_squared() > 0.001 else Vector2.RIGHT
	var end_pos: Vector2 = start_pos + dir_n * base_dist
	var clipped: bool = false
	var wall_normal: Vector2 = -dir_n
	var wall_hit_pos: Vector2 = end_pos

	if is_inside_tree() and get_world_2d() != null:
		var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
		# 1. Straight-line starlight is truncated by Layer 1 (`world`) high walls/cliffs (+ elevated stair rails when on stair)
		var leap_world_mask: int = StageBalance.LAYER_WORLD | (
			StageBalance.LAYER_STAIR_RAILS if get_active_stair_zone() != null else 0
		)
		var ray_q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
			start_pos, start_pos + dir_n * (base_dist + 12.0), leap_world_mask
		)
		ray_q.exclude = [get_rid()]
		ray_q.collide_with_bodies = true
		ray_q.collide_with_areas = false
		ray_q.hit_from_inside = true
		var ray_hit: Dictionary = space.intersect_ray(ray_q)
		if not ray_hit.is_empty():
			var hit_p: Vector2 = ray_hit["position"] as Vector2
			var hit_d: float = start_pos.distance_to(hit_p)
			wall_hit_pos = hit_p
			var rn: Vector2 = ray_hit["normal"] as Vector2
			if rn.length_squared() > 0.001:
				wall_normal = rn.normalized()
			var safe_d: float = maxf(0.0, hit_d - 13.0)
			if safe_d < base_dist:
				clipped = true
				end_pos = start_pos + dir_n * safe_d

		# 2. Landing legalization: if endpoint sits inside `world_low`, extend up to +48px; else roll back
		if _point_overlaps_ground_blocker(space, end_pos, 10.5):
			var resolved: bool = false
			if not clipped:
				var max_ext: float = StageBalance.STAR_LEAP_LOW_COVER_EXTEND_MAX_PX
				var step_px: float = 8.0
				var ext_d: float = step_px
				while ext_d <= max_ext + 0.1:
					var cand_ext: Vector2 = end_pos + dir_n * ext_d
					var high_check: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
						end_pos, cand_ext + dir_n * 10.0, StageBalance.LAYER_WORLD
					)
					high_check.exclude = [get_rid()]
					if not space.intersect_ray(high_check).is_empty():
						break
					if not _point_overlaps_ground_blocker(space, cand_ext, 10.5):
						end_pos = cand_ext
						resolved = true
						break
					ext_d += step_px

			if not resolved:
				var cur_len: float = start_pos.distance_to(end_pos)
				var back_d: float = cur_len - 8.0
				while back_d >= 0.0:
					var cand_back: Vector2 = start_pos + dir_n * back_d
					if not _point_overlaps_ground_blocker(space, cand_back, 10.5):
						end_pos = cand_back
						resolved = true
						break
					back_d -= 8.0
				if not resolved:
					end_pos = start_pos

	if clipped and end_pos.distance_to(wall_hit_pos) > 22.0:
		clipped = false

	return {
		"end_pos": end_pos,
		"wall_clipped": clipped,
		"wall_normal": wall_normal,
		"wall_hit_pos": wall_hit_pos,
	}


func _check_live_starlight_skim() -> void:
	if get_tree() == null:
		return
	for node: Node in get_tree().get_nodes_in_group("arena_obstacles"):
		if node is ArenaObstacle:
			var obs: ArenaObstacle = node as ArenaObstacle
			if not obs.is_low_cover():
				continue
			var oid: int = obs.get_instance_id()
			if _dash_skimmed_ids.has(oid):
				continue
			var center: Vector2 = obs.global_position + obs.get_footprint_center_offset()
			var trigger_r: float = maxf(14.0, obs.footprint_radius * 0.72)
			if global_position.distance_to(center) <= trigger_r:
				_dash_skimmed_ids[oid] = true
				obs.trigger_starlight_skim()


func _point_overlaps_ground_blocker(
	space: PhysicsDirectSpaceState2D,
	world_pos: Vector2,
	radius: float
) -> bool:
	_leap_foot_shape.radius = radius
	var sq := PhysicsShapeQueryParameters2D.new()
	sq.shape = _leap_foot_shape
	sq.transform = Transform2D(0.0, world_pos + Vector2(0.0, -4.0))
	sq.collision_mask = int(get_meta("sap_elevation_mask")) if has_meta("sap_elevation_mask") else StageBalance.MASK_GROUND_WALKER
	sq.exclude = [get_rid()]
	sq.collide_with_bodies = true
	sq.collide_with_areas = false
	return not space.intersect_shape(sq, 1).is_empty()


func _begin_star_leap_visuals() -> void:
	_star_trail_fade_timer = 0.0
	if _star_leap_root != null:
		_star_leap_root.visible = true
		_star_leap_root.modulate.a = 1.0
	if _star_leap_start_ring != null:
		_star_leap_start_ring.visible = true
		_star_leap_start_ring.global_position = _dash_start_pos
		_star_leap_start_ring.modulate = Color(1.0, 0.94, 0.72, 0.88)
	if _star_leap_start_dust != null:
		_star_leap_start_dust.visible = true
		_star_leap_start_dust.global_position = _dash_start_pos + Vector2(0.0, -22.0)
		_star_leap_start_dust.scale = Vector2.ONE
		_star_leap_start_dust.modulate = Color(1.0, 0.96, 0.82, 0.96)
	if _star_leap_end_ring != null:
		_star_leap_end_ring.visible = false
	if _star_leap_end_dust != null:
		_star_leap_end_dust.visible = false
	_update_star_leap_constellation_trail(global_position)


func _update_star_leap_flight_visuals() -> void:
	if _is_warping or _sprite == null:
		return
	var elapsed: float = _dash_total_dur - _dash_timer
	var dissolve_t: float = StageBalance.STAR_LEAP_DISSOLVE_SEC
	if elapsed < dissolve_t:
		_sync_rig_mode_visibility(true)
		var u: float = clampf(elapsed / maxf(dissolve_t, 0.01), 0.0, 1.0)
		_set_body_modulate(Color(1.35, 1.24, 0.86, 1.0 - u))
		if _shadow_sprite != null:
			_shadow_sprite.modulate.a = (1.0 - u) * 0.8
	elif _dash_timer > dissolve_t:
		# Mid-flight: body is pure starlight along the constellation line
		_sync_rig_mode_visibility(false)
		if _shadow_sprite != null:
			_shadow_sprite.modulate.a = 0.0
	else:
		_sync_rig_mode_visibility(true)
		var r_u: float = 1.0 - clampf(_dash_timer / maxf(dissolve_t, 0.01), 0.0, 1.0)
		_set_body_modulate(Color(1.35, 1.26, 0.90, r_u))
		if _shadow_sprite != null:
			_shadow_sprite.modulate.a = r_u


func _update_star_leap_constellation_trail(cur_pos: Vector2) -> void:
	if _star_leap_line == null:
		return
	var p0: Vector2 = _dash_start_pos + Vector2(0.0, -16.0)
	var p1: Vector2 = cur_pos + Vector2(0.0, -16.0)
	var span: Vector2 = p1 - p0
	var perp: Vector2 = Vector2(
		-span.y, span.x
	).normalized() if span.length_squared() > 1.0 else Vector2.UP
	var pts := PackedVector2Array()
	var star_sprites: Array[Sprite2D] = [_star_node_0, _star_node_1, _star_node_2, _star_node_3]
	pts.append(p0)
	for i: int in range(4):
		var t: float = float(i + 1) / 5.0
		var zig: float = (3.0 if (i % 2 == 0) else -3.0) * clampf(span.length() / 96.0, 0.25, 1.0)
		var sp_pt: Vector2 = p0.lerp(p1, t) + perp * zig
		pts.append(sp_pt)
		var node_sp: Sprite2D = star_sprites[i]
		if node_sp != null:
			node_sp.visible = span.length_squared() > 16.0
			node_sp.global_position = sp_pt
	pts.append(p1)
	_star_leap_line.points = pts


func _finish_star_leap() -> void:
	collision_mask = StageBalance.MASK_GROUND_WALKER
	if _brief_invuln_timer <= 0.0:
		_hurtbox.set_forced_invulnerable(false)
	# Snap cleanly onto legal endpoint so zero overlap with world_low ever remains
	if is_inside_tree() and get_world_2d() != null:
		var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
		if _point_overlaps_ground_blocker(space, global_position, 10.0) or _dash_wall_clipped:
			global_position = _dash_target_pos
			reset_physics_interpolation()
	else:
		global_position = _dash_target_pos
		reset_physics_interpolation()
	if _sprite != null and not _is_warping:
		_sync_rig_mode_visibility(true)
		_set_body_modulate(Color(1.0, 1.0, 1.0, 1.0))
	if _shadow_sprite != null and not _is_warping:
		_shadow_sprite.modulate.a = 1.0
	_dash_landing_flash_timer = 0.035
	_star_trail_fade_timer = StageBalance.STAR_LEAP_TRAIL_FADE_SEC
	if _star_leap_end_ring != null:
		_star_leap_end_ring.visible = true
		_star_leap_end_ring.global_position = global_position
		_star_leap_end_ring.modulate = Color(1.0, 0.96, 0.78, 0.92)
	if _star_leap_end_dust != null:
		_star_leap_end_dust.visible = true
		_star_leap_end_dust.global_position = global_position + Vector2(0.0, -22.0)
		_star_leap_end_dust.scale = Vector2.ONE
		_star_leap_end_dust.modulate = Color(1.0, 0.98, 0.88, 0.96)
	_update_star_leap_constellation_trail(global_position)
	_play_throttled_leap_sfx(false)
	if _dash_wall_clipped and global_position.distance_to(_dash_wall_hit_pos) <= 28.0:
		star_leap_wall_clipped.emit(_dash_wall_hit_pos + Vector2(0.0, -16.0), _dash_wall_normal)


func _tick_star_leap_trail_fade(delta: float) -> void:
	_star_trail_fade_timer = maxf(0.0, _star_trail_fade_timer - delta)
	if _star_leap_root != null:
		var a: float = clampf(_star_trail_fade_timer / StageBalance.STAR_LEAP_TRAIL_FADE_SEC, 0.0, 1.0)
		_star_leap_root.modulate.a = a
		if _star_trail_fade_timer <= 0.0:
			_star_leap_root.visible = false


func _play_throttled_leap_sfx(is_depart: bool) -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_leap_sfx_msec < 160 and not is_depart:
		return
	_last_leap_sfx_msec = now_ms
	if is_depart:
		AudioManager.play_sfx_named("dash", "SFX_Weapon", 0.06, -1.5)
	else:
		AudioManager.play_sfx_named("stardust_soft", "SFX_Weapon", 0.05, -4.5)


func _apply_facing(new_sign: float) -> void:
	facing_sign = new_sign
	if _sprite != null:
		_sprite.flip_h = false if _is_4dir_sprite else (facing_sign < 0.0)
	_sync_weapon_anchor_for_dir(get_facing_vector())


func _update_animation(input_vec: Vector2) -> void:
	_last_move_input_vec = input_vec
	var is_moving: bool = input_vec.length_squared() > 0.01 or _dash_timer > 0.0
	if _dash_timer > 0.0:
		set_facing_cardinal(_dash_dir)
	_play_state_animation(is_moving)


func _update_visual_tint() -> void:
	if _is_warping:
		return
	if _hit_flash_timer > 0.0:
		var f_ratio: float = clampf(_hit_flash_timer / maxf(_hit_flash_duration, 0.01), 0.0, 1.0)
		_set_body_hit_flash(f_ratio)
	else:
		_set_body_hit_flash(0.0)

	if _dash_timer > 0.0:
		return
	if _dash_landing_flash_timer > 0.0:
		_sync_rig_mode_visibility(true)
		_set_body_modulate(Color(1.42, 1.36, 1.12, 1.0))
	elif beryl_sanctuary_buff_timer > 0.0:
		_sync_rig_mode_visibility(true)
		var h_breath: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.008)
		_set_body_modulate(Color(
			lerpf(0.90, 0.80, h_breath),
			lerpf(1.08, 1.20, h_breath),
			lerpf(0.94, 0.90, h_breath),
			1.0
		))
	elif overload_timer > 0.0:
		_sync_rig_mode_visibility(true)
		_set_body_modulate(Color(1.25, 1.12, 0.80, 1.0))
	elif _hurtbox.is_invulnerable() and _brief_invuln_timer <= 0.0:
		_sync_rig_mode_visibility(true)
		var blink: float = 0.45 if int(floor(float(Time.get_ticks_msec()) / 65.0)) % 2 == 0 else 1.0
		_set_body_modulate(Color(1.0, 1.0, 1.0, blink))
	else:
		_sync_rig_mode_visibility(true)
		_set_body_modulate(Color(1.0, 1.0, 1.0, 1.0))


func _sync_bar_trails_immediate() -> void:
	if _health == null:
		return
	_hp_trail_val = _health.current_hp
	_hp_trail_hold = 0.0
	_last_observed_hp = _health.current_hp
	_shield_trail_val = _health.current_shield
	_shield_trail_hold = 0.0
	_last_observed_shield = _health.current_shield


func get_hp_trail_value() -> float:
	return _hp_trail_val


func get_shield_trail_value() -> float:
	return _shield_trail_val


func _tick_overhead_bar_trails(delta: float) -> void:
	if _health == null:
		return
	var dirty: bool = false
	if _hp_trail_val > _health.current_hp + 0.05:
		if _hp_trail_hold > 0.0:
			_hp_trail_hold = maxf(0.0, _hp_trail_hold - delta)
		else:
			_hp_trail_val = move_toward(_hp_trail_val, _health.current_hp, _hp_trail_speed * delta)
			dirty = true
	elif _hp_trail_val < _health.current_hp:
		_hp_trail_val = _health.current_hp
		_hp_trail_hold = 0.0
		dirty = true

	if _shield_trail_val > _health.current_shield + 0.05:
		if _shield_trail_hold > 0.0:
			_shield_trail_hold = maxf(0.0, _shield_trail_hold - delta)
		else:
			_shield_trail_val = move_toward(
				_shield_trail_val, _health.current_shield, _shield_trail_speed * delta
			)
			dirty = true
	elif _shield_trail_val < _health.current_shield:
		_shield_trail_val = _health.current_shield
		_shield_trail_hold = 0.0
		dirty = true

	if dirty:
		_update_overhead_bar()


func _update_overhead_bar() -> void:
	if _hp_bar_bg == null or _health == null:
		return
	var visual_shield_cap: float = maxf(_health.current_shield, _shield_trail_val)
	var total_cap: float = maxf(_health.max_hp + visual_shield_cap, 1.0)
	var bar_w: float = 44.0
	var hp_w: float = bar_w * clampf(_health.current_hp / total_cap, 0.0, 1.0)
	var hp_trail_w: float = bar_w * clampf(
		maxf(_hp_trail_val, _health.current_hp) / total_cap, 0.0, 1.0
	)
	var show_hp_tr: bool = (hp_trail_w - hp_w) > 0.35
	var shield_w: float = bar_w * clampf(_health.current_shield / total_cap, 0.0, 1.0)
	var shield_trail_w: float = bar_w * clampf(
		maxf(_shield_trail_val, _health.current_shield) / total_cap, 0.0, 1.0
	)
	var shield_origin_x: float = 1.0 + (hp_trail_w if show_hp_tr else hp_w)
	var shield_max_w: float = maxf(0.0, 1.0 + bar_w - shield_origin_x)

	if _hp_trail != null:
		_hp_trail.position.x = 1.0
		_hp_trail.size.x = hp_trail_w
		_hp_trail.visible = show_hp_tr
	_hp_fill.position.x = 1.0
	_hp_fill.size.x = hp_w

	if _shield_trail != null:
		_shield_trail.position.x = shield_origin_x
		_shield_trail.size.x = minf(shield_trail_w, shield_max_w)
		_shield_trail.visible = (shield_trail_w - shield_w) > 0.35
	_shield_fill.position.x = shield_origin_x
	_shield_fill.size.x = minf(shield_w, shield_max_w)
	_shield_fill.visible = shield_w > 0.5


func _get_move_speed() -> float:
	var base: float = stats.get_move_speed()
	if hub_mode:
		return base * PlayerBalance.HUB_MOVE_SPEED_MULT
	if is_aland_guarding():
		return base * 0.45
	return base


func _get_dash_distance() -> float:
	return character_data.dash_distance if character_data != null else 144.0


func _get_dash_duration() -> float:
	return character_data.dash_duration if character_data != null else 0.18


func apply_trial_stun(duration: float) -> void:
	_trial_stun_timer = maxf(_trial_stun_timer, duration)
	_hit_flash_duration = 0.18
	_hit_flash_timer = 0.18
	_sprite.set_instance_shader_parameter(&"hit_uv", Vector2(0.5, 0.5))
	_sprite.set_instance_shader_parameter(&"hit_radius", 0.48)
	_sprite.set_instance_shader_parameter(&"hit_color", Vector3(0.65, 0.96, 1.0))
	_sprite.set_instance_shader_parameter(&"hit_flash", 1.0)


func clear_trial_states() -> void:
	trial_poise_mode = false
	_trial_stun_timer = 0.0
	_sprite.position = Vector2(0.0, _sprite_base_y)
	_update_visual_tint()


func _on_hurtbox_hit_received(damage: float, knockback: Vector2, source: Node) -> void:
	if hub_mode or _health.is_dead:
		return
	# Aland Tank Space「圣盾架势」: intercepts ANY incoming attack and triggers Iron Wall Parry!
	if is_aland_guarding():
		var atk_pos: Vector2 = (source as Node2D).global_position if source is Node2D else (global_position + get_facing_vector() * 64.0)
		if try_aland_parry_intercept(atk_pos):
			return
	if trial_poise_mode:
		_hit_flash_shield = true
		_hit_flash_duration = 0.16
		_hit_flash_timer = 0.16
		_sprite.set_instance_shader_parameter(&"hit_uv", Vector2(0.5, 0.5))
		_sprite.set_instance_shader_parameter(&"hit_radius", 0.46)
		_sprite.set_instance_shader_parameter(&"hit_color", Vector3(0.62, 0.94, 1.0))
		_sprite.set_instance_shader_parameter(&"hit_flash", 1.0)
		grant_brief_invulnerability(0.85)
		trial_poise_hit.emit(get_body_center_global())
		return
	# Roll dodge chance first (explicit feedback, never silent!)
	if stats.get_dodge() > 0.0 and _rng.randf() < stats.get_dodge():
		player_dodged.emit(get_body_center_global())
		return

	_time_since_damage = 0.0
	var dr_mult: float = 1.0 - clampf(assist_damage_reduction, 0.0, 0.50)
	var mitigated: float = maxf(1.0, round(damage * stats.get_damage_taken_multiplier() * dr_mult))
	var res: Dictionary = _health.apply_damage(mitigated)
	var hp_lost: float = float(res.get("hp_damage", 0.0))
	var shielded: float = float(res.get("shield_absorbed", 0.0))
	var shield_only: bool = hp_lost <= 0.0 and shielded > 0.0
	_hit_flash_shield = shield_only
	_hit_flash_duration = 0.14 if shield_only else 0.17
	_hit_flash_timer = _hit_flash_duration

	var hit_dir: Vector2 = knockback.normalized() if knockback.length_squared() > 1.0 else Vector2(
		-facing_sign, 0.0
	)
	if source is Node2D:
		var from_src: Vector2 = get_body_center_global() - (source as Node2D).global_position
		if from_src.length_squared() > 1.0:
			hit_dir = from_src.normalized()
	_hit_jitter_dir = hit_dir
	_hit_jitter_timer = 0.10 if shield_only else 0.12

	var x_flip: float = -1.0 if _sprite.flip_h else 1.0
	var hit_uv := Vector2(
		clampf(0.5 - hit_dir.x * x_flip * 0.28, 0.2, 0.8), clampf(0.5 - hit_dir.y * 0.22, 0.22, 0.78)
	)
	_sprite.set_instance_shader_parameter(&"hit_uv", hit_uv)
	_sprite.set_instance_shader_parameter(&"hit_radius", 0.44)
	_sprite.set_instance_shader_parameter(
		&"hit_color", Vector3(0.75, 0.95, 1.0) if shield_only else Vector3(1.0, 0.42, 0.46)
	)
	_sprite.set_instance_shader_parameter(&"hit_flash", 1.0)

	if knockback.length_squared() > 1.0:
		var kb_mag: float = knockback.length()
		if kb_mag >= 340.0:
			# Heavy telegraphed boss/elite launch (e.g. Rust Guard charged Shield Shove)
			_hit_knockback_vel = knockback.limit_length(460.0 if shield_only else 620.0)
		else:
			_hit_knockback_vel = knockback.limit_length(150.0 if shield_only else 220.0)
	player_hit_feedback.emit(shield_only, hp_lost, get_body_center_global())


func _on_health_changed(current_hp: float, max_hp: float, shield: float) -> void:
	# Only actual downward HP/shield loss triggers/extends trail hold; passive regen ticks must never
	# stall drain!
	if current_hp < _last_observed_hp - 0.05:
		_hp_trail_val = maxf(_hp_trail_val, _last_observed_hp)
		_hp_trail_val = minf(_hp_trail_val, maxf(max_hp, current_hp))
		_hp_trail_hold = BAR_TRAIL_HOLD_SEC if _hp_trail_hold <= 0.0 else maxf(_hp_trail_hold, 0.10)
		_hp_trail_speed = maxf(max_hp * 0.45, (_hp_trail_val - current_hp) / BAR_TRAIL_DRAIN_SEC)
	elif current_hp >= _hp_trail_val:
		_hp_trail_val = current_hp
		_hp_trail_hold = 0.0
	_last_observed_hp = current_hp

	if shield < _last_observed_shield - 0.05:
		_shield_trail_val = maxf(_shield_trail_val, _last_observed_shield)
		var sh_ref: float = maxf(_health.max_shield if _health != null else 24.0, 24.0)
		_shield_trail_hold = BAR_TRAIL_HOLD_SEC if _shield_trail_hold <= 0.0 else maxf(
			_shield_trail_hold, 0.10
		)
		_shield_trail_speed = maxf(sh_ref * 0.55, (_shield_trail_val - shield) / BAR_TRAIL_DRAIN_SEC)
	elif shield >= _shield_trail_val:
		_shield_trail_val = shield
		_shield_trail_hold = 0.0
	_last_observed_shield = shield

	_update_overhead_bar()
	EventBus.player_health_changed.emit(current_hp, max_hp, shield)


func _on_health_died() -> void:
	player_died.emit()


func _on_health_lethal_guard_triggered() -> void:
	grant_brief_invulnerability(1.0)
	play_empower_absorb_feedback(Color(1.0, 0.92, 0.52, 1.0))
	lethal_guard_burst.emit(get_body_center_global())


const TELEPORT_CIRCLE_BASE_SCALE: Vector2 = Vector2(1.22, 0.76)


func get_transition_style() -> StringName:
	if character_data != null and character_data.transition_style != &"":
		return character_data.transition_style
	return &"star_circle"


func is_warping() -> bool:
	return _is_warping


func restore_normal_visuals() -> void:
	if _warp_tween != null and _warp_tween.is_valid():
		_warp_tween.kill()
	_warp_tween = null
	_is_warping = false
	_cast_anim_timer = 0.0
	_full_body_override_active = false
	_full_body_override_anim = &""
	_full_body_override_phase = -1.0
	_upper_action_timer = 0.0
	_upper_action_anim_prefix = &""
	_upper_action_resolved_full = &""
	_upper_action_priority = UpperActionPriority.LOCOMOTION
	_upper_action_flip_h = false
	_weapon_stance = character_data.default_weapon_stance if character_data != null else &""
	movement_locked = false
	if _hurtbox != null:
		_hurtbox.set_forced_invulnerable(false)
	if _sprite != null:
		_sprite.material = HIT_FLASH_MAT
		_sprite.speed_scale = 1.0
	_set_body_position(Vector2(0.0, _sprite_base_y))
	_set_body_modulate(Color(1.0, 1.0, 1.0, 1.0))
	_set_body_hit_flash(0.0)
	_sync_rig_mode_visibility(true)
	if _shadow_sprite != null:
		_shadow_sprite.modulate.a = 1.0
	if _teleport_circle != null:
		_teleport_circle.visible = false
		_teleport_circle.scale = TELEPORT_CIRCLE_BASE_SCALE
		_teleport_circle.set_instance_shader_parameter(&"appear_progress", 0.0)
		_teleport_circle.set_instance_shader_parameter(&"charge_progress", 0.0)
		_teleport_circle.set_instance_shader_parameter(&"burst_flash", 0.0)
	if _level_up_pillar != null and _level_up_fx_timer <= 0.0:
		_level_up_pillar.visible = false
	if _hp_bar_bg != null:
		_hp_bar_bg.visible = not hub_mode
	_yao_compass_fx_timer = 0.0
	yao_lockon_timer = 0.0
	_beryl_aura_fx_timer = 0.0
	beryl_sanctuary_buff_timer = 0.0
	_beryl_heal_ring_cd = 0.0
	aland_guard_timer = 0.0
	_aland_aegis_fx_timer = 0.0
	_sync_hero_vfx_layers()


func play_depart_warp_out(on_finished: Callable = Callable()) -> void:
	restore_normal_visuals()
	_is_warping = true
	_sync_rig_mode_visibility(true)
	movement_locked = true
	velocity = Vector2.ZERO
	if _hp_bar_bg != null:
		_hp_bar_bg.visible = false
	# Dispatches per CharacterData.transition_style (Yao default: &"star_circle")
	match get_transition_style():
		_:
			_play_depart_star_circle(on_finished)


func play_recall_extract_ascend(on_finished: Callable = Callable()) -> void:
	# Dedicated Recall Beacon beam-up departure: locks character inside the blazing beacon column,
	# lifts Yao straight upward into the floating Zero Star Seal (-78px), flashes warm gold, and
	# dissolves cleanly into ascending starlight before handing off to the Run Summary modal.
	restore_normal_visuals()
	_is_warping = true
	_sync_rig_mode_visibility(true)
	movement_locked = true
	velocity = Vector2.ZERO
	if _hurtbox != null:
		_hurtbox.set_forced_invulnerable(true)
	if _hp_bar_bg != null:
		_hp_bar_bg.visible = false
	if _charge_gauge_pivot != null:
		_charge_gauge_pivot.visible = false
	if _sprite != null:
		_play_state_animation(false)
		_sprite.material = PIXEL_DISSOLVE_MAT
		_sprite.position = Vector2(0.0, _sprite_base_y)
		_sprite.set_instance_shader_parameter(&"dissolve_progress", 0.0)
		_sprite.set_instance_shader_parameter(&"flash_amount", 0.15)
		_sprite.set_instance_shader_parameter(&"emerge_hide", 0.0)

	_warp_tween = create_tween()
	_warp_tween.set_parallel(true)
	# Stage 1 (0.00 - 0.30s): Lock-on golden shimmer + ascending starlight pillar burst
	_warp_tween.tween_callback(_trigger_warp_pillar)
	_warp_tween.tween_callback(_emit_warp_sparks).set_delay(0.12)
	_warp_tween.tween_method(
		_set_warp_pillar_progress, 0.0, 1.0, 0.88
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_warp_tween.tween_method(
		_set_sprite_dissolve_flash, 0.15, 0.72, 0.36
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	# Stage 2 (0.20 - 0.96s): Yao visibly levitates straight UP into the floating Zero Star Seal
	if _sprite != null:
		_warp_tween.tween_property(
			_sprite, "position:y", _sprite_base_y - 78.0, 0.76
		).set_delay(0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if _shadow_sprite != null:
		_warp_tween.tween_property(_shadow_sprite, "modulate:a", 0.0, 0.38).set_delay(0.22)
	_warp_tween.tween_method(_set_sprite_dissolve_flash, 0.72, 1.0, 0.28).set_delay(0.54)
	_warp_tween.tween_method(
		_set_sprite_dissolve, 0.0, 1.0, 0.42
	).set_delay(0.54).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_warp_tween.tween_callback(_emit_warp_sparks).set_delay(0.84)

	# Stage 3 (0.96 - 1.38s): Brief breathing beat while beacon embers scatter before RunModal opens
	_warp_tween.chain().tween_interval(0.38)
	_warp_tween.chain().tween_callback(_on_depart_warp_complete.bind(on_finished))


func play_emergency_star_recall(on_finished: Callable = Callable()) -> void:
	# Pre-00:00 emergency Star-Seal protection ("零刻回溯"):
	# Engraved golden circle snaps open -> Star-Seal pillar & warm sparks ignite -> Yao dissolves
	# upward into safety.
	restore_normal_visuals()
	_is_warping = true
	_sync_rig_mode_visibility(true)
	movement_locked = true
	velocity = Vector2.ZERO
	if _hurtbox != null:
		_hurtbox.set_forced_invulnerable(true)
	if _hp_bar_bg != null:
		_hp_bar_bg.visible = false
	if _charge_gauge_pivot != null:
		_charge_gauge_pivot.visible = false
	if _sprite != null:
		_play_state_animation(false)
		_sprite.material = PIXEL_DISSOLVE_MAT
		_sprite.position = Vector2(0.0, _sprite_base_y)
		_sprite.set_instance_shader_parameter(&"dissolve_progress", 0.0)
		_sprite.set_instance_shader_parameter(&"flash_amount", 0.30)
		_sprite.set_instance_shader_parameter(&"emerge_hide", 0.0)
	if _teleport_circle != null:
		_teleport_circle.visible = true
		_teleport_circle.scale = TELEPORT_CIRCLE_BASE_SCALE * 0.84
		_teleport_circle.set_instance_shader_parameter(&"appear_progress", 0.0)
		_teleport_circle.set_instance_shader_parameter(&"charge_progress", 1.0)
		_teleport_circle.set_instance_shader_parameter(&"burst_flash", 0.70)

	_warp_tween = create_tween()
	_warp_tween.set_ignore_time_scale(true)
	_warp_tween.set_parallel(true)
	_warp_tween.tween_method(
		_set_circle_appear, 0.0, 1.0, 0.16
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _teleport_circle != null:
		_warp_tween.tween_property(
			_teleport_circle, "scale", TELEPORT_CIRCLE_BASE_SCALE * 1.08, 0.22
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_warp_tween.tween_callback(_trigger_warp_pillar).set_delay(0.08)
	_warp_tween.tween_method(
		_set_warp_pillar_progress, 0.0, 1.0, 0.56
	).set_delay(0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_warp_tween.tween_callback(_emit_warp_sparks).set_delay(0.12)
	_warp_tween.tween_method(_set_circle_burst, 0.70, 1.0, 0.10).set_delay(0.14)
	_warp_tween.tween_method(_set_circle_burst, 1.0, 0.0, 0.32).set_delay(0.24)
	_warp_tween.tween_method(_set_sprite_dissolve_flash, 0.30, 1.0, 0.30).set_delay(0.10)
	_warp_tween.tween_method(
		_set_sprite_dissolve, 0.0, 1.0, 0.44
	).set_delay(0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _sprite != null:
		_warp_tween.tween_property(
			_sprite, "position:y", _sprite_base_y - 44.0, 0.52
		).set_delay(0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if _shadow_sprite != null:
		_warp_tween.tween_property(_shadow_sprite, "modulate:a", 0.0, 0.30).set_delay(0.24)
	_warp_tween.tween_method(
		_set_circle_appear, 1.0, 0.0, 0.24
	).set_delay(0.74).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_warp_tween.chain().tween_interval(0.14)
	_warp_tween.chain().tween_callback(_on_depart_warp_complete.bind(on_finished))


func play_midnight_defeat_collapse(on_finished: Callable = Callable()) -> void:
	# Post-00:00 dark-tide defeat ("午夜失守"):
	# Star-Seal has already shattered at midnight; Yao shudders under crimson-indigo eclipse and
	# scatters into ash embers.
	restore_normal_visuals()
	_is_warping = true
	_sync_rig_mode_visibility(true)
	movement_locked = true
	velocity = Vector2.ZERO
	if _hurtbox != null:
		_hurtbox.set_forced_invulnerable(true)
	if _hp_bar_bg != null:
		_hp_bar_bg.visible = false
	if _charge_gauge_pivot != null:
		_charge_gauge_pivot.visible = false
	if _sprite != null:
		_play_state_animation(false)
		_sprite.material = PIXEL_DISSOLVE_MAT
		_sprite.position = Vector2(0.0, _sprite_base_y)
		_sprite.modulate = Color(1.0, 0.52, 0.62, 1.0)
		_sprite.set_instance_shader_parameter(&"dissolve_progress", 0.0)
		_sprite.set_instance_shader_parameter(&"flash_amount", 0.35)
		_sprite.set_instance_shader_parameter(&"emerge_hide", 0.0)

	_warp_tween = create_tween()
	_warp_tween.set_ignore_time_scale(true)
	_warp_tween.set_parallel(true)
	if _sprite != null:
		_warp_tween.tween_property(_sprite, "position:x", -5.0, 0.05)
		_warp_tween.tween_property(_sprite, "position:x", 4.5, 0.06).set_delay(0.05)
		_warp_tween.tween_property(_sprite, "position:x", -3.0, 0.06).set_delay(0.11)
		_warp_tween.tween_property(_sprite, "position:x", 0.0, 0.07).set_delay(0.17)
		_warp_tween.tween_property(
			_sprite, "modulate", Color(0.54, 0.36, 0.72, 1.0), 0.42
		).set_delay(0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_warp_tween.tween_property(
			_sprite, "position:y", _sprite_base_y + 8.0, 0.58
		).set_delay(0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _shadow_sprite != null:
		_warp_tween.tween_property(_shadow_sprite, "modulate:a", 0.0, 0.42).set_delay(0.32)
	_warp_tween.tween_method(_set_sprite_dissolve_flash, 0.35, 0.0, 0.28).set_delay(0.14)
	_warp_tween.tween_method(
		_set_sprite_dissolve, 0.0, 1.0, 0.58
	).set_delay(0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_warp_tween.chain().tween_interval(0.18)
	_warp_tween.chain().tween_callback(_on_depart_warp_complete.bind(on_finished))


func _play_depart_star_circle(on_finished: Callable) -> void:
	if _sprite != null:
		_play_state_animation(false)
		_sprite.material = PIXEL_DISSOLVE_MAT
		_sprite.set_instance_shader_parameter(&"dissolve_progress", 0.0)
		_sprite.set_instance_shader_parameter(&"flash_amount", 0.0)
		_sprite.set_instance_shader_parameter(&"emerge_hide", 0.0)
	if _teleport_circle != null:
		_teleport_circle.visible = true
		_teleport_circle.scale = TELEPORT_CIRCLE_BASE_SCALE * 0.72
		_teleport_circle.set_instance_shader_parameter(&"appear_progress", 0.0)
		_teleport_circle.set_instance_shader_parameter(&"charge_progress", 0.0)
		_teleport_circle.set_instance_shader_parameter(&"burst_flash", 0.0)

	_warp_tween = create_tween()
	_warp_tween.set_parallel(true)

	# Stage 1 (0.00 - 0.18s): Dormant engraved teleport circle unfolds on the ground
	_warp_tween.tween_method(
		_set_circle_appear, 0.0, 1.0, 0.18
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _teleport_circle != null:
		_warp_tween.tween_property(
			_teleport_circle, "scale", TELEPORT_CIRCLE_BASE_SCALE, 0.22
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Stage 2 (0.16 - 0.80s): Visible energy injection fills outer rune ring & inner Star-Disk 0% ->
	# 100%
	_warp_tween.tween_method(
		_set_circle_charge, 0.0, 1.0, 0.64
	).set_delay(0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_warp_tween.tween_callback(_emit_warp_sparks).set_delay(0.28)
	_warp_tween.tween_method(
		_set_sprite_dissolve_flash, 0.0, 0.45, 0.54
	).set_delay(0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# Stage 3 (0.80 - 1.14s): 100% Full-Charge Burst Flash -> Upward Starlight Teleport Vanish!
	_warp_tween.tween_method(_set_circle_burst, 0.0, 1.0, 0.08).set_delay(0.80)
	_warp_tween.tween_method(_set_circle_burst, 1.0, 0.0, 0.24).set_delay(0.88)
	_warp_tween.tween_callback(_trigger_warp_pillar).set_delay(0.80)
	_warp_tween.tween_method(
		_set_warp_pillar_progress, 0.0, 1.0, 0.36
	).set_delay(0.80).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_warp_tween.tween_method(_set_sprite_dissolve_flash, 0.45, 0.95, 0.08).set_delay(0.80)
	_warp_tween.tween_method(
		_set_sprite_dissolve, 0.0, 1.0, 0.28
	).set_delay(0.82).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_warp_tween.tween_property(
		_sprite, "position:y", _sprite_base_y - 18.0, 0.30
	).set_delay(0.82).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if _shadow_sprite != null:
		_warp_tween.tween_property(_shadow_sprite, "modulate:a", 0.0, 0.24).set_delay(0.82)
	# Circle drains & dissolves right after Yao teleports away
	_warp_tween.tween_method(
		_set_circle_appear, 1.0, 0.0, 0.22
	).set_delay(0.94).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_warp_tween.chain().tween_callback(_on_depart_warp_complete.bind(on_finished))


func prepare_for_arrival() -> void:
	restore_normal_visuals()
	_is_warping = true
	_sync_rig_mode_visibility(false)
	movement_locked = true
	velocity = Vector2.ZERO
	if _hurtbox != null:
		_hurtbox.set_forced_invulnerable(true)
	if _hp_bar_bg != null:
		_hp_bar_bg.visible = false
	if _sprite != null:
		_sprite.visible = false
	if _shadow_sprite != null:
		_shadow_sprite.modulate.a = 0.0


func play_arrive_warp_in(
	on_finished: Callable = Callable(),
	play_sfx: bool = true,
	arrive_style: StringName = &""
) -> void:
	restore_normal_visuals()
	_is_warping = true
	_sync_rig_mode_visibility(true)
	movement_locked = true
	velocity = Vector2.ZERO
	if _hurtbox != null:
		_hurtbox.set_forced_invulnerable(true)
	if _hp_bar_bg != null:
		_hp_bar_bg.visible = false

	var style: StringName = GameState.resolve_arrive_style(arrive_style)
	match style:
		&"circle_rise":
			_play_arrive_circle_rise(on_finished, play_sfx)
		&"star_flash":
			_play_arrive_star_flash(on_finished, play_sfx)
		_:
			_play_arrive_beam_descend(on_finished, play_sfx)


func _play_arrive_beam_descend(on_finished: Callable, play_sfx: bool) -> void:
	# Style A: Fully charged textured teleport circle opens -> starlight beam descends -> Yao lands
	if _sprite != null:
		_play_state_animation(false)
		_sprite.material = PIXEL_DISSOLVE_MAT
		_sprite.position = Vector2(0.0, _sprite_base_y - 22.0)
		_sprite.set_instance_shader_parameter(&"dissolve_progress", 1.0)
		_sprite.set_instance_shader_parameter(&"flash_amount", 0.95)
		_sprite.set_instance_shader_parameter(&"emerge_hide", 0.0)
	if _shadow_sprite != null:
		_shadow_sprite.modulate.a = 0.0
	if _teleport_circle != null:
		_teleport_circle.visible = true
		_teleport_circle.scale = TELEPORT_CIRCLE_BASE_SCALE * 0.80
		_teleport_circle.set_instance_shader_parameter(&"appear_progress", 0.0)
		_teleport_circle.set_instance_shader_parameter(&"charge_progress", 1.0)
		_teleport_circle.set_instance_shader_parameter(&"burst_flash", 0.35)

	_warp_tween = create_tween()
	_warp_tween.set_parallel(true)
	_warp_tween.tween_method(
		_set_circle_appear, 0.0, 1.0, 0.16
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _teleport_circle != null:
		_warp_tween.tween_property(
			_teleport_circle, "scale", TELEPORT_CIRCLE_BASE_SCALE, 0.18
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if play_sfx:
		_warp_tween.tween_callback(_play_arrive_sfx).set_delay(0.06)
	# Starlight pillar & descending crystallization
	_warp_tween.tween_callback(_trigger_warp_pillar).set_delay(0.10)
	_warp_tween.tween_method(
		_set_warp_pillar_progress, 0.0, 1.0, 0.46
	).set_delay(0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_warp_tween.tween_method(
		_set_sprite_dissolve, 1.0, 0.0, 0.28
	).set_delay(0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_warp_tween.tween_method(
		_set_sprite_dissolve_flash, 0.95, 0.0, 0.34
	).set_delay(0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_warp_tween.tween_property(
		_sprite, "position:y", _sprite_base_y, 0.32
	).set_delay(0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _shadow_sprite != null:
		_warp_tween.tween_property(_shadow_sprite, "modulate:a", 1.0, 0.24).set_delay(0.18)
	_warp_tween.tween_callback(_emit_warp_sparks).set_delay(0.24)
	_warp_tween.tween_method(_set_circle_burst, 0.35, 0.95, 0.10).set_delay(0.22)
	_warp_tween.tween_method(_set_circle_burst, 0.95, 0.0, 0.22).set_delay(0.32)
	# Reverse-drain circle back to dark and fade out
	_warp_tween.tween_method(
		_set_circle_charge, 1.0, 0.0, 0.32
	).set_delay(0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_warp_tween.tween_method(
		_set_circle_appear, 1.0, 0.0, 0.22
	).set_delay(0.50).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_warp_tween.chain().tween_callback(_on_arrive_warp_complete.bind(on_finished))


func _play_arrive_circle_rise(on_finished: Callable, play_sfx: bool) -> void:
	# Style B: Circle illuminates -> Yao rises smoothly bottom-up from the circle center with golden
	# rim
	if _sprite != null:
		_play_state_animation(false)
		_sprite.material = PIXEL_DISSOLVE_MAT
		_sprite.position = Vector2(0.0, _sprite_base_y + 10.0)
		_sprite.set_instance_shader_parameter(&"dissolve_progress", 0.0)
		_sprite.set_instance_shader_parameter(&"flash_amount", 0.65)
		_sprite.set_instance_shader_parameter(&"emerge_hide", 1.0)
	if _shadow_sprite != null:
		_shadow_sprite.modulate.a = 0.0
	if _teleport_circle != null:
		_teleport_circle.visible = true
		_teleport_circle.scale = TELEPORT_CIRCLE_BASE_SCALE * 0.78
		_teleport_circle.set_instance_shader_parameter(&"appear_progress", 0.0)
		_teleport_circle.set_instance_shader_parameter(&"charge_progress", 0.15)
		_teleport_circle.set_instance_shader_parameter(&"burst_flash", 0.0)

	_warp_tween = create_tween()
	_warp_tween.set_parallel(true)
	_warp_tween.tween_method(
		_set_circle_appear, 0.0, 1.0, 0.16
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _teleport_circle != null:
		_warp_tween.tween_property(
			_teleport_circle, "scale", TELEPORT_CIRCLE_BASE_SCALE, 0.20
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_warp_tween.tween_method(
		_set_circle_charge, 0.15, 1.0, 0.24
	).set_delay(0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if play_sfx:
		_warp_tween.tween_callback(_play_arrive_sfx).set_delay(0.08)
	# Bottom-up emerge straight out of the glowing rune circle
	_warp_tween.tween_method(
		_set_sprite_emerge, 0.0, 1.0, 0.36
	).set_delay(0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_warp_tween.tween_property(
		_sprite, "position:y", _sprite_base_y, 0.36
	).set_delay(0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_warp_tween.tween_method(
		_set_sprite_dissolve_flash, 0.65, 0.0, 0.32
	).set_delay(0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _shadow_sprite != null:
		_warp_tween.tween_property(_shadow_sprite, "modulate:a", 1.0, 0.28).set_delay(0.22)
	_warp_tween.tween_callback(_emit_warp_sparks).set_delay(0.22)
	_warp_tween.tween_method(_set_circle_charge, 1.0, 0.0, 0.28).set_delay(0.42)
	_warp_tween.tween_method(
		_set_circle_appear, 1.0, 0.0, 0.22
	).set_delay(0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_warp_tween.chain().tween_callback(_on_arrive_warp_complete.bind(on_finished))


func _play_arrive_star_flash(on_finished: Callable, play_sfx: bool) -> void:
	# Style C: Snappy roguelike flash-step — circle snaps inward -> incandescent burst -> Yao appears
	# instantly
	if _sprite != null:
		_play_state_animation(false)
		_sprite.material = PIXEL_DISSOLVE_MAT
		_sprite.position = Vector2(0.0, _sprite_base_y)
		_sprite.set_instance_shader_parameter(&"dissolve_progress", 1.0)
		_sprite.set_instance_shader_parameter(&"flash_amount", 1.0)
		_sprite.set_instance_shader_parameter(&"emerge_hide", 0.0)
	if _shadow_sprite != null:
		_shadow_sprite.modulate.a = 0.0
	if _teleport_circle != null:
		_teleport_circle.visible = true
		_teleport_circle.scale = TELEPORT_CIRCLE_BASE_SCALE * 1.48
		_teleport_circle.set_instance_shader_parameter(&"appear_progress", 0.0)
		_teleport_circle.set_instance_shader_parameter(&"charge_progress", 0.45)
		_teleport_circle.set_instance_shader_parameter(&"burst_flash", 0.0)

	_warp_tween = create_tween()
	_warp_tween.set_parallel(true)
	_warp_tween.tween_method(
		_set_circle_appear, 0.0, 1.0, 0.14
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _teleport_circle != null:
		_warp_tween.tween_property(
			_teleport_circle, "scale", TELEPORT_CIRCLE_BASE_SCALE * 1.05, 0.20
		).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_warp_tween.tween_method(
		_set_circle_charge, 0.45, 1.0, 0.18
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if play_sfx:
		_warp_tween.tween_callback(_play_arrive_sfx).set_delay(0.05)
	# Snap burst -> instant crisp appearance!
	_warp_tween.tween_method(_set_circle_burst, 0.0, 1.0, 0.07).set_delay(0.18)
	_warp_tween.tween_method(_set_circle_burst, 1.0, 0.0, 0.22).set_delay(0.25)
	_warp_tween.tween_method(_set_sprite_dissolve, 1.0, 0.0, 0.10).set_delay(0.20)
	_warp_tween.tween_method(
		_set_sprite_dissolve_flash, 1.0, 0.0, 0.26
	).set_delay(0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _shadow_sprite != null:
		_warp_tween.tween_property(_shadow_sprite, "modulate:a", 1.0, 0.12).set_delay(0.20)
	_warp_tween.tween_callback(_emit_warp_sparks).set_delay(0.20)
	_warp_tween.tween_method(
		_set_circle_appear, 1.0, 0.0, 0.20
	).set_delay(0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_warp_tween.chain().tween_callback(_on_arrive_warp_complete.bind(on_finished))


func _play_arrive_sfx() -> void:
	AudioManager.play_sfx_named("tide_arrive", "SFX", 0.0, -2.5)


func _emit_warp_sparks() -> void:
	if _empower_particles != null:
		_empower_particles.emitting = false
		_empower_particles.restart()


func _trigger_warp_pillar() -> void:
	if _level_up_pillar != null:
		_level_up_pillar.visible = true
		var pmat: ShaderMaterial = _level_up_pillar.material as ShaderMaterial
		if pmat != null:
			pmat.set_shader_parameter("progress", 0.0)


func _set_circle_appear(val: float) -> void:
	if _teleport_circle != null:
		_teleport_circle.set_instance_shader_parameter(&"appear_progress", val)


func _set_circle_charge(val: float) -> void:
	if _teleport_circle != null:
		_teleport_circle.set_instance_shader_parameter(&"charge_progress", val)


func _set_circle_burst(val: float) -> void:
	if _teleport_circle != null:
		_teleport_circle.set_instance_shader_parameter(&"burst_flash", val)


func _set_warp_pillar_progress(val: float) -> void:
	if _level_up_pillar != null:
		var pmat: ShaderMaterial = _level_up_pillar.material as ShaderMaterial
		if pmat != null:
			pmat.set_shader_parameter("progress", val)


func _set_sprite_dissolve(val: float) -> void:
	if _sprite != null:
		_sprite.set_instance_shader_parameter(&"dissolve_progress", val)


func _set_sprite_dissolve_flash(val: float) -> void:
	if _sprite != null:
		_sprite.set_instance_shader_parameter(&"flash_amount", val)


func _set_sprite_emerge(val: float) -> void:
	if _sprite != null:
		_sprite.set_instance_shader_parameter(&"emerge_hide", 1.0 - val)


func _on_depart_warp_complete(on_finished: Callable) -> void:
	if _teleport_circle != null:
		_teleport_circle.visible = false
	if _level_up_pillar != null:
		_level_up_pillar.visible = false
	if _sprite != null:
		_sprite.visible = false
	if on_finished.is_valid():
		on_finished.call()


func _on_arrive_warp_complete(on_finished: Callable) -> void:
	restore_normal_visuals()
	if on_finished.is_valid():
		on_finished.call()
