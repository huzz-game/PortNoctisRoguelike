class_name XRaySilhouetteController
extends Node
## Zero-backbuffer-copy local X-ray silhouette controller for Y-Sort props & buildings.
## Dual-path silhouette occlusion architecture:
##   1. Primary: pixel-accurate sprite-alpha occluders via `XRayOccluder2D` (zero physics, zero polygons).
##   2. Fallback: legacy `xray_occlude_y_sort` / `xray_occlude_top_layer` Area2D polygons (kept during T1->T2).
## Supports up to 2 simultaneous occluders and keeps `XRaySilhouette` hidden (`visible = false`, 0 draw calls) when clear.

const GROUP_Y_SORT: StringName = &"xray_occlude_y_sort"
const GROUP_TOP_LAYER: StringName = &"xray_occlude_top_layer"
const MAX_VERTS: int = 48
const MAX_SLOTS: int = 2
const BODY_RECT_OFFSET: Vector2 = Vector2(-14.0, -56.0)
const BODY_RECT_SIZE: Vector2 = Vector2(28.0, 56.0)

@export var source_sprite: AnimatedSprite2D = null
@export var silhouette_sprite: AnimatedSprite2D = null
@export var extra_source_sprites: Array[AnimatedSprite2D] = []
@export var extra_silhouette_sprites: Array[AnimatedSprite2D] = []
@export var detection_area: Area2D = null


class RegionEntry:
	var area: Area2D = null
	var poly_node: CollisionPolygon2D = null
	var is_top_layer: bool = false
	var sort_y: float = 0.0
	var world_points: PackedVector2Array = PackedVector2Array()


class AlphaCandidate:
	var occ: XRayOccluder2D = null
	var score: int = 0
	var sort_y: float = 0.0


var _overlapping: Dictionary = {}
var _active_count: int = 0
var _active_alpha_count: int = 0
var _active_poly_count: int = 0
var _bound_tex0: Texture2D = null
var _bound_tex1: Texture2D = null
var _active_alpha_occluders: Array[XRayOccluder2D] = []
var _terrain_depth_tex: Texture2D = null
var _terrain_depth_img: Image = null
var _terrain_world_size: Vector2 = Vector2.ZERO
var _actor_depth_z: float = 0.0
var _terrain_depth_bias: float = 4.0


func _ready() -> void:
	if silhouette_sprite != null:
		silhouette_sprite.visible = false
	for extra_sil: AnimatedSprite2D in extra_silhouette_sprites:
		if extra_sil != null:
			extra_sil.visible = false
	if detection_area != null:
		if not detection_area.area_entered.is_connected(_on_area_entered):
			detection_area.area_entered.connect(_on_area_entered)
		if not detection_area.area_exited.is_connected(_on_area_exited):
			detection_area.area_exited.connect(_on_area_exited)


func get_active_occluder_count() -> int:
	return _active_count


func get_active_alpha_occluder_count() -> int:
	return _active_alpha_count


func get_active_alpha_occluders() -> Array[XRayOccluder2D]:
	return _active_alpha_occluders.duplicate()


## Forces an immediate sync (useful for deterministic unit tests & teleport verification).
func sync_now() -> void:
	_sync_silhouette()


func set_terrain_depth(depth_tex: Texture2D, depth_img: Image, world_size: Vector2) -> void:
	_terrain_depth_tex = depth_tex
	_terrain_depth_img = depth_img
	_terrain_world_size = world_size
	if silhouette_sprite != null and silhouette_sprite.material is ShaderMaterial:
		var mat: ShaderMaterial = silhouette_sprite.material as ShaderMaterial
		mat.set_shader_parameter(&"terrain_depth_tex", depth_tex)
		mat.set_shader_parameter(&"terrain_world_size", world_size)
		mat.set_shader_parameter(&"terrain_depth_bias", _terrain_depth_bias)


func set_actor_depth_z(depth_z: float) -> void:
	_actor_depth_z = depth_z
	if _terrain_depth_img != null:
		_sync_silhouette()


