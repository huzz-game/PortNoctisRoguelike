class_name StairZone25D
extends Area2D
## Reusable 2.5D staircase & footbridge feel trigger (Scene-First).
## Gives low top-down pixel characters tactile ascending/descending sensation:
##   1. Kinematic slope deflection on diagonal/EW stairs (vx -> subtle vy ride along steps)
##   2. Upward effort slowdown & downward gravity boost based on dot(move_dir, up_direction)
##   3. Integer-snapped tread micro-bob + contact shadow pulse (zero sub-pixel Mixels)
## Footstep audio is NOT owned by StairZone25D; it is resolved generically from baked surface
## attributes (`*_full_attr.png`) x live weather overlays by `WorldSurfaceAudioResolver`.

@export var stair_id: StringName = &""
## Unit direction pointing from lower tier toward higher tier (Vector2.ZERO = flat wood bridge).
@export var up_direction: Vector2 = Vector2.UP
## Lateral-to-vertical kinematic slope deflection: vy += vx * slope_y_per_x (negative = climbs up-right).
@export var slope_y_per_x: float = 0.0
@export var up_speed_mult: float = 0.84
@export var down_speed_mult: float = 1.06
@export var step_distance_px: float = 14.0
@export var bob_height_px: int = 2
## Deprecated: footstep audio is now driven globally by baked SurfaceClass attributes + weather overlays.
@export var footstep_sfx_key: StringName = &""
@export var sfx_volume_db: float = -9.5
## Multi-tier diagonal overpass mode: when true, only engages when entered through West/East stair mouths
## (never when walking on the lower elevation behind the elevated upper balustrade!).
@export var requires_end_entry: bool = false
@export var west_entry_world_x: float = 0.0
@export var east_entry_world_x: float = 0.0
@export var entry_margin_px: float = 14.0
## Optional minimum Y for low-end mouth entry (prevents bumping down from behind low end into stair!).
@export var low_mouth_is_east: bool = true
@export var low_mouth_min_y: float = -100000.0
@export var elevates_player_z_index: bool = false
## Optional foreground lower balustrade sprite elevated to z_index=2 ONLY while an actor traverses this stair.
@export var foreground_rail_path: NodePath = NodePath()
## Per-level terrain collision switching (opt-in; default false preserves legacy single-layer stairs).
@export var level_from: int = 0
@export var level_to: int = 1
@export var enables_per_level_mask_switch: bool = false
@export var level_from_collision_mask: int = 257
@export var level_to_collision_mask: int = 4096
## Dedicated 3D overpass stair corridor collision mask (e.g. 512 = LAYER_STAIR_RAILS) active ONLY while climbing,
## keeping lower-level ground 100% walkable behind horizontal staircases with zero floating diagonal air walls!
@export var stair_corridor_collision_mask: int = 0

## Bodies currently overlapping this Area2D that entered from behind the elevated rail (not yet engaged).
## Re-checked every physics tick so tight U-turns around the east/west stair post ALWAYS engage z_index=+1!
var _pending_overlaps: Array[Node2D] = []
var _active_bodies: Array[Node2D] = []
var _poly_min: Vector2 = Vector2.ZERO
var _poly_max: Vector2 = Vector2.ZERO
var _has_poly_bounds: bool = false


func _sync_foreground_rail_z() -> void:
	if foreground_rail_path.is_empty():
		return
	var fg: CanvasItem = get_node_or_null(foreground_rail_path) as CanvasItem
	if fg == null:
		return
	fg.z_as_relative = false
	fg.z_index = (maxi(level_from, level_to) * 2 + 1) if not _active_bodies.is_empty() else (level_from * 2)


func _update_body_level_mask(body: Node2D, use_hysteresis: bool = true, is_exiting: bool = false) -> void:
	if not enables_per_level_mask_switch or body == null:
		return
	var cur_lv: int = int(body.get_meta("sap_elevation_level", -1)) if use_hysteresis else -1
	var resolved: Dictionary = resolve_exit_level_and_mask(body.global_position, cur_lv)
	var target_lv: int = int(resolved["level"])
	if stair_corridor_collision_mask != 0 and not is_exiting and _active_bodies.has(body):
		# Once the actor has stepped cleanly off either stair mouth onto the flat landing (+/-8px past stair ends),
		# immediately release the stair chute (512) back to the landing's floor mask so players can turn N/S right away!
		var bx: float = body.global_position.x
		var past_mouth: bool = (bx >= east_entry_world_x + 8.0) or (bx <= west_entry_world_x - 8.0)
		if not past_mouth:
			body.set_meta("sap_elevation_level", target_lv)
			body.set_meta("sap_elevation_mask", stair_corridor_collision_mask)
			if body is CollisionObject2D:
				var co: CollisionObject2D = body as CollisionObject2D
				var managed_bits: int = level_from_collision_mask | level_to_collision_mask | stair_corridor_collision_mask
				co.collision_mask = (co.collision_mask & (~managed_bits)) | stair_corridor_collision_mask
			return
	apply_level_collision_mask(body, target_lv)


