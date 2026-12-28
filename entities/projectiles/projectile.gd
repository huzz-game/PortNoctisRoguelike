class_name CombatProjectile
extends Area2D
## Pooled combat projectile supporting friendly & enemy factions, 3 penetration modes,
## true angular homing with torso tracking & target re-acquisition, prism refraction ribbons,
## crisp 3/4-perspective spinning boomerang chakram, TYPE_RECT hardware-batched Sprite2D trails,
## and zero-broadphase centralized swept-segment collision for 350+ projectile horde headroom.

signal despawned(proj: CombatProjectile)
signal hit_hurtbox(proj: CombatProjectile, target_hurtbox: HurtboxComponent)
signal hit_world_wall(
	proj: CombatProjectile, world_pos: Vector2, wall_normal: Vector2, bounced: bool
)
signal ricochet_finale(
	proj: CombatProjectile, world_pos: Vector2, burst_damage: float, burst_radius: float
)
signal sword_judgement_hit(
	proj: CombatProjectile, world_pos: Vector2, burst_damage: float, burst_radius: float
)

enum MotionType {
	STRAIGHT,
	HOMING,
	BOOMERANG,
	REFRACT,
	RICOCHET,
	REVERSE_NEEDLE,
}

const TEX_FRIENDLY: Texture2D = preload(
	"res://entities/projectiles/assets/proj_friendly_star_24x24.png"
)
const TEX_FIREFLY_BOLT: Texture2D = preload(
	"res://entities/projectiles/assets/proj_firefly_bolt_64x64.png"
)
const TEX_STAR_SCATTER: Texture2D = preload(
	"res://entities/projectiles/assets/proj_star_scatter_32x32.png"
)
const TEX_PRISM_BEAM: Texture2D = preload(
	"res://entities/projectiles/assets/proj_prism_beam_64x64.png"
)
const TEX_BOOMERANG: Texture2D = preload(
	"res://entities/projectiles/assets/proj_boomerang_blade_64x64.png"
)
const TEX_BEACON_RAY: Texture2D = preload("res://assets/vfx/pixelfx/w18_guide_ray.png")
const TEX_ENEMY: Texture2D = preload(
	"res://entities/projectiles/assets/proj_enemy_void_orb_24x24.png"
)
const TEX_TRAIL_WISP: Texture2D = preload("res://assets/vfx/pixelfx/trail_magic_wisp_64x16.png")
const TEX_TRAIL_PRISM: Texture2D = preload("res://assets/vfx/pixelfx/trail_prism_arc_64x16.png")
const MAT_HEAD_FRIENDLY: ShaderMaterial = preload(
	"res://entities/projectiles/mat_proj_head_friendly.tres"
)
const MAT_HEAD_SCATTER: ShaderMaterial = preload(
	"res://entities/projectiles/mat_proj_head_scatter.tres"
)
const MAT_HEAD_PRISM: ShaderMaterial = preload(
	"res://entities/projectiles/mat_proj_head_prism.tres"
)
const MAT_HEAD_ENEMY: ShaderMaterial = preload(
	"res://entities/projectiles/mat_proj_head_enemy.tres"
)
const MAT_TRAIL_GOLD: ShaderMaterial = preload(
	"res://entities/projectiles/mat_trail_friendly_gold.tres"
)
const MAT_TRAIL_PRISM: ShaderMaterial = preload(
	"res://entities/projectiles/mat_trail_friendly_prism.tres"
)
const MAT_TRAIL_ENEMY: ShaderMaterial = preload(
	"res://entities/projectiles/mat_trail_enemy_void.tres"
)
const DEFAULT_ANIM_FRAMES: SpriteFrames = preload(
	"res://assets/vfx/pixelfx/projectile_fx_frames.tres"
)

const TRAIL_TEX_W: float = 64.0
const TRAIL_TEX_H: float = 16.0
const BASE_HIT_RADIUS: float = 12.0

var is_enemy: bool = false
var cuttable: bool = false
var weapon_id: StringName = &""
var damage: float = 10.0
var is_crit: bool = false
var knockback: float = 80.0
var velocity: Vector2 = Vector2.RIGHT * 300.0
var speed: float = 300.0
var pierce_remaining: int = 0
var infinite_pierce: bool = false
var motion_type: int = MotionType.STRAIGHT
var max_lifetime: float = 2.0
var icd_seconds: float = SkillBalance.PROJECTILE_INFINITE_PIERCE_ICD_SEC
var managed_by_batch: bool = false
var spatial_grid_ref: SpatialGrid = null
var stage_ref: StageFieldBase = null
var can_crit_split: bool = false
var bonus_homing: bool = false
var is_awakened_shot: bool = false
var is_finale_sword: bool = false
var speed_decay_profile: bool = false
var trigger_depth: int = 0
var cuts_enemy_light_orbs: bool = false
var custom_visual_texture: Texture2D = null
var custom_visual_spec: VisualSpec = null
var visual_profile: StringName = &""
var on_hit_status_id: StringName = &""
var on_hit_status_duration: float = 0.0
var on_hit_status_magnitude: float = 0.0
var secondary_burst_mult: float = 0.0
var secondary_burst_radius: float = 64.0
var area_mult_ref: float = 1.0
var proj_serial_id: int = 0
var _ricochet_stacks: int = 0
var _ricochet_bounce_icd: float = 0.0
var _ricochet_rewound: bool = false
var _ricochet_base_damage: float = 10.0
var _ricochet_base_speed: float = 430.0
var _ricochet_base_scale: float = 1.0
var _reverse_phase: int = 0
var _reverse_saved_dir: Vector2 = Vector2.RIGHT
var _judgement_done: bool = false

var _elapsed: float = 0.0
var _returning: bool = false
var _wall_bounced: bool = false
var _bounced_wall_id: int = 0
var _wall_bounced_at: float = -1.0
var _return_target: Node2D = null
var _homing_target: Node2D = null
var _homing_reacquire_cd: float = 0.0
var _hit_cooldowns: Dictionary = {}
var _hit_once_ids: Dictionary = {}
var _hit_enemy_ids: Dictionary = {}
var _expired_cd_scratch: Array = []
var _grid_scratch: Array[EnemyBase] = []

var _use_trail: bool = true
var _trail_max_length: float = 42.0
var _trail_cur_length: float = 0.0
var _trail_width: float = 12.0
var _trail_tail_offset: float = 0.0
var _last_trail_ang: float = -999.0

var _base_visual_scale: float = 1.0
var _curve_sign: float = 1.0
var _wave_phase: float = 0.0

const BOOM_HIST_CAP: int = 8
const BOOM_UNFOLD_SEC: float = 0.15
const BOOM_RETRACT_START_DIST: float = 112.0
const BOOM_CATCH_DIST: float = 14.0
var _boom_size_mult: float = 1.0
var _boom_hist_pos: PackedVector2Array = PackedVector2Array()
var _boom_hist_rot: PackedFloat32Array = PackedFloat32Array()
var _boom_hist_frame: PackedInt32Array = PackedInt32Array()
var _boom_hist_scale: PackedFloat32Array = PackedFloat32Array()
var _boom_hist_head: int = 0
var _boom_hist_count: int = 0