func _sample_terrain_z(world_pos: Vector2) -> float:
	if _terrain_depth_img == null or _terrain_world_size.x <= 1.0 or _terrain_world_size.y <= 1.0:
		return -100000.0
	var iw: int = _terrain_depth_img.get_width()
	var ih: int = _terrain_depth_img.get_height()
	var px: int = clampi(int(floorf(world_pos.x / _terrain_world_size.x * float(iw))), 0, iw - 1)
	var py: int = clampi(int(floorf(world_pos.y / _terrain_world_size.y * float(ih))), 0, ih - 1)
	var c: Color = _terrain_depth_img.get_pixel(px, py)
	var h_px: float = (roundf(c.r * 255.0) * 256.0 + roundf(c.g * 255.0)) / 16.0
	return world_pos.y + h_px


func _on_area_entered(area: Area2D) -> void:
	if area == null:
		return
	var is_y: bool = area.is_in_group(GROUP_Y_SORT)
	var is_top: bool = area.is_in_group(GROUP_TOP_LAYER)
	if not (is_y or is_top):
		return
	var poly_node: CollisionPolygon2D = _find_poly(area)
	if poly_node == null or poly_node.disabled or poly_node.polygon.size() < 3:
		return
	var entry := RegionEntry.new()
	entry.area = area
	entry.poly_node = poly_node
	entry.is_top_layer = is_top
	_refresh_entry_geometry(entry)
	_overlapping[area] = entry
	_sync_silhouette()


func _on_area_exited(area: Area2D) -> void:
	if _overlapping.erase(area):
		_sync_silhouette()


func _physics_process(_delta: float) -> void:
	if _overlapping.is_empty() and not XRayOccluder2D.has_any() and _terrain_depth_img == null:
		if _active_count != 0 or (silhouette_sprite != null and silhouette_sprite.visible):
			_clear_silhouette()
		return
	_sync_silhouette()


func _get_parent_canvas_layer_id(node: Node) -> int:
	var cur: Node = node
	while cur != null:
		if cur is CanvasLayer:
			return cur.get_instance_id()
		cur = cur.get_parent()
	return 0


func _any_source_visible() -> bool:
	if source_sprite != null and source_sprite.visible and source_sprite.modulate.a >= 0.05:
		return true
	for es: AnimatedSprite2D in extra_source_sprites:
		if es != null and es.is_visible_in_tree() and es.modulate.a >= 0.05:
			return true
	return false


