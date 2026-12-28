class_name FixedShrine
extends StaticBody2D
## Universal fixed-coordinate tactical cooldown shrine for Port Noctis night regions (M-01 / M-02 /
## M-03).
## Enforces cross-platform dwell trigger (plus optional desktop `interact` shortcut on M-01/M-02),
## zero weapon-hit activation, ground VFX strictly at z=-2, and zero-text 3-state visual language.

signal shrine_activated(shrine: FixedShrine, kind: int, world_pos: Vector2)
signal shrine_bell_pulsed(shrine: FixedShrine, world_pos: Vector2)
signal shrine_brazier_ticked(shrine: FixedShrine, world_pos: Vector2, tick_index: int)
signal shrine_monolith_ticked(shrine: FixedShrine, world_pos: Vector2, delta: float)
signal shrine_ready_restored(shrine: FixedShrine, kind: int)

enum Kind {
	STAR_BELL = 0,          # M-01 · 旧港共鸣星钟台 (CD 45s, 解围控场 · 清轻弹)
	OIL_BRAZIER = 1,        # M-02 · 星油聚焰炉 (CD 50s, 聚怪清潮 · 灼烧火环)
	STEADFAST_MONOLITH = 2, # M-03 · 古港稳光石 (CD 65s, 安全光岛 · 续航充能)
}

enum State {
	READY = 0,
	ACTIVE = 1,
	COOLDOWN = 2,
}

const MAT_SHRINE_ZONE: ShaderMaterial = preload("res://assets/shaders/mat_shrine_zone_array.tres")

@export var shrine_kind: Kind = Kind.STAR_BELL
@export var ready_texture: Texture2D = null
@export var cooldown_texture: Texture2D = null
@export var sprite_offset: Vector2 = Vector2(0.0, -48.0)
@export var footprint_polygon: PackedVector2Array = PackedVector2Array()
@export var occlude_polygon: PackedVector2Array = PackedVector2Array()
@export var cooldown_occlude_polygon: PackedVector2Array = PackedVector2Array()

var state: State = State.READY
var dwell_elapsed: float = 0.0
var active_remaining: float = 0.0
var cooldown_remaining: float = 0.0
var activation_count: int = 0
var target_player: PlayerController = null

const CD_RING_MIN_OUTER_RADIUS_PX: float = 42.0
const CD_RING_THICKNESS_PX: float = 6.5
const CD_RING_FOOTPRINT_CLEARANCE_PX: float = 4.5

var _brazier_tick_accum: float = 0.0
var _brazier_ticks_fired: int = 0
var _anim_time: float = 0.0
var _footprint_half_extents: Vector2 = Vector2.ZERO
var _footprint_center_offset: Vector2 = Vector2.ZERO
var _footprint_radius: float = StageBalance.SHRINE_FOOTPRINT_RADIUS_PX
var _cd_ring_outer_radius: float = CD_RING_MIN_OUTER_RADIUS_PX

@onready var _zone_rect: ColorRect = get_node_or_null("ActiveZoneRect") as ColorRect
@onready var _ground_pivot: Node2D = get_node_or_null("GroundZonePivot") as Node2D
@onready var _zone_ring: AnimatedSprite2D = $GroundZonePivot/ActiveZoneRing
@onready var _cd_arc_rect: ColorRect = $GroundZonePivot/CooldownArcRect
@onready var _shadow: Sprite2D = get_node_or_null("ShadowSprite") as Sprite2D
@onready var _sprite: Sprite2D = $PedestalSprite
@onready var _ready_glow: Sprite2D = $ReadyGlowSprite
@onready var _ready_particles: CPUParticles2D = $ReadyParticles
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
@onready var _poly_0: CollisionPolygon2D = get_node_or_null(
	"FootprintPolygon0"
) as CollisionPolygon2D
@onready var _xray_area: Area2D = get_node_or_null("XRayOccludeArea") as Area2D
@onready var _xray_poly: CollisionPolygon2D = get_node_or_null(
	"XRayOccludeArea/OccludePoly"
) as CollisionPolygon2D


func _ready() -> void:
	add_to_group("fixed_shrines")
	collision_layer = StageBalance.LAYER_WORLD
	collision_mask = 0
	_sync_footprint_collider()
	_sync_xray_occlude()
	_apply_visual_state()


