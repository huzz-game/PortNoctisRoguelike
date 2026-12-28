class_name ArenaObstacle
extends StaticBody2D
## Universal 2.5D arena obstacle supporting high solid walls (`world`), destructible 3-state high
## walls
## (`INTACT -> CRACKED -> RUBBLE` transitioning `world -> world_low` on 4 heavy Boss/Elite impacts),
## low cover (`world_low`), behind-canopy alpha=0.55 smooth fade, and Star-Leap starlight skim
## feedback.

signal wall_damaged(obstacle: ArenaObstacle, new_state: int, world_pos: Vector2)
signal wall_collapsed(obstacle: ArenaObstacle, world_pos: Vector2)

enum Kind {
	HIGH_SOLID = 0,
	HIGH_DESTRUCTIBLE = 1,
	LOW_COVER = 2,
	DECOR_ONLY = 3,
}

enum WallState {
	INTACT = 0,
	CRACKED = 1,
	RUBBLE = 2,
}

@export var obstacle_kind: Kind = Kind.HIGH_SOLID
@export var footprint_radius: float = 28.0
@export var blocks_canopy_view: bool = true
@export var sprite_offset: Vector2 = Vector2(0.0, -32.0)
@export var rubble_sprite_offset: Vector2 = Vector2(0.0, -16.0)
@export var canopy_box_size: Vector2 = Vector2(76.0, 64.0)
@export var canopy_box_offset: Vector2 = Vector2(0.0, -44.0)
@export var intact_texture: Texture2D = null
@export var cracked_texture: Texture2D = null
@export var rubble_texture: Texture2D = null
@export var collapse_frames: Array[Texture2D] = []
@export var footprint_polygons: Array[PackedVector2Array] = []
@export var rubble_polygons: Array[PackedVector2Array] = []
@export var occlude_polygon: PackedVector2Array = PackedVector2Array()

var wall_state: WallState = WallState.INTACT
var sector_id: int = 0

var _heavy_hits: int = 0
var _shake_timer: float = 0.0
var _skim_timer: float = 0.0
var _collapse_anim_timer: float = 0.0
var _last_sfx_msec: int = -9999
var _footprint_half_extents: Vector2 = Vector2.ZERO
var _footprint_center_offset: Vector2 = Vector2.ZERO

@onready var _shadow: Sprite2D = $ShadowSprite
@onready var _sprite: Sprite2D = $Sprite2D
@onready var _skim_sprite: Sprite2D = $StarSkimSprite
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
@onready var _poly_0: CollisionPolygon2D = get_node_or_null(
	"FootprintPolygon0"
) as CollisionPolygon2D
@onready var _poly_1: CollisionPolygon2D = get_node_or_null(
	"FootprintPolygon1"
) as CollisionPolygon2D
@onready var _xray_area: Area2D = get_node_or_null("XRayOccludeArea") as Area2D
@onready var _xray_poly: CollisionPolygon2D = get_node_or_null(
	"XRayOccludeArea/OccludePoly"
) as CollisionPolygon2D
@onready var _dust_particles: CPUParticles2D = $RubbleDustParticles


func _ready() -> void:
	add_to_group("arena_obstacles")
	_apply_configuration()


func setup_obstacle(
	p_kind: Kind,
	p_radius: float,
	p_intact: Texture2D,
	p_sprite_offset: Vector2 = Vector2(0.0, -32.0),
	p_cracked: Texture2D = null,
	p_rubble: Texture2D = null,
	p_blocks_canopy: bool = true,
	p_canopy_size: Vector2 = Vector2(76.0, 64.0),
	p_canopy_offset: Vector2 = Vector2(0.0, -44.0),
	p_footprint_polygons: Array[PackedVector2Array] = [],
	p_rubble_polygons: Array[PackedVector2Array] = [],
	p_rubble_sprite_offset: Vector2 = Vector2.ZERO,
	p_occlude_polygon: PackedVector2Array = PackedVector2Array()
) -> void:
	obstacle_kind = p_kind
	footprint_radius = p_radius
	intact_texture = p_intact
	sprite_offset = p_sprite_offset
	if p_rubble_sprite_offset != Vector2.ZERO:
		rubble_sprite_offset = p_rubble_sprite_offset
	else:
		rubble_sprite_offset = Vector2(p_sprite_offset.x, minf(-12.0, p_sprite_offset.y * 0.45))
	cracked_texture = p_cracked
	rubble_texture = p_rubble
	blocks_canopy_view = p_blocks_canopy
	canopy_box_size = p_canopy_size
	canopy_box_offset = p_canopy_offset
	footprint_polygons = p_footprint_polygons.duplicate()
	rubble_polygons = p_rubble_polygons.duplicate()
	occlude_polygon = p_occlude_polygon
	wall_state = WallState.INTACT
	_heavy_hits = 0
	if is_node_ready():
		_apply_configuration()


