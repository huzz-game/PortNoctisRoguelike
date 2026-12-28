class_name MeleeHitboxProfile
extends Resource
## Pre-baked per-frame concave polygon hitbox profile for 2.5D melee VFX animations.
## Pre-baked directly from each animation frame's pixel contour (simplified via RDP to ~8-20
## circle-vs-polygon runtime collision with zero per-frame contour extraction cost).

@export var animation_name: StringName = &""
@export var frame_size: Vector2i = Vector2i(256, 256)
@export var sprite_offset: Vector2 = Vector2.ZERO
@export var reference_reach_px: float = 122.0
@export var perspective_y: float = 0.62
## Array of per-frame polygon lists: frame_polygons[f] is an Array of PackedVector2Array
## in centered local sprite pixels (relative to AnimatedSprite2D center before sprite_offset).
@export var frame_polygons: Array = []
## Precomputed local AABB per frame (before sprite_offset) for instant O(1) broadphase culling.
@export var frame_aabbs: Array[Rect2] = []
## Total vertex count per frame (used by regression tests to enforce performance budget).
@export var frame_vertex_counts: PackedInt32Array = PackedInt32Array()


func get_frame_count() -> int:
	return frame_polygons.size()


func has_active_polygons(frame_idx: int) -> bool:
	if frame_idx < 0 or frame_idx >= frame_polygons.size():
		return false
	var raw: Variant = frame_polygons[frame_idx]
	if not (raw is Array):
		return false
	return not (raw as Array).is_empty()


func get_frame_polygons(frame_idx: int) -> Array:
	if frame_idx < 0 or frame_idx >= frame_polygons.size():
		return []
	var raw: Variant = frame_polygons[frame_idx]
	return raw as Array if raw is Array else []


func get_frame_aabb(frame_idx: int) -> Rect2:
	if frame_idx < 0 or frame_idx >= frame_aabbs.size():
		return Rect2()
	return frame_aabbs[frame_idx]