func _sync_xray_occlude() -> void:
	if _xray_area == null or _xray_poly == null:
		return
	var active_poly: PackedVector2Array = occlude_polygon
	if state == State.COOLDOWN and cooldown_occlude_polygon.size() >= 3:
		active_poly = cooldown_occlude_polygon
	if active_poly.size() >= 3:
		_xray_poly.polygon = active_poly
		_xray_poly.disabled = false
		_xray_poly.visible = true
		_xray_area.monitorable = true
	else:
		_xray_poly.disabled = true
		_xray_poly.visible = false
		_xray_area.monitorable = false


func _sync_footprint_collider() -> void:
	if footprint_polygon.size() >= 3 and _poly_0 != null:
		if _collision_shape != null:
			_collision_shape.disabled = true
			_collision_shape.visible = false
		_poly_0.polygon = footprint_polygon
		_poly_0.disabled = false
		_poly_0.visible = true
		var min_p := Vector2(1e9, 1e9)
		var max_p := Vector2(-1e9, -1e9)
		for pt: Vector2 in footprint_polygon:
			min_p.x = minf(min_p.x, pt.x)
			min_p.y = minf(min_p.y, pt.y)
			max_p.x = maxf(max_p.x, pt.x)
			max_p.y = maxf(max_p.y, pt.y)
		_footprint_half_extents = (max_p - min_p) * 0.5
		_footprint_center_offset = (min_p + max_p) * 0.5
		_footprint_radius = maxf(16.0, maxf(_footprint_half_extents.x, _footprint_half_extents.y))
		var max_ellip_r: float = 0.0
		for pt: Vector2 in footprint_polygon:
			var rel: Vector2 = pt - _footprint_center_offset
			var er: float = Vector2(rel.x, rel.y / StageBalance.GROUND_ELLIPSE_SY).length()
			if er > max_ellip_r:
				max_ellip_r = er
		_cd_ring_outer_radius = maxf(
			CD_RING_MIN_OUTER_RADIUS_PX,
			ceilf(max_ellip_r + CD_RING_FOOTPRINT_CLEARANCE_PX + CD_RING_THICKNESS_PX)
		)
		if _shadow != null:
			_shadow.position = _footprint_center_offset + Vector2(0.0, 2.0)
			_shadow.scale = Vector2(
				clampf(_footprint_half_extents.x / 13.0, 1.2, 3.6),
				clampf(_footprint_half_extents.y / 6.5, 1.0, 2.6)
			)
		_sync_ground_ring_geometry()
		return
	_footprint_half_extents = Vector2.ZERO
	_footprint_center_offset = Vector2(0.0, -4.0)
	_footprint_radius = StageBalance.SHRINE_FOOTPRINT_RADIUS_PX
	_cd_ring_outer_radius = CD_RING_MIN_OUTER_RADIUS_PX
	if _poly_0 != null:
		_poly_0.disabled = true
		_poly_0.visible = false
	if _collision_shape != null:
		_collision_shape.disabled = false
		_collision_shape.visible = true
		var circle: CircleShape2D = _collision_shape.shape as CircleShape2D
		if circle != null:
			circle.radius = StageBalance.SHRINE_FOOTPRINT_RADIUS_PX
	_sync_ground_ring_geometry()


func _sync_ground_ring_geometry() -> void:
	var center_px: Vector2 = _footprint_center_offset.round()
	if _ground_pivot != null:
		_ground_pivot.position = center_px
		_ground_pivot.scale = Vector2.ONE
	if _cd_arc_rect != null:
		var half_w: float = _cd_ring_outer_radius + 4.0
		var half_h: float = ceilf(_cd_ring_outer_radius * StageBalance.GROUND_ELLIPSE_SY) + 4.0
		_cd_arc_rect.scale = Vector2.ONE
		_cd_arc_rect.offset_left = -half_w
		_cd_arc_rect.offset_top = -half_h
		_cd_arc_rect.offset_right = half_w
		_cd_arc_rect.offset_bottom = half_h


func get_cd_ring_outer_radius() -> float:
	return _cd_ring_outer_radius


