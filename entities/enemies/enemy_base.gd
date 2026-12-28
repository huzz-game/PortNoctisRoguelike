class_name EnemyBase
extends WorldActor25D
## Pooled Tidebeast / Elite / Mini-Boss / Region Boss base entity.
## Enforces dual-collider separation (foot WorldMover != torso Hurtbox), single-direction
## right+flip_h,
## non-silent frontal [铁壁] blocking, phosphor chain explosion, and 3-phase boss phase-locks.

signal died_with_data(enemy: EnemyBase, data: EnemyData, world_pos: Vector2)
@warning_ignore("unused_signal")
signal blocked_hit(enemy: EnemyBase, world_pos: Vector2)
@warning_ignore("unused_signal")
signal frozen_hit_deflected(enemy: EnemyBase, world_pos: Vector2)
signal damage_taken(
	enemy: EnemyBase, amount: float, is_crit: bool, world_pos: Vector2, weapon_id: StringName
)
@warning_ignore("unused_signal")
signal marrow_burn_ticked(
	enemy: EnemyBase, amount: float, world_pos: Vector2, weapon_id: StringName
)
signal cast_orb_requested(
	origin: Vector2, direction: Vector2, speed: float, damage: float, cuttable: bool
)
signal cast_sigil_requested(target_pos: Vector2, radius: float, damage: float)
signal chain_explosion_requested(
	origin: Vector2, radius: float, damage: float, source_enemy: EnemyBase
)
signal boss_phase_changed(enemy: EnemyBase, new_phase: int)
signal melee_telegraph_started(enemy: EnemyBase, kind: StringName, world_pos: Vector2)
signal melee_impact_triggered(
	enemy: EnemyBase, kind: StringName, world_pos: Vector2, impact_dir: Vector2
)
signal guard_broken(enemy: EnemyBase, world_pos: Vector2)
signal enemy_hazard_requested(
	kind: StringName, pos: Vector2, radius: float, damage: float, duration: float
)
signal minion_spawn_requested(enemy_id: StringName, pos: Vector2, count: int)
signal enemy_sfx_requested(sfx_key: String, world_pos: Vector2)
signal enemy_tempo_requested(tempo_mult: float, duration_sec: float)
signal enemy_reverse_orb_requested(
	origin: Vector2, direction: Vector2, speed: float, damage: float, cuttable: bool
)

enum SurfaceFxMode {
	NONE = 0,
	ELECTRIC = 1,
	BURN = 2,
	FROST = 3,
}

const MAT_HORDE_READABLE: ShaderMaterial = preload(
	"res://entities/enemies/mat_enemy_horde_readable.tres"
)
const MAT_CHAMPION_READABLE: ShaderMaterial = preload(
	"res://entities/enemies/mat_enemy_readable.tres"
)
const MAT_MELEE_TELEGRAPH: ShaderMaterial = preload(
	"res://entities/enemies/mat_enemy_melee_telegraph.tres"
)
const _HIT_RES_LANDED: Dictionary = {"landed": true, "blocked": false}
const _HIT_RES_MISS: Dictionary = {"landed": false, "blocked": false}
const _HIT_RES_BLOCKED: Dictionary = {"landed": false, "blocked": true}
const _HIT_RES_FROZEN: Dictionary = {"landed": false, "blocked": false, "frozen_immune": true}

var enemy_data: EnemyData = null
var target_player: PlayerController = null
var stage_ref: StageFieldBase = null
var is_enraged: bool = false
var boss_phase: int = 1
var dmg_scale: float = 1.0
var speed_scale: float = 1.0
var bonus_kb_resist: float = 0.0
var squad_id: int = -1
var squad_slot_offset: Vector2 = Vector2.ZERO
var boids_steer: Vector2 = Vector2.ZERO
var trial_evade_bounds: Rect2 = Rect2()
var _trial_evade_sign: float = 1.0
var _trial_evade_flip_timer: float = 1.6

var _knockback_vel: Vector2 = Vector2.ZERO
var _launch_active: bool = false
var _launch_phase: int = 0
var _launch_elapsed: float = 0.0
var _launch_duration: float = 0.56
var _launch_peak_h: float = 56.0
var _launch_vel: Vector2 = Vector2.ZERO
var _launch_spin: float = 10.5
var _launch_height_px: float = 0.0
var _launch_base_shadow_scale: float = 1.0
var _launch_squash_timer: float = 0.0
var _launch_icd: float = 0.0
var _kb_recent_timer: float = 0.0
var _external_pull_vel: Vector2 = Vector2.ZERO
var _external_pull_timer: float = 0.0
var _flash_timer: float = 0.0
var _flash_duration: float = 0.12
var _surface_fx_timer: float = 0.0
var _surface_fx_duration: float = 0.22
var _surface_fx_mode: SurfaceFxMode = SurfaceFxMode.NONE
var _hit_jitter_timer: float = 0.0
var _hit_jitter_dir: Vector2 = Vector2.RIGHT
var _last_hit_contact_pos: Vector2 = Vector2.ZERO
var _last_hit_dir: Vector2 = Vector2.RIGHT
var _cast_timer: float = 2.0
var _contact_cooldown: float = 0.0
var _flee_timer: float = 15.0
var _phase_lock_timer: float = 0.0
var _next_phase_lock_idx: int = 0
var spawn_serial_id: int = 0
var _sim_elapsed_sec: float = 0.0
var _phys_step_count: int = 0
var _last_hit_weapon_id: StringName = &""
var _last_hit_was_crit: bool = false
var _last_hit_is_dot_tick: bool = false
var _last_hit_surface_fx: SurfaceFxMode = SurfaceFxMode.NONE
var _last_hit_trigger_depth: int = 0
var _anim_accum: float = 0.0
var _anim_index: int = 0
const HP_TRAIL_HOLD_SEC: float = 0.13
const HP_TRAIL_DRAIN_SEC: float = 0.28
const NORMAL_HP_BAR_HOLD_SEC: float = 1.35
const MAX_VISIBLE_NORMAL_HP_BARS: int = 16

static var _visible_normal_hp_bars: int = 0

var _base_sprite_y: float = -24.0
var _last_sprite_pos: Vector2 = Vector2(0.0, -24.0)
var _hp_bar_width: float = 48.0
var _hp_trail_val: float = 0.0
var _hp_trail_hold: float = 0.0
var _hp_trail_speed: float = 100.0
var _normal_hp_bar_timer: float = 0.0
var _counts_toward_normal_hp_cap: bool = false
var _bell_vuln_base_y: float = -72.0
var status_table: StatusTable = StatusTable.new()
var _dot_events_scratch: Array[Dictionary] = []
var _guard_broken_timer: float = 0.0
var _ace_a03_vuln_enabled: bool = false
var _horn_haste_timer: float = 0.0
var _horn_haste_mult: float = 1.0
var _ally_heal_icd: float = 0.0
var _is_summoned_instance: bool = false
var _behavior: EnemyBehavior = null
var _fsm_runner: StateMachineRunner = StateMachineRunner.new()
var _behavior_cache: Dictionary = {}
var _steer_side_sign: float = 0.0
var _steer_lock_timer: float = 0.0
var _no_los_timer: float = 0.0
var _action_frames: Array[Texture2D] = []
var _action_fps: float = 10.0
var _action_loop: bool = false
var _action_accum: float = 0.0
var _action_index: int = -1
var _hold_idle_stance: bool = false
var _uses_horde_shader: bool = true
var _horde_flash_kind: int = 0
var _horde_flash_crimson: bool = false
var _horde_hit_side: int = 1
var _horde_hit_band: int = 0
var _horde_status_code: int = 0
var _last_horde_r: int = -1
var _last_horde_g: int = -1
var _last_horde_b: int = -1
var _champ_fx_cleared: bool = true
var _cached_allow_overlap: bool = false
var _in_anim_view: bool = true
var _spatial_grid_mode: bool = false
var _horde_ai_lod: bool = false
var _lod_slot: int = 0
var _los_cache_timer: float = 0.0
var _cached_high_los: bool = true
var _cached_ground_los: bool = false
var _cached_flow_dir: Vector2 = Vector2.ZERO
var _player_hurtbox: HurtboxComponent = null
var _mover_sleep_queued: bool = false

@onready var _world_mover: CollisionShape2D = $WorldMover
@onready var _aura_pivot: Node2D = $AuraPivot
@onready var _aura_sprite: Sprite2D = $AuraPivot/BossAuraSprite
@onready var _telegraph_pivot: Node2D = $TelegraphPivot
@onready var _telegraph_rect: ColorRect = $TelegraphPivot/TelegraphRect
@onready var _shadow: Sprite2D = $ShadowSprite
@onready var _sprite: Sprite2D = $Sprite2D
@onready var _cast_anchor: Marker2D = $CastAnchor
@onready var _health: HealthComponent = $Health
@onready var _hurtbox: HurtboxComponent = $Hurtbox
@onready var _hurtbox_shape: CollisionShape2D = $Hurtbox/CollisionShape2D
@onready var _hp_bar_bg: ColorRect = $HpBarBg
@onready var _hp_bar_trail: ColorRect = $HpBarBg/HpBarTrail
@onready var _hp_bar_fill: ColorRect = $HpBarBg/HpBarFill
@onready var _bell_vuln_mark: Sprite2D = $BellVulnMark


