class_name WorldProp25D
extends Node2D
## Unified 2.5D Scene-First Prop/Structure Base Component (Gen-3 `collision25d`).
## Every reusable world prop (furniture, pillar, booth, barrel, shrine, architecture) is
## compiled once into a self-contained `.tscn` prefab using this root script, bundling:
##   - Integer-aligned `Sprite` (or explicit multi-slice Y-Sort children for concave L-shapes)
##   - Dedicated physics channels (`Move_L0`, optional `Projectile`, optional `Sight`)
##   - Optional `XRayOcclude` (`Area2D` in `xray_occlude_y_sort` / `xray_occlude_top_layer`)
## Level scenes simply instantiate the `.tscn` prefab and optionally attach `InteractableZone`.

@export var prop_id: StringName = &""
@export var footprint_center_local: Vector2 = Vector2.ZERO
@export var is_multi_slice_ysort: bool = false
@export var blocks_movement: bool = true
@export var blocks_projectiles: bool = false
@export var blocks_sight: bool = false
@export var supports_xray_occlusion: bool = false


func _ready() -> void:
	# Leaf single-sprite props must NOT enable y_sort_enabled on root, or negative-Y sprite
	# offsets would shift the Y-Sort pivot upward. Only multi-slice concave props enable it.
	if not is_multi_slice_ysort:
		y_sort_enabled = false


func get_ground_global_position() -> Vector2:
	return to_global(footprint_center_local)


func _find_channel_body(channel_name: StringName) -> StaticBody2D:
	for ch: Node in get_children():
		if ch is StaticBody2D and ch.name == channel_name:
			return ch as StaticBody2D
	return null


func get_move_body() -> StaticBody2D:
	return _find_channel_body(&"Move_L0")


func get_projectile_body() -> StaticBody2D:
	return _find_channel_body(&"Projectile")


func get_sight_body() -> StaticBody2D:
	return _find_channel_body(&"Sight")


func get_xray_areas() -> Array[Area2D]:
	var result: Array[Area2D] = []
	for ch: Node in get_children():
		if ch is Area2D:
			var a: Area2D = ch as Area2D
			if a.is_in_group(&"xray_occlude_y_sort") or a.is_in_group(&"xray_occlude_top_layer"):
				result.append(a)
	return result


func set_collision_enabled(enabled: bool) -> void:
	for body_name: String in ["Move_L0", "Projectile", "Sight"]:
		var body: StaticBody2D = get_node_or_null(body_name) as StaticBody2D
		if body == null:
			continue
		for ch: Node in body.get_children():
			if ch is CollisionPolygon2D:
				(ch as CollisionPolygon2D).disabled = not enabled
			elif ch is CollisionShape2D:
				(ch as CollisionShape2D).disabled = not enabled