func _set_cd_arc_state(fill_ratio: float, ring_mode_half: float) -> void:
	if _cd_arc_rect == null:
		return
	_cd_arc_rect.color = Color(
		clampf(fill_ratio, 0.0, 1.0),
		ring_mode_half,
		clampf(_cd_ring_outer_radius / 255.0, 0.0, 1.0),
		1.0
	)


func get_footprint_half_extents() -> Vector2:
	return _footprint_half_extents


func get_footprint_center_offset() -> Vector2:
	return _footprint_center_offset


func get_footprint_radius() -> float:
	return _footprint_radius


func bind_player(player: PlayerController) -> void:
	target_player = player


func get_interact_radius() -> float:
	if shrine_kind == Kind.STEADFAST_MONOLITH:
		return StageBalance.M03_MONOLITH_INTERACT_RADIUS_PX
	return StageBalance.SHRINE_INTERACT_RADIUS_PX


func get_required_dwell_sec() -> float:
	match shrine_kind:
		Kind.STAR_BELL:
			return StageBalance.M01_BELL_HOLD_SEC
		Kind.OIL_BRAZIER:
			return StageBalance.M02_BRAZIER_HOLD_SEC
		Kind.STEADFAST_MONOLITH:
			return StageBalance.M03_MONOLITH_HOLD_SEC
	return 0.50


func get_cooldown_duration() -> float:
	match shrine_kind:
		Kind.STAR_BELL:
			return StageBalance.M01_BELL_CD_SEC
		Kind.OIL_BRAZIER:
			return StageBalance.M02_BRAZIER_CD_SEC
		Kind.STEADFAST_MONOLITH:
			return StageBalance.M03_MONOLITH_CD_SEC
	return 45.0


func get_active_duration() -> float:
	match shrine_kind:
		Kind.STAR_BELL:
			return StageBalance.M01_BELL_WAVE_DUR_SEC
		Kind.OIL_BRAZIER:
			return StageBalance.M02_BRAZIER_DURATION_SEC
		Kind.STEADFAST_MONOLITH:
			return StageBalance.M03_MONOLITH_DURATION_SEC
	return 1.0


func get_effect_radius() -> float:
	match shrine_kind:
		Kind.STAR_BELL:
			return StageBalance.M01_BELL_RADIUS_PX
		Kind.OIL_BRAZIER:
			return StageBalance.M02_BRAZIER_RADIUS_PX
		Kind.STEADFAST_MONOLITH:
			return StageBalance.M03_MONOLITH_RADIUS_PX
	return 240.0


func allows_instant_interact_key() -> bool:
	# M-01 and M-02 allow desktop `E` (`interact`) shortcut; M-03 requires 1.5s dwell to prevent
	# mis-trigger
	return shrine_kind == Kind.STAR_BELL or shrine_kind == Kind.OIL_BRAZIER


func is_player_in_trigger_range(player: PlayerController) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var hc: HealthComponent = player.get_health_component()
	if hc != null and hc.is_dead:
		return false
	return global_position.distance_to(player.global_position) <= get_interact_radius()


func try_instant_interact(player: PlayerController = null) -> bool:
	var p: PlayerController = player if player != null else target_player
	if state != State.READY or not allows_instant_interact_key():
		return false
	if not is_player_in_trigger_range(p):
		return false
	_activate_shrine()
	return true


func force_activate_for_test() -> void:
	if state == State.READY:
		_activate_shrine()


func _physics_process(delta: float) -> void:
	_anim_time += delta

	match state:
		State.READY:
			if is_player_in_trigger_range(target_player):
				if allows_instant_interact_key() and Input.is_action_just_pressed("interact"):
					_activate_shrine()
					return
				dwell_elapsed += delta
				if dwell_elapsed >= get_required_dwell_sec():
					_activate_shrine()
					return
			else:
				dwell_elapsed = maxf(0.0, dwell_elapsed - delta * 2.2)
			_update_ready_visuals()

		State.ACTIVE:
			active_remaining = maxf(0.0, active_remaining - delta)
			_tick_active_effect(delta)
			_update_active_visuals()
			if active_remaining <= 0.0:
				_enter_cooldown()

		State.COOLDOWN:
			cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
			_update_cooldown_visuals()
			if cooldown_remaining <= 0.0:
				state = State.READY
				dwell_elapsed = 0.0
				_apply_visual_state()
				AudioManager.play_sfx_named("stardust_soft", "SFX_UI", 0.04, -5.5)
				shrine_ready_restored.emit(self, shrine_kind)