func setup(
	data: EnemyData,
	spawn_pos: Vector2,
	player: PlayerController,
	hp_scale: float = 1.0,
	enraged: bool = false,
	p_dmg_scale: float = -1.0,
	p_speed_scale: float = -1.0,
	p_bonus_kb_resist: float = 0.0,
	p_squad_id: int = -1,
	p_squad_offset: Vector2 = Vector2.ZERO,
	p_spawn_serial_id: int = 0
) -> void:
	enemy_data = data
	spawn_serial_id = p_spawn_serial_id
	_sim_elapsed_sec = 0.0
	_phys_step_count = 0
	target_player = player
	if stage_ref == null and get_parent() is StageFieldBase:
		stage_ref = get_parent() as StageFieldBase
	global_position = spawn_pos
	reset_physics_interpolation()
	if data != null and data.trait_flying:
		collision_mask = StageBalance.LAYER_WORLD
	else:
		collision_mask = StageBalance.MASK_GROUND_WALKER
	_steer_side_sign = 0.0
	_steer_lock_timer = 0.0
	_no_los_timer = 0.0
	_cached_allow_overlap = false
	_in_anim_view = true
	_lod_slot = spawn_serial_id & 1
	_los_cache_timer = float(spawn_serial_id & 7) * 0.015
	_cached_high_los = true
	_cached_ground_los = false
	_cached_flow_dir = Vector2.ZERO
	_release_normal_hp_bar_slot()
	_normal_hp_bar_timer = 0.0
	_player_hurtbox = (
		player.get_node_or_null("Hurtbox") as HurtboxComponent
		if (player != null and is_instance_valid(player))
		else null
	)
	is_enraged = enraged
	dmg_scale = (
		p_dmg_scale
		if p_dmg_scale > 0.0
		else (MonsterBalance.MIDNIGHT_ENRAGED_DMG_MULT if enraged else 1.0)
	)
	speed_scale = (
		p_speed_scale
		if p_speed_scale > 0.0
		else (MonsterBalance.MIDNIGHT_ENRAGED_SPEED_MULT if enraged else 1.0)
	)
	bonus_kb_resist = clampf(p_bonus_kb_resist, 0.0, 0.85)
	squad_id = p_squad_id
	squad_slot_offset = p_squad_offset
	boids_steer = Vector2.ZERO
	boss_phase = 1
	_next_phase_lock_idx = 0
	_phase_lock_timer = 0.0
	_knockback_vel = Vector2.ZERO
	_clear_parabolic_launch()
	_launch_icd = 0.0
	_kb_recent_timer = 0.0
	_external_pull_vel = Vector2.ZERO
	_external_pull_timer = 0.0
	_flash_timer = 0.0
	_hit_jitter_timer = 0.0
	_contact_cooldown = 0.0
	_flee_timer = MonsterBalance.TREASURE_RAT_FLEE_SEC
	_reset_marrow_statuses()
	_behavior = null
	_hold_idle_stance = false
	_surface_fx_timer = 0.0
	_surface_fx_mode = SurfaceFxMode.NONE
	_last_hit_is_dot_tick = false
	_hp_trail_val = 0.0
	_hp_trail_hold = 0.0
	_uses_horde_shader = true
	_horde_flash_kind = 0
	_horde_flash_crimson = false
	_horde_hit_side = 1
	_horde_hit_band = 0
	_horde_status_code = 1 if enraged else 0
	_last_horde_r = -1
	_last_horde_g = -1
	_last_horde_b = -1
	_champ_fx_cleared = true
	if _hp_bar_trail != null:
		_hp_bar_trail.visible = false
	if _sprite != null:
		if _sprite.material != MAT_HORDE_READABLE:
			_sprite.material = MAT_HORDE_READABLE
		_sprite.modulate = Color.WHITE
		_sync_horde_packed_color(0.0, 0.0, 0)
	clear_action_anim()
	hide_telegraph()
	trial_evade_bounds = Rect2()
	_trial_evade_sign = 1.0
	_trial_evade_flip_timer = 1.6
	if _bell_vuln_mark != null:
		_bell_vuln_mark.visible = false
	_cast_timer = data.cast_interval * 0.65 if data != null else 2.5

	if data != null:
		var scaled_hp: float = data.max_hp * hp_scale * (
			MonsterBalance.MIDNIGHT_ENRAGED_HP_MULT
			if enraged
			else 1.0
		)
		_health.reset(scaled_hp, 0.0)
		_anim_accum = 0.0
		_anim_index = 0
		_base_sprite_y = data.sprite_offset_y
		_sprite.texture = data.anim_frames[0] if not data.anim_frames.is_empty() else data.sprite_texture
		_last_sprite_pos = Vector2(0.0, _base_sprite_y)
		_sprite.position = _last_sprite_pos
		_sprite.scale = Vector2.ONE
		if _uses_horde_shader:
			_sprite.modulate = Color.WHITE
			_sync_horde_packed_color(0.0, 0.0, 0)
		else:
			_sprite.modulate = Color(1.0, 0.78, 0.82, 1.0) if enraged else Color(1.0, 1.0, 1.0, 1.0)
			_sprite.set_instance_shader_parameter(&"hit_flash", 0.0)
			_sprite.set_instance_shader_parameter(&"hit_uv", Vector2(0.5, 0.5))
			_sprite.set_instance_shader_parameter(&"surface_fx_strength", 0.0)
			_sprite.set_instance_shader_parameter(&"surface_fx_mode", 0.0)
		if _shadow != null:
			var sh_scale: float = clampf(data.foot_radius / 11.0, 0.9, 3.6)
			_shadow.scale = Vector2(sh_scale, sh_scale)
		if _aura_pivot != null and _aura_sprite != null:
			if data.tier == EnemyData.Tier.BOSS:
				_aura_pivot.visible = true
				_aura_pivot.scale = Vector2(1.85, 1.14)
				_aura_sprite.modulate = Color(1.1, 0.35, 0.45, 0.92)
			elif data.tier == EnemyData.Tier.MINI_BOSS:
				_aura_pivot.visible = true
				_aura_pivot.scale = Vector2(1.48, 0.92)
				_aura_sprite.modulate = Color(0.96, 0.36, 0.68, 0.90)
			elif data.tier == EnemyData.Tier.ELITE:
				_aura_pivot.visible = true
				_aura_pivot.scale = Vector2(1.32, 0.82)
				_aura_sprite.modulate = Color(0.86, 0.42, 0.92, 0.86)
			else:
				_aura_pivot.visible = false
		var foot_circle: CircleShape2D = _world_mover.shape as CircleShape2D
		if foot_circle != null:
			foot_circle.radius = data.foot_radius
		var capsule: CapsuleShape2D = _hurtbox_shape.shape as CapsuleShape2D
		if capsule != null:
			capsule.radius = data.hurtbox_radius
			capsule.height = data.hurtbox_height
		_hurtbox_shape.position = Vector2(0.0, data.hurtbox_offset_y)
		_hurtbox_shape.rotation = PI * 0.5 if data.hurtbox_rotated_horizontal else 0.0
		_is_summoned_instance = data.is_summoned
		_horn_haste_timer = 0.0
		_horn_haste_mult = 1.0
		_ally_heal_icd = 0.0
		if data.tier == EnemyData.Tier.BOSS or data.tier == EnemyData.Tier.MINI_BOSS:
			_hp_bar_width = 86.0
			_hp_bar_fill.color = Color(1.0, 0.24, 0.34, 1.0)
		elif data.tier == EnemyData.Tier.ELITE:
			_hp_bar_width = 66.0
			_hp_bar_fill.color = Color(0.84, 0.30, 0.82, 1.0)
		else:
			_hp_bar_width = 46.0
			_hp_bar_fill.color = Color(1.0, 0.271, 0.345, 1.0)
		_hp_bar_bg.size = Vector2(_hp_bar_width + 2.0, 7.0 if data.tier >= EnemyData.Tier.ELITE else 6.0)
		_hp_bar_fill.size.y = _hp_bar_bg.size.y - 2.0
		if _hp_bar_trail != null:
			_hp_bar_trail.size = Vector2(_hp_bar_width, _hp_bar_bg.size.y - 2.0)
		_hp_trail_val = scaled_hp
		_hp_trail_hold = 0.0
		_hp_trail_speed = maxf(scaled_hp * 0.50, 20.0)
		_hp_bar_bg.position = Vector2(-_hp_bar_bg.size.x * 0.5, data.sprite_offset_y * 2.0 - 10.0)
		_hp_bar_bg.visible = (data.tier == EnemyData.Tier.ELITE)
		_bell_vuln_base_y = _hp_bar_bg.position.y - 14.0
		if _bell_vuln_mark != null:
			_bell_vuln_mark.position = Vector2(0.0, _bell_vuln_base_y)
			_bell_vuln_mark.visible = false
		_update_hp_bar()
		_apply_facing(1.0, true)
		var c_brain: CompiledBrainSpec = data.get_compiled_brain()
		if c_brain != null:
			_fsm_runner.bind_brain(c_brain, self)
			_behavior = _fsm_runner
		elif data.behavior_script != null:
			if _behavior_cache.has(data.behavior_script):
				_behavior = _behavior_cache[data.behavior_script] as EnemyBehavior
				_behavior.setup(self)
			else:
				var beh_obj: Object = data.behavior_script.new()
				if beh_obj is EnemyBehavior:
					_behavior = beh_obj as EnemyBehavior
					_behavior_cache[data.behavior_script] = _behavior
					_behavior.setup(self)
	_sync_open_ground_collider_sleep(true)


func set_spatial_grid_mode(enabled: bool) -> void:
	_spatial_grid_mode = enabled
	if _hurtbox != null:
		_hurtbox.set_notify_transform(not enabled)
		_hurtbox.collision_layer = 0 if enabled else 32
		_hurtbox.monitoring = false
		_hurtbox.monitorable = not enabled
		_hurtbox.set_deferred("monitoring", false)
		_hurtbox.set_deferred("monitorable", not enabled)
	if _hurtbox_shape != null:
		_hurtbox_shape.disabled = enabled
		_hurtbox_shape.set_deferred("disabled", enabled)


func on_pool_set_collision_immediate(enabled: bool) -> void:
	if not enabled:
		_set_mover_sleeping(true, true)
	elif _world_mover != null:
		_set_mover_sleeping(false, true)
	if _hurtbox != null:
		_hurtbox.set_notify_transform(enabled and (not _spatial_grid_mode))
		_hurtbox.monitoring = false
		_hurtbox.monitorable = enabled and (not _spatial_grid_mode)
	if _hurtbox_shape != null:
		_hurtbox_shape.disabled = (not enabled) or _spatial_grid_mode


func on_pool_set_collision_active(enabled: bool) -> void:
	if not enabled:
		set_notify_transform(false)
		_mover_sleep_queued = true
		if _world_mover != null:
			_world_mover.set_deferred("disabled", true)
	elif not _spatial_grid_mode:
		set_notify_transform(true)
		_mover_sleep_queued = false
		if _world_mover != null:
			_world_mover.set_deferred("disabled", false)
	if _hurtbox != null:
		_hurtbox.set_notify_transform(enabled and (not _spatial_grid_mode))
		_hurtbox.set_deferred("monitoring", false)
		_hurtbox.set_deferred("monitorable", enabled and (not _spatial_grid_mode))
	if _hurtbox_shape != null:
		_hurtbox_shape.set_deferred("disabled", (not enabled) or _spatial_grid_mode)


func _set_mover_sleeping(sleeping: bool, force: bool = false) -> void:
	if _world_mover == null:
		return
	if not force and _mover_sleep_queued == sleeping and _world_mover.disabled == sleeping:
		return
	_mover_sleep_queued = sleeping
	if sleeping:
		if not _world_mover.disabled:
			_world_mover.disabled = true
		_world_mover.set_deferred("disabled", true)
		set_notify_transform(false)
	else:
		var needs_xform_sync: bool = (
			force or _world_mover.disabled or not is_transform_notification_enabled()
		)
		if _world_mover.disabled:
			_world_mover.disabled = false
		if needs_xform_sync:
			PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, global_transform)
			if not can_process():
				call_deferred(&"_sync_mover_body_transform")
		_world_mover.set_deferred("disabled", false)
		set_notify_transform(true)


func _sync_mover_body_transform() -> void:
	if _world_mover != null and not _world_mover.disabled and not _mover_sleep_queued:
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, global_transform)


func _sync_open_ground_collider_sleep(force: bool = false) -> void:
	if _world_mover == null:
		return
	if (
		_spatial_grid_mode
		and stage_ref != null
		and is_instance_valid(stage_ref)
		and trial_evade_bounds.size.x <= 0.0
		and enemy_data != null
		and not is_behavior_unstoppable()
		and stage_ref.camera_bounds.has_point(global_position)
		and stage_ref.get_clearance_at(global_position) > enemy_data.foot_radius + 16.0
	):
		_set_mover_sleeping(true, force)
	else:
		_set_mover_sleeping(false, force)


func _exit_tree() -> void:
	_release_normal_hp_bar_slot()


func _release_normal_hp_bar_slot() -> void:
	if _counts_toward_normal_hp_cap:
		_counts_toward_normal_hp_cap = false
		_visible_normal_hp_bars = maxi(0, _visible_normal_hp_bars - 1)


func _show_hp_bar_on_damage() -> void:
	if _hp_bar_bg == null or enemy_data == null:
		return
	if enemy_data.tier == EnemyData.Tier.BOSS or enemy_data.tier == EnemyData.Tier.MINI_BOSS:
		_hp_bar_bg.visible = false
		return
	if enemy_data.tier == EnemyData.Tier.ELITE:
		_hp_bar_bg.visible = true
		return
	_normal_hp_bar_timer = NORMAL_HP_BAR_HOLD_SEC
	if _hp_bar_bg.visible:
		return
	if _visible_normal_hp_bars < MAX_VISIBLE_NORMAL_HP_BARS:
		_counts_toward_normal_hp_cap = true
		_visible_normal_hp_bars += 1
		_hp_bar_bg.visible = true