@onready var _boom_shadow: Sprite2D = $BoomShadow
@onready var _boom_echo1: AnimatedSprite2D = $BoomEcho1
@onready var _boom_echo2: AnimatedSprite2D = $BoomEcho2
@onready var _boom_echo3: AnimatedSprite2D = $BoomEcho3
@onready var _trail: Sprite2D = $Trail
@onready var _visual_pivot: Node2D = $VisualPivot
@onready var _sprite: Sprite2D = $VisualPivot/Sprite2D
@onready var _anim_sprite: AnimatedSprite2D = $VisualPivot/AnimSprite
@onready var _col_shape: CollisionShape2D = $CollisionShape2D


func enable_batch_mode(grid: SpatialGrid, stage: StageFieldBase) -> void:
	managed_by_batch = true
	spatial_grid_ref = grid
	stage_ref = stage
	set_physics_process(false)
	set_notify_transform(false)
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	if _col_shape != null:
		_col_shape.disabled = true
		_col_shape.set_deferred("disabled", true)


func on_pool_set_collision_immediate(enabled: bool) -> void:
	if managed_by_batch or not enabled:
		set_notify_transform(false)
		monitoring = false
		monitorable = false
		if _col_shape != null:
			_col_shape.disabled = true
	else:
		set_notify_transform(true)
		monitoring = collision_mask != 0
		monitorable = true
		if _col_shape != null:
			_col_shape.disabled = false


func on_pool_set_collision_active(enabled: bool) -> void:
	if managed_by_batch or not enabled:
		set_notify_transform(false)
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
		if _col_shape != null:
			_col_shape.set_deferred("disabled", true)
	else:
		set_notify_transform(true)
		set_deferred("monitoring", collision_mask != 0)
		set_deferred("monitorable", true)
		if _col_shape != null:
			_col_shape.set_deferred("disabled", false)


static func _enemy_dedup_key(node_ref: Object) -> int:
	if node_ref is EnemyBase:
		var eb: EnemyBase = node_ref as EnemyBase
		if eb.spawn_serial_id > 0:
			return eb.spawn_serial_id
	if node_ref is HurtboxComponent:
		var hb: HurtboxComponent = node_ref as HurtboxComponent
		if hb.owner is EnemyBase:
			var eb2: EnemyBase = hb.owner as EnemyBase
			if eb2.spawn_serial_id > 0:
				return eb2.spawn_serial_id
	return node_ref.get_instance_id() if node_ref != null else 0


func can_hit_enemy(enemy: EnemyBase) -> bool:
	if enemy == null:
		return false
	var ekey: int = _enemy_dedup_key(enemy)
	if not infinite_pierce:
		return not _hit_enemy_ids.has(ekey)
	var hb: HurtboxComponent = enemy.get_hurtbox()
	return hb != null and not _hit_cooldowns.has(ekey)


func get_hit_once_count() -> int:
	return _hit_enemy_ids.size()


func on_pool_acquire() -> void:
	_reset_trail(false)
	_reset_boomerang_visuals(false)
	if managed_by_batch:
		set_physics_process(false)
		set_notify_transform(false)


func on_pool_release() -> void:
	_reset_trail(false)
	_reset_boomerang_visuals(false)
	if _anim_sprite != null:
		_anim_sprite.stop()
		_anim_sprite.sprite_frames = DEFAULT_ANIM_FRAMES
		_anim_sprite.material = null
		_anim_sprite.speed_scale = 1.0
		_anim_sprite.flip_h = false
	if is_in_group("friendly_projectiles"):
		remove_from_group("friendly_projectiles")
	cuts_enemy_light_orbs = false
	custom_visual_texture = null
	custom_visual_spec = null
	visual_profile = &""
	_homing_target = null
	_return_target = null


func get_trail_current_length() -> float:
	return _trail_cur_length if (_trail != null and _trail.visible) else 0.0


func get_trail_width() -> float:
	return _trail_width


func get_hit_radius() -> float:
	return BASE_HIT_RADIUS * maxf(absf(scale.x), 0.25)


