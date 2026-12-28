class_name MeleePolygonOps
extends RefCounted
## Standard computational geometry operators for per-frame 2.5D concave melee polygon hitboxes.
## Visual VFX and collision share the EXACT same 2.5D plane transform:
##   world = origin + Vector2(rot.x, rot.y * perspective_y)
## where rot = ((local_pt + sprite_offset) * uniform_scale).rotated(aim_angle).


static func world_to_local_plane(
	world_pos: Vector2,
	origin_ground: Vector2,
	aim_angle: float,
	uniform_scale: float,
	sprite_offset: Vector2,
	perspective_y: float = 0.62
) -> Vector2:
	var sy: float = maxf(perspective_y, 0.05)
	var inv_s: float = 1.0 / maxf(uniform_scale, 0.001)
	var rel: Vector2 = world_pos - origin_ground
	var plane: Vector2 = Vector2(rel.x, rel.y / sy)
	return plane.rotated(-aim_angle) * inv_s - sprite_offset


static func local_plane_to_world(
	local_pt: Vector2,
	origin_visual: Vector2,
	aim_angle: float,
	uniform_scale: float,
	sprite_offset: Vector2,
	perspective_y: float = 0.62
) -> Vector2:
	var rot: Vector2 = ((local_pt + sprite_offset) * uniform_scale).rotated(aim_angle)
	return origin_visual + Vector2(rot.x, rot.y * perspective_y)


static func circle_intersects_polygon(
	center: Vector2,
	radius: float,
	poly: PackedVector2Array
) -> bool:
	## Exact simple polygon (convex OR concave) vs circle intersection:
	## A circle intersects a simple polygon iff its center lies inside the polygon OR
	## its distance to at least one boundary edge segment is <= radius.
	var n: int = poly.size()
	if n < 3:
		return false
	if Geometry2D.is_point_in_polygon(center, poly):
		return true
	var r_sq: float = radius * radius
	for i: int in range(n):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(center, a, b)
		if center.distance_squared_to(closest) <= r_sq:
			return true
	return false


static func circle_intersects_frame_profile(
	profile: MeleeHitboxProfile,
	frame_idx: int,
	enemy_ground_pos: Vector2,
	enemy_radius: float,
	origin_ground: Vector2,
	aim_angle: float,
	uniform_scale: float
) -> bool:
	if profile == null or not profile.has_active_polygons(frame_idx):
		return false
	var local_p: Vector2 = world_to_local_plane(
		enemy_ground_pos,
		origin_ground,
		aim_angle,
		uniform_scale,
		profile.sprite_offset,
		profile.perspective_y
	)
	var local_r: float = maxf(0.0, enemy_radius) / maxf(uniform_scale, 0.001)
	var aabb: Rect2 = profile.get_frame_aabb(frame_idx)
	if aabb.size.x > 0.0 and aabb.size.y > 0.0:
		if not aabb.grow(local_r).has_point(local_p):
			return false
	var polys: Array = profile.get_frame_polygons(frame_idx)
	for raw_poly: Variant in polys:
		if raw_poly is PackedVector2Array:
			if circle_intersects_polygon(local_p, local_r, raw_poly as PackedVector2Array):
				return true
	return false


static func build_world_debug_polygons(
	profile: MeleeHitboxProfile,
	frame_idx: int,
	origin_visual: Vector2,
	aim_angle: float,
	uniform_scale: float
) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if profile == null or not profile.has_active_polygons(frame_idx):
		return out
	var polys: Array = profile.get_frame_polygons(frame_idx)
	for raw_poly: Variant in polys:
		if not (raw_poly is PackedVector2Array):
			continue
		var src: PackedVector2Array = raw_poly as PackedVector2Array
		var dst: PackedVector2Array = PackedVector2Array()
		dst.resize(src.size())
		for i: int in range(src.size()):
			dst[i] = local_plane_to_world(
				src[i],
				origin_visual,
				aim_angle,
				uniform_scale,
				profile.sprite_offset,
				profile.perspective_y
			)
		out.append(dst)
	return out