func on_pool_release() -> void:
	_release_normal_hp_bar_slot()
	_normal_hp_bar_timer = 0.0
	velocity = Vector2.ZERO
	_knockback_vel = Vector2.ZERO
	_clear_parabolic_launch()
	_launch_icd = 0.0
	_kb_recent_timer = 0.0
	_external_pull_vel = Vector2.ZERO
	_external_pull_timer = 0.0
	boids_steer = Vector2.ZERO
	squad_id = -1
	squad_slot_offset = Vector2.ZERO
	trial_evade_bounds = Rect2()
	_steer_side_sign = 0.0
	_steer_lock_timer = 0.0
	_no_los_timer = 0.0
	_behavior = null
	_hold_idle_stance = false
	_surface_fx_timer = 0.0
	_surface_fx_mode = SurfaceFxMode.NONE
	_flash_timer = 0.0
	_hit_jitter_timer = 0.0
	_last_hit_is_dot_tick = false
	_hp_trail_val = 0.0
	_hp_trail_hold = 0.0
	_cached_allow_overlap = false
	_in_anim_view = true
	_player_hurtbox = null
	_reset_marrow_statuses()
	if _sprite != null:
		_sprite.rotation = 0.0
		_sprite.modulate = Color.WHITE
	_horde_flash_kind = 0
	_horde_flash_crimson = false
	_horde_hit_side = 1
	_horde_hit_band = 0
	_horde_status_code = 0
	if _hp_bar_trail != null:
		_hp_bar_trail.visible = false
	if _sprite != null:
		_sprite.material = MAT_HORDE_READABLE
		_sprite.modulate = Color.WHITE
		_uses_horde_shader = true
		_last_horde_r = -1
		_last_horde_g = -1
		_last_horde_b = -1
		_sync_horde_packed_color(0.0, 0.0, 0)
	clear_action_anim()
	hide_telegraph()


func get_hurtbox() -> HurtboxComponent:
	return _hurtbox


func get_spatial_flags_fast() -> int:
	var flg: int = 0
	if status_table.has_any_flag(StatusRegistry.FLAG_UNTARGETABLE_PASSTHROUGH):
		flg |= 3
	if enemy_data != null:
		if enemy_data.tier == EnemyData.Tier.BOSS:
			flg |= 6
		if enemy_data.trait_flying:
			flg |= 8
		if enemy_data.trait_flee_treasure:
			flg |= 2
	if _cached_allow_overlap or (_behavior != null and _behavior.is_unstoppable()):
		flg |= 2
	return flg


func is_dead_fast() -> bool:
	return _health == null or _health.is_dead


func get_hp_ratio() -> float:
	if _health == null:
		return 1.0
	return clampf(_health.current_hp / maxf(_health.max_hp, 1.0), 0.0, 1.0)


func is_overlap_allowed() -> bool:
	return _cached_allow_overlap


func set_in_anim_view(in_view: bool) -> void:
	_in_anim_view = in_view


func set_horde_ai_lod(enabled: bool) -> void:
	_horde_ai_lod = enabled


func is_in_anim_view() -> bool:
	return _in_anim_view


func _sync_horde_packed_color(flash_ratio: float, fx_ratio: float, fx_mode_int: int) -> void:
	if _sprite == null or not _uses_horde_shader:
		return
	# Quantize flash/fx to 3 crisp steps & canonicalize idle state to Color.WHITE so GLES3
	# RasterizerCanvas merges 250+ Y-sorted enemies into 2-4 Draw Calls instead of 170+!
	var is_normal_mob: bool = (
		enemy_data == null
		or (enemy_data.tier == EnemyData.Tier.NORMAL and enemy_data.enemy_id != &"training_dummy")
	)
	var f_step: int = 0
	if is_normal_mob:
		if flash_ratio > 0.14:
			f_step = 7
	else:
		if flash_ratio > 0.55:
			f_step = 7
		elif flash_ratio > 0.08:
			f_step = 4
	var s_step: int = 0
	if fx_mode_int > 0:
		if is_normal_mob:
			if fx_ratio > 0.16:
				s_step = 7
		elif fx_ratio > 0.55:
			s_step = 7
		elif fx_ratio > 0.08:
			s_step = 4
	var b_b: int = clampi(_horde_status_code, 0, 5)
	if is_normal_mob and b_b != 1 and b_b != 5:
		b_b = 0
	if f_step > 0 and not is_normal_mob and _horde_flash_crimson:
		b_b |= 8
	if f_step == 0 and s_step == 0 and b_b == 0:
		if _last_horde_r != 255 or _last_horde_g != 255 or _last_horde_b != 255:
			_last_horde_r = 255
			_last_horde_g = 255
			_last_horde_b = 255
			_sprite.self_modulate = Color.WHITE
		return
	var r_b: int = 0
	if f_step > 0:
		r_b = (f_step | (1 << 5)) if is_normal_mob else (
			f_step | ((_horde_flash_kind & 3) << 3) | ((_horde_hit_side & 3) << 5)
		)
	var g_b: int = 0 if s_step == 0 else (s_step | ((fx_mode_int & 3) << 3))
	if f_step > 0 and not is_normal_mob:
		g_b |= (_horde_hit_band & 3) << 5
	if r_b != _last_horde_r or g_b != _last_horde_g or b_b != _last_horde_b:
		_last_horde_r = r_b
		_last_horde_g = g_b
		_last_horde_b = b_b
		_sprite.self_modulate = Color8(r_b, g_b, b_b, 255)


func get_max_hp() -> float:
	return _health.max_hp if _health != null else (enemy_data.max_hp if enemy_data != null else 1.0)


func is_phase_locked() -> bool:
	return _phase_lock_timer > 0.0


func get_behavior_state() -> StringName:
	return _behavior.get_state_name() if _behavior != null else &"default"


func set_facing_immediate(new_sign: float) -> void:
	_apply_facing(1.0 if new_sign >= 0.0 else -1.0)


func trigger_behavior_flash(hit_uv: Vector2, color_rgb: Vector3, duration: float) -> void:
	_trigger_local_flash(hit_uv, color_rgb, duration)


func trigger_surface_fx(mode: SurfaceFxMode, duration: float = 0.24) -> void:
	if _sprite == null or mode == SurfaceFxMode.NONE:
		return
	_surface_fx_mode = mode
	_surface_fx_duration = maxf(duration, 0.08)
	_surface_fx_timer = maxf(_surface_fx_timer, _surface_fx_duration)
	if _uses_horde_shader:
		var cur_f: float = clampf(
			_flash_timer / maxf(_flash_duration, 0.01), 0.0, 1.0
		) if _flash_timer > 0.0 else 0.0
		_sync_horde_packed_color(cur_f, 1.0, int(mode))
	else:
		_champ_fx_cleared = false
		_sprite.set_instance_shader_parameter(&"surface_fx_mode", float(int(mode)))
		_sprite.set_instance_shader_parameter(&"surface_fx_strength", 1.0)


func was_last_hit_dot_tick() -> bool:
	return _last_hit_is_dot_tick


func get_last_hit_trigger_depth() -> int:
	return _last_hit_trigger_depth


func get_surface_fx_mode() -> SurfaceFxMode:
	if _surface_fx_timer > 0.0 and _surface_fx_mode != SurfaceFxMode.NONE:
		return _surface_fx_mode
	if status_table.has_active_channel(&"stun") or status_table.has_active_channel(&"paralysis"):
		return SurfaceFxMode.ELECTRIC
	if status_table.has_active_channel(&"burn"):
		return SurfaceFxMode.BURN
	if status_table.has_active_channel(&"freeze"):
		return SurfaceFxMode.FROST
	return SurfaceFxMode.NONE


func get_surface_fx_strength() -> float:
	if _surface_fx_timer > 0.0 and _surface_fx_mode != SurfaceFxMode.NONE:
		return clampf(_surface_fx_timer / maxf(_surface_fx_duration, 0.01), 0.0, 1.0)
	if status_table.has_active_channel(&"stun") or status_table.has_active_channel(&"paralysis"):
		return 0.52
	if status_table.has_active_channel(&"burn"):
		return 0.44
	if status_table.has_active_channel(&"freeze"):
		return 0.65
	return 0.0


func play_action_clip(
	clip_name: StringName,
	fps: float = 10.0,
	loop: bool = false,
	start_frame: int = 0,
	end_frame: int = -1
) -> void:
	if enemy_data == null or not enemy_data.action_clips.has(clip_name):
		return
	var raw_arr: Array = enemy_data.action_clips[clip_name] as Array
	if raw_arr.is_empty():
		return
	var lo: int = clampi(start_frame, 0, raw_arr.size() - 1)
	var hi: int = raw_arr.size() - 1 if end_frame < 0 else clampi(end_frame, lo, raw_arr.size() - 1)
	_action_frames.clear()
	for idx: int in range(lo, hi + 1):
		var tex: Texture2D = raw_arr[idx] as Texture2D
		if tex != null:
			_action_frames.append(tex)
	if _action_frames.is_empty():
		return
	_action_fps = maxf(fps, 1.0)
	_action_loop = loop
	_action_accum = 0.0
	_action_index = 0
	if _sprite != null:
		_sprite.texture = _action_frames[0]


func clear_action_anim() -> void:
	_action_frames.clear()
	_action_accum = 0.0
	_action_index = -1
	if _sprite != null and enemy_data != null:
		_sprite.texture = enemy_data.anim_frames[
			0
		] if not enemy_data.anim_frames.is_empty() else enemy_data.sprite_texture


func show_charge_telegraph(
	dir: Vector2, length_px: float, width_px: float, progress: float
) -> void:
	if _telegraph_pivot == null or _telegraph_rect == null:
		return
	if _telegraph_rect.material != MAT_MELEE_TELEGRAPH:
		_telegraph_rect.material = MAT_MELEE_TELEGRAPH
	var safe_dir: Vector2 = dir.normalized() if dir.length_squared() > 0.001 else Vector2(
		facing_sign, 0.0
	)
	_telegraph_pivot.visible = true
	_telegraph_pivot.scale = Vector2.ONE
	_telegraph_pivot.rotation = safe_dir.angle()
	_telegraph_rect.rotation = 0.0
	_telegraph_rect.pivot_offset = Vector2.ZERO
	_telegraph_rect.position = Vector2(0.0, -width_px * 0.5)
	_telegraph_rect.size = Vector2(length_px, width_px)
	_telegraph_rect.color = Color(
		clampf(progress, 0.0, 1.0) * 0.48,
		0.5,
		clampf(roundf(length_px * 0.5) / 255.0, 0.01, 0.98),
		clampf(roundf(width_px * 0.5) / 255.0, 0.01, 0.98)
	)


