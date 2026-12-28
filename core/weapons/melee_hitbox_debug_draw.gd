class_name MeleeHitboxDebugDraw
extends Node2D
## Lightweight debug wireframe overlay for per-frame 2.5D concave melee hitbox polygons.
## Toggleable from F6 PlaygroundPreview workbench so developers can visually verify
## 1:1 pixel-contour to concave-polygon collision alignment on every animation frame.

var _polygons: Array[PackedVector2Array] = []
var _pivot_world: Vector2 = Vector2.ZERO
var _has_pivot: bool = false
var _outline_color: Color = Color(0.24, 1.0, 0.86, 0.95)
var _fill_color: Color = Color(0.24, 1.0, 0.86, 0.16)
var _vertex_color: Color = Color(1.0, 0.32, 0.42, 1.0)


func set_debug_polygons(
	polys: Array[PackedVector2Array],
	pivot_world: Vector2 = Vector2.ZERO,
	show_pivot: bool = false
) -> void:
	_polygons = polys
	_pivot_world = pivot_world
	_has_pivot = show_pivot
	visible = not _polygons.is_empty()
	queue_redraw()


func clear_debug_polygons() -> void:
	if _polygons.is_empty() and not visible:
		return
	_polygons.clear()
	_has_pivot = false
	visible = false
	queue_redraw()


func _draw() -> void:
	if _polygons.is_empty():
		return
	for poly: PackedVector2Array in _polygons:
		var n: int = poly.size()
		if n < 3:
			continue
		var local_pts: PackedVector2Array = PackedVector2Array()
		local_pts.resize(n)
		for i: int in range(n):
			local_pts[i] = to_local(poly[i])
		var tri_idx: PackedInt32Array = Geometry2D.triangulate_polygon(local_pts)
		if tri_idx.size() >= 3:
			for t: int in range(0, tri_idx.size(), 3):
				var tri := PackedVector2Array([
					local_pts[tri_idx[t]],
					local_pts[tri_idx[t + 1]],
					local_pts[tri_idx[t + 2]],
				])
				draw_colored_polygon(tri, _fill_color)
		var closed := PackedVector2Array()
		closed.resize(n + 1)
		for i: int in range(n):
			closed[i] = local_pts[i]
		closed[n] = local_pts[0]
		# gate:ignore VFX_NO_RAW_DRAW
		draw_polyline(closed, _outline_color, 1.5, false)
		for i: int in range(n):
			var vp: Vector2 = local_pts[i]
			draw_rect(Rect2(vp - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), _vertex_color, true)
	if _has_pivot:
		var lp: Vector2 = to_local(_pivot_world)
		# gate:ignore VFX_NO_RAW_DRAW
		draw_line(lp + Vector2(-6.0, 0.0), lp + Vector2(6.0, 0.0), Color(1.0, 0.90, 0.35, 0.95), 1.5)
		# gate:ignore VFX_NO_RAW_DRAW
		draw_line(lp + Vector2(0.0, -6.0), lp + Vector2(0.0, 6.0), Color(1.0, 0.90, 0.35, 0.95), 1.5)