func setup_friendly(
	start_pos: Vector2,
	dir: Vector2,
	proj_speed: float,
	proj_damage: float,
	crit: bool,
	kb: float,
	pierce: int,
	inf_pierce: bool,
	m_type: int,
	src_weapon: StringName,
	lifetime: float = 2.0,
	scale_mult: float = 1.0,
	return_owner: Node2D = null,
	tint: Color = Color(1.0, 0.94, 0.72, 0.92)
) -> void:
	is_enemy = false
	cuttable = false
	if not is_in_group("friendly_projectiles"):
		add_to_group("friendly_projectiles")
	weapon_id = src_weapon
	global_position = start_pos
	rotation = 0.0
	reset_physics_interpolation()
	var launch_dir: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
	speed = maxf(proj_speed, 40.0)
	velocity = launch_dir * speed
	damage = proj_damage
	is_crit = crit
	knockback = kb
	pierce_remaining = maxi(0, pierce)
	infinite_pierce = inf_pierce
	motion_type = m_type
	max_lifetime = maxf(lifetime, 0.2)
	_elapsed = 0.0
	_returning = false
	_wall_bounced = false
	_bounced_wall_id = 0
	_wall_bounced_at = -1.0
	_return_target = return_owner
	_homing_target = null
	_homing_reacquire_cd = 0.0
	_hit_cooldowns.clear()
	_hit_once_ids.clear()
	_hit_enemy_ids.clear()
	can_crit_split = (
		m_type == MotionType.STRAIGHT
		or m_type == MotionType.HOMING
		or m_type == MotionType.REFRACT
	)
	bonus_homing = false
	is_awakened_shot = false
	is_finale_sword = false
	# Resolve declarative visual profile & speed-decay strictly from WeaponSpec (zero weapon_id
	# hardcoding).
	var resolved_profile: StringName = visual_profile
	var resolved_speed_decay: bool = false
	if resolved_profile == &"" and src_weapon != &"":
		var reg_w: WeaponData = ContentRegistry.get_weapon(src_weapon)
		if reg_w != null:
			var wspec: WeaponSpec = reg_w.get_compiled_spec()
			if wspec != null:
				resolved_profile = wspec.view_binding
				resolved_speed_decay = wspec.speed_decay_profile
	speed_decay_profile = resolved_speed_decay
	trigger_depth = 0
	on_hit_status_id = &""
	on_hit_status_duration = 0.0
	on_hit_status_magnitude = 0.0
	secondary_burst_mult = 0.0
	secondary_burst_radius = 64.0
	area_mult_ref = 1.0
	_ricochet_stacks = 0
	_ricochet_bounce_icd = 0.0
	_ricochet_rewound = false
	_ricochet_base_damage = proj_damage
	_ricochet_base_speed = speed
	_ricochet_base_scale = scale_mult
	_reverse_phase = 0
	_reverse_saved_dir = launch_dir
	_judgement_done = false
	_curve_sign = 1.0 if (proj_serial_id % 2 == 0) else -1.0
	_wave_phase = fmod(float(proj_serial_id % 628) * 0.01, TAU)

	if not managed_by_batch:
		collision_layer = 64
		collision_mask = 32 | StageBalance.LAYER_WORLD
	scale = Vector2(scale_mult, scale_mult)

	_base_visual_scale = 1.0
	var use_anim: bool = false
	var use_custom_anim: bool = false
	var anim_mat: Material = null
	var head_mat: Material = MAT_HEAD_SCATTER
	var head_z: int = 16
	_use_trail = true
	_trail.material = MAT_TRAIL_GOLD
	_trail.texture = TEX_TRAIL_WISP
	_trail.self_modulate = Color(1.0, 0.96, 0.86, 0.96)
	_trail.z_index = 12
	_trail_max_length = 30.0 * scale_mult
	_trail_tail_offset = 0.0
	_trail_width = 11.5 * scale_mult

	# Priority 1: Explicit declarative VisualSpec (Mod or promoted vanilla) — pure data, never polluted
	# by legacy presets.
	if custom_visual_spec != null and custom_visual_spec.texture != null:
		var resolved_mod_mat: Material = _resolve_mod_material(custom_visual_spec)
		head_mat = resolved_mod_mat
		_base_visual_scale = custom_visual_spec.scale_factor
		if custom_visual_spec.z_band >= 4:
			head_z = clampi(custom_visual_spec.z_band, 4, 20)
		if custom_visual_spec.is_animated():
			use_anim = true
			use_custom_anim = true
			anim_mat = resolved_mod_mat
		else:
			_sprite.texture = custom_visual_spec.texture
	else:
		# Priority 2: Declarative WeaponSpec.view_binding profile (shared identically by official &
		# Mod/patched weapons).
		match resolved_profile:
			&"firefly_bolt":
				_sprite.texture = TEX_FIREFLY_BOLT
				head_mat = MAT_HEAD_FRIENDLY
				head_z = 15
				_base_visual_scale = 0.74
				_trail_max_length = 42.0 * scale_mult
				_trail_tail_offset = 0.0
				_trail_width = 13.0 * scale_mult
			&"star_scatter":
				_sprite.texture = TEX_STAR_SCATTER
				head_mat = MAT_HEAD_SCATTER
				head_z = 16
				_base_visual_scale = 1.0
				_trail_max_length = 24.0 * scale_mult
				_trail_tail_offset = 1.0
				_trail_width = 10.0 * scale_mult
			&"prism_beam":
				_sprite.texture = TEX_PRISM_BEAM
				head_mat = MAT_HEAD_PRISM
				head_z = 17
				_base_visual_scale = 0.86
				_trail.material = MAT_TRAIL_PRISM
				_trail.texture = TEX_TRAIL_PRISM
				_trail.self_modulate = Color(0.92, 0.98, 1.0, 0.98)
				_trail.z_index = 13
				_trail_max_length = 54.0 * scale_mult
				_trail_tail_offset = 0.0
				_trail_width = 12.0 * scale_mult
			&"boomerang_star":
				_sprite.texture = TEX_BOOMERANG
				head_z = 17
				use_anim = true
				_use_trail = false
				_base_visual_scale = 0.96
			&"timesand_saw":
				_sprite.texture = TEX_BOOMERANG
				head_z = 17
				use_anim = true
				_use_trail = true
				_trail.material = MAT_TRAIL_PRISM
				_trail.texture = TEX_TRAIL_PRISM
				_trail.self_modulate = Color(0.86, 0.96, 1.0, 0.85)
				_trail.z_index = 13
				_trail_max_length = 28.0 * scale_mult
				_trail_tail_offset = 0.0
				_trail_width = 9.0 * scale_mult
				_base_visual_scale = 1.0
			&"star_swords":
				_sprite.texture = TEX_PRISM_BEAM
				head_z = 17
				use_anim = true
				_use_trail = true
				_trail.material = MAT_TRAIL_PRISM
				_trail.texture = TEX_TRAIL_PRISM
				_trail.self_modulate = Color(0.92, 0.98, 1.0, 0.96)
				_trail.z_index = 13
				_trail_max_length = 46.0 * scale_mult
				_trail_tail_offset = 0.0
				_trail_width = 10.5 * scale_mult
				_base_visual_scale = 1.0
			&"beacon_ray":
				_sprite.texture = TEX_BEACON_RAY
				head_mat = MAT_HEAD_PRISM
				head_z = 16
				_base_visual_scale = 1.0
				_trail.material = MAT_TRAIL_PRISM
				_trail.texture = TEX_TRAIL_PRISM
				_trail.self_modulate = Color(0.84, 0.97, 1.0, 0.90)
				_trail.z_index = 13
				_trail_max_length = 40.0 * scale_mult
				_trail_tail_offset = 0.0
				_trail_width = 8.0 * scale_mult
			_:
				_sprite.texture = custom_visual_texture if custom_visual_texture != null else TEX_FRIENDLY
				head_mat = MAT_HEAD_SCATTER
				head_z = 16
				_base_visual_scale = 1.0
				_trail_max_length = 30.0 * scale_mult
				_trail_tail_offset = 0.0
				_trail_width = 11.5 * scale_mult

	_visual_pivot.z_index = head_z

	_sprite.material = head_mat
	_sprite.modulate = tint
	_sprite.scale = Vector2.ONE
	_sprite.visible = not use_anim

	_anim_sprite.material = anim_mat
	_anim_sprite.modulate = tint if use_custom_anim else Color(1.0, 1.0, 1.0, 1.0)
	_anim_sprite.scale = Vector2.ONE
	_anim_sprite.visible = use_anim
	var is_boom: bool = (motion_type == MotionType.BOOMERANG)
	_anim_sprite.flip_h = is_boom and (_curve_sign < 0.0)
	_anim_sprite.speed_scale = 1.22 if is_boom else 1.0
	if use_custom_anim and custom_visual_spec != null:
		var mod_anim: StringName = &"mod_proj"
		var mod_sf: SpriteFrames = custom_visual_spec.get_or_build_sprite_frames(mod_anim, true)
		_anim_sprite.sprite_frames = mod_sf
		_anim_sprite.frame = 0
		_anim_sprite.play(mod_anim)
	elif use_anim:
		if _anim_sprite.sprite_frames != DEFAULT_ANIM_FRAMES:
			_anim_sprite.sprite_frames = DEFAULT_ANIM_FRAMES
		if resolved_profile == &"timesand_saw":
			_anim_sprite.play(&"timesand_saw")
		elif resolved_profile == &"star_swords":
			_anim_sprite.play(&"star_sword")
		else:
			_anim_sprite.play(&"boomerang_chakram")
	else:
		if _anim_sprite.sprite_frames != DEFAULT_ANIM_FRAMES:
			_anim_sprite.sprite_frames = DEFAULT_ANIM_FRAMES
		_anim_sprite.stop()

	_boom_size_mult = 0.26 if is_boom else 1.0
	var init_vis_s: float = _base_visual_scale * _boom_size_mult
	_visual_pivot.scale = Vector2(init_vis_s, init_vis_s)
	_visual_pivot.rotation = 0.0 if is_boom else velocity.angle()
	_reset_trail(_use_trail)
	_reset_boomerang_visuals(is_boom)


