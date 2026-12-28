class_name PixelVfxPool
extends Node2D
## Ring-buffered shared pixel spark & multi-frame pixelfx animated VFX pool (all nodes pre-placed
## in .tscn, zero runtime node creation; palette-locked to Port Noctis 128-color scheme).

var _warm_idx: int = 0
var _block_idx: int = 0
var _crimson_idx: int = 0
var _anim_idx: int = 0
var _death_idx: int = 0
var _custom_idx: int = 0
var _death_slots: Array[Dictionary] = []

@onready var _warm_pool: Array[CPUParticles2D] = [
	$WarmSparks0 as CPUParticles2D,
	$WarmSparks1 as CPUParticles2D,
	$WarmSparks2 as CPUParticles2D,
	$WarmSparks3 as CPUParticles2D,
	$WarmSparks4 as CPUParticles2D,
]
@onready var _block_pool: Array[CPUParticles2D] = [
	$BlockSparks0 as CPUParticles2D,
	$BlockSparks1 as CPUParticles2D,
	$BlockSparks2 as CPUParticles2D,
]
@onready var _crimson_pool: Array[CPUParticles2D] = [
	$CrimsonSparks0 as CPUParticles2D,
	$CrimsonSparks1 as CPUParticles2D,
	$CrimsonSparks2 as CPUParticles2D,
	$CrimsonSparks3 as CPUParticles2D,
]
@onready var _anim_pool: Array[AnimatedSprite2D] = [
	$AnimFx0 as AnimatedSprite2D,
	$AnimFx1 as AnimatedSprite2D,
	$AnimFx2 as AnimatedSprite2D,
	$AnimFx3 as AnimatedSprite2D,
	$AnimFx4 as AnimatedSprite2D,
	$AnimFx5 as AnimatedSprite2D,
	$AnimFx6 as AnimatedSprite2D,
	$AnimFx7 as AnimatedSprite2D,
	$AnimFx8 as AnimatedSprite2D,
	$AnimFx9 as AnimatedSprite2D,
	$AnimFx10 as AnimatedSprite2D,
	$AnimFx11 as AnimatedSprite2D,
]
@onready var _death_pool: Array[Sprite2D] = [
	$DeathFx0 as Sprite2D,
	$DeathFx1 as Sprite2D,
	$DeathFx2 as Sprite2D,
	$DeathFx3 as Sprite2D,
	$DeathFx4 as Sprite2D,
	$DeathFx5 as Sprite2D,
]
@onready var _custom_pool: Array[AnimatedSprite2D] = [
	$CustomVfx0 as AnimatedSprite2D,
	$CustomVfx1 as AnimatedSprite2D,
	$CustomVfx2 as AnimatedSprite2D,
	$CustomVfx3 as AnimatedSprite2D,
	$CustomVfx4 as AnimatedSprite2D,
	$CustomVfx5 as AnimatedSprite2D,
]


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for anim_sp: AnimatedSprite2D in _anim_pool:
		anim_sp.visible = false
		if not anim_sp.animation_finished.is_connected(_on_anim_finished):
			anim_sp.animation_finished.connect(_on_anim_finished.bind(anim_sp))
	for custom_sp: AnimatedSprite2D in _custom_pool:
		custom_sp.visible = false
		if not custom_sp.animation_finished.is_connected(_on_anim_finished):
			custom_sp.animation_finished.connect(_on_anim_finished.bind(custom_sp))
	_death_slots.clear()
	for sp: Sprite2D in _death_pool:
		sp.visible = false
		_death_slots.append({
			"sprite": sp,
			"active": false,
			"frames": [],
			"fps": 12.0,
			"elapsed": 0.0,
		})


func _process(delta: float) -> void:
	for slot: Dictionary in _death_slots:
		if not bool(slot.get("active", false)):
			continue
		var frames: Array = slot.get("frames", []) as Array
		var sp: Sprite2D = slot.get("sprite", null) as Sprite2D
		if sp == null or frames.is_empty():
			slot["active"] = false
			if sp != null:
				sp.visible = false
			continue
		var elapsed: float = float(slot.get("elapsed", 0.0)) + delta
		slot["elapsed"] = elapsed
		var fps: float = maxf(float(slot.get("fps", 12.0)), 1.0)
		var idx: int = int(floor(elapsed * fps))
		if idx >= frames.size():
			slot["active"] = false
			sp.visible = false
			continue
		sp.texture = frames[idx] as Texture2D
		var fade_start: float = float(frames.size()) * 0.72 / fps
		var total_dur: float = float(frames.size()) / fps
		if elapsed > fade_start:
			var a: float = clampf(
				1.0 - (elapsed - fade_start) / maxf(total_dur - fade_start, 0.05), 0.0, 1.0
			)
			sp.modulate = Color(1.0, 1.0, 1.0, a)
		else:
			sp.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _on_anim_finished(anim_sp: AnimatedSprite2D) -> void:
	anim_sp.visible = false


func _play_anim_fx(
	anim_name: StringName,
	world_pos: Vector2,
	rot_rad: float = 0.0,
	scale_mult: float = 1.0,
	tint: Color = Color(1.0, 1.0, 1.0, 1.0)
) -> void:
	var sp: AnimatedSprite2D = _anim_pool[_anim_idx]
	_anim_idx = (_anim_idx + 1) % _anim_pool.size()
	sp.global_position = world_pos
	sp.reset_physics_interpolation()
	sp.rotation = rot_rad
	sp.scale = Vector2(scale_mult, scale_mult)
	sp.modulate = tint
	sp.visible = true
	sp.stop()
	sp.frame = 0
	sp.play(anim_name)