func show_sector_telegraph(
	dir: Vector2, radius_px: float, half_angle_cos: float, progress: float
) -> void:
	if _telegraph_pivot == null or _telegraph_rect == null:
		return
	if _telegraph_rect.material != MAT_MELEE_TELEGRAPH:
		_telegraph_rect.material = MAT_MELEE_TELEGRAPH
	var safe_dir: Vector2 = dir.normalized() if dir.length_squared() > 0.001 else Vector2(
		facing_sign, 0.0
	)
	var ellip_dir: Vector2 = Vector2(safe_dir.x, safe_dir.y / 0.62).normalized()
	var diam: float = radius_px * 2.0
	_telegraph_pivot.visible = true
	_telegraph_pivot.scale = Vector2(1.0, 0.62)
	_telegraph_pivot.rotation = 0.0
	_telegraph_rect.size = Vector2(diam, diam)
	_telegraph_rect.position = Vector2(-radius_px, -radius_px)
	_telegraph_rect.pivot_offset = Vector2(radius_px, radius_px)
	_telegraph_rect.rotation = ellip_dir.angle()
	var half_diam_norm: float = clampf(roundf(diam * 0.5) / 255.0, 0.01, 0.98)
	_telegraph_rect.color = Color(
		0.52 + clampf(progress, 0.0, 1.0) * 0.48,
		clampf((half_angle_cos + 1.0) * 0.5, 0.0, 1.0),
		half_diam_norm,
		half_diam_norm
	)


func hide_telegraph() -> void:
	if _telegraph_pivot != null:
		_telegraph_pivot.visible = false


func apply_melee_hit_to_player(damage: float, knockback: Vector2) -> bool:
	if target_player == null or not is_instance_valid(target_player):
		return false
	var player_hurtbox: HurtboxComponent = target_player.get_node_or_null(
		"Hurtbox"
	) as HurtboxComponent
	if player_hurtbox == null:
		return false
	return player_hurtbox.receive_hit(damage, knockback, self)


func emit_melee_telegraph(kind: StringName) -> void:
	melee_telegraph_started.emit(self, kind, global_position)


func emit_melee_impact(kind: StringName, world_pos: Vector2, impact_dir: Vector2) -> void:
	melee_impact_triggered.emit(self, kind, world_pos, impact_dir)


func emit_guard_broken() -> void:
	guard_broken.emit(self, get_torso_global_position())


func emit_custom_hazard(
	kind: StringName, pos: Vector2, radius: float, damage: float, duration: float
) -> void:
	enemy_hazard_requested.emit(kind, pos, radius, damage, duration)


func emit_minion_spawn(enemy_id: StringName, pos: Vector2, count: int = 1) -> void:
	minion_spawn_requested.emit(enemy_id, pos, count)


func emit_custom_sfx(sfx_key: String) -> void:
	if (
		enemy_data != null
		and enemy_data.audio_spec != null
		and enemy_data.audio_spec.custom_stream != null
	):
		if (
			sfx_key.is_empty()
			or sfx_key == enemy_data.audio_spec.sfx_key
			or sfx_key == String(enemy_data.audio_spec.audio_id)
		):
			var sim_sec: float = float(Engine.get_physics_frames()) * (1.0 / 60.0)
			AudioSpec.try_play(enemy_data.audio_spec, AudioManager, sim_sec)
			return
	if not sfx_key.is_empty():
		enemy_sfx_requested.emit(sfx_key, global_position)


func emit_tempo_change(tempo_mult: float, duration_sec: float) -> void:
	enemy_tempo_requested.emit(tempo_mult, duration_sec)


func emit_orb(
	origin: Vector2, direction: Vector2, speed: float, damage: float, cuttable: bool = true
) -> void:
	cast_orb_requested.emit(origin, direction, speed, damage, cuttable)


func emit_reverse_orb(
	origin: Vector2, direction: Vector2, speed: float, damage: float, cuttable: bool = true
) -> void:
	enemy_reverse_orb_requested.emit(origin, direction, speed, damage, cuttable)


func emit_sigil(target_pos: Vector2, radius: float, damage: float) -> void:
	cast_sigil_requested.emit(target_pos, radius, damage)


func get_cast_anchor_global() -> Vector2:
	return _cast_anchor.global_position if _cast_anchor != null else get_torso_global_position()


func apply_horn_haste(duration_sec: float, mult: float = 1.20) -> void:
	if _health == null or _health.is_dead:
		return
	_horn_haste_timer = maxf(_horn_haste_timer, duration_sec)
	_horn_haste_mult = maxf(_horn_haste_mult, mult)


func apply_ally_heal(pct: float, icd_sec: float = 5.0) -> bool:
	if _health == null or _health.is_dead or _ally_heal_icd > 0.0:
		return false
	if (
		enemy_data != null
		and (enemy_data.tier == EnemyData.Tier.BOSS or enemy_data.tier == EnemyData.Tier.MINI_BOSS)
	):
		return false
	_ally_heal_icd = icd_sec
	_health.heal(_health.max_hp * clampf(pct, 0.0, 0.35))
	_update_hp_bar()
	return true


func is_summoned_minion() -> bool:
	return _is_summoned_instance


func mark_summoned() -> void:
	_is_summoned_instance = true


func _reset_marrow_statuses() -> void:
	status_table.reset()
	_dot_events_scratch.clear()
	_guard_broken_timer = 0.0
	_ace_a03_vuln_enabled = false


func apply_ace_burn(attacker_atk: float, source_id: StringName = &"ace_burn") -> void:
	if enemy_data == null or _health.is_dead:
		return
	_ace_a03_vuln_enabled = true
	status_table.apply_registered_status(
		&"ace_burn",
		enemy_data.tier,
		is_behavior_unstoppable(),
		&"ace_a03",
		attacker_atk,
		source_id
	)


func mark_in_friendly_zone(duration_sec: float = 0.85, enable_a03_vuln: bool = false) -> void:
	if enemy_data == null or _health.is_dead:
		return
	status_table.put_slot(&"zone_mark", &"friendly_zone_mark", &"zone", 1.0, duration_sec)
	if enable_a03_vuln:
		_ace_a03_vuln_enabled = true


func is_ace_a03_vulnerable() -> bool:
	if not _ace_a03_vuln_enabled:
		return false
	return status_table.has_active_channel(&"burn") or status_table.has_active_channel(&"zone_mark")


func get_total_vuln_pct() -> float:
	var a04_bonus: float = 0.0
	if (
		enemy_data != null
		and target_player != null
		and target_player.stats != null
		and (
			enemy_data.tier == EnemyData.Tier.ELITE
			or enemy_data.tier == EnemyData.Tier.MINI_BOSS
			or enemy_data.tier == EnemyData.Tier.BOSS
		)
	):
		a04_bonus = target_player.stats.get_elite_boss_vuln()
	var raw_v: float = (
		status_table.get_channel_sum(&"vuln", WickBalance.GLOBAL_VULN_CAP)
		+ (_behavior.get_extra_vuln_pct() if _behavior != null else 0.0)
		+ (WickBalance.ACE_A03_VULN_BONUS_PCT if is_ace_a03_vulnerable() else 0.0)
		+ a04_bonus
	)
	return clampf(raw_v, 0.0, WickBalance.GLOBAL_VULN_CAP)


func is_amber_frozen() -> bool:
	return status_table.has_any_flag(StatusRegistry.FLAG_UNTARGETABLE_PASSTHROUGH)


func is_star_stunned() -> bool:
	return status_table.has_active_channel(&"stun")


func is_micro_paralyzed() -> bool:
	return status_table.has_active_channel(&"paralysis")


func get_micro_paralysis_icd() -> float:
	return status_table.get_reapply_icd(&"micro_paralysis")


func get_effective_slow_pct() -> float:
	return status_table.get_channel_max(&"slow", 0.70)


func get_oil_slow_pct() -> float:
	return status_table.get_status_max_value(&"oil_slow")


func apply_custom_slow_source(source_key: StringName, pct: float, duration_sec: float) -> bool:
	if enemy_data == null or _health.is_dead or is_behavior_unstoppable():
		return false
	if pct <= 0.0 or duration_sec <= 0.0:
		return false
	var res: Dictionary = status_table.put_slot(&"slow", &"oil_slow", source_key, pct, duration_sec)
	return bool(res.get("applied", false))


func apply_oil_slow(
	duration_sec: float,
	slow_normal: float,
	slow_elite: float,
	slow_boss: float,
	source_key: StringName = &"oil_pool"
) -> bool:
	if enemy_data == null or _health.is_dead:
		return false
	if is_behavior_unstoppable():
		return false
	var pct: float = slow_normal
	if enemy_data.tier == EnemyData.Tier.BOSS or enemy_data.tier == EnemyData.Tier.MINI_BOSS:
		pct = slow_boss
	elif enemy_data.tier == EnemyData.Tier.ELITE:
		pct = slow_elite
	if pct <= 0.0:
		return false
	var res: Dictionary = status_table.put_slot(&"slow", &"oil_slow", source_key, pct, duration_sec)
	return bool(res.get("applied", false))


func apply_micro_paralysis() -> bool:
	if enemy_data == null or _health.is_dead:
		return false
	var res: Dictionary = status_table.apply_registered_status(
		&"micro_paralysis",
		enemy_data.tier,
		is_behavior_unstoppable(),
		&"thunder_spire"
	)
	if not bool(res.get("applied", false)):
		return false
	var dur: float = float(res.get("duration", 0.28))
	trigger_surface_fx(SurfaceFxMode.ELECTRIC, maxf(0.28, dur))
	_refresh_status_modulate()
	return true


func is_behavior_unstoppable() -> bool:
	return _behavior != null and _behavior.is_unstoppable()


func apply_thunder_pull(
	center: Vector2,
	pull_speed_normal: float,
	pull_speed_elite: float,
	min_stop_radius: float
) -> bool:
	return EnemyCombatOps.apply_thunder_pull(
		self, center, pull_speed_normal, pull_speed_elite, min_stop_radius
	)


func get_marrow_vuln_bonus() -> float:
	return status_table.get_status_max_value(&"marrow_vuln")


func apply_marrow_status(
	marrow: MarrowData,
	attacker_atk: float,
	source_weapon_id: StringName
) -> Dictionary:
	return EnemyCombatOps.apply_marrow_status(self, marrow, attacker_atk, source_weapon_id)


func apply_marrow_stun(dur_sec: float, icd_sec: float = 5.0) -> bool:
	return EnemyCombatOps.apply_marrow_stun(self, dur_sec, icd_sec)


func _refresh_status_modulate() -> void:
	EnemyCombatOps.refresh_status_modulate(self)


func apply_midnight_escalation(
	new_dmg_scale: float,
	new_speed_scale: float,
	new_bonus_kb_resist: float,
	hp_boost_ratio: float = 1.0
) -> void:
	is_enraged = true
	dmg_scale = maxf(dmg_scale, new_dmg_scale)
	speed_scale = maxf(speed_scale, new_speed_scale)
	bonus_kb_resist = clampf(maxf(bonus_kb_resist, new_bonus_kb_resist), 0.0, 0.85)
	_refresh_status_modulate()
	if hp_boost_ratio > 1.001 and _health != null and not _health.is_dead:
		_health.max_hp *= hp_boost_ratio
		_health.current_hp = minf(_health.max_hp, _health.current_hp * hp_boost_ratio)
		_hp_trail_val = minf(_health.max_hp, maxf(_health.current_hp, _hp_trail_val * hp_boost_ratio))
		_update_hp_bar()


const GROUND_PERSPECTIVE_Y: float = 0.62