func _sync_silhouette() -> void:
	if silhouette_sprite == null or source_sprite == null:
		return
	if not _any_source_visible():
		_clear_silhouette()
		return
	var parent_2d: Node2D = get_parent() as Node2D
	if parent_2d == null:
		_clear_silhouette()
		return

	var player_pos: Vector2 = parent_2d.global_position
	var player_y: float = player_pos.y
	# Legacy polygon path still checks upper torso to keep low boulders waist-hidden in battle scenes.
	var core_samples: Array[Vector2] = [
		player_pos + Vector2(0.0, -28.0),
		player_pos + Vector2(0.0, -44.0),
		player_pos + Vector2(-9.0, -32.0),
		player_pos + Vector2(9.0, -32.0),
	]
	# Pixel-accurate XRayOccluder2D is only mounted on tall occluders (never low boulders), so
	# ANY occluded body region (feet to head) immediately renders starlight silhouette continuously.
	var alpha_samples: Array[Vector2] = [
		player_pos + Vector2(0.0, -4.0),
		player_pos + Vector2(-7.0, -6.0),
		player_pos + Vector2(7.0, -6.0),
		player_pos + Vector2(0.0, -16.0),
		player_pos + Vector2(-8.0, -18.0),
		player_pos + Vector2(8.0, -18.0),
		player_pos + Vector2(0.0, -28.0),
		player_pos + Vector2(-9.0, -32.0),
		player_pos + Vector2(9.0, -32.0),
		player_pos + Vector2(0.0, -44.0),
		player_pos + Vector2(0.0, -54.0),
	]

	# 1. Primary path: pixel-accurate XRayOccluder2D candidates
	var alpha_chosen: Array[XRayOccluder2D] = []
	if XRayOccluder2D.has_any():
		var body_rect: Rect2 = Rect2(player_pos + BODY_RECT_OFFSET, BODY_RECT_SIZE)
		var w2d: World2D = parent_2d.get_world_2d()
		var cl_id: int = _get_parent_canvas_layer_id(parent_2d)
		var raw_cands: Array[XRayOccluder2D] = XRayOccluder2D.query_candidates(body_rect, w2d, cl_id)
		var scored: Array[AlphaCandidate] = []
		for occ: XRayOccluder2D in raw_cands:
			var occ_host: CanvasItem = occ.get_parent() as CanvasItem
			var occ_z: int = occ_host.z_index if occ_host != null else 0
			if parent_2d.z_index > occ_z and not occ.always_in_front:
				continue
			var sy: float = occ.get_sort_y()
			var behind_ok: bool = occ.always_in_front or (occ_z > parent_2d.z_index) or (player_y < sy - 1.0)
			if not behind_ok:
				continue
			var hits: int = 0
			for pt: Vector2 in alpha_samples:
				if occ.is_opaque_at(pt):
					hits += 1
			if hits > 0:
				var ac := AlphaCandidate.new()
				ac.occ = occ
				ac.score = hits
				ac.sort_y = sy
				scored.append(ac)
		if scored.size() > 1:
			scored.sort_custom(_compare_alpha_candidates)
		var take_n: int = mini(scored.size(), MAX_SLOTS)
		for i: int in range(take_n):
			alpha_chosen.append(scored[i].occ)

	# 2. Fallback path: legacy xray_occlude_y_sort / xray_occlude_top_layer polygons
	var poly_budget: int = MAX_SLOTS - alpha_chosen.size()
	var active_polys: Array[PackedVector2Array] = []
	if not _overlapping.is_empty():
		var dead_keys: Array[Area2D] = []
		for key: Variant in _overlapping.keys():
			var area: Area2D = key as Area2D
			if area == null or not is_instance_valid(area) or not area.monitorable:
				dead_keys.append(area)
				continue
			var entry: RegionEntry = _overlapping[area] as RegionEntry
			if entry.poly_node == null or not is_instance_valid(entry.poly_node) or entry.poly_node.disabled:
				dead_keys.append(area)
				continue
			if poly_budget <= 0:
				continue
			_refresh_entry_geometry(entry)
			if entry.world_points.size() < 3:
				continue
			var behind_ok: bool = entry.is_top_layer or player_y < entry.sort_y - 1.0
			if behind_ok and _is_core_occluded_poly(entry.world_points, core_samples):
				active_polys.append(entry.world_points)
				poly_budget -= 1
		for dk: Area2D in dead_keys:
			_overlapping.erase(dk)

	# 3. True 3D terrain depth buffer occlusion (zero slices, zero seams)
	var terrain_occluded: bool = false
	if _terrain_depth_img != null:
		for pt: Vector2 in alpha_samples:
			if _sample_terrain_z(pt) > _actor_depth_z + _terrain_depth_bias:
				terrain_occluded = true
				break

	_active_alpha_count = alpha_chosen.size()
	_active_poly_count = active_polys.size()
	_active_count = _active_alpha_count + _active_poly_count + (1 if terrain_occluded else 0)
	_active_alpha_occluders = alpha_chosen

	if _active_count == 0:
		_clear_silhouette()
		return

	var mat: ShaderMaterial = silhouette_sprite.material as ShaderMaterial
	if mat == null:
		return

	mat.set_shader_parameter(&"has_terrain_depth", terrain_occluded)
	if terrain_occluded:
		mat.set_shader_parameter(&"terrain_depth_tex", _terrain_depth_tex)
		mat.set_shader_parameter(&"terrain_world_size", _terrain_world_size)
		mat.set_shader_parameter(&"actor_depth_z", _actor_depth_z)
		mat.set_shader_parameter(&"terrain_depth_bias", _terrain_depth_bias)

	# Push alpha-occluder uniforms (only re-bind textures when changed)
	mat.set_shader_parameter(&"occ_count", _active_alpha_count)
	if _active_alpha_count >= 1:
		var o0: XRayOccluder2D = alpha_chosen[0]
		var tex0: Texture2D = o0.get_mask_texture()
		if tex0 != _bound_tex0:
			mat.set_shader_parameter(&"occ_tex0", tex0)
			_bound_tex0 = tex0
		var rows0: PackedVector3Array = o0.get_uv_rows()
		mat.set_shader_parameter(&"occ0_u", rows0[0])
		mat.set_shader_parameter(&"occ0_v", rows0[1])
		mat.set_shader_parameter(&"occ0_bounds", o0.get_uv_bounds())
	if _active_alpha_count >= 2:
		var o1: XRayOccluder2D = alpha_chosen[1]
		var tex1: Texture2D = o1.get_mask_texture()
		if tex1 != _bound_tex1:
			mat.set_shader_parameter(&"occ_tex1", tex1)
			_bound_tex1 = tex1
		var rows1: PackedVector3Array = o1.get_uv_rows()
		mat.set_shader_parameter(&"occ1_u", rows1[0])
		mat.set_shader_parameter(&"occ1_v", rows1[1])
		mat.set_shader_parameter(&"occ1_bounds", o1.get_uv_bounds())

	# Push legacy polygon uniforms
	if _active_poly_count >= 1:
		mat.set_shader_parameter(&"count0", mini(active_polys[0].size(), MAX_VERTS))
		mat.set_shader_parameter(&"poly0", active_polys[0])
	else:
		mat.set_shader_parameter(&"count0", 0)
	if _active_poly_count >= 2:
		mat.set_shader_parameter(&"count1", mini(active_polys[1].size(), MAX_VERTS))
		mat.set_shader_parameter(&"poly1", active_polys[1])
	else:
		mat.set_shader_parameter(&"count1", 0)

	# Mirror exact live frame, facing, offset, and transform from source_sprite
	_mirror_one_silhouette(source_sprite, silhouette_sprite)
	var pair_n: int = mini(extra_source_sprites.size(), extra_silhouette_sprites.size())
	for pi: int in range(pair_n):
		_mirror_one_silhouette(extra_source_sprites[pi], extra_silhouette_sprites[pi])