func setup_enemy(
	start_pos: Vector2,
	dir: Vector2,
	proj_speed: float,
	proj_damage: float,
	is_cuttable: bool = true,
	lifetime: float = 4.0,
	scale_mult: float = 1.0
) -> void:
	is_enemy = true
	if is_in_group("friendly_projectiles"):
		remove_from_group("friendly_projectiles")
	cuttable = is_cuttable
	weapon_id = &"enemy_orb"
	visual_profile = &""
	global_position = start_pos
	rotation = 0.0
	reset_physics_interpolation()
	var launch_dir: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
	speed = maxf(proj_speed, 40.0)
	velocity = launch_dir * speed
	damage = proj_damage
	is_crit = false
	knockback = 40.0
	pierce_remaining = 0
	infinite_pierce = false
	motion_type = MotionType.STRAIGHT
	max_lifetime = maxf(lifetime, 0.5)
	_elapsed = 0.0
	_returning = false
	_wall_bounced = false
	_bounced_wall_id = 0
	_wall_bounced_at = -1.0
	_return_target = null
	_homing_target = null
	_hit_cooldowns.clear()
	_hit_once_ids.clear()
	_hit_enemy_ids.clear()
	can_crit_split = false
	bonus_homing = false
	is_awakened_shot = false
	is_finale_sword = false
	area_mult_ref = 1.0
	_ricochet_stacks = 0
	_ricochet_bounce_icd = 0.0
	_ricochet_rewound = false
	_ricochet_base_damage = proj_damage
	_ricochet_base_speed = speed
	_ricochet_base_scale = scale_mult
	_reverse_phase = 0
	_reverse_saved_dir = launch_dir
	_judgement_done = false
	_curve_sign = 1.0 if (proj_serial_id % 2 == 0) else -1.0
	_wave_phase = fmod(float(proj_serial_id % 628) * 0.01, TAU)

	if not managed_by_batch:
		collision_layer = 128
		collision_mask = 16 | StageBalance.LAYER_WORLD
	scale = Vector2(scale_mult, scale_mult)

	_base_visual_scale = 0.92 if is_cuttable else 1.06
	_use_trail = true
	_sprite.texture = TEX_ENEMY
	_sprite.material = MAT_HEAD_ENEMY
	_sprite.modulate = Color(0.88, 0.72, 0.96, 0.94) if is_cuttable else Color(1.0, 1.0, 1.0, 1.0)
	_sprite.scale = Vector2.ONE
	_sprite.visible = true
	_anim_sprite.visible = false
	_anim_sprite.stop()
	if _anim_sprite.sprite_frames != DEFAULT_ANIM_FRAMES:
		_anim_sprite.sprite_frames = DEFAULT_ANIM_FRAMES
	_anim_sprite.material = null
	custom_visual_spec = null
	custom_visual_texture = null

	_trail.material = MAT_TRAIL_ENEMY
	_trail.texture = TEX_TRAIL_WISP
	_trail.self_modulate = (
		Color(0.86, 0.66, 0.98, 0.90) if is_cuttable else Color(1.0, 0.94, 0.96, 0.98)
	)
	_trail.z_index = 11 if is_cuttable else 12
	_trail_max_length = (24.0 if is_cuttable else 34.0) * scale_mult
	_trail_tail_offset = 0.0
	_trail_width = (10.5 if is_cuttable else 13.5) * scale_mult

	_visual_pivot.z_index = 17 if is_cuttable else 18
	_visual_pivot.scale = Vector2(_base_visual_scale, _base_visual_scale)
	_visual_pivot.rotation = velocity.angle()
	_reset_trail(true)
	_reset_boomerang_visuals(false)


func _resolve_mod_material(vspec: VisualSpec) -> Material:
	if vspec == null:
		return MAT_HEAD_SCATTER
	if vspec.shared_material != null:
		return vspec.shared_material
	match vspec.preset_material_key:
		&"friendly_flame":
			return MAT_HEAD_FRIENDLY
		&"friendly_scatter":
			return MAT_HEAD_SCATTER
		&"friendly_prism":
			return MAT_HEAD_PRISM
		&"unshaded_add":
			return VisualSpec.get_shared_blend_material(&"blend_add")
		&"unshaded_mix":
			return VisualSpec.get_shared_blend_material(&"blend_mix")
		&"none":
			return null
		_:
			return VisualSpec.get_shared_blend_material(vspec.blend_mode)


func set_homing_target(target: Node2D) -> void:
	_homing_target = target


func set_curve_direction(sign_val: float) -> void:
	_curve_sign = -1.0 if sign_val < 0.0 else 1.0
	if _anim_sprite != null and _anim_sprite.visible:
		_anim_sprite.flip_h = _curve_sign < 0.0


func get_visual_rotation() -> float:
	if _visual_pivot != null:
		return _visual_pivot.rotation
	return rotation


func force_despawn() -> void:
	_reset_trail(false)
	_reset_boomerang_visuals(false)
	despawned.emit(self)


func try_step_fast_open_orb(delta: float, active_stage: StageFieldBase, spin_tick: bool) -> bool:
	if _elapsed < 0.14:
		return false
	var prev_p: Vector2 = global_position
	var next_p: Vector2 = prev_p + velocity * delta
	if active_stage != null and active_stage.has_high_wall_near_segment(prev_p, next_p):
		return false
	_elapsed += delta
	if _elapsed >= max_lifetime:
		_emit_despawn()
		return true
	global_position = next_p
	if spin_tick:
		var spin_rate: float = 3.8 if cuttable else 5.2
		_visual_pivot.rotation += spin_rate * _curve_sign * (delta * 4.0)
	return true


func _physics_process(delta: float) -> void:
	if managed_by_batch:
		return
	var prev_pos: Vector2 = step_motion_and_walls(delta, stage_ref)
	if prev_pos.x < -500000.0:
		return
	if infinite_pierce:
		for area: Area2D in get_overlapping_areas():
			if area is HurtboxComponent:
				_handle_hurtbox_overlap(area as HurtboxComponent)