func receive_combat_hit(
	damage: float,
	is_crit: bool,
	knockback: Vector2,
	hit_source_pos: Vector2,
	weapon_id: StringName,
	bypass_front_block: bool = false,
	is_dot_tick: bool = false,
	surface_fx: SurfaceFxMode = SurfaceFxMode.NONE,
	is_piercing: bool = false,
	break_guard: bool = false,
	trigger_depth: int = 0
) -> Dictionary:
	var ctx := HitContext.new()
	ctx.attacker_player = target_player
	ctx.target_enemy = self
	ctx.weapon_id = weapon_id
	ctx.raw_damage = damage
	ctx.is_crit = is_crit
	ctx.knockback = knockback
	ctx.hit_source_pos = hit_source_pos
	ctx.bypass_front_block = bypass_front_block
	ctx.break_guard = break_guard
	ctx.is_dot_tick = is_dot_tick
	ctx.surface_fx = int(surface_fx)
	ctx.is_piercing = is_piercing
	ctx.trigger_depth = trigger_depth
	var w_def: WeaponData = ContentRegistry.get_weapon(weapon_id)
	if w_def != null:
		ctx.tags = w_def.get_effective_tag_bitset(false)
		ctx.proc_coeff = w_def.proc_coeff
	var res: HitResult = CombatResolver.resolve_hit(ctx)
	if res.frozen_deflected:
		return _HIT_RES_FROZEN
	if res.blocked:
		return _HIT_RES_BLOCKED
	return _HIT_RES_LANDED if res.landed else _HIT_RES_MISS


func resolve_combat_hit_context(ctx: HitContext, res: HitResult) -> HitResult:
	return EnemyCombatOps.resolve_combat_hit_context(self, ctx, res)


func apply_bell_resonance(duration_sec: float = 3.0, bonus_pct: float = 0.25) -> bool:
	if enemy_data == null or _health.is_dead:
		return false
	var was_active: bool = status_table.has_active_status(&"bell_vuln")
	status_table.put_slot(&"vuln", &"bell_vuln", &"echo_bell", bonus_pct, duration_sec)
	if _bell_vuln_mark != null:
		_bell_vuln_mark.visible = true
		_bell_vuln_mark.position = Vector2(0.0, _bell_vuln_base_y)
		_bell_vuln_mark.modulate = Color(1.0, 1.0, 1.0, 1.0)
	return not was_active


func is_bell_vulnerable() -> bool:
	return status_table.has_active_channel(&"vuln")


func apply_shrine_bell_shock(shrine_origin: Vector2) -> void:
	EnemyCombatOps.apply_shrine_bell_shock(self, shrine_origin)


func get_torso_global_position() -> Vector2:
	if enemy_data != null:
		return Vector2(global_position.x, global_position.y + enemy_data.hurtbox_offset_y)
	return _hurtbox_shape.global_position


func get_ground_global_position() -> Vector2:
	return global_position


func get_ground_footprint_radius() -> float:
	if enemy_data != null:
		return maxf(enemy_data.foot_radius, enemy_data.hurtbox_radius * 0.65)
	return 14.0


func elliptical_ground_distance_to(
	ground_center: Vector2,
	perspective_y: float = GROUND_PERSPECTIVE_Y
) -> float:
	var rel: Vector2 = global_position - ground_center
	return Vector2(rel.x, rel.y / maxf(0.1, perspective_y)).length()


func is_within_ground_ellipse(
	ground_center: Vector2,
	radius: float,
	extra_pad: float = 0.0,
	perspective_y: float = GROUND_PERSPECTIVE_Y
) -> bool:
	var foot_r: float = get_ground_footprint_radius()
	return elliptical_ground_distance_to(ground_center, perspective_y) <= radius + foot_r + extra_pad


func is_in_ground_wave_ring(
	ground_center: Vector2,
	inner_radius: float,
	outer_radius: float,
	extra_pad: float = 0.0,
	perspective_y: float = GROUND_PERSPECTIVE_Y
) -> bool:
	var foot_r: float = get_ground_footprint_radius()
	var dist: float = elliptical_ground_distance_to(ground_center, perspective_y)
	var pad: float = foot_r + extra_pad
	return dist <= outer_radius + pad and dist >= inner_radius - pad


func _tick_marrow_statuses(delta: float) -> void:
	if _guard_broken_timer > 0.0:
		_guard_broken_timer = maxf(0.0, _guard_broken_timer - delta)
	if status_table.is_empty():
		return
	var any_expired: bool = status_table.tick(delta, _dot_events_scratch)
	for evt: Dictionary in _dot_events_scratch:
		if _health.is_dead:
			break
		var dot_ctx := HitContext.new()
		dot_ctx.attacker_player = target_player
		dot_ctx.target_enemy = self
		dot_ctx.weapon_id = evt.get("weapon_id", &"") as StringName
		dot_ctx.phase_id = &"status_dot"
		dot_ctx.raw_damage = float(evt.get("raw_tick_damage", 1.0))
		dot_ctx.is_crit = false
		dot_ctx.suppress_crit_events = true
		dot_ctx.bypass_front_block = true
		dot_ctx.is_dot_tick = true
		dot_ctx.surface_fx = int(SurfaceFxMode.BURN)
		dot_ctx.hit_source_pos = get_torso_global_position()
		var w_def: WeaponData = ContentRegistry.get_weapon(dot_ctx.weapon_id)
		if w_def != null:
			dot_ctx.tags = w_def.get_effective_tag_bitset(false)
		CombatResolver.resolve_hit(dot_ctx)
	if any_expired:
		_refresh_status_modulate()