func _mirror_one_silhouette(src: AnimatedSprite2D, sil: AnimatedSprite2D) -> void:
	if sil == null:
		return
	if src == null or not src.is_visible_in_tree() or src.modulate.a < 0.05 or src.sprite_frames == null:
		sil.visible = false
		return
	sil.sprite_frames = src.sprite_frames
	sil.animation = src.animation
	sil.frame = src.frame
	sil.flip_h = src.flip_h
	sil.flip_v = src.flip_v
	sil.position = src.global_position - (get_parent() as Node2D).global_position
	sil.scale = src.scale
	sil.rotation = src.rotation
	sil.visible = true


static func _compare_alpha_candidates(a: AlphaCandidate, b: AlphaCandidate) -> bool:
	if a.score != b.score:
		return a.score > b.score
	return a.sort_y > b.sort_y


func _clear_silhouette() -> void:
	_active_count = 0
	_active_alpha_count = 0
	_active_poly_count = 0
	_active_alpha_occluders.clear()
	_bound_tex0 = null
	_bound_tex1 = null
	if silhouette_sprite != null:
		silhouette_sprite.visible = false
	for extra_sil: AnimatedSprite2D in extra_silhouette_sprites:
		if extra_sil != null:
			extra_sil.visible = false
	if silhouette_sprite == null:
		return
	var mat: ShaderMaterial = silhouette_sprite.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"occ_count", 0)
		mat.set_shader_parameter(&"occ_tex0", null)
		mat.set_shader_parameter(&"occ_tex1", null)
		mat.set_shader_parameter(&"count0", 0)
		mat.set_shader_parameter(&"count1", 0)
		mat.set_shader_parameter(&"has_terrain_depth", false)


func _refresh_entry_geometry(entry: RegionEntry) -> void:
	var local_poly: PackedVector2Array = entry.poly_node.polygon
	var n: int = mini(local_poly.size(), MAX_VERTS)
	var world_pts := PackedVector2Array()
	world_pts.resize(n)
	var max_y: float = -INF
	for i: int in range(n):
		var wp: Vector2 = entry.poly_node.to_global(local_poly[i])
		world_pts[i] = wp
		if wp.y > max_y:
			max_y = wp.y
	entry.world_points = world_pts
	var host: Node2D = entry.area.get_parent() as Node2D
	entry.sort_y = host.global_position.y if host != null else max_y


func _is_core_occluded_poly(world_points: PackedVector2Array, core_samples: Array[Vector2]) -> bool:
	for pt: Vector2 in core_samples:
		if Geometry2D.is_point_in_polygon(pt, world_points):
			return true
	return false


func _find_poly(area: Area2D) -> CollisionPolygon2D:
	for child: Node in area.get_children():
		if child is CollisionPolygon2D:
			return child as CollisionPolygon2D
	return null