## Advances projectile motion & high-wall collision for one physics step.
## Returns `prev_pos` if projectile remains active for hurtbox sweep, or `Vector2(-999999, -999999)`
## if stopped/despawned.
func step_motion_and_walls(delta: float, active_stage: StageFieldBase = null) -> Vector2:
	_elapsed += delta
	if _elapsed >= max_lifetime:
		_emit_despawn()
		return Vector2(-999999.0, -999999.0)

	_tick_hit_cooldowns(delta)
	if _ricochet_bounce_icd > 0.0:
		_ricochet_bounce_icd = maxf(0.0, _ricochet_bounce_icd - delta)

	if motion_type == MotionType.HOMING and not is_enemy:
		_step_homing(delta)
	elif motion_type == MotionType.BOOMERANG and not is_enemy:
		if _step_boomerang(delta):
			return Vector2(-999999.0, -999999.0)
	elif motion_type == MotionType.RICOCHET and not is_enemy:
		_step_ricochet(delta)
	elif motion_type == MotionType.REVERSE_NEEDLE and is_enemy:
		_step_reverse_needle(delta)
	elif motion_type == MotionType.REFRACT and not is_enemy:
		if bonus_homing:
			_apply_gentle_homing(delta, 2.2)
			_visual_pivot.rotation = velocity.angle()
	else:
		if speed_decay_profile and not is_enemy:
			var life_t: float = clampf(_elapsed / max_lifetime, 0.0, 1.0)
			var cur_spd: float = speed * lerpf(1.26, 0.78, life_t)
			velocity = velocity.normalized() * cur_spd
			if bonus_homing:
				_apply_gentle_homing(delta, 2.0)
				_visual_pivot.rotation = velocity.angle()
		elif is_enemy:
			var spin_rate: float = 3.8 if cuttable else 5.2
			_visual_pivot.rotation += spin_rate * _curve_sign * delta
		else:
			if bonus_homing:
				_apply_gentle_homing(delta, 2.2)
				_visual_pivot.rotation = velocity.angle()

	var prev_pos: Vector2 = global_position
	var next_pos: Vector2 = prev_pos + velocity * delta
	if _check_world_wall_segment(prev_pos, next_pos, active_stage):
		return Vector2(-999999.0, -999999.0)

	global_position = next_pos
	if _use_trail:
		_step_sprite_trail(prev_pos.distance_to(next_pos), false)
	elif motion_type == MotionType.BOOMERANG and not is_enemy:
		_step_boomerang_echoes()
	return prev_pos


func resolve_hurtbox_overlap(hurtbox: HurtboxComponent) -> void:
	if hurtbox != null and visible:
		_handle_hurtbox_overlap(hurtbox)


func _apply_gentle_homing(delta: float, max_turn_rad: float) -> void:
	if not _is_valid_homing_target(_homing_target):
		_homing_target = _find_next_homing_target(420.0)
	if _homing_target == null:
		return
	var aim_pos: Vector2 = _get_target_aim_position(_homing_target)
	var to_t: Vector2 = aim_pos - global_position
	if to_t.length_squared() <= 4.0:
		return
	var cur_ang: float = velocity.angle()
	var diff: float = wrapf(to_t.angle() - cur_ang, -PI, PI)
	cur_ang += clampf(diff, -max_turn_rad * delta, max_turn_rad * delta)
	velocity = Vector2.RIGHT.rotated(cur_ang) * maxf(velocity.length(), speed)


func _step_ricochet(delta: float) -> void:
	_visual_pivot.rotation = 0.0
	if _return_target != null and is_instance_valid(_return_target):
		var center: Vector2 = _return_target.global_position
		var offset_v: Vector2 = global_position - center
		var ring_r: float = SkillBalance.SAW_VIRTUAL_RING_RADIUS_PX
		var dist: float = offset_v.length()
		if dist >= ring_r and velocity.dot(offset_v) > 0.0 and _ricochet_bounce_icd <= 0.0:
			var inward_n: Vector2 = -offset_v.normalized()
			global_position = center + offset_v.normalized() * (ring_r - 4.0)
			_apply_ricochet_bounce(inward_n, global_position)
	var _unused: float = delta


func _apply_ricochet_bounce(normal: Vector2, hit_pos: Vector2) -> void:
	var n: Vector2 = normal.normalized() if normal.length_squared() > 0.001 else (
		-velocity.normalized()
	)
	_ricochet_bounce_icd = SkillBalance.SAW_BOUNCE_ICD_SEC
	velocity = velocity.bounce(n)
	if is_awakened_shot and _ricochet_stacks < SkillBalance.SAW_AWAKENED_MAX_STACKS:
		_ricochet_stacks += 1
		var stack_f: float = float(_ricochet_stacks)
		damage = _ricochet_base_damage * (1.0 + stack_f * SkillBalance.SAW_AWAKENED_DMG_PER_BOUNCE)
		speed = _ricochet_base_speed * (1.0 + stack_f * SkillBalance.SAW_AWAKENED_SPEED_PER_BOUNCE)
		velocity = velocity.normalized() * speed
		var new_s: float = _ricochet_base_scale * (
			1.0
			+ stack_f * SkillBalance.SAW_AWAKENED_RADIUS_PER_BOUNCE
		)
		scale = Vector2(new_s, new_s)
		if _ricochet_stacks >= SkillBalance.SAW_AWAKENED_MAX_STACKS and not _ricochet_rewound:
			_ricochet_rewound = true
			can_crit_split = false
			var burst_r: float = SkillBalance.SAW_REWIND_SLASH_RADIUS_PX * clampf(
				sqrt(area_mult_ref), 0.9, 1.4
			)
			ricochet_finale.emit(self, hit_pos, damage * SkillBalance.SAW_REWIND_SLASH_MULT, burst_r)
	hit_world_wall.emit(self, hit_pos, n, true)


func _step_reverse_needle(_delta: float) -> void:
	# Region 3 #38 Reverse Needle: 1.1s outbound -> 0.45s hover telegraph -> 1.15x return!
	if _reverse_phase == 0 and _elapsed >= 1.10:
		_reverse_phase = 1
		velocity = Vector2.ZERO
		_sprite.modulate = Color(1.0, 0.42, 0.50, 1.0)
	elif _reverse_phase == 1 and _elapsed >= 1.55:
		_reverse_phase = 2
		velocity = -_reverse_saved_dir * (speed * 1.15)
		_visual_pivot.rotation = velocity.angle()
		_sprite.modulate = Color(1.0, 0.85, 0.95, 1.0)
	elif _reverse_phase != 1:
		_visual_pivot.rotation = velocity.angle()


func _step_homing(delta: float) -> void:
	if not _is_valid_homing_target(_homing_target):
		_homing_target = null
		if _homing_reacquire_cd > 0.0:
			_homing_reacquire_cd -= delta
		else:
			_homing_target = _find_next_homing_target(460.0)
			if _homing_target == null:
				_homing_reacquire_cd = 0.08

	var cur_angle: float = velocity.angle()
	if _homing_target != null:
		var aim_pos: Vector2 = _get_target_aim_position(_homing_target)
		var to_target: Vector2 = aim_pos - global_position
		var dist: float = to_target.length()
		if dist > 2.0:
			var desired_angle: float = to_target.angle()
			var ramp: float = clampf(_elapsed / 0.20, 0.0, 1.0)
			var turn_rate: float = lerpf(5.8, 11.5, ramp)
			var angle_diff: float = wrapf(desired_angle - cur_angle, -PI, PI)
			cur_angle += clampf(angle_diff, -turn_rate * delta, turn_rate * delta)
			var sway_weight: float = clampf((dist - 55.0) / 140.0, 0.0, 1.0)
			cur_angle += sin(_elapsed * 11.5 + _wave_phase) * 1.15 * sway_weight * delta
	else:
		cur_angle += sin(_elapsed * 8.5 + _wave_phase) * 1.65 * delta

	velocity = Vector2.RIGHT.rotated(cur_angle) * speed
	_visual_pivot.rotation = cur_angle
	_sprite.scale = Vector2.ONE


