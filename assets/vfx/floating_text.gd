class_name FloatingText
extends Node2D
## Pooled floating combat text supporting B1 per-enemy 0.14s in-place damage accumulation
## (keeps active outlined Label count low while making burst multi-hit totals crisp & punchy).

signal finished(instance: FloatingText)

var owner_enemy_id: int = 0
var accum_damage: float = 0.0
var has_crit: bool = false

var _elapsed: float = 0.0
var _duration: float = 0.52
var _velocity: Vector2 = Vector2(0.0, -48.0)
var _base_scale: float = 1.0
var _pop_timer: float = 0.0
var _text_dirty: bool = false
var _last_shaped_frame: int = -1

@onready var _label: Label = $Label


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func on_pool_release() -> void:
	owner_enemy_id = 0
	accum_damage = 0.0
	has_crit = false
	_pop_timer = 0.0
	_text_dirty = false
	_last_shaped_frame = -1


func setup(
	world_pos: Vector2,
	text_value: String,
	color: Color,
	scale_mult: float = 1.0,
	duration: float = 0.52
) -> void:
	owner_enemy_id = 0
	accum_damage = 0.0
	has_crit = false
	_pop_timer = 0.0
	_text_dirty = false
	_last_shaped_frame = Engine.get_process_frames()
	global_position = world_pos
	_elapsed = 0.0
	_duration = maxf(duration, 0.15)
	_velocity = Vector2(0.0, -52.0)
	_base_scale = scale_mult
	scale = Vector2(scale_mult, scale_mult)
	modulate = Color(1.0, 1.0, 1.0, 1.0)
	_label.text = text_value
	_label.modulate = color


func setup_damage(
	world_pos: Vector2,
	enemy_id: int,
	dmg_amount: float,
	is_crit: bool,
	color: Color,
	scale_mult: float = 1.0
) -> void:
	var disp_val: int = maxi(1, int(round(dmg_amount)))
	var text_str: String = "%d!" % disp_val if is_crit else "%d" % disp_val
	setup(world_pos, text_str, color, scale_mult, 0.48)
	owner_enemy_id = enemy_id
	accum_damage = maxf(0.0, dmg_amount)
	has_crit = is_crit


func can_merge_for_enemy(enemy_id: int, max_window_sec: float = 0.14) -> bool:
	return (
		visible
		and enemy_id != 0
		and owner_enemy_id == enemy_id
		and _elapsed <= max_window_sec
	)


func accumulate_damage(extra_dmg: float, is_crit: bool, anchor_pos: Vector2) -> void:
	accum_damage += maxf(0.0, extra_dmg)
	var crit_upgraded: bool = is_crit and not has_crit
	if is_crit:
		has_crit = true
	var cur_f: int = Engine.get_process_frames()
	if crit_upgraded or cur_f != _last_shaped_frame:
		var disp_val: int = maxi(1, int(round(accum_damage)))
		_label.text = "%d!" % disp_val if has_crit else "%d" % disp_val
		_last_shaped_frame = cur_f
		_text_dirty = false
	else:
		_text_dirty = true
	if has_crit:
		_label.modulate = Color(1.0, 0.88, 0.34, 1.0)
	_base_scale = 1.24 if has_crit else maxf(_base_scale, 1.04)
	_pop_timer = 0.09
	scale = Vector2(_base_scale * 1.15, _base_scale * 1.15)
	_elapsed = minf(_elapsed, 0.05)
	modulate.a = 1.0
	global_position = global_position.lerp(anchor_pos, 0.55)
	_velocity = Vector2(0.0, -54.0)


func _process(delta: float) -> void:
	if _text_dirty:
		var disp_val: int = maxi(1, int(round(accum_damage)))
		_label.text = "%d!" % disp_val if has_crit else "%d" % disp_val
		_last_shaped_frame = Engine.get_process_frames()
		_text_dirty = false
	_elapsed += delta
	if _pop_timer > 0.0:
		_pop_timer = maxf(0.0, _pop_timer - delta)
		var pop_t: float = _pop_timer / 0.09
		var s: float = _base_scale * lerpf(1.0, 1.15, pop_t)
		scale = Vector2(s, s)
	global_position += _velocity * delta
	_velocity.y *= 0.94
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	modulate.a = 1.0 - t * t
	if _elapsed >= _duration:
		finished.emit(self)
