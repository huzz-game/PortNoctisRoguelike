class_name GroundHazard
extends Area2D
## Pooled 3/4 Low-Top-Down perspective (SY = 0.62) ground sigil for enemy thorny landing warnings
## and expanding Echo-Bell sonic ellipses.

signal expired(hazard: GroundHazard)
signal triggered_hit(
	target_hurtbox: HurtboxComponent, damage: float, weapon_id: StringName, is_enemy: bool
)
signal spatial_pulse_requested(hazard: GroundHazard)

const PERSPECTIVE_Y: float = 0.62
const DEFAULT_RUNE_FRAMES: SpriteFrames = preload(
	"res://assets/vfx/pixelfx/ground_rune_circles.tres"
)

var is_enemy: bool = false
var weapon_id: StringName = &""
var hazard_kind: StringName = &""
var damage: float = 12.0
var radius: float = 64.0
var duration: float = 2.0
var charge_time: float = 0.0
var tick_interval: float = 0.35
var cuts_enemy_orbs: bool = false
var is_persistent_enemy_hazard: bool = false
var terrain_slow_pct: float = 0.0
var light_suppress_pct: float = 0.0
var is_ignitable_oil: bool = false
var is_delayed_echo: bool = false
var _player_ref: PlayerController = null

var _elapsed: float = 0.0
var _detonated: bool = false
var _tick_timer: float = 0.0
var _target_scale: float = 1.0
var _is_expanding_wave: bool = false
var _friendly_tint: Color = Color(1.0, 0.94, 0.72, 0.72)

@onready var _ring_pivot: Node2D = $RingPivot
@onready var _sonic_sprite: Sprite2D = $RingPivot/SonicSprite
@onready var _rune_sprite: AnimatedSprite2D = $RuneSprite
@onready var _shape: CollisionShape2D = $CollisionShape2D


func setup_enemy_sigil(
	world_pos: Vector2, sigil_radius: float, sigil_damage: float, windup_sec: float = 1.15
) -> void:
	is_enemy = true
	z_index = -1
	weapon_id = &"enemy_sigil"
	hazard_kind = &"enemy_sigil"
	global_position = world_pos
	reset_physics_interpolation()
	radius = sigil_radius
	damage = sigil_damage
	charge_time = windup_sec
	duration = windup_sec + 0.25
	cuts_enemy_orbs = false
	is_persistent_enemy_hazard = false
	terrain_slow_pct = 0.0
	light_suppress_pct = 0.0
	is_ignitable_oil = false
	is_delayed_echo = false
	_player_ref = null
	_is_expanding_wave = false
	_elapsed = 0.0
	_detonated = false
	_tick_timer = 0.0

	collision_layer = 128
	collision_mask = 16
	_sonic_sprite.visible = false
	_rune_sprite.visible = true
	if _rune_sprite.sprite_frames != DEFAULT_RUNE_FRAMES:
		_rune_sprite.sprite_frames = DEFAULT_RUNE_FRAMES
	_rune_sprite.material = null
	_rune_sprite.play(&"crimson")
	_rune_sprite.modulate = Color(1.0, 0.72, 0.76, 0.68)
	# Outer ellipse radius in rune_ring_crimson is 64px
	_target_scale = radius / 64.0
	_rune_sprite.scale = Vector2(_target_scale, _target_scale)
	_set_radius(radius)