func _engage_body(body: Node2D) -> void:
	if not _active_bodies.has(body):
		_active_bodies.append(body)
	_sync_foreground_rail_z()
	if enables_per_level_mask_switch:
		_update_body_level_mask(body)
		set_physics_process(true)
	body.call("enter_stair_zone", self)


func _ready() -> void:
	collision_layer = 0
	collision_mask = StageBalance.LAYER_PLAYER_MOVER
	monitorable = false
	monitoring = true
	set_physics_process(false)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	_cache_poly_bounds()


func _cache_poly_bounds() -> void:
	for ch: Node in get_children():
		if ch is CollisionPolygon2D:
			var cp: CollisionPolygon2D = ch as CollisionPolygon2D
			if cp.polygon.size() >= 3:
				var min_p: Vector2 = Vector2(INF, INF)
				var max_p: Vector2 = Vector2(-INF, -INF)
				for pt: Vector2 in cp.polygon:
					var wp: Vector2 = cp.to_global(pt)
					min_p.x = minf(min_p.x, wp.x)
					min_p.y = minf(min_p.y, wp.y)
					max_p.x = maxf(max_p.x, wp.x)
					max_p.y = maxf(max_p.y, wp.y)
				_poly_min = min_p
				_poly_max = max_p
				_has_poly_bounds = true
				return


func sample_actor_height_px(body_world_pos: Vector2, h_level_px: float) -> float:
	## Continuous 3D stair height (in pixels) along the staircase span so 3D Z-buffer depth stays seamless on every step.
	var h_from: float = float(level_from) * h_level_px
	var h_to: float = float(level_to) * h_level_px
	if not _has_poly_bounds:
		_cache_poly_bounds()
	if not _has_poly_bounds:
		return h_from
	var pad: float = 14.0
	var t: float = 0.0
	if absf(slope_y_per_x) > 0.005:
		var x0: float = _poly_min.x + pad
		var x1: float = _poly_max.x - pad
		var span_x: float = maxf(x1 - x0, 8.0)
		var raw_t: float = clampf((body_world_pos.x - x0) / span_x, 0.0, 1.0)
		t = raw_t if up_direction.x >= 0.0 else (1.0 - raw_t)
	else:
		var y0: float = _poly_min.y + pad
		var y1: float = _poly_max.y - pad
		var span_y: float = maxf(y1 - y0, 8.0)
		var raw_t: float = clampf((body_world_pos.y - y0) / span_y, 0.0, 1.0)
		t = (1.0 - raw_t) if up_direction.y < 0.0 else raw_t
	return lerpf(h_from, h_to, t)


func _is_valid_overpass_entry(body: Node2D) -> bool:
	var bx: float = body.global_position.x
	var by: float = body.global_position.y
	if enables_per_level_mask_switch and stair_corridor_collision_mask != 0:
		var cur_lv: int = int(body.get_meta("sap_elevation_level", level_from))
		if cur_lv == level_to:
			return (bx <= west_entry_world_x + entry_margin_px) if low_mouth_is_east else (bx >= east_entry_world_x - entry_margin_px)
		if cur_lv == level_from:
			if low_mouth_is_east:
				return (bx >= east_entry_world_x - entry_margin_px) and (by >= low_mouth_min_y)
			return (bx <= west_entry_world_x + entry_margin_px) and (by >= low_mouth_min_y)
		return false
	# Legacy harbor overpass path
	var at_high: bool = false
	var at_low: bool = false
	if low_mouth_is_east:
		at_high = (bx <= west_entry_world_x + 8.0)
		at_low = (bx >= east_entry_world_x - entry_margin_px) and (by >= low_mouth_min_y)
	else:
		at_high = (bx >= east_entry_world_x - 8.0)
		at_low = (bx <= west_entry_world_x + entry_margin_px) and (by >= low_mouth_min_y)
	var in_corridor_south_of_backwall: bool = (low_mouth_min_y > -90000.0) and (by >= low_mouth_min_y + 4.0)
	return at_high or at_low or in_corridor_south_of_backwall


func _physics_process(_delta: float) -> void:
	for i: int in range(_pending_overlaps.size() - 1, -1, -1):
		var body: Node2D = _pending_overlaps[i]
		if not is_instance_valid(body):
			_pending_overlaps.remove_at(i)
			continue
		if _is_valid_overpass_entry(body):
			_pending_overlaps.remove_at(i)
			_engage_body(body)
	if enables_per_level_mask_switch:
		for j: int in range(_active_bodies.size() - 1, -1, -1):
			var abody: Node2D = _active_bodies[j]
			if not is_instance_valid(abody):
				_active_bodies.remove_at(j)
				continue
			_update_body_level_mask(abody)
	if _pending_overlaps.is_empty() and (not enables_per_level_mask_switch or _active_bodies.is_empty()):
		set_physics_process(false)


