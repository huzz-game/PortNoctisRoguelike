class_name WorldActor25D
extends CharacterBody2D
## Unified 2.5D World Actor Abstract Base (shared by PlayerController, HubNpc, and EnemyBase).
## Enforces the core 2.5D spatial & occlusion contracts across all moving entities:
##   - Root origin `(0, 0)` = exact foot ground-contact anchor
##   - Leaf root `y_sort_enabled = false` (prevents negative-Y sprite offsets from inverting Y-Sort)
##   - Shared ground/torso coordinate queries and facing sign
## Capability components (`Health`, `Hurtbox`, `InteractableZone`, `XRaySilhouetteController`)
## are composed cleanly onto concrete actor scenes as needed.

@export var actor_torso_offset_y: float = -22.0
@export var actor_footprint_radius: float = 10.0
## Attribute-driven ground-weather interaction traits (shared by Player, HubNpc, and any grounded actor):
## Flying/floating actors simply opt out via `casts_ground_footprints = false` / `casts_grass_wake = false`.
@export var casts_ground_footprints: bool = true
@export var casts_grass_wake: bool = true
@export var footprint_track_profile: String = "biped_boot"
@export var footprint_stride_px: float = 13.0
@export var footprint_foot_offset_y: float = 2.0
@export var footprint_stance_half_width_px: float = 3.5
@export var footprint_toe_out_rad: float = 0.14

var facing_sign: float = 1.0


func _enforce_actor_ysort_contract() -> void:
	# Leaf actors sort in their parent Y-Sort container strictly by root foot `global_position.y`.
	y_sort_enabled = false


func get_ground_global_position() -> Vector2:
	return global_position


func get_torso_global_position() -> Vector2:
	return Vector2(global_position.x, global_position.y + actor_torso_offset_y)


func get_ground_footprint_radius() -> float:
	return actor_footprint_radius
