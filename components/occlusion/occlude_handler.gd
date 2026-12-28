## 遮挡处理器（G-Studio 运行时子节点组件 · 适配 CanvasItem / AnimatedSprite2D）
## 作为子节点添加到任何需要场景多边形遮挡功能的实体下，支持最多 2 个重叠遮挡区同时生效。
class_name OccludeHandler extends Node

const OPACITY_PREFIX: String = "occlude_opacity_"
const MAX_VERTS: int = 64

@export var sprite: CanvasItem
@export var detection_area: Area2D
@export var occlude_shader: Shader = preload("occlude.gdshader")


class OccludeData:
	var area: Area2D
	var shape_node: Node2D
	var world_points: Array[Vector2] = []
	var is_top_layer: bool = false
	var is_y_sort: bool = false
	var sort_y: float = 0.0
	var opacity: float = 0.0
	var is_screen_mask: bool = false


var _active: Dictionary = {}
var _shader_ready: bool = false
var _supports_multi_slot: bool = false
var _active_slot_count: int = 0


func _ready() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	if sprite == null or detection_area == null:
		for child: Node in parent_node.get_children():
			if sprite == null and (child is Sprite2D or child is AnimatedSprite2D):
				sprite = child as CanvasItem
			elif detection_area == null and child is Area2D:
				detection_area = child as Area2D
	if sprite == null or detection_area == null:
		return
	_ensure_shader_material()
	if not detection_area.area_entered.is_connected(_on_area_entered):
		detection_area.area_entered.connect(_on_area_entered)
	if not detection_area.area_exited.is_connected(_on_area_exited):
		detection_area.area_exited.connect(_on_area_exited)


func get_active_region_count() -> int:
	return _active_slot_count


func _ensure_shader_material() -> void:
	if sprite.material is ShaderMaterial:
		var existing_mat: ShaderMaterial = sprite.material as ShaderMaterial
		if existing_mat.shader != null and _shader_supports_occlusion(existing_mat.shader):
			_shader_ready = true
			_supports_multi_slot = _shader_supports_slot_1(existing_mat.shader)
			return
		return
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = occlude_shader
	sprite.material = mat
	_shader_ready = true
	_supports_multi_slot = _shader_supports_slot_1(occlude_shader)


func _shader_supports_occlusion(shader_res: Shader) -> bool:
	var code: String = shader_res.code
	return code.contains("point_count") and code.contains("poly[")


func _shader_supports_slot_1(shader_res: Shader) -> bool:
	var code: String = shader_res.code
	return code.contains("point_count_1") and code.contains("poly_1[")


func _physics_process(_delta: float) -> void:
	if not _shader_ready or sprite == null:
		return
	if _active.is_empty():
		if _active_slot_count != 0:
			_clear_shader()
		return
	_sync_all_active()


static func parse_opacity(area: Area2D) -> float:
	for group: StringName in area.get_groups():
		var g: String = String(group)
		if g.begins_with(OPACITY_PREFIX):
			var val: int = g.substr(OPACITY_PREFIX.length()).to_int()
			return clampf(float(val) / 100.0, 0.0, 1.0)
	return -1.0


func _on_area_entered(area: Area2D) -> void:
	if not _shader_ready or area == null:
		return
	var is_top: bool = area.is_in_group("occlude_top_layer")
	var is_y_sort: bool = area.is_in_group("occlude_y_sort")
	var is_screen_mask: bool = area.is_in_group("occlude_screen_mask")
	var opacity: float = parse_opacity(area)
	if not (is_top or is_y_sort or is_screen_mask):
		return

	var shape_node: Node2D = _find_shape_child(area)
	if shape_node == null:
		return

	var data: OccludeData = OccludeData.new()
	data.area = area
	data.shape_node = shape_node
	data.is_top_layer = is_top
	data.is_y_sort = is_y_sort
	data.is_screen_mask = is_screen_mask
	data.opacity = opacity if opacity >= 0.0 else 0.0
	_refresh_world_points(data)

	_active[area] = data
	_sync_all_active()


