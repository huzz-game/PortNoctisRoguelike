class_name WorldDetailsCanvas
extends Control
## World-space 10240x10240 renderer for nautical sea-lanes (over water) & high-density cartographic stamps.
## Land roads & building courtyards are rendered natively inside world_terrain_splat.gdshader via
## sub-pixel Smooth-Min SDF + real painted cobblestone/packed-earth seamless texture (zero blocky draw_rect roads!).

var _world_size: Vector2 = Vector2(10240.0, 10240.0)
var _paths: Array[Dictionary] = []
var _stamps: Array[Dictionary] = []
var _stamp_textures: Dictionary = {}
var _reveal_checker: Callable = Callable()


func configure(
	world_size: Vector2,
	paths: Array[Dictionary],
	stamps: Array[Dictionary],
	stamp_textures: Dictionary,
	reveal_checker: Callable = Callable()
) -> void:
	_world_size = world_size
	_paths = paths
	_stamps = stamps
	_stamp_textures = stamp_textures
	_reveal_checker = reveal_checker
	size = _world_size
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func refresh_fog_mask() -> void:
	queue_redraw()


func _is_pt_revealed(px: Vector2) -> bool:
	if not _reveal_checker.is_valid():
		return true
	var uv: Vector2 = Vector2(
		clampf(px.x / maxf(1.0, _world_size.x), 0.0, 1.0),
		clampf(px.y / maxf(1.0, _world_size.y), 0.0, 1.0)
	)
	return bool(_reveal_checker.call(uv))


func _draw() -> void:
	# 1. Nautical Sea Lanes ONLY (land roads + courtyards live inside GPU Smooth-Min SDF Terrain Shader!)
	for p_dict: Dictionary in _paths:
		if str(p_dict.get("kind", "")) != "sea_lane":
			continue
		var pts_raw: Array = p_dict.get("points_uv", []) as Array
		if pts_raw.size() < 2:
			continue
		var pts: PackedVector2Array = _subdivide_path(pts_raw)
		if pts.size() >= 2:
			_draw_pixel_sea_lane(pts)

	# 2. High-Density Reusable Cartographic Pixel Stamps (sorted top-to-bottom)
	# Minor ground clutter (camps, boats, reefs) stays hidden under unexplored fog so small POIs are never spoiled,
	# while tall monuments & mountain peaks render into the underlying pass so height-aware volumetric fog can
	# naturally reveal their dark mysterious upper silhouettes peeking above the rolling valley mist!
	for st: Dictionary in _stamps:
		var skey: String = str(st.get("stamp", ""))
		var tex: Texture2D = _stamp_textures.get(skey, null) as Texture2D
		if tex == null:
			continue
		var uv_a: Array = st.get("uv", [0.5, 0.5]) as Array
		var sz_a: Array = st.get("size_px", [128, 128]) as Array
		if uv_a.size() < 2 or sz_a.size() < 2:
			continue
		var center: Vector2 = Vector2(float(uv_a[0]) * _world_size.x, float(uv_a[1]) * _world_size.y)
		if not _is_pt_revealed(center) and (skey == "outpost_camp" or skey == "boats_mooring" or skey == "reef_rocks"):
			continue
		var sz: Vector2 = Vector2(float(sz_a[0]), float(sz_a[1]))
		var rect: Rect2 = Rect2(
			Vector2(roundf(center.x - sz.x * 0.5), roundf(center.y - sz.y * 0.5)),
			sz
		)
		draw_texture_rect(tex, rect, false)


func _subdivide_path(pts_uv: Array) -> PackedVector2Array:
	var ctrl: Array[Vector2] = []
	for item: Variant in pts_uv:
		if item is Array and (item as Array).size() >= 2:
			var a: Array = item as Array
			ctrl.append(Vector2(float(a[0]) * _world_size.x, float(a[1]) * _world_size.y))
	if ctrl.size() <= 2:
		return PackedVector2Array(ctrl)
	var out: PackedVector2Array = PackedVector2Array()
	var segs: int = 10
	for i: int in range(ctrl.size() - 1):
		var p0: Vector2 = ctrl[maxi(0, i - 1)]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[i + 1]
		var p3: Vector2 = ctrl[mini(ctrl.size() - 1, i + 2)]
		for s: int in range(segs):
			var t: float = float(s) / float(segs)
			var t2: float = t * t
			var t3: float = t2 * t
			var pt: Vector2 = 0.5 * (
				(2.0 * p1)
				+ (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			)
			out.append(pt)
	out.append(ctrl[ctrl.size() - 1])
	return out


func _draw_pixel_sea_lane(pts: PackedVector2Array) -> void:
	var samples: Array[Vector2] = _resample_points(pts, 26.0)
	for i: int in range(samples.size()):
		var pt: Vector2 = samples[i]
		if not _is_pt_revealed(pt):
			continue
		var sn: Vector2 = Vector2(floorf(pt.x * 0.5) * 2.0, floorf(pt.y * 0.5) * 2.0)
		draw_rect(Rect2(sn - Vector2(4.0, 2.0), Vector2(8.0, 8.0)), Color(0.04, 0.14, 0.24, 0.72), true)
		draw_rect(Rect2(sn - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(0.95, 0.90, 0.66, 0.92), true)


func _resample_points(pts: PackedVector2Array, step_px: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if pts.size() < 2:
		return out
	var acc: float = 0.0
	out.append(pts[0])
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg: float = a.distance_to(b)
		if seg < 0.5:
			continue
		var dir: Vector2 = (b - a) / seg
		var pos: float = step_px - acc
		while pos <= seg:
			out.append(a + dir * pos)
			pos += step_px
		acc = seg - (pos - step_px)
	return out