func setup_enemy_hazard(
	kind: StringName,
	world_pos: Vector2,
	hz_radius: float,
	hz_damage: float,
	hz_duration: float,
	player_ref: PlayerController = null
) -> void:
	is_enemy = true
	z_index = -1
	weapon_id = kind
	hazard_kind = kind
	global_position = world_pos
	reset_physics_interpolation()
	radius = maxf(24.0, hz_radius)
	damage = maxf(0.0, hz_damage)
	duration = maxf(0.35, hz_duration)
	cuts_enemy_orbs = false
	is_persistent_enemy_hazard = true
	terrain_slow_pct = 0.0
	light_suppress_pct = 0.0
	is_ignitable_oil = false
	is_delayed_echo = false
	_player_ref = player_ref
	_is_expanding_wave = false
	_elapsed = 0.0
	_detonated = false
	_tick_timer = 0.25
	tick_interval = 0.45
	charge_time = 0.0

	collision_layer = 128
	collision_mask = 16
	_sonic_sprite.visible = false
	_rune_sprite.visible = true
	if _rune_sprite.sprite_frames != DEFAULT_RUNE_FRAMES:
		_rune_sprite.sprite_frames = DEFAULT_RUNE_FRAMES
	_rune_sprite.material = null
	_rune_sprite.play(&"crimson")
	_target_scale = radius / 64.0
	_rune_sprite.scale = Vector2(_target_scale, _target_scale)

	match kind:
		&"wisteria_vines":
			terrain_slow_pct = 0.22
			_rune_sprite.modulate = Color(0.72, 0.42, 0.88, 0.66)
		&"dark_mist", &"mist_wall":
			terrain_slow_pct = 0.25
			light_suppress_pct = 0.16
			_rune_sprite.modulate = Color(0.38, 0.32, 0.56, 0.72)
		&"black_oil":
			terrain_slow_pct = 0.28
			is_ignitable_oil = true
			_rune_sprite.modulate = Color(0.28, 0.22, 0.36, 0.78)
		&"scorch_crack":
			terrain_slow_pct = 0.15
			_rune_sprite.modulate = Color(1.0, 0.38, 0.26, 0.76)
		&"phosphor_mine", &"time_echo", &"fake_lure_trap", &"shock_ring":
			is_persistent_enemy_hazard = false
			is_delayed_echo = true
			charge_time = maxf(0.45, duration - 0.18)
			_rune_sprite.modulate = (
				Color(0.54, 0.90, 0.94, 0.68)
				if kind == &"fake_lure_trap"
				else Color(1.0, 0.45, 0.50, 0.72)
			)
		_:
			_rune_sprite.modulate = Color(0.95, 0.36, 0.46, 0.70)
	_set_radius(radius)


