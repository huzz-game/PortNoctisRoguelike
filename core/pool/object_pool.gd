class_name ObjectPool
extends Node
## Reusable scene-based object pool for enemies, projectiles, pickups, and VFX.
## Uses O(1) swap-and-pop active tracking and safe deferred collision toggling.

@export var scene: PackedScene = null
@export var initial_size: int = 0
@export var max_size: int = 256
@export var auto_expand: bool = true
@export var manage_collision: bool = true

var _available: Array[Node] = []
var _active: Array[Node] = []
var _active_idx_by_id: Dictionary = {}


func _ready() -> void:
	if scene != null and initial_size > 0:
		prewarm(initial_size)


func prewarm(count: int) -> void:
	if scene == null:
		return
	var target: int = mini(count, max_size)
	while get_total_count() < target:
		var inst: Node = _create_instance()
		if inst == null:
			break
		_deactivate_node(inst)
		_available.append(inst)


func acquire() -> Node:
	var inst: Node = null
	if not _available.is_empty():
		inst = _available.pop_back() as Node
	elif auto_expand and get_total_count() < max_size:
		inst = _create_instance()
	if inst == null:
		return null
	_activate_node(inst)
	var new_idx: int = _active.size()
	_active.append(inst)
	_active_idx_by_id[inst.get_instance_id()] = new_idx
	if inst.has_method("on_pool_acquire"):
		inst.call("on_pool_acquire")
	return inst


func release(instance: Node) -> void:
	if instance == null:
		return
	var iid: int = instance.get_instance_id()
	if not _active_idx_by_id.has(iid):
		return
	var idx: int = int(_active_idx_by_id[iid])
	_active_idx_by_id.erase(iid)
	var last_idx: int = _active.size() - 1
	if idx != last_idx and last_idx >= 0:
		var tail_node: Node = _active[last_idx]
		_active[idx] = tail_node
		if tail_node != null:
			_active_idx_by_id[tail_node.get_instance_id()] = idx
	_active.pop_back()
	if instance.has_method("on_pool_release"):
		instance.call("on_pool_release")
	_deactivate_node(instance)
	_available.append(instance)


func release_all() -> void:
	var snapshot: Array[Node] = _active.duplicate()
	for inst: Node in snapshot:
		release(inst)


func get_active_count() -> int:
	return _active.size()


func get_available_count() -> int:
	return _available.size()


func get_total_count() -> int:
	return _active.size() + _available.size()


func _create_instance() -> Node:
	if scene == null:
		return null
	var inst: Node = scene.instantiate()
	_set_collision_immediate(inst, false)
	add_child(inst)
	return inst


func _set_collision_immediate(node: Node, enabled: bool) -> void:
	if node.has_method("on_pool_set_collision_immediate"):
		node.call("on_pool_set_collision_immediate", enabled)
		return
	if node is Area2D:
		var area: Area2D = node as Area2D
		area.monitoring = enabled and area.collision_mask != 0
		area.monitorable = enabled
	elif node is CollisionShape2D:
		var shape: CollisionShape2D = node as CollisionShape2D
		shape.disabled = not enabled
	for child: Node in node.get_children():
		_set_collision_immediate(child, enabled)


func _activate_node(node: Node) -> void:
	if node.has_method("on_pool_set_process_active"):
		node.call("on_pool_set_process_active", true)
	else:
		node.set_deferred("process_mode", Node.PROCESS_MODE_INHERIT)
	if node is CanvasItem:
		var canvas_item: CanvasItem = node as CanvasItem
		canvas_item.visible = true
	node.reset_physics_interpolation()
	if manage_collision:
		_set_collision_active(node, true)


func _deactivate_node(node: Node) -> void:
	if node is CanvasItem:
		var canvas_item: CanvasItem = node as CanvasItem
		canvas_item.visible = false
	if manage_collision:
		_set_collision_active(node, false)
	if node.has_method("on_pool_set_process_active"):
		node.call("on_pool_set_process_active", false)
	else:
		node.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)


func _set_collision_active(node: Node, enabled: bool) -> void:
	if node.has_method("on_pool_set_collision_active"):
		node.call("on_pool_set_collision_active", enabled)
		return
	if node is Area2D:
		var area: Area2D = node as Area2D
		area.set_deferred("monitoring", enabled and area.collision_mask != 0)
		area.set_deferred("monitorable", enabled)
	elif node is CollisionShape2D:
		var shape: CollisionShape2D = node as CollisionShape2D
		shape.set_deferred("disabled", not enabled)
	for child: Node in node.get_children():
		if child is Area2D or child is CollisionShape2D:
			_set_collision_active(child, enabled)