func _activate_shrine() -> void:
	state = State.ACTIVE
	dwell_elapsed = 0.0
	active_remaining = get_active_duration()
	activation_count += 1
	_brazier_tick_accum = 0.0
	_brazier_ticks_fired = 0
	_apply_visual_state()

	match shrine_kind:
		Kind.STAR_BELL:
			AudioManager.play_sfx_named("beacon_bell", "SFX_Priority", 0.0, -1.5)
			shrine_bell_pulsed.emit(self, global_position)
		Kind.OIL_BRAZIER:
			AudioManager.play_sfx_named("lamp_lit", "SFX_Priority", 0.0, 0.0)
			# Fire tick 0 immediately on ignition, then 8 more every 0.5s (= 9 ticks over 4.5s)
			_brazier_ticks_fired = 1
			shrine_brazier_ticked.emit(self, global_position, 0)
		Kind.STEADFAST_MONOLITH:
			AudioManager.play_sfx_named("lamp_lit", "SFX_Priority", 0.04, -1.0)
	shrine_activated.emit(self, shrine_kind, global_position)


func _tick_active_effect(delta: float) -> void:
	match shrine_kind:
		Kind.OIL_BRAZIER:
			_brazier_tick_accum += delta
			var max_ticks: int = int(
				round(StageBalance.M02_BRAZIER_DURATION_SEC / StageBalance.M02_BRAZIER_TICK_SEC)
			)
			while (
				_brazier_tick_accum >= StageBalance.M02_BRAZIER_TICK_SEC
				and _brazier_ticks_fired < max_ticks
			):
				_brazier_tick_accum -= StageBalance.M02_BRAZIER_TICK_SEC
				var idx: int = _brazier_ticks_fired
				_brazier_ticks_fired += 1
				shrine_brazier_ticked.emit(self, global_position, idx)
		Kind.STEADFAST_MONOLITH:
			shrine_monolith_ticked.emit(self, global_position, delta)


func _enter_cooldown() -> void:
	state = State.COOLDOWN
	cooldown_remaining = get_cooldown_duration()
	_apply_visual_state()


func _apply_visual_state() -> void:
	if _sprite != null:
		_sprite.position = sprite_offset
		if state == State.COOLDOWN:
			if cooldown_texture != null:
				_sprite.texture = cooldown_texture
				_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
			else:
				if ready_texture != null:
					_sprite.texture = ready_texture
				# Cold indigo extinguished tint when no separate cooldown sprite is assigned
				_sprite.modulate = Color(0.42, 0.48, 0.72, 1.0)
		else:
			if ready_texture != null:
				_sprite.texture = ready_texture
			_sprite.modulate = Color(
				1.08, 1.02, 0.90, 1.0
			) if state == State.ACTIVE else Color(1.0, 1.0, 1.0, 1.0)

	if _ready_particles != null:
		_ready_particles.emitting = (state == State.READY or state == State.ACTIVE)

	if _ready_glow != null:
		_ready_glow.visible = (state != State.COOLDOWN)
		_ready_glow.position = sprite_offset + Vector2(0.0, -8.0)

	if _zone_ring != null:
		# Retired 5x upscaled bitmap ring in favor of 1:1 world-pixel ActiveZoneRect
		_zone_ring.visible = false
		_zone_ring.stop()

	if _zone_rect != null:
		_zone_rect.visible = (state == State.ACTIVE)
		if state == State.ACTIVE:
			if _zone_rect.material != MAT_SHRINE_ZONE:
				_zone_rect.material = MAT_SHRINE_ZONE
			var rad: float = get_effect_radius()
			var half_w: float = ceilf(rad + 22.0)
			var half_h: float = ceilf(rad * StageBalance.GROUND_ELLIPSE_SY + 24.0)
			var zone_center: Vector2 = _footprint_center_offset.round()
			_zone_rect.scale = Vector2.ONE
			_zone_rect.offset_left = zone_center.x - half_w
			_zone_rect.offset_top = zone_center.y - half_h
			_zone_rect.offset_right = zone_center.x + half_w
			_zone_rect.offset_bottom = zone_center.y + half_h
			_zone_rect.set_instance_shader_parameter(&"effect_radius_px", rad)
			_zone_rect.set_instance_shader_parameter(&"rect_half_w", half_w)
			_zone_rect.set_instance_shader_parameter(&"rect_half_h", half_h)
			_zone_rect.set_instance_shader_parameter(&"shrine_mode", float(int(shrine_kind)))
			_zone_rect.set_instance_shader_parameter(&"progress", 0.0)
			_zone_rect.set_instance_shader_parameter(&"fade_alpha", 1.0)

	if _cd_arc_rect != null:
		_cd_arc_rect.visible = true
		if state == State.COOLDOWN:
			_set_cd_arc_state(0.0, 1.0)
		elif state == State.ACTIVE:
			_set_cd_arc_state(1.0, 0.5)
		else:
			_set_cd_arc_state(0.0, 0.0)
	_sync_xray_occlude()