func setup_friendly_zone(
	world_pos: Vector2,
	zone_radius: float,
	zone_damage: float,
	zone_duration: float,
	source_weapon: StringName,
	cut_orbs: bool = false,
	custom_visual: VisualSpec = null,
	custom_tint: Color = Color(1.0, 0.94, 0.72, 0.72)
) -> void:
	is_enemy = false
	z_index = clampi(custom_visual.z_band, -3, -2) if custom_visual != null else -3
	weapon_id = source_weapon
	hazard_kind = source_weapon
	is_persistent_enemy_hazard = false
	terrain_slow_pct = 0.0
	light_suppress_pct = 0.0
	is_ignitable_oil = false
	is_delayed_echo = false
	_player_ref = null
	global_position = world_pos
	reset_physics_interpolation()
	radius = zone_radius
	damage = zone_damage
	charge_time = 0.0
	duration = zone_duration
	tick_interval = 0.32
	cuts_enemy_orbs = cut_orbs
	_is_expanding_wave = false
	_elapsed = 0.0
	_detonated = false
	_tick_timer = 0.0
	_friendly_tint = custom_tint

	collision_layer = 64
	collision_mask = 32 | (128 if cut_orbs else 0)
	_ring_pivot.scale = Vector2(1.0, PERSPECTIVE_Y)
	if _is_expanding_wave:
		_rune_sprite.visible = false
		_sonic_sprite.visible = true
		_target_scale = (radius * 2.0) / 204.0
		_sonic_sprite.modulate = Color(0.92, 0.98, 1.0, 0.66)
		_sonic_sprite.scale = Vector2(_target_scale * 0.28, _target_scale * 0.28)
	elif custom_visual != null and custom_visual.texture != null:
		_sonic_sprite.visible = false
		_rune_sprite.visible = true
		var mod_anim: StringName = &"mod_zone"
		var mod_sf: SpriteFrames = custom_visual.get_or_build_sprite_frames(mod_anim, true)
		_rune_sprite.sprite_frames = mod_sf
		_rune_sprite.material = (
			custom_visual.shared_material
			if custom_visual.shared_material != null
			else VisualSpec.get_shared_blend_material(custom_visual.blend_mode)
		)
		_rune_sprite.frame = 0
		_rune_sprite.play(mod_anim)
		var frame_sz: Vector2 = custom_visual.get_frame_size()
		var base_half_w: float = maxf(16.0, frame_sz.x * 0.5)
		_target_scale = (radius / base_half_w) * custom_visual.scale_factor
		_rune_sprite.scale = Vector2(_target_scale, _target_scale)
		_rune_sprite.modulate = _friendly_tint
	else:
		_sonic_sprite.visible = false
		_rune_sprite.visible = true
		if _rune_sprite.sprite_frames != DEFAULT_RUNE_FRAMES:
			_rune_sprite.sprite_frames = DEFAULT_RUNE_FRAMES
		_rune_sprite.material = null
		_rune_sprite.play(&"gold")
		_target_scale = radius / 64.0
		_rune_sprite.scale = Vector2(_target_scale, _target_scale)
		_rune_sprite.modulate = _friendly_tint
	_set_radius(radius)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if is_enemy:
		if is_persistent_enemy_hazard:
			var rem_e: float = maxf(0.0, duration - _elapsed)
			var fade_e: float = clampf(rem_e / 0.45, 0.0, 1.0)
			_rune_sprite.modulate.a = (0.58 + 0.14 * sin(_elapsed * 5.0)) * fade_e
			if _player_ref != null and is_instance_valid(_player_ref):
				var rel_p: Vector2 = _player_ref.global_position - global_position
				var ellip_d: float = Vector2(rel_p.x, rel_p.y / PERSPECTIVE_Y).length()
				if ellip_d <= radius:
					if terrain_slow_pct > 0.0:
						_player_ref.apply_terrain_slow(terrain_slow_pct, 0.35)
					if light_suppress_pct > 0.0:
						_player_ref.apply_light_suppression(light_suppress_pct, 0.45)
			if damage > 0.0:
				_tick_timer -= delta
				if _tick_timer <= 0.0:
					_tick_timer = tick_interval
					_apply_area_pulse()
		else:
			var prog: float = clampf(_elapsed / maxf(charge_time, 0.05), 0.0, 1.0)
			if hazard_kind == &"fake_lure_trap":
				if prog < 0.55:
					_rune_sprite.modulate = Color(0.54, 0.90, 0.94, 0.65 + 0.20 * prog)
				else:
					_rune_sprite.modulate = Color(1.0, 0.34, 0.44, 0.78 + 0.20 * prog)
			else:
				_rune_sprite.modulate = Color(1.0, 0.65 + 0.35 * prog, 0.68 + 0.25 * prog, 0.60 + 0.38 * prog)
			if not _detonated and _elapsed >= charge_time:
				_detonated = true
				_apply_area_pulse()
	else:
		if _is_expanding_wave:
			var t: float = clampf(_elapsed / maxf(duration, 0.05), 0.0, 1.0)
			var ease_out: float = 1.0 - pow(1.0 - t, 2.5)
			var cur_s: float = lerpf(_target_scale * 0.28, _target_scale * 1.04, ease_out)
			_sonic_sprite.scale = Vector2(cur_s, cur_s)
			var alpha: float = pow(1.0 - t, 1.35) * 0.66
			_sonic_sprite.modulate = Color(0.95, 0.98, 1.0, alpha)
		else:
			var rem: float = maxf(0.0, duration - _elapsed)
			var fade: float = clampf(rem / 0.40, 0.0, 1.0)
			var pulse: float = 0.64 + 0.12 * sin(_elapsed * 5.5)
			_rune_sprite.modulate = Color(_friendly_tint.r, _friendly_tint.g, _friendly_tint.b, pulse * fade)
		_tick_timer -= delta
		if _tick_timer <= 0.0:
			_tick_timer = tick_interval
			_apply_area_pulse()

	if _elapsed >= duration:
		expired.emit(self)


func _apply_area_pulse() -> void:
	if not is_enemy:
		spatial_pulse_requested.emit(self)
	if not monitoring:
		return
	for area: Area2D in get_overlapping_areas():
		if cuts_enemy_orbs and not is_enemy and area is CombatProjectile:
			var proj: CombatProjectile = area as CombatProjectile
			if proj.is_enemy and proj.cuttable:
				proj.force_despawn()
				continue
		if area is HurtboxComponent:
			var hurtbox: HurtboxComponent = area as HurtboxComponent
			triggered_hit.emit(hurtbox, damage, weapon_id, is_enemy)


func _set_radius(r: float) -> void:
	_shape.scale = Vector2(1.0, PERSPECTIVE_Y)
	var circle: CircleShape2D = _shape.shape as CircleShape2D
	if circle != null:
		circle.radius = r