func _active_footprint_polygons() -> Array[PackedVector2Array]:
	if wall_state == WallState.RUBBLE and not rubble_polygons.is_empty():
		return rubble_polygons
	return footprint_polygons


func has_polygon_footprint() -> bool:
	return not _active_footprint_polygons().is_empty()


func get_footprint_half_extents() -> Vector2:
	return _footprint_half_extents


func get_footprint_center_offset() -> Vector2:
	return _footprint_center_offset


func _apply_configuration() -> void:
	if _sprite != null:
		_sprite.position = sprite_offset
		if intact_texture != null:
			_sprite.texture = intact_texture
		_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)

	if _skim_sprite != null:
		_skim_sprite.visible = false

	_sync_collision_layers()
	_sync_collision_shapes()
	_sync_xray_occlude()


func _sync_xray_occlude() -> void:
	if _xray_area == null or _xray_poly == null:
		return
	var enable_xray: bool = is_high_blocker() and blocks_canopy_view and occlude_polygon.size() >= 3
	if enable_xray:
		_xray_poly.polygon = occlude_polygon
		_xray_poly.disabled = false
		_xray_poly.visible = true
		_xray_area.monitorable = true
	else:
		_xray_poly.disabled = true
		_xray_poly.visible = false
		_xray_area.monitorable = false


func _sync_collision_shapes() -> void:
	var decor: bool = (obstacle_kind == Kind.DECOR_ONLY)
	var polys: Array[PackedVector2Array] = _active_footprint_polygons()
	var use_polys: bool = (not decor) and (not polys.is_empty()) and (_poly_0 != null)

	if use_polys:
		if _collision_shape != null:
			_collision_shape.disabled = true
			_collision_shape.visible = false
		_poly_0.polygon = polys[0]
		_poly_0.disabled = false
		_poly_0.visible = true
		if _poly_1 != null:
			if polys.size() >= 2 and polys[1].size() >= 3:
				_poly_1.polygon = polys[1]
				_poly_1.disabled = false
				_poly_1.visible = true
			else:
				_poly_1.disabled = true
				_poly_1.visible = false

		var min_p := Vector2(1e9, 1e9)
		var max_p := Vector2(-1e9, -1e9)
		for poly: PackedVector2Array in polys:
			for pt: Vector2 in poly:
				min_p.x = minf(min_p.x, pt.x)
				min_p.y = minf(min_p.y, pt.y)
				max_p.x = maxf(max_p.x, pt.x)
				max_p.y = maxf(max_p.y, pt.y)
		_footprint_half_extents = (max_p - min_p) * 0.5
		_footprint_center_offset = (min_p + max_p) * 0.5
		footprint_radius = maxf(10.0, maxf(_footprint_half_extents.x, _footprint_half_extents.y))
		if _shadow != null:
			_shadow.visible = true
			_shadow.position = _footprint_center_offset + Vector2(0.0, 2.0)
			_shadow.scale = Vector2(
				clampf(_footprint_half_extents.x / 13.5, 0.9, 4.4),
				clampf(_footprint_half_extents.y / 6.5, 0.85, 2.8)
			)
		return

	# Fallback circular shape (used by legacy fixtures / unit tests without baked polygons)
	_footprint_half_extents = Vector2.ZERO
	_footprint_center_offset = Vector2.ZERO
	if _poly_0 != null:
		_poly_0.disabled = true
		_poly_0.visible = false
	if _poly_1 != null:
		_poly_1.disabled = true
		_poly_1.visible = false
	if _collision_shape != null:
		_collision_shape.disabled = decor
		_collision_shape.visible = not decor
		var circle: CircleShape2D = _collision_shape.shape as CircleShape2D
		if circle != null:
			circle.radius = maxf(8.0, footprint_radius)
	if _shadow != null:
		_shadow.visible = not decor
		_shadow.position = Vector2(0.0, 2.0)
		var sh_s: float = clampf(footprint_radius / 14.0, 0.85, 3.2)
		_shadow.scale = Vector2(sh_s, sh_s * 0.92)


func _sync_collision_layers() -> void:
	collision_mask = 0
	if obstacle_kind == Kind.DECOR_ONLY:
		collision_layer = 0
		return

	if is_high_blocker():
		collision_layer = StageBalance.LAYER_WORLD
	else:
		collision_layer = StageBalance.LAYER_WORLD_LOW


func is_high_blocker() -> bool:
	if obstacle_kind == Kind.HIGH_SOLID:
		return true
	if obstacle_kind == Kind.HIGH_DESTRUCTIBLE and wall_state != WallState.RUBBLE:
		return true
	return false


func is_low_cover() -> bool:
	if obstacle_kind == Kind.LOW_COVER:
		return true
	if obstacle_kind == Kind.HIGH_DESTRUCTIBLE and wall_state == WallState.RUBBLE:
		return true
	return false


func is_walkable_blocker() -> bool:
	return obstacle_kind != Kind.DECOR_ONLY