func _update_ready_visuals() -> void:
	if _ready_glow != null:
		var breath: float = 0.52 + 0.18 * sin(_anim_time * 3.4)
		_ready_glow.modulate = Color(1.0, 0.88, 0.46, breath)
	if _cd_arc_rect != null:
		var ratio: float = clampf(dwell_elapsed / maxf(get_required_dwell_sec(), 0.05), 0.0, 1.0)
		_cd_arc_rect.visible = ratio > 0.02
		if _cd_arc_rect.visible:
			_set_cd_arc_state(ratio, 0.0)


func _update_active_visuals() -> void:
	var dur: float = maxf(get_active_duration(), 0.05)
	var prog: float = clampf(1.0 - (active_remaining / dur), 0.0, 1.0)
	if _zone_ring != null:
		_zone_ring.visible = false
	if _zone_rect != null:
		if _zone_rect.material != MAT_SHRINE_ZONE:
			_zone_rect.material = MAT_SHRINE_ZONE
		_zone_rect.visible = true
		_zone_rect.scale = Vector2.ONE
		var fade_val: float = 0.94
		if shrine_kind == Kind.OIL_BRAZIER:
			fade_val = clampf(active_remaining / 0.45, 0.0, 1.0) * 0.92
		elif shrine_kind == Kind.STEADFAST_MONOLITH:
			fade_val = clampf(active_remaining / 0.55, 0.0, 1.0) * 0.90
		_zone_rect.set_instance_shader_parameter(&"shrine_mode", float(int(shrine_kind)))
		_zone_rect.set_instance_shader_parameter(&"progress", prog)
		_zone_rect.set_instance_shader_parameter(&"fade_alpha", fade_val)
	if _cd_arc_rect != null:
		_cd_arc_rect.visible = true
		_set_cd_arc_state(1.0 - prog, 0.5)


func _update_cooldown_visuals() -> void:
	if _cd_arc_rect == null:
		return
	_cd_arc_rect.visible = true
	var cd_total: float = maxf(get_cooldown_duration(), 0.1)
	var ratio: float = clampf(1.0 - (cooldown_remaining / cd_total), 0.0, 1.0)
	_set_cd_arc_state(ratio, 1.0)


func get_light_entry() -> Dictionary:
	if state == State.COOLDOWN:
		return {}
	if state == State.ACTIVE:
		match shrine_kind:
			Kind.STAR_BELL:
				return {
					"position": global_position + Vector2(0.0, -32.0),
					"radius": 260.0,
					"strength": 0.94,
				}
			Kind.OIL_BRAZIER:
				return {
					"position": global_position + Vector2(0.0, -28.0),
					"radius": StageBalance.M02_BRAZIER_RADIUS_PX,
					"strength": 0.94,
				}
			Kind.STEADFAST_MONOLITH:
				return {
					"position": global_position + Vector2(0.0, -36.0),
					"radius": StageBalance.M03_MONOLITH_RADIUS_PX,
					"strength": 1.0,
				}
	return {
		"position": global_position + Vector2(0.0, -32.0),
		"radius": 156.0,
		"strength": 0.74,
	}