func emit_warm_burst(world_pos: Vector2, spray_dir: Vector2 = Vector2.ZERO) -> void:
	var emitter: CPUParticles2D = _warm_pool[_warm_idx]
	_warm_idx = (_warm_idx + 1) % _warm_pool.size()
	emitter.local_coords = true
	emitter.global_position = world_pos
	emitter.reset_physics_interpolation()
	if spray_dir.length_squared() > 0.01:
		emitter.direction = spray_dir.normalized()
		emitter.spread = 58.0
	else:
		emitter.spread = 180.0
	emitter.restart()
	emitter.emitting = true


func emit_block_burst(world_pos: Vector2, spray_dir: Vector2 = Vector2.ZERO) -> void:
	var emitter: CPUParticles2D = _block_pool[_block_idx]
	_block_idx = (_block_idx + 1) % _block_pool.size()
	emitter.local_coords = true
	emitter.global_position = world_pos
	emitter.reset_physics_interpolation()
	if spray_dir.length_squared() > 0.01:
		emitter.direction = spray_dir.normalized()
		emitter.spread = 68.0
	else:
		emitter.spread = 180.0
	emitter.restart()
	emitter.emitting = true


func emit_crimson_burst(world_pos: Vector2) -> void:
	var emitter: CPUParticles2D = _crimson_pool[_crimson_idx]
	_crimson_idx = (_crimson_idx + 1) % _crimson_pool.size()
	emitter.local_coords = true
	emitter.global_position = world_pos
	emitter.reset_physics_interpolation()
	emitter.restart()
	emitter.emitting = true


func emit_hit_impact(world_pos: Vector2, hit_dir: Vector2, is_crit: bool = false) -> void:
	var angle: float = hit_dir.angle() if hit_dir.length_squared() > 0.01 else 0.0
	if is_crit:
		_play_anim_fx(&"crit_hit", world_pos, angle, 0.72, Color(1.0, 0.98, 0.90, 0.96))
	else:
		_play_anim_fx(&"hit_spark", world_pos, angle, 0.66, Color(1.0, 0.98, 0.92, 0.94))
	emit_warm_burst(world_pos, hit_dir if hit_dir.length_squared() > 0.01 else Vector2.RIGHT)


func emit_block_impact(world_pos: Vector2, toward_attacker_dir: Vector2) -> void:
	var angle: float = (
		toward_attacker_dir.angle()
		if toward_attacker_dir.length_squared() > 0.01
		else 0.0
	)
	_play_anim_fx(&"parry_block", world_pos, angle, 0.78, Color(0.92, 0.98, 1.0, 0.96))
	emit_block_burst(world_pos, toward_attacker_dir)


func emit_sonic_cut_spark(world_pos: Vector2, outward_dir: Vector2) -> void:
	var angle: float = outward_dir.angle() if outward_dir.length_squared() > 0.01 else 0.0
	_play_anim_fx(&"parry_block", world_pos, angle, 0.68, Color(0.62, 0.96, 1.0, 0.98))
	emit_block_burst(world_pos, outward_dir)


func emit_phosphor_explosion(world_pos: Vector2) -> void:
	_play_anim_fx(&"phosphor_blast", world_pos, 0.0, 0.85, Color(1.0, 0.96, 0.92, 0.95))
	emit_crimson_burst(world_pos)


func emit_enemy_death_poof(world_pos: Vector2, scale_mult: float = 0.88) -> void:
	_play_anim_fx(&"enemy_poof", world_pos, 0.0, scale_mult, Color(1.0, 0.96, 1.0, 0.92))


func emit_enemy_death_sequence(
	frames: Array[Texture2D],
	world_pos: Vector2,
	sprite_offset_y: float,
	flip_h: bool,
	fps: float = 12.0
) -> void:
	if frames.is_empty() or _death_slots.is_empty():
		emit_enemy_death_poof(world_pos + Vector2(0.0, -20.0), 1.25)
		return
	var slot: Dictionary = _death_slots[_death_idx]
	_death_idx = (_death_idx + 1) % _death_slots.size()
	var sp: Sprite2D = slot.get("sprite", null) as Sprite2D
	if sp == null:
		return
	sp.global_position = world_pos + Vector2(0.0, sprite_offset_y)
	sp.flip_h = flip_h
	sp.texture = frames[0]
	sp.modulate = Color(1.0, 1.0, 1.0, 1.0)
	sp.visible = true
	slot["frames"] = frames
	slot["fps"] = fps
	slot["elapsed"] = 0.0
	slot["active"] = true
	emit_crimson_burst(world_pos + Vector2(0.0, sprite_offset_y * 0.5))


func emit_star_reliquary_burst(world_pos: Vector2, scale_mult: float = 0.92) -> void:
	_play_anim_fx(&"star_burst", world_pos, 0.0, scale_mult, Color(1.0, 0.98, 0.90, 0.94))
	emit_warm_burst(world_pos)


func emit_custom_vfx(
	frames: SpriteFrames,
	anim_name: StringName,
	world_pos: Vector2,
	rot_rad: float = 0.0,
	scale_vec: Vector2 = Vector2.ONE,
	z_abs: int = 12,
	offset_px: Vector2 = Vector2.ZERO,
	tint: Color = Color(1.0, 1.0, 1.0, 1.0),
	mat: Material = null
) -> void:
	if frames == null or _custom_pool.is_empty():
		return
	var sp: AnimatedSprite2D = _custom_pool[_custom_idx]
	_custom_idx = (_custom_idx + 1) % _custom_pool.size()
	sp.sprite_frames = frames
	sp.material = mat
	sp.global_position = world_pos
	sp.rotation = rot_rad
	sp.scale = scale_vec
	sp.offset = offset_px
	sp.z_as_relative = false
	sp.z_index = z_abs
	sp.modulate = tint
	sp.visible = true
	sp.stop()
	sp.frame = 0
	sp.play(anim_name)