func _physics_process(delta: float) -> void:
	if enemy_data == null:
		return
	_sim_elapsed_sec += delta
	_phys_step_count += 1
	if _health.is_dead:
		if _behavior != null and _behavior.tick_while_dead(delta):
			_revive_from_behavior()
		return

	if (
		_horde_ai_lod
		and ((_phys_step_count + _lod_slot) & 1) == 1
		and enemy_data.tier == EnemyData.Tier.NORMAL
		and _behavior == null
		and not enemy_data.trait_flee_treasure
		and not enemy_data.trait_ranged_caster
		and not enemy_data.trait_thorny_sigil
		and trial_evade_bounds.size.x <= 0.0
		and _phase_lock_timer <= 0.0
		and not is_amber_frozen()
		and not is_star_stunned()
		and not is_micro_paralyzed()
		and _knockback_vel == Vector2.ZERO
		and _external_pull_timer <= 0.0
		and _world_mover != null
		and _world_mover.disabled
		and target_player != null
		and is_instance_valid(target_player)
		and global_position.distance_squared_to(target_player.global_position) > 3600.0
	):
		if _contact_cooldown > 0.0:
			_contact_cooldown = maxf(0.0, _contact_cooldown - delta)
		if _hp_bar_bg != null and _hp_bar_bg.visible:
			_tick_hp_trail(delta)
		_tick_marrow_statuses(delta)
		if _health.is_dead:
			return
		if (
			_flash_timer > 0.0
			or _surface_fx_timer > 0.0
			or status_table.has_active_channel(&"burn")
			or _horde_status_code != 0
			or _last_horde_r != 255
		):
			if _flash_timer > 0.0:
				_flash_timer = maxf(0.0, _flash_timer - delta)
			if _surface_fx_timer > 0.0:
				_surface_fx_timer = maxf(0.0, _surface_fx_timer - delta)
				if _surface_fx_timer <= 0.0:
					_surface_fx_mode = SurfaceFxMode.NONE
			var f_l: float = clampf(
				_flash_timer / maxf(_flash_duration, 0.01), 0.0, 1.0
			) if _flash_timer > 0.0 else 0.0
			_sync_horde_packed_color(f_l, get_surface_fx_strength(), int(get_surface_fx_mode()))
		_anim_accum += delta
		global_position += velocity * delta
		return

	_tick_hp_trail(delta)

	if _phase_lock_timer > 0.0:
		_phase_lock_timer = maxf(0.0, _phase_lock_timer - delta)
		if _flash_timer > 0.0 or _surface_fx_timer > 0.0 or _last_horde_r != 255:
			if _flash_timer > 0.0:
				_flash_timer = maxf(0.0, _flash_timer - delta)
			if _surface_fx_timer > 0.0:
				_surface_fx_timer = maxf(0.0, _surface_fx_timer - delta)
				if _surface_fx_timer <= 0.0:
					_surface_fx_mode = SurfaceFxMode.NONE
			var pf_r: float = clampf(
				_flash_timer / maxf(_flash_duration, 0.01), 0.0, 1.0
			) if _flash_timer > 0.0 else 0.0
			if _uses_horde_shader:
				_sync_horde_packed_color(pf_r, get_surface_fx_strength(), int(get_surface_fx_mode()))
			else:
				_sprite.set_instance_shader_parameter(&"hit_flash", pf_r)
		var pj_off := Vector2.ZERO
		if _hit_jitter_timer > 0.0:
			_hit_jitter_timer = maxf(0.0, _hit_jitter_timer - delta)
			var p_amp: float = (_hit_jitter_timer / 0.11) * 3.5
			var p_wave: float = 1.0 if int(floor(_hit_jitter_timer * 60.0)) % 2 == 0 else -0.6
			pj_off = Vector2(
				round(_hit_jitter_dir.x * p_amp * p_wave), round(_hit_jitter_dir.y * p_amp * p_wave * 0.5)
			)
		var lock_sp := Vector2(pj_off.x, _base_sprite_y + pj_off.y)
		if lock_sp != _last_sprite_pos:
			_last_sprite_pos = lock_sp
			_sprite.position = lock_sp
		velocity = Vector2.ZERO
		move_and_slide()
		return

	_tick_marrow_statuses(delta)
	if _health.is_dead:
		return

	var f_ratio: float = 0.0
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		f_ratio = clampf(_flash_timer / maxf(_flash_duration, 0.01), 0.0, 1.0)
		if not _uses_horde_shader:
			_sprite.set_instance_shader_parameter(&"hit_flash", f_ratio)

	if _surface_fx_timer > 0.0:
		_surface_fx_timer = maxf(0.0, _surface_fx_timer - delta)
		if _surface_fx_timer <= 0.0:
			_surface_fx_mode = SurfaceFxMode.NONE
	var fx_mode_out: int = int(get_surface_fx_mode())
	var fx_ratio_out: float = get_surface_fx_strength()

	if _uses_horde_shader:
		if f_ratio > 0.0 or fx_mode_out > 0 or _horde_status_code != 0 or _last_horde_r != 255:
			_sync_horde_packed_color(f_ratio, fx_ratio_out, fx_mode_out)
	else:
		if fx_mode_out > 0 and fx_ratio_out > 0.001:
			_champ_fx_cleared = false
			_sprite.set_instance_shader_parameter(&"surface_fx_mode", float(fx_mode_out))
			_sprite.set_instance_shader_parameter(&"surface_fx_strength", fx_ratio_out)
		elif not _champ_fx_cleared:
			_champ_fx_cleared = true
			_sprite.set_instance_shader_parameter(&"surface_fx_mode", 0.0)
			_sprite.set_instance_shader_parameter(&"surface_fx_strength", 0.0)

	if _external_pull_timer > 0.0:
		_external_pull_timer = maxf(0.0, _external_pull_timer - delta)
		if _external_pull_timer <= 0.0:
			_external_pull_vel = Vector2.ZERO

	if _launch_icd > 0.0:
		_launch_icd = maxf(0.0, _launch_icd - delta)

	# Frozen solid inside Cold Amber crystal: zero movement, zero frame advance, zero attacks!
	if is_amber_frozen():
		_clear_parabolic_launch()
		_sprite.position = Vector2(0.0, _base_sprite_y)
		_external_pull_vel = Vector2.ZERO
		_external_pull_timer = 0.0
		velocity = Vector2.ZERO
		return

	# 2.5D Parabolic Knockback Launch (e.g. Aland Hammer-Throw batting enemies through the air!)
	if _launch_active:
		_tick_parabolic_launch(delta)
		return

	# Star-Stunned (星殛) or Micro-Paralyzed (轻微麻痹): brief electric 1px tremble & halt (obeys knockback &
	# pull!)
	if is_star_stunned() or is_micro_paralyzed():
		var t_ref: float = (
			status_table.get_channel_max_remaining(&"stun")
			if is_star_stunned()
			else status_table.get_channel_max_remaining(&"paralysis")
		)
		var elec_x: float = 1.0 if int(floor(t_ref * 54.0)) % 2 == 0 else -1.0
		_sprite.position = Vector2(elec_x, _base_sprite_y)
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 580.0 * delta)
		velocity = _knockback_vel + _external_pull_vel
		if velocity.length_squared() > 0.25:
			_step_kinematic_body(delta, false, Vector2.RIGHT)
		return

	# Pixel-crisp directional impact recoil jitter (zero scale stretching / zero warped pixels!)
	if _aura_pivot != null and _aura_pivot.visible and _aura_sprite != null:
		var aura_spd: float = 1.6 if enemy_data.tier == EnemyData.Tier.BOSS else 1.05
		_aura_sprite.rotation += delta * aura_spd
	var jitter_off := Vector2.ZERO
	if _hit_jitter_timer > 0.0:
		_hit_jitter_timer = maxf(0.0, _hit_jitter_timer - delta)
		var amp: float = (_hit_jitter_timer / 0.11) * 3.5
		var wave: float = 1.0 if int(floor(_hit_jitter_timer * 60.0)) % 2 == 0 else -0.6
		jitter_off = Vector2(
			round(_hit_jitter_dir.x * amp * wave), round(_hit_jitter_dir.y * amp * wave * 0.5)
		)

	var eff_slow_pct: float = get_effective_slow_pct()
	var anim_spd_mult: float = 1.0 - eff_slow_pct * 0.65
	_anim_accum += delta * maxf(0.35, anim_spd_mult)
	var bob_y: float = 0.0
	if not _action_frames.is_empty():
		var clip_rate: float = _action_fps * (
			1.0
			if (_behavior != null and _behavior.is_unstoppable())
			else maxf(0.45, anim_spd_mult)
		)
		_action_accum += delta * clip_rate
		var raw_idx: int = int(floor(_action_accum))
		var next_act_idx: int = (
			raw_idx % _action_frames.size()
			if _action_loop
			else mini(raw_idx, _action_frames.size() - 1)
		)
		if next_act_idx != _action_index:
			_action_index = next_act_idx
			_sprite.texture = _action_frames[_action_index]
		bob_y = 0.0
		var act_sp := Vector2(jitter_off.x, _base_sprite_y + jitter_off.y)
		if act_sp != _last_sprite_pos:
			_last_sprite_pos = act_sp
			_sprite.position = act_sp
	elif _in_anim_view:
		if not enemy_data.anim_frames.is_empty():
			var is_grounded_still: bool = (
				_hold_idle_stance
				or (
					velocity.length_squared() < 36.0
					and not enemy_data.trait_ranged_caster
					and enemy_data.tier != EnemyData.Tier.BOSS
					and enemy_data.tier != EnemyData.Tier.MINI_BOSS
				)
			)
			if is_grounded_still:
				if not enemy_data.idle_frames.is_empty():
					var idle_idx: int = int(
						floor(_anim_accum * maxf(enemy_data.idle_fps, 1.0))
					) % enemy_data.idle_frames.size()
					if idle_idx != _anim_index or _sprite.texture != enemy_data.idle_frames[idle_idx]:
						_anim_index = idle_idx
						_sprite.texture = enemy_data.idle_frames[idle_idx]
				elif _anim_index != 0:
					_anim_index = 0
					_sprite.texture = enemy_data.anim_frames[0]
				bob_y = 0.0
			else:
				var next_idx: int = int(
					floor(_anim_accum * maxf(enemy_data.anim_fps, 1.0))
				) % enemy_data.anim_frames.size()
				if next_idx != _anim_index:
					_anim_index = next_idx
					_sprite.texture = enemy_data.anim_frames[_anim_index]
					if enemy_data.anim_spec != null:
						var ev_code: int = enemy_data.anim_spec.get_frame_event(&"walk", _anim_index)
						if ev_code == AnimSpec.EVENT_SFX_TRIGGER and enemy_data.audio_spec != null:
							emit_custom_sfx(enemy_data.audio_spec.sfx_key)
				bob_y = round(sin(_anim_accum * 4.5) * 1.5)
		else:
			bob_y = round(sin(_anim_accum * 5.2) * 2.5)
		var new_sp := Vector2(jitter_off.x, _base_sprite_y + bob_y + jitter_off.y)
		if new_sp != _last_sprite_pos:
			_last_sprite_pos = new_sp
			_sprite.position = new_sp

	if _bell_vuln_mark != null:
		var bell_rem: float = status_table.get_status_max_remaining(&"bell_vuln")
		var marrow_v_rem: float = status_table.get_status_max_remaining(&"marrow_vuln")
		var active_v_rem: float = status_table.get_channel_max_remaining(&"vuln")
		if active_v_rem <= 0.0:
			_bell_vuln_mark.visible = false
		else:
			_bell_vuln_mark.visible = true
			if _in_anim_view:
				var vib_x: float = round(sin(_anim_accum * 34.0) * 1.4)
				var bob_m: float = round(sin(_anim_accum * 6.5) * 1.5)
				var fade_m: float = clampf(active_v_rem / 0.45, 0.0, 1.0)
				_bell_vuln_mark.position = Vector2(vib_x, _bell_vuln_base_y + bob_m)
				var mark_col: Color = (
					Color(1.0, 0.88, 0.48, 0.96 * fade_m)
					if marrow_v_rem > bell_rem
					else Color(1.0, 1.0, 1.0, 0.96 * fade_m)
				)
				_bell_vuln_mark.modulate = mark_col

	if _contact_cooldown > 0.0:
		_contact_cooldown = maxf(0.0, _contact_cooldown - delta)

	if target_player == null or not is_instance_valid(target_player):
		return

	var to_player: Vector2 = target_player.global_position - global_position
	var dist: float = to_player.length()
	var dir: Vector2 = to_player / maxf(dist, 0.001)

	if _steer_lock_timer > 0.0:
		_steer_lock_timer = maxf(0.0, _steer_lock_timer - delta)

	var refresh_los: bool = false
	_los_cache_timer -= delta
	if _los_cache_timer <= 0.0:
		_los_cache_timer = 0.12
		refresh_los = true

	var has_high_los: bool = _cached_high_los
	if (
		enemy_data.trait_ranged_caster
		or enemy_data.trait_flying
	) and stage_ref != null and is_instance_valid(stage_ref):
		if refresh_los:
			_cached_high_los = stage_ref.has_high_wall_line_of_sight(
				_cast_anchor.global_position, target_player.get_body_center_global()
			)
			has_high_los = _cached_high_los
	else:
		has_high_los = true

	if not has_high_los:
		_no_los_timer += delta
	else:
		_no_los_timer = 0.0

	# Global player flow-field navigation for land monsters (prevents concave wall/arch piling)
	var nav_dir: Vector2 = dir
	if (
		stage_ref != null
		and is_instance_valid(stage_ref)
		and trial_evade_bounds.size.x <= 0.0
		and not enemy_data.trait_flee_treasure
	):
		if enemy_data.trait_flying:
			if not has_high_los and dist > StageBalance.FLOW_DIRECT_CHASE_DIST_PX:
				if refresh_los or _cached_flow_dir == Vector2.ZERO:
					_cached_flow_dir = stage_ref.get_flow_direction(global_position, enemy_data.foot_radius)
				if _cached_flow_dir.length_squared() > 0.01:
					nav_dir = _cached_flow_dir
		else:
			if dist <= StageBalance.FLOW_DIRECT_CHASE_DIST_PX:
				if refresh_los:
					_cached_ground_los = stage_ref.has_ground_walk_line_of_sight(
						global_position, target_player.global_position
					)
			else:
				_cached_ground_los = false
			if not _cached_ground_los:
				if refresh_los or _cached_flow_dir == Vector2.ZERO:
					_cached_flow_dir = stage_ref.get_flow_direction(global_position, enemy_data.foot_radius)
				if _cached_flow_dir.length_squared() > 0.01:
					nav_dir = _cached_flow_dir

	var spd: float = enemy_data.move_speed * speed_scale * maxf(0.25, 1.0 - eff_slow_pct)
	if _horn_haste_timer > 0.0:
		_horn_haste_timer = maxf(0.0, _horn_haste_timer - delta)
		spd *= _horn_haste_mult
		if _horn_haste_timer <= 0.0:
			_horn_haste_mult = 1.0
	if _ally_heal_icd > 0.0:
		_ally_heal_icd = maxf(0.0, _ally_heal_icd - delta)
	# [趋光] Phototaxis accelerates +25% when stepping inside player's warm light
	if enemy_data.trait_phototaxis and dist <= target_player.get_light_radius():
		spd *= MonsterBalance.PHOTOTAXIS_LIGHT_SPEED_MULT

	var lock_facing: bool = false
	var has_desired_facing: bool = false
	var desired_facing: float = facing_sign
	var override_movement: bool = false
	var override_vel: Vector2 = Vector2.ZERO
	var is_unstoppable: bool = false
	var allow_overlap: bool = false
	var suppress_contact: bool = false
	if _behavior != null and trial_evade_bounds.size.x <= 0.0:
		var beh_cmd: Dictionary = _behavior.tick(delta, to_player, dist, nav_dir, spd)
		if not beh_cmd.is_empty():
			_hold_idle_stance = bool(beh_cmd.get("stance_idle", false))
			lock_facing = bool(beh_cmd.get("lock_facing", false))
			if lock_facing and beh_cmd.has("desired_facing"):
				has_desired_facing = true
				desired_facing = float(beh_cmd["desired_facing"])
			override_movement = bool(beh_cmd.get("override_movement", false))
			if override_movement:
				override_vel = beh_cmd.get("velocity", Vector2.ZERO) as Vector2
			is_unstoppable = bool(beh_cmd.get("unstoppable", false))
			allow_overlap = bool(beh_cmd.get("allow_overlap", false))
			suppress_contact = bool(beh_cmd.get("suppress_contact", false))
		else:
			_hold_idle_stance = false
	else:
		_hold_idle_stance = false

	if lock_facing:
		if has_desired_facing:
			_apply_facing(desired_facing)
	elif absf(nav_dir.x) > 0.08:
		var is_evading: bool = enemy_data.trait_flee_treasure or trial_evade_bounds.size.x > 0.0
		var face_dir: float = -1.0 if (is_evading and dir.x > 0.0) else (1.0 if nav_dir.x > 0.0 else -1.0)
		_apply_facing(face_dir)

	var move_dir: Vector2 = nav_dir
	if _steer_lock_timer > 0.0 and absf(_steer_side_sign) > 0.1:
		var tang_steer: Vector2 = Vector2(-nav_dir.y, nav_dir.x) * _steer_side_sign
		move_dir = (nav_dir * 0.52 + tang_steer * 0.85).normalized()
	if (
		boids_steer.length_squared() > 0.0004
		and not enemy_data.trait_flee_treasure
		and enemy_data.tier != EnemyData.Tier.BOSS
	):
		move_dir = (move_dir + boids_steer).normalized()

	var desired_vel: Vector2 = move_dir * spd
	if override_movement:
		desired_vel = override_vel
	elif trial_evade_bounds.size.x > 0.0:
		_trial_evade_flip_timer -= delta
		if _trial_evade_flip_timer <= 0.0:
			_trial_evade_flip_timer = 1.45
			_trial_evade_sign = -_trial_evade_sign
		var tang: Vector2 = Vector2(-dir.y, dir.x) * _trial_evade_sign
		var away: Vector2 = (
			-dir * 0.78
			+ tang * 0.62
		).normalized() if dist < 240.0 else (tang * 0.92 - dir * 0.20).normalized()
		var center_pull: Vector2 = Vector2.ZERO
		var pad_rect: Rect2 = trial_evade_bounds.grow(-54.0)
		if not pad_rect.has_point(global_position):
			center_pull = (pad_rect.get_center() - global_position).normalized() * 1.35
		desired_vel = (away + center_pull).normalized() * spd
		if absf(desired_vel.x) > 4.0:
			_apply_facing(1.0 if desired_vel.x > 0.0 else -1.0)
	elif enemy_data.trait_flee_treasure:
		var tangent_dir: Vector2 = Vector2(-dir.y, dir.x)
		var flee_dir: Vector2 = (
			(dir * 0.35 + tangent_dir * 0.94).normalized()
			if dist > 260.0
			else (-dir * 0.82 + tangent_dir * 0.57).normalized()
		)
		desired_vel = flee_dir * spd
		_flee_timer -= delta
		if _flee_timer <= 0.0:
			# Treasure rat escapes underground cleanly
			died_with_data.emit(self, null, global_position)
			return
	elif (
		enemy_data.trait_ranged_caster
		and dist < MonsterBalance.RANGED_STOP_DISTANCE_PX
		and enemy_data.tier != EnemyData.Tier.BOSS
	):
		# Anti-wall-cheese: if ranged elite has lost LOS for > 2.0s, actively reposition along flow-field!
		if _no_los_timer >= StageBalance.RANGED_NO_LOS_REPOSITION_SEC:
			desired_vel = move_dir * (spd * 1.12)
		else:
			desired_vel = boids_steer * (spd * 0.45)

	_cached_allow_overlap = allow_overlap
	if not allow_overlap and not enemy_data.trait_flee_treasure and trial_evade_bounds.size.x <= 0.0:
		var stop_dist: float = enemy_data.preferred_stop_distance
		var check_dist: float = dist
		if stop_dist > 0.0:
			# Match 3/4 Low-Top-Down ground plane (SY=0.62) so vertical/diagonal approaches
			# walk close enough to sit cleanly inside ground-ellipse melee sectors!
			check_dist = Vector2(to_player.x, to_player.y / 0.62).length()
		else:
			stop_dist = (
				MonsterBalance.BOSS_MIN_STANDOFF_PX
				if enemy_data.tier == EnemyData.Tier.BOSS
				else (enemy_data.foot_radius + MonsterBalance.MIN_BODY_SEPARATION_PAD_PX)
			)
		if check_dist <= stop_dist:
			var inward_spd: float = desired_vel.dot(dir)
			if inward_spd > 0.0:
				desired_vel -= dir * inward_spd

	if _kb_recent_timer > 0.0:
		_kb_recent_timer = maxf(0.0, _kb_recent_timer - delta)
	_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 580.0 * delta)
	velocity = desired_vel if is_unstoppable else (desired_vel + _knockback_vel + _external_pull_vel)
	_step_kinematic_body(delta, is_unstoppable, desired_vel, nav_dir)

	# Contact damage against player Hurtbox (scales with global timeline / midnight cycle dmg_scale)
	var contact_range: float = enemy_data.foot_radius + 20.0
	if (
		not suppress_contact
		and enemy_data.contact_damage > 0.0
		and dist <= contact_range
		and _contact_cooldown <= 0.0
	):
		_contact_cooldown = MonsterBalance.CONTACT_DAMAGE_COOLDOWN_SEC
		if _player_hurtbox == null or not is_instance_valid(_player_hurtbox):
			_player_hurtbox = target_player.get_node_or_null("Hurtbox") as HurtboxComponent
		if _player_hurtbox != null:
			_player_hurtbox.receive_hit(
				enemy_data.contact_damage * dmg_scale,
				dir * MonsterBalance.CONTACT_PASSIVE_KNOCKBACK,
				self
			)

	# Ranged casting / Boss patterns (behaviors with handles_boss_casting() own their own timers!)
	var beh_owns_cast: bool = _behavior != null and _behavior.handles_boss_casting()
	if not beh_owns_cast and (enemy_data.trait_ranged_caster or enemy_data.trait_thorny_sigil):
		_cast_timer -= delta
		if _cast_timer <= 0.0:
			_perform_cast(dir, has_high_los)