func _on_body_entered(body: Node2D) -> void:
	if body == null or not body.has_method("enter_stair_zone"):
		return
	if enables_per_level_mask_switch:
		var cur_lv: int = int(body.get_meta("sap_elevation_level", 0))
		if cur_lv != level_from and cur_lv != level_to:
			return
	if requires_end_entry:
		if not _is_valid_overpass_entry(body):
			if not _pending_overlaps.has(body):
				_pending_overlaps.append(body)
				set_physics_process(true)
			return
	_engage_body(body)


func _on_body_exited(body: Node2D) -> void:
	if body != null:
		var was_active: bool = _active_bodies.has(body)
		_pending_overlaps.erase(body)
		_active_bodies.erase(body)
		for i: int in range(_active_bodies.size() - 1, -1, -1):
			if not is_instance_valid(_active_bodies[i]):
				_active_bodies.remove_at(i)
		_sync_foreground_rail_z()
		if _pending_overlaps.is_empty() and (not enables_per_level_mask_switch or _active_bodies.is_empty()):
			set_physics_process(false)
		if was_active:
			if body.has_method("exit_stair_zone"):
				body.call("exit_stair_zone", self)
			if enables_per_level_mask_switch:
				_update_body_level_mask(body, false, true)


func resolve_exit_level_and_mask(body_world_pos: Vector2, current_level: int = -1) -> Dictionary:
	## Determine whether an actor belongs to `level_to` (high mouth) or `level_from` (low mouth).
	## Diagonal EW stairs use pure horizontal X progress so hugging the north/south handrail never shifts
	## the transition threshold, and an optional +/-8px hysteresis band prevents mask thrashing mid-stair.
	var offset: Vector2 = body_world_pos - global_position
	var progress: float = 0.0
	if absf(slope_y_per_x) > 0.005:
		var sign_x: float = 1.0 if up_direction.x >= 0.0 else -1.0
		progress = offset.x * sign_x
	else:
		var dir: Vector2 = up_direction.normalized() if up_direction.length_squared() > 0.0001 else Vector2.UP
		progress = offset.dot(dir)
	var hyst_px: float = 8.0
	var exited_high: bool
	if current_level == level_from:
		exited_high = progress >= hyst_px
	elif current_level == level_to:
		exited_high = progress > -hyst_px
	else:
		exited_high = progress >= 0.0
	return {
		"level": level_to if exited_high else level_from,
		"mask": level_to_collision_mask if exited_high else level_from_collision_mask,
		"exited_high": exited_high,
	}


func apply_level_collision_mask(body: Node2D, target_level: int) -> void:
	## Switch only the level-specific terrain collision bits on `body`, preserving all non-terrain mask bits.
	if body == null:
		return
	var target_bits: int = level_to_collision_mask if target_level == level_to else level_from_collision_mask
	body.set_meta("sap_elevation_level", target_level)
	body.set_meta("sap_elevation_mask", target_bits)
	if body is CollisionObject2D:
		var co: CollisionObject2D = body as CollisionObject2D
		var managed_bits: int = level_from_collision_mask | level_to_collision_mask | stair_corridor_collision_mask
		co.collision_mask = (co.collision_mask & (~managed_bits)) | target_bits


func compute_adjusted_direction(input_dir: Vector2) -> Vector2:
	if input_dir.length_squared() <= 0.0001:
		return Vector2.ZERO
	var dir: Vector2 = input_dir.normalized()
	if absf(slope_y_per_x) > 0.005 and absf(dir.x) > 0.15:
		# Converge toward the exact stair slope instead of double-adding diagonal player input (e.g. D+W on up-right stairs)
		var ideal_y: float = dir.x * slope_y_per_x
		if dir.y * ideal_y >= 0.0:
			var blend: float = clampf(absf(dir.x) * 1.15, 0.55, 1.0)
			dir.y = lerpf(dir.y, ideal_y, blend)
		else:
			dir.y = lerpf(dir.y, ideal_y, 0.45)
		dir = dir.normalized()
	return dir


func compute_climb_dot(move_dir: Vector2) -> float:
	if up_direction.length_squared() <= 0.0001 or move_dir.length_squared() <= 0.0001:
		return 0.0
	return clampf(move_dir.normalized().dot(up_direction.normalized()), -1.0, 1.0)


func compute_speed_multiplier(climb_dot: float) -> float:
	if climb_dot > 0.0:
		return lerpf(1.0, up_speed_mult, climb_dot)
	if climb_dot < 0.0:
		return lerpf(1.0, down_speed_mult, -climb_dot)
	return 1.0
