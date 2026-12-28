class_name XRayOccluder2D
extends Node
## Pixel-accurate X-ray occluder: the occlusion mask IS the sprite's own alpha channel.
## Place as a child of the Y-sorted Node2D that owns `sprite`. Zero physics bodies/areas needed.
## Handles 2.5D Y-sort and overhead arch X-ray occlusion zones.

const ALPHA_THRESHOLD: float = 0.5
const GRID_CELL_SIZE: float = 256.0
const SPATIAL_GRID_THRESHOLD: int = 32

@export var sprite: Sprite2D = null
## Overhead arches / deep eaves that always render in front regardless of sort_y.
@export var always_in_front: bool = false
## Optional mask texture (same dimensions & UV layout as sprite.texture) to exclude sub-regions.
@export var mask_override: Texture2D = null
## Set true for moving occluders so their spatial-grid cells refresh every query.
@export var dynamic_transform: bool = false
@export var enabled: bool = true

static var _registry: Array[XRayOccluder2D] = []
static var _dynamic_registry: Array[XRayOccluder2D] = []
static var _grid: Dictionary = {} # Vector2i -> Array[XRayOccluder2D]
static var _grid_dirty: bool = true
static var _bitmap_cache: Dictionary = {} # String -> BitMap

var _cached_world_rect: Rect2 = Rect2()
var _cached_sort_y: float = 0.0
var _cached_uv_rows: PackedVector3Array = PackedVector3Array()
var _cached_uv_bounds: Vector4 = Vector4(0.0, 0.0, 1.0, 1.0)
var _cached_xform: Transform2D = Transform2D()
var _cached_tex_id: int = 0
var _cached_frame: int = -1
var _cached_region: Rect2 = Rect2()
var _cached_flip_bits: int = -1
var _cached_offset: Vector2 = Vector2.ZERO
var _cached_hvframes: Vector2i = Vector2i.ZERO
var _cache_valid: bool = false
var _grid_cells: Array[Vector2i] = []


func _enter_tree() -> void:
	if not _registry.has(self):
		_registry.append(self)
	if dynamic_transform and not _dynamic_registry.has(self):
		_dynamic_registry.append(self)
	_grid_dirty = true


func _ready() -> void:
	if sprite == null:
		sprite = _auto_find_sprite()
	if dynamic_transform and not _dynamic_registry.has(self):
		_dynamic_registry.append(self)
	_cache_valid = false
	_grid_dirty = true


func _exit_tree() -> void:
	_registry.erase(self)
	_dynamic_registry.erase(self)
	_remove_from_grid()
	_cache_valid = false


func _auto_find_sprite() -> Sprite2D:
	var host: Node = get_parent()
	if host == null:
		return null
	if host is Sprite2D:
		return host as Sprite2D
	var named: Sprite2D = host.get_node_or_null("Sprite2D") as Sprite2D
	if named != null:
		return named
	named = host.get_node_or_null("Sprite") as Sprite2D
	if named != null:
		return named
	for ch: Node in host.get_children():
		if ch is Sprite2D:
			return ch as Sprite2D
	return null


static func get_registry() -> Array[XRayOccluder2D]:
	return _registry


static func has_any() -> bool:
	return not _registry.is_empty()


static func clear_bitmap_cache() -> void:
	_bitmap_cache.clear()


static func query_candidates(world_rect: Rect2, world_2d: World2D, canvas_layer_id: int) -> Array[XRayOccluder2D]:
	var result: Array[XRayOccluder2D] = []
	if _registry.is_empty():
		return result

	if _registry.size() <= SPATIAL_GRID_THRESHOLD:
		for occ: XRayOccluder2D in _registry:
			if not is_instance_valid(occ) or not occ.enabled:
				continue
			if not occ._matches_context(world_2d, canvas_layer_id):
				continue
			if occ.get_world_rect().intersects(world_rect):
				result.append(occ)
		return result

	if _grid_dirty:
		_rebuild_grid()

	var min_cx: int = int(floorf(world_rect.position.x / GRID_CELL_SIZE))
	var max_cx: int = int(floorf(world_rect.end.x / GRID_CELL_SIZE))
	var min_cy: int = int(floorf(world_rect.position.y / GRID_CELL_SIZE))
	var max_cy: int = int(floorf(world_rect.end.y / GRID_CELL_SIZE))

	var seen: Dictionary = {}
	for cy: int in range(min_cy, max_cy + 1):
		for cx: int in range(min_cx, max_cx + 1):
			var key: Vector2i = Vector2i(cx, cy)
			if not _grid.has(key):
				continue
			var bucket: Array = _grid[key] as Array
			for item: Variant in bucket:
				var occ: XRayOccluder2D = item as XRayOccluder2D
				if occ == null or not is_instance_valid(occ) or not occ.enabled:
					continue
				var oid: int = occ.get_instance_id()
				if seen.has(oid):
					continue
				seen[oid] = true
				if not occ._matches_context(world_2d, canvas_layer_id):
					continue
				if occ._cached_world_rect.intersects(world_rect):
					result.append(occ)

	for dyn_occ: XRayOccluder2D in _dynamic_registry:
		if not is_instance_valid(dyn_occ) or not dyn_occ.enabled:
			continue
		var oid: int = dyn_occ.get_instance_id()
		if seen.has(oid):
			continue
		if not dyn_occ._matches_context(world_2d, canvas_layer_id):
			continue
		if dyn_occ.get_world_rect().intersects(world_rect):
			result.append(dyn_occ)

	return result