func _step_kinematic_body(
	delta: float,
	is_unstoppable: bool,
	desired_vel: Vector2 = Vector2.ZERO,
	nav_dir: Vector2 = Vector2.RIGHT
) -> void:
	if (
		not is_unstoppable
		and stage_ref != null
		and is_instance_valid(stage_ref)
		and trial_evade_bounds.size.x <= 0.0
		and enemy_data != null
	):
		var next_p: Vector2 = global_position + velocity * delta
		if (
			stage_ref.camera_bounds.has_point(next_p)
			and stage_ref.get_clearance_at(next_p) > enemy_data.foot_radius + 14.0
		):
			if _spatial_grid_mode and _world_mover != null and not _mover_sleep_queued:
				_set_mover_sleeping(true)
			global_position = next_p
			return

	if _world_mover != null and (_mover_sleep_queued or _world_mover.disabled):
		_set_mover_sleeping(false)
	move_and_slide()
	if get_slide_collision_count() > 0:
		for col_idx: int in range(get_slide_collision_count()):
			var col: KinematicCollision2D = get_slide_collision(col_idx)
			if col == null:
				continue
			var col_obj: Object = col.get_collider()
			var c_norm: Vector2 = col.get_normal()
			# Heavy unstoppable Boss/Elite rush damages destructible high walls on collision
			if is_unstoppable and col_obj is ArenaObstacle and c_norm.dot(desired_vel.normalized()) < -0.35:
				(col_obj as ArenaObstacle).apply_heavy_impact(col.get_position(), 2)
			# Local tangent obstacle steering with 0.6s side lock (eliminates wall-center jitter)
			if not (col_obj is CharacterBody2D) and c_norm.dot(nav_dir) < -0.25:
				if _steer_lock_timer <= 0.0:
					var tang_pos: Vector2 = Vector2(-nav_dir.y, nav_dir.x)
					var side_pick: float = 1.0
					if stage_ref != null and is_instance_valid(stage_ref):
						var cl_l: float = stage_ref.get_clearance_at(global_position + tang_pos * 28.0)
						var cl_r: float = stage_ref.get_clearance_at(global_position - tang_pos * 28.0)
						if absf(cl_l - cl_r) > 2.0:
							side_pick = 1.0 if cl_l >= cl_r else -1.0
						else:
							side_pick = 1.0 if velocity.dot(tang_pos) >= 0.0 else -1.0
					else:
						side_pick = 1.0 if velocity.dot(tang_pos) >= 0.0 else -1.0
					_steer_side_sign = side_pick
					_steer_lock_timer = StageBalance.STEER_SIDE_LOCK_SEC
			if _behavior != null:
				_behavior.on_slide_collision(c_norm)


func _perform_cast(dir_to_player: Vector2, has_high_los: bool = true) -> void:
	EnemyCombatOps.perform_cast(self, dir_to_player, has_high_los)


func _perform_boss_cast(dir_to_player: Vector2, cd_scale: float) -> void:
	EnemyCombatOps.perform_boss_cast(self, dir_to_player, cd_scale)


func _apply_facing(new_sign: float, force: bool = false) -> void:
	if not force and new_sign == facing_sign:
		return
	facing_sign = new_sign
	_sprite.flip_h = facing_sign < 0.0
	if enemy_data != null:
		_cast_anchor.position = Vector2(
			enemy_data.cast_anchor_offset.x * facing_sign,
			enemy_data.cast_anchor_offset.y
		)


func get_last_hit_dir() -> Vector2:
	return _last_hit_dir


func _update_hit_contact_and_uv(hit_source_pos: Vector2) -> Vector2:
	return EnemyCombatOps.update_hit_contact_and_uv(self, hit_source_pos)


func _trigger_local_flash(hit_uv: Vector2, color_rgb: Vector3, duration: float) -> void:
	EnemyCombatOps.trigger_local_flash(self, hit_uv, color_rgb, duration)


func _trigger_hit_jitter(dir: Vector2, duration: float) -> void:
	_hit_jitter_dir = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	_hit_jitter_timer = maxf(_hit_jitter_timer, duration)


func get_hp_trail_value() -> float:
	return _hp_trail_val


func _notify_hp_damage_for_trail() -> void:
	if _health == null:
		return
	if _health.current_hp < _hp_trail_val - 0.05:
		_hp_trail_val = minf(_hp_trail_val, maxf(_health.max_hp, _health.current_hp))
		_hp_trail_hold = HP_TRAIL_HOLD_SEC if _hp_trail_hold <= 0.0 else maxf(_hp_trail_hold, 0.09)
		_hp_trail_speed = maxf(
			_health.max_hp * 0.48, (_hp_trail_val - _health.current_hp) / HP_TRAIL_DRAIN_SEC
		)
	else:
		_hp_trail_val = _health.current_hp
		_hp_trail_hold = 0.0


func _tick_hp_trail(delta: float) -> void:
	if _health == null or (_hp_bar_bg != null and not _hp_bar_bg.visible):
		return
	if _hp_trail_val > _health.current_hp + 0.05:
		if _hp_trail_hold > 0.0:
			_hp_trail_hold = maxf(0.0, _hp_trail_hold - delta)
		else:
			_hp_trail_val = move_toward(_hp_trail_val, _health.current_hp, _hp_trail_speed * delta)
			_update_hp_bar()
	elif _hp_trail_val < _health.current_hp:
		_hp_trail_val = _health.current_hp
		_hp_trail_hold = 0.0
		_update_hp_bar()
	elif (
		enemy_data != null
		and enemy_data.tier == EnemyData.Tier.NORMAL
		and enemy_data.enemy_id != &"training_dummy"
		and _normal_hp_bar_timer > 0.0
	):
		_normal_hp_bar_timer = maxf(0.0, _normal_hp_bar_timer - delta)
		if _normal_hp_bar_timer <= 0.0:
			_hp_bar_bg.visible = false
			_release_normal_hp_bar_slot()


func _revive_from_behavior() -> void:
	if _health == null or enemy_data == null:
		return
	_health.reset(_health.max_hp, 0.0)
	_hp_trail_val = _health.max_hp
	_hp_trail_hold = 0.0
	_reset_marrow_statuses()
	if _sprite != null:
		_sprite.rotation = 0.0
		_sprite.modulate = Color.WHITE
	if _hp_bar_bg != null:
		_hp_bar_bg.visible = true
		_update_hp_bar()
	if _behavior != null:
		_behavior.on_revive()


func _update_hp_bar() -> void:
	if _health == null:
		return
	var max_hp_safe: float = maxf(_health.max_hp, 1.0)
	var ratio: float = clampf(_health.current_hp / max_hp_safe, 0.0, 1.0)
	var fill_w: float = _hp_bar_width * ratio
	if absf(_hp_bar_fill.size.x - fill_w) >= 0.40 or fill_w <= 0.01 or ratio >= 0.999:
		_hp_bar_fill.size.x = fill_w
	if _hp_bar_trail != null:
		var trail_ratio: float = clampf(maxf(_hp_trail_val, _health.current_hp) / max_hp_safe, 0.0, 1.0)
		var trail_w: float = _hp_bar_width * trail_ratio
		var show_tr: bool = (trail_w - fill_w) > 0.35
		if _hp_bar_trail.visible != show_tr:
			_hp_bar_trail.visible = show_tr
		if show_tr and absf(_hp_bar_trail.size.x - trail_w) >= 0.40:
			_hp_bar_trail.size.x = trail_w