func _step_boomerang(delta: float) -> bool:
	var split_time: float = max_lifetime * 0.44
	if not _returning and _elapsed >= split_time:
		_returning = true

	var retract_mult: float = 1.0
	if not _returning:
		var out_t: float = clampf(_elapsed / maxf(split_time, 0.05), 0.0, 1.0)
		var cur_ang: float = velocity.angle() + _curve_sign * lerpf(1.35, 2.65, out_t) * delta
		var cur_spd: float = speed * lerpf(1.24, 0.36, out_t * out_t)
		velocity = Vector2.RIGHT.rotated(cur_ang) * cur_spd
	elif _return_target != null and is_instance_valid(_return_target):
		var target_pos: Vector2 = _return_target.global_position
		if _return_target.has_method("get_weapon_anchor_global"):
			target_pos = _return_target.call("get_weapon_anchor_global") as Vector2
		var back_vec: Vector2 = target_pos - global_position
		var back_dist: float = back_vec.length()
		if back_dist <= BOOM_CATCH_DIST:
			_emit_despawn()
			return true
		if back_dist < BOOM_RETRACT_START_DIST:
			var close_t: float = clampf(
				(back_dist - BOOM_CATCH_DIST) / maxf(BOOM_RETRACT_START_DIST - BOOM_CATCH_DIST, 1.0),
				0.0,
				1.0
			)
			retract_mult = lerpf(0.20, 1.0, pow(close_t, 0.85))
		var ret_t: float = clampf(
			(_elapsed - split_time) / maxf(max_lifetime - split_time, 0.1), 0.0, 1.0
		)
		var cur_ang: float = velocity.angle()
		var desired_ang: float = back_vec.angle()
		var angle_diff: float = wrapf(desired_ang - cur_ang, -PI, PI)
		var turn_rate: float = lerpf(18.5, 11.0, clampf(back_dist / BOOM_RETRACT_START_DIST, 0.0, 1.0))
		cur_ang += clampf(angle_diff, -turn_rate * delta, turn_rate * delta)
		var ret_spd: float = speed * lerpf(0.60, 1.38, ret_t)
		velocity = Vector2.RIGHT.rotated(cur_ang) * ret_spd

	var unfold_mult: float = 1.0
	if _elapsed < BOOM_UNFOLD_SEC:
		var u: float = clampf(_elapsed / BOOM_UNFOLD_SEC, 0.0, 1.0)
		var inv: float = 1.0 - u
		var ease_val: float = 1.0 - inv * inv * inv + sin(u * PI) * 0.09
		unfold_mult = clampf(lerpf(0.26, 1.0, ease_val), 0.26, 1.06)
	var rem_life: float = max_lifetime - _elapsed
	if rem_life < 0.16:
		retract_mult = minf(retract_mult, lerpf(0.20, 1.0, clampf(rem_life / 0.16, 0.0, 1.0)))

	_boom_size_mult = unfold_mult * retract_mult
	var vis_s: float = _base_visual_scale * _boom_size_mult
	_visual_pivot.scale = Vector2(vis_s, vis_s)
	if _boom_shadow != null:
		_boom_shadow.scale = Vector2(1.08, 0.94) * _boom_size_mult
		_boom_shadow.modulate.a = 0.56 * clampf(_boom_size_mult, 0.18, 1.0)

	_visual_pivot.rotation = clampf((velocity.x / maxf(speed, 1.0)) * 0.08, -0.08, 0.08)
	var spd_ratio: float = clampf(velocity.length() / maxf(speed, 1.0), 0.35, 1.45)
	var retract_spin_boost: float = lerpf(1.22, 1.0, clampf(retract_mult, 0.22, 1.0))
	_anim_sprite.speed_scale = lerpf(
		0.95, 1.25, clampf((spd_ratio - 0.35) / 1.05, 0.0, 1.0)
	) * retract_spin_boost
	return false


func _is_valid_homing_target(target: Node2D) -> bool:
	if target == null or not is_instance_valid(target) or not target.visible:
		return false
	if _hit_enemy_ids.has(_enemy_dedup_key(target)):
		return false
	if target is EnemyBase:
		var eb: EnemyBase = target as EnemyBase
		return not eb.is_amber_frozen() and not eb.is_dead_fast()
	var hc: HealthComponent = target.get_node_or_null("Health") as HealthComponent
	if hc != null and hc.is_dead:
		return false
	return true


func _has_clear_wall_sight(target_pos: Vector2) -> bool:
	if stage_ref != null and is_instance_valid(stage_ref):
		if (
			stage_ref.camera_bounds.has_point(global_position)
			and stage_ref.camera_bounds.has_point(target_pos)
		):
			return stage_ref.has_high_wall_line_of_sight(global_position, target_pos)
	if not is_inside_tree() or get_world_2d() == null:
		return true
	if global_position.distance_squared_to(target_pos) <= 16.0:
		return true
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var rq: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		global_position, target_pos, StageBalance.LAYER_WORLD
	)
	rq.collide_with_bodies = true
	rq.collide_with_areas = false
	return space.intersect_ray(rq).is_empty()


func _pick_best_from_grid_scratch(max_d2: float, ignore_owner: Node) -> Node2D:
	var best1: EnemyBase = null
	var best1_d2: float = max_d2
	var best1_aim := Vector2.ZERO
	var best2: EnemyBase = null
	var best2_d2: float = max_d2
	var best2_aim := Vector2.ZERO
	var n_cand: int = _grid_scratch.size()
	var stride: int = 1 if n_cand <= 28 else maxi(1, int(floorf(float(n_cand) / 24.0)))
	var idx: int = 0
	while idx < n_cand:
		var enemy_node: EnemyBase = _grid_scratch[idx]
		idx += stride
		if enemy_node == ignore_owner or not _is_valid_homing_target(enemy_node):
			continue
		var aim_p: Vector2 = enemy_node.get_torso_global_position()
		var d2: float = global_position.distance_squared_to(aim_p)
		if d2 < best1_d2:
			best2 = best1
			best2_d2 = best1_d2
			best2_aim = best1_aim
			best1 = enemy_node
			best1_d2 = d2
			best1_aim = aim_p
		elif d2 < best2_d2:
			best2 = enemy_node
			best2_d2 = d2
			best2_aim = aim_p
	if best1 == null:
		return null
	if _has_clear_wall_sight(best1_aim):
		return best1
	if best2 != null and _has_clear_wall_sight(best2_aim):
		return best2
	return best1