static func _rebuild_grid() -> void:
	_grid.clear()
	for occ: XRayOccluder2D in _registry:
		if not is_instance_valid(occ):
			continue
		occ._grid_cells.clear()
		if occ.dynamic_transform:
			continue
		if occ.sprite == null:
			occ.sprite = occ._auto_find_sprite()
		if occ.sprite == null or occ.get_mask_texture() == null:
			continue
		var wr: Rect2 = occ.get_world_rect()
		if wr.size.x <= 0.0 or wr.size.y <= 0.0:
			continue
		var min_cx: int = int(floorf(wr.position.x / GRID_CELL_SIZE))
		var max_cx: int = int(floorf(wr.end.x / GRID_CELL_SIZE))
		var min_cy: int = int(floorf(wr.position.y / GRID_CELL_SIZE))
		var max_cy: int = int(floorf(wr.end.y / GRID_CELL_SIZE))
		for cy: int in range(min_cy, max_cy + 1):
			for cx: int in range(min_cx, max_cx + 1):
				var key: Vector2i = Vector2i(cx, cy)
				if not _grid.has(key):
					_grid[key] = []
				(_grid[key] as Array).append(occ)
				occ._grid_cells.append(key)
	_grid_dirty = false


func _remove_from_grid() -> void:
	for key: Vector2i in _grid_cells:
		if _grid.has(key):
			var bucket: Array = _grid[key] as Array
			bucket.erase(self)
			if bucket.is_empty():
				_grid.erase(key)
	_grid_cells.clear()


## Call after moving a static occluder at runtime so its spatial-grid bucket updates immediately.
func refresh_bounds() -> void:
	_cache_valid = false
	_grid_dirty = true


func get_mask_texture() -> Texture2D:
	if mask_override != null:
		return mask_override
	if sprite != null:
		return sprite.texture
	return null


func get_sort_y() -> float:
	var host: Node2D = get_parent() as Node2D
	if host != null:
		return host.global_position.y
	if sprite != null:
		return sprite.global_position.y
	return 0.0


func get_canvas_layer_id() -> int:
	var cur: Node = get_parent()
	while cur != null:
		if cur is CanvasLayer:
			return cur.get_instance_id()
		cur = cur.get_parent()
	return 0


func _matches_context(world_2d: World2D, canvas_layer_id: int) -> bool:
	if sprite == null or not is_instance_valid(sprite):
		sprite = _auto_find_sprite()
	if sprite == null or not sprite.is_visible_in_tree():
		return false
	if get_mask_texture() == null:
		return false
	if world_2d != null and sprite.get_world_2d() != world_2d:
		return false
	if get_canvas_layer_id() != canvas_layer_id:
		return false
	return true


