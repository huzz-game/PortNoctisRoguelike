class_name OrbitFireOrb
extends Node2D
## Tangent-aligned spinning comet fireball for w06_orbit_fire with 3/4 elliptical
## depth layering and two pre-placed fading pixel-flame afterimage echoes (zero skinny Line2D
## string).

const HISTORY_CAP: int = 10
const ECHO1_LAG: int = 3
const ECHO2_LAG: int = 6

var _initialized_pos: bool = false
var _last_pos: Vector2 = Vector2.ZERO
var _hist_pos: PackedVector2Array = PackedVector2Array()
var _hist_rot: PackedFloat32Array = PackedFloat32Array()
var _hist_scale: PackedFloat32Array = PackedFloat32Array()

@onready var _flame: AnimatedSprite2D = $FlameSprite
@onready var _echo1: AnimatedSprite2D = $Echo1
@onready var _echo2: AnimatedSprite2D = $Echo2


func _ready() -> void:
	for sp: AnimatedSprite2D in [_flame, _echo1, _echo2]:
		if sp != null and not sp.is_playing():
			sp.play(&"orbit_flame")


func set_phase_offset(index: int, is_awakened: bool) -> void:
	if _flame != null and _flame.sprite_frames != null:
		var count: int = _flame.sprite_frames.get_frame_count(&"orbit_flame")
		if count > 0:
			_flame.frame = (index * 3) % count
			if _echo1 != null:
				_echo1.frame = (index * 3 + count - 2) % count
			if _echo2 != null:
				_echo2.frame = (index * 3 + count - 4) % count
	var base_mod: Color = Color(1.0, 0.98, 0.86, 1.0) if is_awakened else Color(1.0, 0.95, 0.80, 0.98)
	if _flame != null:
		_flame.modulate = base_mod
	_clear_history()


func update_orbit_state(
	world_pos: Vector2,
	tangent_dir: Vector2,
	depth_z: int,
	depth_scale: float,
	_delta: float = 1.0 / 60.0
) -> void:
	var snapped_in: bool = not _initialized_pos
	if _initialized_pos and _last_pos.distance_to(world_pos) > 120.0:
		_clear_history()
		snapped_in = true

	global_position = world_pos
	z_index = depth_z
	_last_pos = world_pos
	_initialized_pos = true
	if snapped_in:
		reset_physics_interpolation()

	# Rotate flame so the bright fireball core leads forward (+tangent_dir) and the animated
	# 10-frame pixel flame tongue streams naturally backward (-tangent_dir)!
	var dir: Vector2 = (
		tangent_dir.normalized()
		if tangent_dir.length_squared() > 0.0001
		else Vector2.RIGHT
	)
	var flame_rot: float = dir.angle() - PI * 0.5

	if _flame != null:
		_flame.scale = Vector2(depth_scale, depth_scale)
		_flame.rotation = flame_rot

	_hist_pos.append(world_pos)
	_hist_rot.append(flame_rot)
	_hist_scale.append(depth_scale)
	while _hist_pos.size() > HISTORY_CAP:
		_hist_pos.remove_at(0)
		_hist_rot.remove_at(0)
		_hist_scale.remove_at(0)

	_apply_echo(_echo1, ECHO1_LAG, 0.78, depth_z - 1)
	_apply_echo(_echo2, ECHO2_LAG, 0.58, depth_z - 2)


func _apply_echo(echo: AnimatedSprite2D, lag: int, scale_ratio: float, target_z: int) -> void:
	if echo == null:
		return
	var n: int = _hist_pos.size()
	if n <= lag:
		echo.visible = false
		return
	var idx: int = n - 1 - lag
	var was_hidden: bool = not echo.visible
	echo.visible = true
	echo.global_position = _hist_pos[idx]
	echo.rotation = _hist_rot[idx]
	var s: float = _hist_scale[idx] * scale_ratio
	echo.scale = Vector2(s, s)
	echo.z_index = target_z
	if was_hidden:
		echo.reset_physics_interpolation()


func _clear_history() -> void:
	_hist_pos.clear()
	_hist_rot.clear()
	_hist_scale.clear()
	_initialized_pos = false
	if _echo1 != null:
		_echo1.visible = false
	if _echo2 != null:
		_echo2.visible = false