func _find_next_homing_target(max_dist: float, ignore_owner: Node = null) -> Node2D:
	if spatial_grid_ref != null:
		var near_r: float = minf(120.0, max_dist)
		spatial_grid_ref.query_circle_torso(global_position, near_r, _grid_scratch, false)
		if not _grid_scratch.is_empty():
			var near_hit: Node2D = _pick_best_from_grid_scratch(near_r * near_r, ignore_owner)
			if near_hit != null:
				return near_hit
		if max_dist > near_r + 1.0:
			spatial_grid_ref.query_circle_torso(global_position, max_dist, _grid_scratch, false)
			if not _grid_scratch.is_empty():
				return _pick_best_from_grid_scratch(max_dist * max_dist, ignore_owner)
		return null

	var best_los: Node2D = null
	var best_los_d: float = max_dist
	var best_any: Node2D = null
	var best_any_d: float = max_dist

	if get_tree() == null:
		return null
	for candidate: Node in get_tree().get_nodes_in_group("enemies"):
		if candidate == ignore_owner or not (candidate is Node2D):
			continue
		var enemy_fb: Node2D = candidate as Node2D
		if not _is_valid_homing_target(enemy_fb):
			continue
		var aim_fb: Vector2 = _get_target_aim_position(enemy_fb)
		var d_fb: float = global_position.distance_to(aim_fb)
		if d_fb < best_any_d:
			best_any_d = d_fb
			best_any = enemy_fb
		if d_fb < best_los_d and _has_clear_wall_sight(aim_fb):
			best_los_d = d_fb
			best_los = enemy_fb
	return best_los if best_los != null else best_any


func _get_target_aim_position(target: Node2D) -> Vector2:
	if target is EnemyBase:
		return (target as EnemyBase).get_torso_global_position()
	return target.global_position


func _step_sprite_trail(step_dist: float, reset_segment: bool) -> void:
	if _trail == null:
		return
	var prev_len: float = _trail_cur_length
	if reset_segment:
		_trail_cur_length = minf(6.0, _trail_max_length)
		_last_trail_ang = -999.0
	else:
		_trail_cur_length = minf(_trail_max_length, _trail_cur_length + step_dist)
	var fwd_ang: float = velocity.angle() if velocity.length_squared() > 1.0 else 0.0
	if (
		not reset_segment
		and _trail.visible
		and absf(_trail_cur_length - prev_len) < 0.25
		and absf(fwd_ang - _last_trail_ang) < 0.008
	):
		return
	_last_trail_ang = fwd_ang
	var sc: float = maxf(absf(scale.x), 0.05)
	_trail.visible = true
	if _trail_tail_offset != 0.0:
		var fwd := Vector2(cos(fwd_ang), sin(fwd_ang))
		_trail.position = (-fwd * _trail_tail_offset) / sc
	elif _trail.position != Vector2.ZERO:
		_trail.position = Vector2.ZERO
	_trail.rotation = fwd_ang
	_trail.scale = Vector2(
		maxf(_trail_cur_length, 2.0) / (TRAIL_TEX_W * sc),
		maxf(_trail_width, 2.0) / (TRAIL_TEX_H * sc)
	)


func _reset_trail(show_and_seed: bool) -> void:
	if _trail == null:
		_trail_cur_length = 0.0
		return
	if not show_and_seed:
		_trail_cur_length = 0.0
		_trail.visible = false
		return
	_trail_cur_length = minf(6.0, _trail_max_length)
	_step_sprite_trail(0.0, true)


func _reset_boomerang_visuals(active: bool) -> void:
	_boom_hist_head = 0
	_boom_hist_count = 0
	if _boom_hist_pos.size() != BOOM_HIST_CAP:
		_boom_hist_pos.resize(BOOM_HIST_CAP)
		_boom_hist_rot.resize(BOOM_HIST_CAP)
		_boom_hist_frame.resize(BOOM_HIST_CAP)
		_boom_hist_scale.resize(BOOM_HIST_CAP)
	if not active:
		_boom_size_mult = 1.0
	if _boom_shadow != null:
		_boom_shadow.visible = active
		_boom_shadow.scale = Vector2(1.08, 0.94) * _boom_size_mult
		_boom_shadow.modulate.a = 0.56 * clampf(_boom_size_mult, 0.18, 1.0)
	for echo: AnimatedSprite2D in [_boom_echo1, _boom_echo2, _boom_echo3]:
		if echo != null:
			echo.stop()
			echo.visible = false


func _step_boomerang_echoes() -> void:
	if _anim_sprite == null or not _anim_sprite.visible:
		return
	_boom_hist_pos[_boom_hist_head] = global_position
	_boom_hist_rot[_boom_hist_head] = _visual_pivot.rotation
	_boom_hist_frame[_boom_hist_head] = _anim_sprite.frame
	_boom_hist_scale[_boom_hist_head] = _boom_size_mult
	_boom_hist_head = (_boom_hist_head + 1) % BOOM_HIST_CAP
	if _boom_hist_count < BOOM_HIST_CAP:
		_boom_hist_count += 1

	_apply_boom_echo(_boom_echo1, 1, 0.94)
	_apply_boom_echo(_boom_echo2, 3, 0.86)
	_apply_boom_echo(_boom_echo3, 5, 0.76)


func _apply_boom_echo(echo: AnimatedSprite2D, lag: int, scale_ratio: float) -> void:
	if echo == null:
		return
	if _boom_hist_count <= lag:
		echo.visible = false
		return
	var was_visible: bool = echo.visible
	var idx: int = (_boom_hist_head - 1 - lag + BOOM_HIST_CAP * 2) % BOOM_HIST_CAP
	echo.visible = true
	echo.global_position = _boom_hist_pos[idx]
	echo.rotation = _boom_hist_rot[idx]
	echo.flip_h = _anim_sprite.flip_h
	echo.frame = _boom_hist_frame[idx]
	echo.scale = scale * (_base_visual_scale * _boom_hist_scale[idx] * scale_ratio)
	if not was_visible:
		echo.reset_physics_interpolation()


func _emit_despawn() -> void:
	_reset_trail(false)
	_reset_boomerang_visuals(false)
	despawned.emit(self)


func _tick_hit_cooldowns(delta: float) -> void:
	if _hit_cooldowns.is_empty():
		return
	_expired_cd_scratch.clear()
	for key: Variant in _hit_cooldowns.keys():
		var rem: float = float(_hit_cooldowns[key]) - delta
		if rem <= 0.0:
			_expired_cd_scratch.append(key)
		else:
			_hit_cooldowns[key] = rem
	for key: Variant in _expired_cd_scratch:
		_hit_cooldowns.erase(key)


func _on_area_entered(area: Area2D) -> void:
	if not managed_by_batch and area is HurtboxComponent:
		_handle_hurtbox_overlap(area as HurtboxComponent)


func _on_body_entered(body: Node2D) -> void:
	if managed_by_batch:
		return
	if not visible or (motion_type == MotionType.BOOMERANG and _returning):
		return
	if (
		body != null
		and body.get_instance_id() == _bounced_wall_id
		and (_elapsed - _wall_bounced_at) <= 0.06
	):
		return
	if body is CollisionObject2D:
		var co: CollisionObject2D = body as CollisionObject2D
		if (co.collision_layer & StageBalance.LAYER_WORLD) != 0:
			var vel_dir: Vector2 = (
				velocity.normalized()
				if velocity.length_squared() > 0.001
				else Vector2.RIGHT
			)
			var hit_p: Vector2 = global_position
			var hit_n: Vector2 = -vel_dir
			if is_inside_tree() and get_world_2d() != null:
				var rq: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
					global_position - vel_dir * 20.0,
					global_position + vel_dir * 16.0,
					StageBalance.LAYER_WORLD
				)
				rq.collide_with_bodies = true
				rq.collide_with_areas = false
				rq.hit_from_inside = true
				var ray_hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(rq)
				if not ray_hit.is_empty():
					hit_p = ray_hit.get("position", hit_p) as Vector2
					var rn: Vector2 = ray_hit.get("normal", Vector2.ZERO) as Vector2
					if rn.length_squared() > 0.001:
						hit_n = rn.normalized()
			_resolve_world_wall_impact(body, hit_p, hit_n)


