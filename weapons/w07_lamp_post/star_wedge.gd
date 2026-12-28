class_name StarWedge
extends Node2D
## Individual floating, vertically symmetric, center-glowing Star-Wedge pylon for W07.
## Emerges bottom-up from a Kamui-style spatial twist vortex, bobs and spins in 3D pixel frames,
## and dissolves into golden embers when its sealed circuit finishes.

const CORE_BASE_OFFSET_Y: float = -28.0
const MAT_SPATIAL_VORTEX: ShaderMaterial = preload("res://assets/shaders/mat_spatial_vortex.tres")
const MAT_PIXEL_DISSOLVE: ShaderMaterial = preload("res://assets/shaders/mat_pixel_dissolve.tres")

enum State {
	INACTIVE,
	EMERGING,
	ACTIVE,
	DISSOLVING,
}

var state: int = State.INACTIVE
var phase_seed: float = 0.0
var _state_timer: float = 0.0
var _vortex_timer: float = 0.0
var _bob_time: float = 0.0

@onready var _vortex_sprite: Sprite2D = $VortexPivot/VortexSprite
@onready var _shadow_sprite: Sprite2D = $ShadowSprite
@onready var _wedge_anim: AnimatedSprite2D = $WedgeAnim


func _ready() -> void:
	deactivate_immediate()


func spawn_at(world_pos: Vector2, seed_phase: float = 0.0) -> void:
	global_position = world_pos
	reset_physics_interpolation()
	phase_seed = seed_phase
	state = State.EMERGING
	_state_timer = 0.0
	_vortex_timer = 0.0
	_bob_time = seed_phase
	visible = true

	if _vortex_sprite.material != MAT_SPATIAL_VORTEX:
		_vortex_sprite.material = MAT_SPATIAL_VORTEX
	_vortex_sprite.visible = true
	_vortex_sprite.set_instance_shader_parameter(&"open_progress", 0.05)
	_shadow_sprite.visible = true
	_shadow_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
	if _wedge_anim.material != MAT_PIXEL_DISSOLVE:
		_wedge_anim.material = MAT_PIXEL_DISSOLVE
	_wedge_anim.visible = true
	_wedge_anim.play(&"spin")
	_wedge_anim.position = Vector2(0.0, CORE_BASE_OFFSET_Y + 12.0)
	_wedge_anim.set_instance_shader_parameter(&"emerge_hide", 0.95)
	_wedge_anim.set_instance_shader_parameter(&"flash_amount", 0.78)
	_wedge_anim.set_instance_shader_parameter(&"dissolve_progress", 0.0)


func start_dissolve() -> void:
	if state == State.INACTIVE or state == State.DISSOLVING:
		return
	state = State.DISSOLVING
	_state_timer = 0.0
	_vortex_sprite.visible = false


func pulse_detonation_flash() -> void:
	if state == State.ACTIVE:
		_wedge_anim.set_instance_shader_parameter(&"flash_amount", 0.75)


func deactivate_immediate() -> void:
	state = State.INACTIVE
	visible = false
	if _vortex_sprite != null:
		_vortex_sprite.visible = false
	if _wedge_anim != null:
		_wedge_anim.set_instance_shader_parameter(&"dissolve_progress", 0.0)
		_wedge_anim.set_instance_shader_parameter(&"flash_amount", 0.0)
		_wedge_anim.set_instance_shader_parameter(&"emerge_hide", 0.0)


func is_ready_for_links() -> bool:
	return state == State.ACTIVE or (state == State.EMERGING and _state_timer >= 0.28)


func get_core_global_position() -> Vector2:
	return global_position + _wedge_anim.position


func get_floor_global_position() -> Vector2:
	return global_position


func _process(delta: float) -> void:
	if state == State.INACTIVE:
		return

	_bob_time += delta
	_state_timer += delta

	# Spatial vortex lifecycle (opens 0..0.24s, collapses 0.24..0.54s)
	if _vortex_sprite.visible:
		_vortex_timer += delta
		var v_norm: float = clampf(_vortex_timer / 0.54, 0.0, 1.0)
		var open_p: float = sin((v_norm / 0.45) * PI * 0.5) if v_norm < 0.45 else maxf(
			0.0, 1.0 - pow((v_norm - 0.45) / 0.55, 1.5)
		)
		_vortex_sprite.set_instance_shader_parameter(&"open_progress", open_p)
		if v_norm >= 1.0:
			_vortex_sprite.visible = false

	match state:
		State.EMERGING:
			var emerge_p: float = clampf((_state_timer - 0.10) / 0.28, 0.0, 1.0)
			var wx: float = sin(emerge_p * TAU) * (1.0 - emerge_p) * 2.5
			var cur_y: float = lerpf(CORE_BASE_OFFSET_Y + 14.0, CORE_BASE_OFFSET_Y, emerge_p)
			_wedge_anim.position = Vector2(round(wx), round(cur_y))
			_wedge_anim.set_instance_shader_parameter(
				&"emerge_hide", 1.0 - clampf(0.08 + emerge_p * 0.92, 0.08, 1.0)
			)
			_wedge_anim.set_instance_shader_parameter(&"flash_amount", (1.0 - emerge_p) * 0.78)
			_shadow_sprite.modulate.a = emerge_p * 0.78
			if _state_timer >= 0.38:
				state = State.ACTIVE
				_state_timer = 0.0
				_wedge_anim.set_instance_shader_parameter(&"emerge_hide", 0.0)
				_wedge_anim.set_instance_shader_parameter(&"flash_amount", 0.0)
		State.ACTIVE:
			var bob: float = round(sin(_bob_time * 4.2 + phase_seed) * 2.5)
			_wedge_anim.position = Vector2(0.0, CORE_BASE_OFFSET_Y + bob)
			var cur_flash: Variant = _wedge_anim.get_instance_shader_parameter(&"flash_amount")
			if cur_flash is float and float(cur_flash) > 0.01:
				_wedge_anim.set_instance_shader_parameter(
					&"flash_amount", maxf(0.0, float(cur_flash) - delta * 2.8)
				)
			_shadow_sprite.modulate.a = 0.78
		State.DISSOLVING:
			var dp: float = clampf(_state_timer / 0.52, 0.0, 1.0)
			_wedge_anim.set_instance_shader_parameter(&"dissolve_progress", dp)
			_shadow_sprite.modulate.a = (1.0 - dp) * 0.78
			if dp >= 1.0:
				deactivate_immediate()