func apply_boss_phase_clamp(incoming_dmg: float) -> float:
	return _apply_boss_phase_clamp(incoming_dmg)


func _apply_boss_phase_clamp(incoming_dmg: float) -> float:
	var clamped_damage: float = incoming_dmg
	if enemy_data != null and enemy_data.tier == EnemyData.Tier.BOSS:
		var locks: PackedFloat32Array = enemy_data.phase_locks
		if locks.is_empty():
			locks = PackedFloat32Array(
				[MonsterBalance.BOSS_PHASE2_HP_RATIO, MonsterBalance.BOSS_PHASE3_HP_RATIO]
			)
		if _next_phase_lock_idx < locks.size():
			var lock_hp: float = _health.max_hp * locks[_next_phase_lock_idx]
			if _health.current_hp - clamped_damage <= lock_hp:
				clamped_damage = maxf(1.0, _health.current_hp - lock_hp)
				_next_phase_lock_idx += 1
				boss_phase = _next_phase_lock_idx + 1
				_phase_lock_timer = MonsterBalance.BOSS_PHASE_LOCK_INVULN_SEC
				if _behavior != null:
					_behavior.on_boss_phase_changed(boss_phase)
				boss_phase_changed.emit(self, boss_phase)
	return clamped_damage


func _on_hurtbox_hit_received(damage: float, knockback: Vector2, _source: Node) -> void:
	if enemy_data == null or _health.is_dead:
		return

	# Check Boss 60% / 30% phase locks to prevent one-shot skipping of phases
	var clamped_damage: float = _apply_boss_phase_clamp(damage)

	# Optional lethal-damage intercept (e.g. #24 Mast Puppet breaks into 2s upper-torso crawler)
	if _behavior != null and _health.current_hp - clamped_damage <= 0.0:
		if _behavior.intercept_lethal_damage():
			clamped_damage = maxf(0.0, _health.current_hp - maxf(1.0, _health.max_hp * 0.25))

	_health.apply_damage_fast(clamped_damage)
	_notify_hp_damage_for_trail()
	_show_hp_bar_on_damage()
	if _hp_bar_bg.visible:
		_update_hp_bar()
	var current_uv := Vector2(0.5, 0.5)
	if _uses_horde_shader:
		var band_y: float = 0.26 if _horde_hit_band == 1 else (0.72 if _horde_hit_band == 2 else 0.48)
		current_uv = Vector2(
			0.26 if _horde_hit_side == 0 else (0.74 if _horde_hit_side == 2 else 0.50), band_y
		)
	else:
		current_uv = _sprite.get_instance_shader_parameter(&"hit_uv") as Vector2
		if current_uv == Vector2.ZERO:
			current_uv = Vector2(0.5, 0.5)
	if _last_hit_was_crit:
		_trigger_local_flash(current_uv, Vector3(1.0, 0.92, 0.52), 0.14)
		_trigger_hit_jitter(_last_hit_dir, 0.11)
	elif _last_hit_is_dot_tick:
		# Periodic DoT tick relies primarily on silhouette-clipped elemental surface FX
		# with an element-matched subtle pulse so burning oil flashes warm amber, not cyan.
		var dot_col: Vector3 = Vector3(0.92, 0.98, 1.0)
		if _last_hit_surface_fx == SurfaceFxMode.BURN:
			dot_col = Vector3(1.0, 0.84, 0.46)
		elif _last_hit_surface_fx == SurfaceFxMode.FROST:
			dot_col = Vector3(0.76, 0.97, 1.0)
		_trigger_local_flash(current_uv, dot_col, 0.06)
		_trigger_hit_jitter(_last_hit_dir, 0.04)
	else:
		_trigger_local_flash(current_uv, Vector3(1.0, 0.98, 0.92), 0.11)
		_trigger_hit_jitter(_last_hit_dir, 0.09)
	var resist: float = clampf(
		enemy_data.knockback_resist + (
			bonus_kb_resist
			if enemy_data.tier == EnemyData.Tier.NORMAL
			else 0.0
		),
		0.0,
		0.98
	)
	if knockback.length_squared() > 0.01 and (_behavior == null or not _behavior.is_unstoppable()):
		# Outward impact knockback overrides any lingering inward electric pull cleanly!
		_external_pull_vel = Vector2.ZERO
		_external_pull_timer = 0.0
		var impulse: Vector2 = knockback * (1.0 - resist)
		if _kb_recent_timer > 0.0:
			# Anti-snowplow: fast multi-hit / high attack speed applies diminished nudge instead of pushing
			# endlessly
			impulse *= 0.22
		# Preserve higher environmental/shrine shock velocities (e.g. M-01 Star Bell) instead of
		# truncating them
		var kb_cap: float = maxf(320.0, _knockback_vel.length())
		_knockback_vel = (_knockback_vel + impulse).limit_length(kb_cap)
		_kb_recent_timer = maxf(_kb_recent_timer, 0.18)
	var emit_pos: Vector2 = (
		_last_hit_contact_pos
		if _last_hit_contact_pos != Vector2.ZERO
		else get_torso_global_position()
	)
	damage_taken.emit(self, clamped_damage, _last_hit_was_crit, emit_pos, _last_hit_weapon_id)


func is_parabolic_launched() -> bool:
	return _launch_active


func get_parabolic_height_px() -> float:
	return _launch_height_px


func launch_parabolic_arc(
	impulse_vel: Vector2,
	peak_height_px: float = 56.0,
	duration_sec: float = 0.56,
	spin_rad_per_sec: float = 10.5
) -> bool:
	if enemy_data == null or _health == null or _health.is_dead:
		return false
	if (
		enemy_data.tier == EnemyData.Tier.BOSS
		or enemy_data.tier == EnemyData.Tier.MINI_BOSS
		or enemy_data.enemy_id == &"training_dummy"
		or is_behavior_unstoppable()
		or is_amber_frozen()
		or _launch_icd > 0.0
	):
		return false
	var vel_scale: float = 1.0
	var h_scale: float = 1.0
	var dur_scale: float = 1.0
	var spin_val: float = spin_rad_per_sec
	if enemy_data.tier == EnemyData.Tier.ELITE:
		vel_scale = 0.52
		h_scale = 0.44
		dur_scale = 0.68
		spin_val = clampf(spin_rad_per_sec * 0.32, -3.5, 3.5)
	var resist: float = clampf(enemy_data.knockback_resist + bonus_kb_resist, 0.0, 0.75)
	vel_scale *= (1.0 - resist * 0.45)
	if not _launch_active and _shadow != null:
		_launch_base_shadow_scale = maxf(0.5, _shadow.scale.x)
	_launch_active = true
	_launch_phase = 0
	_launch_elapsed = 0.0
	_launch_duration = maxf(0.24, duration_sec * dur_scale)
	_launch_peak_h = maxf(18.0, peak_height_px * h_scale)
	_launch_vel = impulse_vel * vel_scale
	_launch_spin = spin_val
	_launch_height_px = 0.0
	_launch_squash_timer = 0.0
	_launch_icd = _launch_duration * 0.72
	_knockback_vel = Vector2.ZERO
	z_index = 4
	return true


func _clear_parabolic_launch() -> void:
	if not _launch_active and _launch_height_px <= 0.0 and _launch_squash_timer <= 0.0:
		return
	_launch_active = false
	_launch_phase = 0
	_launch_elapsed = 0.0
	_launch_height_px = 0.0
	_launch_vel = Vector2.ZERO
	_launch_squash_timer = 0.0
	z_index = 0
	if _sprite != null:
		_sprite.rotation = 0.0
		_sprite.scale = Vector2.ONE
		_last_sprite_pos = Vector2(0.0, _base_sprite_y)
		_sprite.position = _last_sprite_pos
	if _shadow != null:
		var base_s: float = (
			_launch_base_shadow_scale
			if _launch_base_shadow_scale > 0.1
			else (clampf(enemy_data.foot_radius / 11.0, 0.9, 3.6) if enemy_data != null else 1.0)
		)
		_shadow.scale = Vector2(base_s, base_s)
		_shadow.modulate.a = 1.0


func _tick_parabolic_launch(delta: float) -> void:
	_launch_elapsed += delta
	var u: float = clampf(_launch_elapsed / maxf(_launch_duration, 0.08), 0.0, 1.0)
	var h: float = 4.0 * _launch_peak_h * u * (1.0 - u)
	_launch_height_px = h

	var ground_v: Vector2 = _launch_vel * lerpf(1.0, 0.65, u)
	velocity = ground_v
	if velocity.length_squared() > 1.0:
		_step_kinematic_body(delta, false, velocity.normalized())

	if _sprite != null:
		var sp_pos := Vector2(0.0, _base_sprite_y - roundf(h))
		_last_sprite_pos = sp_pos
		_sprite.position = sp_pos
		if _launch_phase == 0:
			_sprite.rotation += _launch_spin * delta
			_sprite.scale = Vector2.ONE
		else:
			_sprite.rotation = lerpf(_sprite.rotation, 0.0, minf(1.0, delta * 14.0))
			if _launch_squash_timer > 0.0:
				_launch_squash_timer = maxf(0.0, _launch_squash_timer - delta)
				var sq: float = _launch_squash_timer / 0.12
				_sprite.scale = Vector2(1.0 + 0.22 * sq, 1.0 - 0.20 * sq)
			else:
				_sprite.scale = Vector2.ONE

	if _shadow != null:
		var sh_mult: float = clampf(1.0 - h / 115.0, 0.36, 1.0)
		var base_s: float = maxf(0.5, _launch_base_shadow_scale)
		_shadow.scale = Vector2(base_s * sh_mult, base_s * sh_mult)
		_shadow.modulate.a = clampf(1.0 - h / 145.0, 0.34, 1.0)

	if u >= 1.0:
		if _launch_phase == 0:
			_launch_phase = 1
			_launch_elapsed = 0.0
			_launch_duration = 0.22
			_launch_peak_h = maxf(10.0, _launch_peak_h * 0.25)
			_launch_vel *= 0.36
			_launch_squash_timer = 0.12
			emit_melee_impact(&"heavy_land", global_position, Vector2.DOWN)
		else:
			_clear_parabolic_launch()


func _on_health_died() -> void:
	_clear_parabolic_launch()
	if _behavior != null:
		_behavior.on_death()
	if enemy_data != null and enemy_data.trait_explosive:
		chain_explosion_requested.emit(
			global_position,
			enemy_data.explosion_radius,
			enemy_data.explosion_damage * dmg_scale,
			self
		)
	if (
		enemy_data != null
		and enemy_data.death_split_count > 0
		and enemy_data.death_split_enemy_id != &""
	):
		minion_spawn_requested.emit(
			enemy_data.death_split_enemy_id, global_position, enemy_data.death_split_count
		)
	if enemy_data != null and enemy_data.death_hazard_kind != &"":
		enemy_hazard_requested.emit(
			enemy_data.death_hazard_kind, global_position, 64.0, enemy_data.contact_damage * dmg_scale, 3.0
		)
	died_with_data.emit(self, enemy_data, global_position)