func _check_world_wall_segment(
	from_pos: Vector2,
	to_pos: Vector2,
	active_stage: StageFieldBase = null
) -> bool:
	if not visible or not is_inside_tree() or get_world_2d() == null:
		return false
	if motion_type == MotionType.BOOMERANG and _returning:
		return false
	if from_pos.distance_squared_to(to_pos) <= 0.0001:
		return false
	# Fast O(1) stage high_wall_grid reject eliminates ~95% of open-ground PhysicsServer raycasts
	if active_stage != null and is_instance_valid(active_stage):
		if not active_stage.has_high_wall_near_segment(from_pos, to_pos):
			return false
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var rq: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		from_pos, to_pos, StageBalance.LAYER_WORLD
	)
	rq.collide_with_bodies = true
	rq.collide_with_areas = false
	rq.hit_from_inside = true
	var hit: Dictionary = space.intersect_ray(rq)
	if hit.is_empty():
		return false
	var collider: Node = hit.get("collider") as Node
	var hit_pos: Vector2 = hit.get("position", to_pos) as Vector2
	var hit_norm: Vector2 = hit.get("normal", Vector2.ZERO) as Vector2
	if hit_norm.length_squared() < 0.001:
		hit_norm = -velocity.normalized()
	return _resolve_world_wall_impact(collider, hit_pos, hit_norm)


func _resolve_world_wall_impact(collider: Node, hit_pos: Vector2, hit_normal: Vector2) -> bool:
	var n: Vector2 = hit_normal.normalized() if hit_normal.length_squared() > 0.001 else (
		-velocity.normalized()
	)
	if n.length_squared() < 0.001:
		n = Vector2.LEFT

	# 1. Refracting beam projectiles: 1 physical mirror reflection off high walls (wall-bank trick
	# shot!)
	if not is_enemy and motion_type == MotionType.REFRACT:
		if not _wall_bounced:
			_wall_bounced = true
			_bounced_wall_id = collider.get_instance_id() if collider != null else 0
			_wall_bounced_at = _elapsed
			global_position = hit_pos + n * (14.0 * maxf(scale.x, 1.0))
			velocity = velocity.bounce(n)
			_visual_pivot.rotation = velocity.angle()
			if _use_trail:
				_step_sprite_trail(0.0, true)
			hit_world_wall.emit(self, hit_pos, n, true)
			return true
		if (
			collider != null
			and collider.get_instance_id() == _bounced_wall_id
			and (_elapsed - _wall_bounced_at) <= 0.06
		):
			return false

	# 2. W12 Boomerang Star: hitting a high wall outward immediately triggers early turnaround!
	if not is_enemy and motion_type == MotionType.BOOMERANG:
		if not _returning:
			_returning = true
			_elapsed = maxf(_elapsed, max_lifetime * 0.44)
			global_position = hit_pos + n * 6.0
			velocity = n * (speed * 0.68)
			_step_boomerang_echoes()
			hit_world_wall.emit(self, hit_pos, n, true)
			return true
		return false

	# 2b. W13 Timesand Saw: physical mirror bounce off high walls with BOUNCE_ICD & linear stack cap!
	if not is_enemy and motion_type == MotionType.RICOCHET:
		global_position = hit_pos + n * (14.0 * maxf(scale.x, 1.0))
		if _ricochet_bounce_icd <= 0.0:
			_apply_ricochet_bounce(n, hit_pos)
		else:
			velocity = velocity.bounce(n)
		if _use_trail:
			_step_sprite_trail(0.0, true)
		return true

	# 3. Universal fair interception: all linear bolts (W01/W02 & ALL enemy orbs) stop & shatter on
	# high walls.
	global_position = hit_pos
	if is_enemy and not cuttable and collider is ArenaObstacle:
		(collider as ArenaObstacle).apply_heavy_impact(hit_pos, 1)
	hit_world_wall.emit(self, hit_pos, n, false)
	_emit_despawn()
	return true


func _handle_hurtbox_overlap(hurtbox: HurtboxComponent) -> void:
	var target_id: int = _enemy_dedup_key(hurtbox)
	if infinite_pierce:
		if _hit_cooldowns.has(target_id):
			return
		_hit_cooldowns[target_id] = icd_seconds
		hit_hurtbox.emit(self, hurtbox)
		# W13 Timesand Saw: bounce off Elite / Mini-Boss / Boss torsos with BOUNCE_ICD
		if (
			not is_enemy
			and motion_type == MotionType.RICOCHET
			and _ricochet_bounce_icd <= 0.0
			and hurtbox.owner is EnemyBase
		):
			var eb: EnemyBase = hurtbox.owner as EnemyBase
			if eb.enemy_data != null and eb.enemy_data.tier != EnemyData.Tier.NORMAL:
				var away_n: Vector2 = (global_position - eb.get_torso_global_position()).normalized()
				_apply_ricochet_bounce(away_n, global_position)
		return

	if _hit_once_ids.has(target_id):
		return
	_hit_once_ids[target_id] = true
	if hurtbox.owner != null:
		_hit_enemy_ids[_enemy_dedup_key(hurtbox.owner)] = true
	# Friendly bolts pass cleanly through Amber-Frozen enemies without spending pierce!
	if not is_enemy and hurtbox.owner is EnemyBase and (hurtbox.owner as EnemyBase).is_amber_frozen():
		hit_hurtbox.emit(self, hurtbox)
		if motion_type == MotionType.HOMING:
			_homing_target = _find_next_homing_target(420.0)
		return
	hit_hurtbox.emit(self, hurtbox)
	if is_finale_sword and not _judgement_done and not is_enemy:
		_judgement_done = true
		var j_rad: float = SkillBalance.SWORD_AWAKENED_CROSS_RADIUS_PX * clampf(
			sqrt(area_mult_ref), 0.9, 1.6
		)
		sword_judgement_hit.emit(self, global_position, damage, j_rad)

	if pierce_remaining > 0:
		pierce_remaining -= 1
		if motion_type == MotionType.REFRACT:
			_refract_toward_next_enemy(hurtbox.owner)
		elif motion_type == MotionType.HOMING:
			_homing_target = _find_next_homing_target(420.0)
	else:
		_emit_despawn()


func _refract_toward_next_enemy(ignore_owner: Node) -> void:
	var best_enemy: Node2D = _find_next_homing_target(380.0, ignore_owner)
	if best_enemy != null:
		var next_aim: Vector2 = _get_target_aim_position(best_enemy)
		velocity = (next_aim - global_position).normalized() * speed
		_visual_pivot.rotation = velocity.angle()
		if _use_trail:
			_step_sprite_trail(0.0, true)