func _ensure_transform_cache() -> void:
	if sprite == null or not is_instance_valid(sprite):
		_cache_valid = false
		return
	var tex: Texture2D = get_mask_texture()
	if tex == null:
		_cache_valid = false
		return
	var xform: Transform2D = sprite.get_global_transform()
	var tex_id: int = tex.get_instance_id()
	var frame_idx: int = sprite.frame
	var reg: Rect2 = sprite.region_rect if sprite.region_enabled else Rect2()
	var flip_bits: int = (1 if sprite.flip_h else 0) | (2 if sprite.flip_v else 0) | (4 if sprite.centered else 0) | (8 if sprite.region_enabled else 0)
	var offset_v: Vector2 = sprite.offset
	var hvframes: Vector2i = Vector2i(sprite.hframes, sprite.vframes)
	if (
		_cache_valid
		and _cached_xform == xform
		and _cached_tex_id == tex_id
		and _cached_frame == frame_idx
		and _cached_region == reg
		and _cached_flip_bits == flip_bits
		and _cached_offset == offset_v
		and _cached_hvframes == hvframes
	):
		return

	var local_rect: Rect2 = sprite.get_rect()
	var c0: Vector2 = xform * local_rect.position
	var c1: Vector2 = xform * Vector2(local_rect.end.x, local_rect.position.y)
	var c2: Vector2 = xform * local_rect.end
	var c3: Vector2 = xform * Vector2(local_rect.position.x, local_rect.end.y)
	var min_x: float = minf(minf(c0.x, c1.x), minf(c2.x, c3.x))
	var max_x: float = maxf(maxf(c0.x, c1.x), maxf(c2.x, c3.x))
	var min_y: float = minf(minf(c0.y, c1.y), minf(c2.y, c3.y))
	var max_y: float = maxf(maxf(c0.y, c1.y), maxf(c2.y, c3.y))
	_cached_world_rect = Rect2(min_x, min_y, max_x - min_x, max_y - min_y)
	_cached_sort_y = get_sort_y()

	var tex_size: Vector2 = tex.get_size()
	var safe_tex_w: float = maxf(tex_size.x, 1.0)
	var safe_tex_h: float = maxf(tex_size.y, 1.0)
	var reg_pos: Vector2 = sprite.region_rect.position if sprite.region_enabled else Vector2.ZERO
	var reg_size: Vector2 = sprite.region_rect.size if sprite.region_enabled else tex_size
	var hf: int = maxi(1, sprite.hframes)
	var vf: int = maxi(1, sprite.vframes)
	var fx: int = sprite.frame % hf
	var fy: int = int(floorf(float(sprite.frame) / float(hf))) % vf
	var frame_size: Vector2 = Vector2(reg_size.x / float(hf), reg_size.y / float(vf))
	var uv_min: Vector2 = Vector2(
		(reg_pos.x + float(fx) * frame_size.x) / safe_tex_w,
		(reg_pos.y + float(fy) * frame_size.y) / safe_tex_h
	)
	var uv_span: Vector2 = Vector2(frame_size.x / safe_tex_w, frame_size.y / safe_tex_h)
	_cached_uv_bounds = Vector4(uv_min.x, uv_min.y, uv_min.x + uv_span.x, uv_min.y + uv_span.y)

	var inv_xform: Transform2D = xform.affine_inverse()
	var inv_w: float = 1.0 / maxf(local_rect.size.x, 0.0001)
	var inv_h: float = 1.0 / maxf(local_rect.size.y, 0.0001)
	var sx: float = (-uv_span.x if sprite.flip_h else uv_span.x) * inv_w
	var sy: float = (-uv_span.y if sprite.flip_v else uv_span.y) * inv_h
	var u_base: float = uv_min.x + (uv_span.x if sprite.flip_h else 0.0) + sx * (inv_xform.origin.x - local_rect.position.x)
	var v_base: float = uv_min.y + (uv_span.y if sprite.flip_v else 0.0) + sy * (inv_xform.origin.y - local_rect.position.y)
	_cached_uv_rows = PackedVector3Array([
		Vector3(sx * inv_xform.x.x, sx * inv_xform.y.x, u_base),
		Vector3(sy * inv_xform.x.y, sy * inv_xform.y.y, v_base),
	])

	_cached_xform = xform
	_cached_tex_id = tex_id
	_cached_frame = frame_idx
	_cached_region = reg
	_cached_flip_bits = flip_bits
	_cached_offset = offset_v
	_cached_hvframes = hvframes
	_cache_valid = true


func get_world_rect() -> Rect2:
	_ensure_transform_cache()
	return _cached_world_rect


func get_uv_rows() -> PackedVector3Array:
	_ensure_transform_cache()
	return _cached_uv_rows


func get_uv_bounds() -> Vector4:
	_ensure_transform_cache()
	return _cached_uv_bounds


func world_to_uv(world_pos: Vector2) -> Vector2:
	_ensure_transform_cache()
	if _cached_uv_rows.size() < 2:
		return Vector2(-1.0, -1.0)
	var u_row: Vector3 = _cached_uv_rows[0]
	var v_row: Vector3 = _cached_uv_rows[1]
	return Vector2(
		u_row.x * world_pos.x + u_row.y * world_pos.y + u_row.z,
		v_row.x * world_pos.x + v_row.y * world_pos.y + v_row.z
	)


func is_opaque_at(world_pos: Vector2) -> bool:
	_ensure_transform_cache()
	if not _cache_valid:
		return false
	var uv: Vector2 = world_to_uv(world_pos)
	if (
		uv.x < _cached_uv_bounds.x
		or uv.x >= _cached_uv_bounds.z
		or uv.y < _cached_uv_bounds.y
		or uv.y >= _cached_uv_bounds.w
	):
		return false
	var tex: Texture2D = get_mask_texture()
	if tex == null:
		return false
	var bm: BitMap = _get_or_build_bitmap(tex)
	if bm == null:
		return false
	var bm_size: Vector2i = bm.get_size()
	if bm_size.x <= 0 or bm_size.y <= 0:
		return false
	var tx: int = clampi(int(floorf(uv.x * float(bm_size.x))), 0, bm_size.x - 1)
	var ty: int = clampi(int(floorf(uv.y * float(bm_size.y))), 0, bm_size.y - 1)
	return bm.get_bit(tx, ty)


static func _get_or_build_bitmap(tex: Texture2D) -> BitMap:
	var key: String = tex.resource_path if not tex.resource_path.is_empty() else str(tex.get_instance_id())
	if _bitmap_cache.has(key):
		return _bitmap_cache[key] as BitMap
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	var bm: BitMap = BitMap.new()
	bm.create_from_image_alpha(img, ALPHA_THRESHOLD)
	_bitmap_cache[key] = bm
	return bm