func is_destructible_intact() -> bool:
	return obstacle_kind == Kind.HIGH_DESTRUCTIBLE and wall_state != WallState.RUBBLE


func get_heavy_hits() -> int:
	return _heavy_hits


func apply_heavy_impact(hit_pos: Vector2, hit_power: int = 1) -> Dictionary:
	if not is_destructible_intact():
		return {"damaged": false, "collapsed": false, "state": wall_state}

	_heavy_hits += maxi(1, hit_power)
	_shake_timer = 0.14
	_play_throttled_stone_sfx(false)

	if _heavy_hits >= StageBalance.WALL_COLLAPSE_HITS:
		wall_state = WallState.RUBBLE
		# Immediate same-frame physics layer + polygon + X-ray deactivation: world -> world_low
		_sync_collision_layers()
		_sync_collision_shapes()
		_sync_xray_occlude()
		if not collapse_frames.is_empty():
			_collapse_anim_timer = StageBalance.WALL_COLLAPSE_ANIM_SEC
			_sprite.texture = collapse_frames[0]
		elif rubble_texture != null:
			_sprite.texture = rubble_texture
			_sprite.position = rubble_sprite_offset
		else:
			# Fallback visual flatten when dedicated rubble sprite is not bound
			_sprite.position = Vector2(sprite_offset.x, -12.0)
			_sprite.modulate = Color(0.68, 0.72, 0.82, 1.0)
		if _dust_particles != null:
			_dust_particles.restart()
			_dust_particles.emitting = true
		_play_throttled_stone_sfx(true)
		wall_collapsed.emit(self, hit_pos)
		return {"damaged": true, "collapsed": true, "state": wall_state}

	if _heavy_hits >= StageBalance.WALL_CRACK_HITS and wall_state == WallState.INTACT:
		wall_state = WallState.CRACKED
		if cracked_texture != null and _sprite != null:
			_sprite.texture = cracked_texture
		elif _sprite != null:
			_sprite.modulate = Color(0.86, 0.84, 0.92, 1.0)
	if _dust_particles != null:
		_dust_particles.restart()
		_dust_particles.emitting = true
	wall_damaged.emit(self, wall_state, hit_pos)
	return {"damaged": true, "collapsed": false, "state": wall_state}


func trigger_starlight_skim() -> void:
	if not is_low_cover() or _skim_sprite == null:
		return
	_skim_timer = 0.22
	_skim_sprite.visible = true
	_skim_sprite.position = Vector2(0.0, -14.0)
	_skim_sprite.scale = Vector2(clampf(footprint_radius / 8.0, 1.8, 3.6), 1.4)
	_skim_sprite.modulate = Color(1.0, 0.95, 0.68, 0.92)


func get_current_visual_alpha() -> float:
	# Solid walls stay 100% opaque while occluded hero renders zero-copy X-ray silhouette
	return 1.0


func _play_throttled_stone_sfx(collapsed: bool) -> void:
	# Only state-change collapse into RUBBLE emits SFX; pre-collapse heavy hits rely on shake, dust &
	# CRACKED visual
	if not collapsed:
		return
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_sfx_msec < 160:
		return
	_last_sfx_msec = now_ms
	AudioManager.play_sfx_named("meteor_impact", "SFX_Impact", 0.05, -4.5)


func _process(delta: float) -> void:
	if _sprite == null:
		return

	if _collapse_anim_timer > 0.0:
		_collapse_anim_timer = maxf(0.0, _collapse_anim_timer - delta)
		if not collapse_frames.is_empty():
			var prog: float = 1.0 - (_collapse_anim_timer / StageBalance.WALL_COLLAPSE_ANIM_SEC)
			var f_idx: int = clampi(
				int(floor(prog * float(collapse_frames.size()))), 0, collapse_frames.size() - 1
			)
			_sprite.texture = collapse_frames[f_idx]
		if _collapse_anim_timer <= 0.0 and rubble_texture != null:
			_sprite.texture = rubble_texture
			_sprite.position = Vector2(sprite_offset.x, minf(-12.0, sprite_offset.y * 0.5))

	var shake_x: float = 0.0
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		shake_x = 2.0 if int(floor(_shake_timer * 60.0)) % 2 == 0 else -2.0

	var base_y: float = sprite_offset.y
	if wall_state == WallState.RUBBLE and _collapse_anim_timer <= 0.0:
		base_y = rubble_sprite_offset.y if rubble_texture != null else -12.0
	_sprite.position = Vector2(sprite_offset.x + shake_x, base_y)

	if _skim_timer > 0.0 and _skim_sprite != null:
		_skim_timer = maxf(0.0, _skim_timer - delta)
		var sk_ratio: float = _skim_timer / 0.22
		_skim_sprite.modulate.a = sk_ratio * 0.90
		if _skim_timer <= 0.0:
			_skim_sprite.visible = false