func _on_area_exited(area: Area2D) -> void:
	if _active.erase(area):
		_sync_all_active()


func _sync_all_active() -> void:
	if not _shader_ready or sprite == null:
		return
	var mat: ShaderMaterial = sprite.material as ShaderMaterial
	if mat == null:
		return
	var parent_2d: Node2D = get_parent() as Node2D
	var player_y: float = parent_2d.global_position.y if parent_2d != null else 0.0

	var top_list: Array[OccludeData] = []
	var y_list: Array[OccludeData] = []
	var dead_keys: Array[Area2D] = []

	for key: Variant in _active.keys():
		var area: Area2D = key as Area2D
		if area == null or not is_instance_valid(area):
			dead_keys.append(area)
			continue
		var data: OccludeData = _active[area] as OccludeData
		if data == null or data.shape_node == null or not is_instance_valid(data.shape_node):
			dead_keys.append(area)
			continue
		_refresh_world_points(data)
		if data.world_points.size() < 3:
			continue
		if data.is_y_sort and not data.is_top_layer and player_y >= data.sort_y:
			continue
		if data.is_top_layer:
			top_list.append(data)
		else:
			y_list.append(data)

	for dk: Area2D in dead_keys:
		_active.erase(dk)

	var chosen: Array[OccludeData] = []
	for d: OccludeData in top_list:
		chosen.append(d)
	for d: OccludeData in y_list:
		chosen.append(d)

	var max_slots: int = 2 if _supports_multi_slot else 1
	var count: int = mini(chosen.size(), max_slots)
	_active_slot_count = count
	if count == 0:
		_clear_shader()
		return

	var d0: OccludeData = chosen[0]
	mat.set_shader_parameter("use_screen_mask", d0.is_screen_mask)
	mat.set_shader_parameter("occlude_opacity", d0.opacity)
	mat.set_shader_parameter("point_count", mini(d0.world_points.size(), MAX_VERTS))
	mat.set_shader_parameter("poly", d0.world_points)

	if _supports_multi_slot:
		if count >= 2:
			var d1: OccludeData = chosen[1]
			mat.set_shader_parameter("occlude_opacity_1", d1.opacity)
			mat.set_shader_parameter("point_count_1", mini(d1.world_points.size(), MAX_VERTS))
			mat.set_shader_parameter("poly_1", d1.world_points)
		else:
			mat.set_shader_parameter("point_count_1", 0)


func _refresh_world_points(data: OccludeData) -> void:
	data.world_points = _get_world_points(data.shape_node)
	if data.is_y_sort:
		data.sort_y = -INF
		for p: Vector2 in data.world_points:
			if p.y > data.sort_y:
				data.sort_y = p.y


func _clear_shader() -> void:
	_active_slot_count = 0
	if not _shader_ready or sprite == null:
		return
	var mat: ShaderMaterial = sprite.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("point_count", 0)
	mat.set_shader_parameter("use_screen_mask", false)
	if _supports_multi_slot:
		mat.set_shader_parameter("point_count_1", 0)


func _find_shape_child(area: Area2D) -> Node2D:
	for child: Node in area.get_children():
		if child is CollisionPolygon2D or child is CollisionShape2D:
			return child as Node2D
	return null


func _get_world_points(shape_node: Node2D) -> Array[Vector2]:
	var local_points: Array[Vector2] = []
	if shape_node is CollisionPolygon2D:
		var poly_node: CollisionPolygon2D = shape_node as CollisionPolygon2D
		local_points.assign(poly_node.polygon)
	elif shape_node is CollisionShape2D:
		var cs: CollisionShape2D = shape_node as CollisionShape2D
		if cs.shape is RectangleShape2D:
			var half: Vector2 = (cs.shape as RectangleShape2D).size / 2.0
			local_points = [
				Vector2(-half.x, -half.y),
				Vector2(half.x, -half.y),
				Vector2(half.x, half.y),
				Vector2(-half.x, half.y),
			]
	var world_points: Array[Vector2] = []
	for p: Vector2 in local_points:
		world_points.append(shape_node.to_global(p))
	return world_points
