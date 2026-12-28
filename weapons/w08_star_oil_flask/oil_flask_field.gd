class_name OilFlaskField
extends Node2D
## Scene-First W08 Alchemy Fire Flask (炼金火瓶) / Awakened Eternal Fire Sea (★ 不熄火海) controller.
## ZERO runtime node creation; strict canonical Z-layering:
## - PoolsLayer (z=-3, blend_mix): dark-tar molten oil puddles + low curling flames (NEVER obscures
## z=0 entities or z=-2 red telegraphs)
## - ShadowsLayer (z=-1): parabolic ground projection shadows under flying flasks
## - FlasksLayer / ShatterLayer (z=8): spinning blown-glass flasks + oil-splash glass-shatter bursts
## Universal combat contracts:
## - EnemyBase.is_within_ground_ellipse() + bypass_front_block = true (burns shielded Rust Guards!)
## - Periodic DoT ticks pass is_dot_tick = true + SurfaceFxMode.BURN (silhouette-clipped warm
## embers)
## - Awakened ★ 不熄火海: splashes 2 non-recursive sub-pools, applies independent oil slow
## (-25%/18%/12%),
##   and any enemy death inside an awakened pool extends remaining burn time +1.2s (capped at 1.80x)
## .

signal oil_flask_hit_requested(
	enemy: EnemyBase,
	damage: float,
	is_crit: bool,
	knockback: Vector2,
	origin: Vector2,
	is_dot_tick: bool,
	apply_oil_slow: bool
)
signal oil_flask_shattered(world_pos: Vector2, is_awakened: bool, is_subpool: bool)
signal sanctuary_spring_pulse(center_pos: Vector2, radius: float, pulse_damage: float)

var _sanctuary_sprite: Sprite2D = null
var _sanctuary_particles: CPUParticles2D = null
var _sanctuary_active: bool = false
var _sanctuary_center: Vector2 = Vector2.ZERO
var _sanctuary_radius: float = 165.0
var _sanctuary_timer: float = 0.0
var _sanctuary_appear_anim: float = 0.0
var _sanctuary_pulse_timer: float = 0.0
var _sanctuary_pulse_anim: float = 1.0
var _sanctuary_pulse_dmg: float = 24.0

const WEAPON_ID: StringName = &"w08_star_oil_flask"
const PERSPECTIVE_Y: float = 0.62
const MAX_FLASK_SLOTS: int = 10
const MAX_POOL_SLOTS: int = 14
const MAX_SHATTER_SLOTS: int = 10
const POOL_NATIVE_RADIUS: float = 52.0
const MAX_DYNAMIC_LIGHTS: int = 4
const MAT_OIL_POOL: ShaderMaterial = preload("res://assets/shaders/mat_oil_fire_pool.tres")
const PARAM_SLOT_A: StringName = &"slot_params_a"
const PARAM_SLOT_B: StringName = &"slot_params_b"

var stage_ref: StageFieldBase = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _spatial_grid: SpatialGrid = null
var _grid_scratch: Array[EnemyBase] = []
var _pool_mat: Material = null
var _pool_params_a: Array[Vector4] = []
var _pool_params_b: Array[Vector4] = []
var _pool_params_dirty: bool = false
var _pending_throws: Array[Dictionary] = []
var _flask_states: Array[Dictionary] = []
var _pool_states: Array[Dictionary] = []
var _enemy_tick_icd: Dictionary = {}
var _next_shatter_idx: int = 0
var _last_throw_sfx_msec: int = -1000
var _last_shatter_sfx_msec: int = -1000
var _last_burn_sfx_msec: int = -1000

var _pool_roots: Array[Node2D] = []
var _pool_anims: Array[ColorRect] = []
var _shadow_sprites: Array[Sprite2D] = []
var _flask_roots: Array[Node2D] = []
var _flask_sprites: Array[Sprite2D] = []
var _shatter_anims: Array[AnimatedSprite2D] = []

@onready var _pools_layer: Node2D = $PoolsLayer
@onready var _shadows_layer: Node2D = $ShadowsLayer
@onready var _flasks_layer: Node2D = $FlasksLayer
@onready var _shatter_layer: Node2D = $ShatterLayer


func _ready() -> void:
	_rng.seed = 8087731
	_sanctuary_sprite = get_node_or_null("SanctuarySpringSprite") as Sprite2D
	_sanctuary_particles = get_node_or_null("SanctuaryAmbientParticles") as CPUParticles2D
	_bind_pools()
	reset_field()


func _bind_pools() -> void:
	_pool_roots.clear()
	_pool_anims.clear()
	_pool_states.clear()
	_pool_params_a.resize(MAX_POOL_SLOTS)
	_pool_params_b.resize(MAX_POOL_SLOTS)
	for s_i: int in range(MAX_POOL_SLOTS):
		_pool_params_a[s_i] = Vector4.ZERO
		_pool_params_b[s_i] = Vector4.ZERO
	if _pools_layer != null:
		for i: int in range(MAX_POOL_SLOTS):
			var root_n: Node2D = _pools_layer.get_node_or_null("Pool%d" % i) as Node2D
			if root_n == null:
				continue
			var anim_n: ColorRect = root_n.get_node("PoolAnim") as ColorRect
			anim_n.material = MAT_OIL_POOL
			anim_n.color = Color8(i, 0, 0, 255)
			_pool_roots.append(root_n)
			_pool_anims.append(anim_n)
			_pool_states.append({
				"active": false,
				"pos": Vector2.ZERO,
				"radius": 62.0,
				"initial_dur": 3.40,
				"remaining": 0.0,
				"max_remaining": 6.12,
				"elapsed": 0.0,
				"tick_dmg": 10.0,
				"tick_timer": 0.25,
				"awakened": false,
				"is_subpool": false,
				"refresh_flash": 0.0,
				"seed_phase": float(i) * 1.37,
			})

	_shadow_sprites.clear()
	_flask_roots.clear()
	_flask_sprites.clear()
	_flask_states.clear()
	for i: int in range(MAX_FLASK_SLOTS):
		var sh: Sprite2D = _shadows_layer.get_node_or_null(
			"Shadow%d"
			% i
		) as Sprite2D if _shadows_layer != null else null
		var fr: Node2D = _flasks_layer.get_node_or_null(
			"Flask%d"
			% i
		) as Node2D if _flasks_layer != null else null
		if sh == null or fr == null:
			continue
		var fs: Sprite2D = fr.get_node("FlaskSprite") as Sprite2D
		_shadow_sprites.append(sh)
		_flask_roots.append(fr)
		_flask_sprites.append(fs)
		_flask_states.append({
			"active": false,
			"start_pos": Vector2.ZERO,
			"target_pos": Vector2.ZERO,
			"elapsed": 0.0,
			"flight_sec": 0.50,
			"arc_height": 68.0,
			"spin_speed": 10.0,
			"radius": 62.0,
			"duration": 3.40,
			"shatter_dmg": 12.0,
			"tick_dmg": 7.0,
			"is_crit": false,
			"knockback": 0.0,
			"awakened": false,
			"is_subpool": false,
		})

	_shatter_anims.clear()
	if _shatter_layer != null:
		for i: int in range(MAX_SHATTER_SLOTS):
			var sa: AnimatedSprite2D = _shatter_layer.get_node_or_null("Shatter%d" % i) as AnimatedSprite2D
			if sa == null:
				continue
			if not sa.animation_finished.is_connected(_on_shatter_finished.bind(sa)):
				sa.animation_finished.connect(_on_shatter_finished.bind(sa))
			_shatter_anims.append(sa)


func _on_shatter_finished(anim_node: AnimatedSprite2D) -> void:
	if is_instance_valid(anim_node):
		anim_node.visible = false


func bind_spatial_grid(grid: SpatialGrid) -> void:
	_spatial_grid = grid


func _query_ellipse_enemies(
	center: Vector2, radius: float, pad: float, include_frozen: bool = false
) -> Array[EnemyBase]:
	if _spatial_grid != null:
		_spatial_grid.query_ellipse_ground(
			center, radius, PERSPECTIVE_Y, pad, _grid_scratch, include_frozen
		)
		return _grid_scratch
	_grid_scratch.clear()
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase:
			var e: EnemyBase = node as EnemyBase
			if e.visible and (include_frozen or not e.is_amber_frozen()):
				if e.is_within_ground_ellipse(center, radius, pad, PERSPECTIVE_Y):
					_grid_scratch.append(e)
	return _grid_scratch


func reset_field() -> void:
	_pending_throws.clear()
	_enemy_tick_icd.clear()
	if _pool_mat == null and not _pool_anims.is_empty() and _pool_anims[0].material != null:
		_pool_mat = _pool_anims[0].material
	for i: int in range(_pool_states.size()):
		_pool_states[i]["active"] = false
		_pool_states[i]["remaining"] = 0.0
		if i < MAX_POOL_SLOTS:
			_pool_params_a[i] = Vector4.ZERO
			_pool_params_b[i] = Vector4.ZERO
		if i < _pool_roots.size():
			_pool_roots[i].visible = false
			_pool_roots[i].scale = Vector2.ONE
	_pool_params_dirty = true
	_flush_pool_shader_params()
	for i: int in range(_flask_states.size()):
		_flask_states[i]["active"] = false
		if i < _flask_roots.size():
			_flask_roots[i].visible = false
			_shadow_sprites[i].visible = false
	for sa: AnimatedSprite2D in _shatter_anims:
		sa.visible = false
		sa.stop()
	_sanctuary_active = false
	_sanctuary_timer = 0.0
	_sanctuary_appear_anim = 0.0
	_sanctuary_pulse_anim = 1.0
	if _sanctuary_sprite != null:
		_sanctuary_sprite.visible = false
	if _sanctuary_particles != null:
		_sanctuary_particles.emitting = false


func _flush_pool_shader_params() -> void:
	if not _pool_params_dirty:
		return
	_pool_params_dirty = false
	var mat: ShaderMaterial = (
		_pool_mat
		if _pool_mat is ShaderMaterial
		else MAT_OIL_POOL
	) as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(PARAM_SLOT_A, _pool_params_a)
		mat.set_shader_parameter(PARAM_SLOT_B, _pool_params_b)


func spawn_flask_volley(throws: Array[Dictionary]) -> void:
	for item: Dictionary in throws:
		var delay: float = maxf(0.0, float(item.get("delay", 0.0)))
		if delay <= 0.001:
			_launch_flask(item)
		else:
			var queued: Dictionary = item.duplicate()
			queued["delay"] = delay
			_pending_throws.append(queued)


func on_enemy_died_at(world_pos: Vector2) -> int:
	## Awakened ★ 不熄火海: any enemy dying inside an active awakened pool extends its duration +1.2s
	## (capped).
	var refreshed_count: int = 0
	for i: int in range(_pool_states.size()):
		var st: Dictionary = _pool_states[i]
		if not bool(st["active"]) or not bool(st["awakened"]):
			continue
		var p_pos: Vector2 = st["pos"] as Vector2
		var p_rad: float = float(st["radius"])
		var rel: Vector2 = world_pos - p_pos
		var edist: float = Vector2(rel.x, rel.y / PERSPECTIVE_Y).length()
		if edist <= p_rad + 18.0:
			var max_rem: float = float(st["max_remaining"])
			var new_rem: float = minf(max_rem, float(st["remaining"]) + SkillBalance.FLASK_KILL_REFRESH_SEC)
			if new_rem > float(st["remaining"]) + 0.01:
				st["remaining"] = new_rem
				st["refresh_flash"] = 1.0
				refreshed_count += 1
	return refreshed_count


func get_active_pool_count() -> int:
	var c: int = 0
	for st: Dictionary in _pool_states:
		if bool(st["active"]):
			c += 1
	return c


func is_point_in_active_pool(world_pos: Vector2) -> bool:
	for st: Dictionary in _pool_states:
		if not bool(st["active"]):
			continue
		var p_pos: Vector2 = st["pos"] as Vector2
		var p_rad: float = float(st["radius"])
		if _elliptical_dist(world_pos, p_pos) <= p_rad + 6.0:
			return true
	return false


func detonate_nearby_pools(center_pos: Vector2, max_dist: float) -> Array[Vector2]:
	var detonated: Array[Vector2] = []
	for i: int in range(_pool_states.size()):
		var st: Dictionary = _pool_states[i]
		if not bool(st["active"]):
			continue
		var p_pos: Vector2 = st["pos"] as Vector2
		if _elliptical_dist(center_pos, p_pos) <= max_dist + float(st["radius"]):
			detonated.append(p_pos)
			st["refresh_flash"] = 1.0
			_spawn_shatter_burst(p_pos, float(st["radius"]), true, false)
	return detonated


func activate_sanctuary_spring(center_pos: Vector2, radius: float, duration: float, pulse_dmg: float) -> void:
	_sanctuary_active = true
	_sanctuary_center = center_pos.round()
	_sanctuary_radius = maxf(96.0, radius)
	_sanctuary_timer = maxf(1.0, duration)
	_sanctuary_appear_anim = 0.0
	_sanctuary_pulse_timer = 0.05
	_sanctuary_pulse_anim = 0.0
	_sanctuary_pulse_dmg = maxf(1.0, pulse_dmg)
	if _sanctuary_sprite != null:
		# Native 320x320 magic circle -> radius 160px at exact 1:1 pixels
		var s_xy: float = clampf(_sanctuary_radius / 160.0, 0.78, 1.55)
		_sanctuary_sprite.global_position = _sanctuary_center
		_sanctuary_sprite.reset_physics_interpolation()
		_sanctuary_sprite.scale = Vector2(s_xy, s_xy * PERSPECTIVE_Y)
		_sanctuary_sprite.set_instance_shader_parameter(&"appear_progress", 0.05)
		_sanctuary_sprite.set_instance_shader_parameter(&"pulse_progress", 0.0)
		_sanctuary_sprite.set_instance_shader_parameter(&"fade_alpha", 1.0)
		_sanctuary_sprite.visible = true
	if _sanctuary_particles != null:
		_sanctuary_particles.global_position = _sanctuary_center
		_sanctuary_particles.emission_rect_extents = Vector2(_sanctuary_radius * 0.76, _sanctuary_radius * PERSPECTIVE_Y * 0.72)
		_sanctuary_particles.emitting = true


func is_point_in_sanctuary_spring(world_pos: Vector2) -> bool:
	if not _sanctuary_active or _sanctuary_timer <= 0.0:
		return false
	return _elliptical_dist(world_pos, _sanctuary_center) <= _sanctuary_radius + 8.0


func get_active_pool_positions(exclude_expiring_sec: float = 0.45) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	for item: Dictionary in _pending_throws:
		positions.append(item.get("target_pos", Vector2.ZERO) as Vector2)
	for fst: Dictionary in _flask_states:
		if bool(fst["active"]):
			positions.append(fst["target_pos"] as Vector2)
	for st: Dictionary in _pool_states:
		if bool(st["active"]) and float(st["remaining"]) > exclude_expiring_sec:
			positions.append(st["pos"] as Vector2)
	return positions


func get_active_flask_count() -> int:
	var c: int = 0
	for st: Dictionary in _flask_states:
		if bool(st["active"]):
			c += 1
	return c


func get_active_pools_debug() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for st: Dictionary in _pool_states:
		if bool(st["active"]):
			out.append(st.duplicate())
	return out


func get_dynamic_lights() -> Array[Dictionary]:
	var lights: Array[Dictionary] = []
	for st: Dictionary in _pool_states:
		if not bool(st["active"]):
			continue
		var rem: float = float(st["remaining"])
		var fade: float = clampf(rem / 0.55, 0.0, 1.0)
		var is_awk: bool = bool(st["awakened"])
		var flash: float = float(st["refresh_flash"])
		lights.append({
			"position": st["pos"] as Vector2,
			"radius": float(st["radius"]) * (1.42 if is_awk else 1.28),
			"strength": clampf((0.52 if is_awk else 0.42) + flash * 0.22, 0.0, 0.78) * fade,
			"priority": (2.0 if is_awk else 1.0) + rem * 0.1 + flash,
		})
	if lights.size() > MAX_DYNAMIC_LIGHTS:
		lights.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["priority"]) > float(b["priority"])
		)
		lights.resize(MAX_DYNAMIC_LIGHTS)
	return lights


func _physics_process(delta: float) -> void:
	_tick_enemy_icd(delta)
	_tick_pending_throws(delta)
	_tick_flasks(delta)
	_tick_pools(delta)
	_tick_sanctuary_spring(delta)


func _tick_sanctuary_spring(delta: float) -> void:
	if not _sanctuary_active:
		return
	_sanctuary_timer = maxf(0.0, _sanctuary_timer - delta)
	_sanctuary_appear_anim = minf(1.0, _sanctuary_appear_anim + delta * 3.2)
	_sanctuary_pulse_timer -= delta
	if _sanctuary_pulse_timer <= 0.0 and _sanctuary_timer > 0.05:
		_sanctuary_pulse_timer = 1.0
		_sanctuary_pulse_anim = 0.0
		sanctuary_spring_pulse.emit(_sanctuary_center, _sanctuary_radius, _sanctuary_pulse_dmg)
	if _sanctuary_pulse_anim < 1.0:
		_sanctuary_pulse_anim = minf(1.0, _sanctuary_pulse_anim + delta * 1.45)
	if _sanctuary_sprite != null:
		var a: float = clampf(_sanctuary_timer / 0.55, 0.0, 1.0) if _sanctuary_timer < 0.55 else 1.0
		_sanctuary_sprite.set_instance_shader_parameter(&"appear_progress", _sanctuary_appear_anim)
		_sanctuary_sprite.set_instance_shader_parameter(&"pulse_progress", _sanctuary_pulse_anim)
		_sanctuary_sprite.set_instance_shader_parameter(&"fade_alpha", a)
	if _sanctuary_timer <= 0.0:
		_sanctuary_active = false
		if _sanctuary_sprite != null:
			_sanctuary_sprite.visible = false
		if _sanctuary_particles != null:
			_sanctuary_particles.emitting = false


func _tick_enemy_icd(delta: float) -> void:
	if _enemy_tick_icd.is_empty():
		return
	var expired: Array = []
	for key: Variant in _enemy_tick_icd.keys():
		var rem: float = float(_enemy_tick_icd[key]) - delta
		if rem <= 0.0:
			expired.append(key)
		else:
			_enemy_tick_icd[key] = rem
	for key: Variant in expired:
		_enemy_tick_icd.erase(key)


func _tick_pending_throws(delta: float) -> void:
	if _pending_throws.is_empty():
		return
	var idx: int = _pending_throws.size() - 1
	while idx >= 0:
		var item: Dictionary = _pending_throws[idx]
		var rem: float = float(item.get("delay", 0.0)) - delta
		if rem <= 0.0:
			_pending_throws.remove_at(idx)
			_launch_flask(item)
		else:
			item["delay"] = rem
		idx -= 1


func _pick_free_flask_slot() -> int:
	for i: int in range(_flask_states.size()):
		if not bool(_flask_states[i]["active"]):
			return i
	var best_idx: int = 0
	var max_prog: float = -1.0
	for i: int in range(_flask_states.size()):
		var prog: float = float(_flask_states[i]["elapsed"]) / maxf(
			0.1, float(_flask_states[i]["flight_sec"])
		)
		if prog > max_prog:
			max_prog = prog
			best_idx = i
	return best_idx


func _pick_free_pool_slot(max_active_cap: int = MAX_POOL_SLOTS) -> int:
	var active_cnt: int = 0
	var first_free: int = -1
	for i: int in range(_pool_states.size()):
		if bool(_pool_states[i]["active"]):
			active_cnt += 1
		elif first_free == -1:
			first_free = i
	if first_free != -1 and active_cnt < max_active_cap:
		return first_free
	# Recycle lowest-remaining active pool (preferring sub-pools before main pools)
	var pick_idx: int = 0
	var lowest_score: float = INF
	for i: int in range(_pool_states.size()):
		var st: Dictionary = _pool_states[i]
		if not bool(st["active"]):
			continue
		var score: float = float(st["remaining"]) + (0.0 if bool(st["is_subpool"]) else 1.5)
		if score < lowest_score:
			lowest_score = score
			pick_idx = i
	return pick_idx


func _elliptical_dist(a: Vector2, b: Vector2) -> float:
	var rel: Vector2 = a - b
	return Vector2(rel.x, rel.y / PERSPECTIVE_Y).length()


func _find_clear_subpool_pos(
	center_pos: Vector2,
	base_ang: float,
	splash_dist: float,
	sub_r: float,
	extra_avoid: Array[Vector2]
) -> Vector2:
	var occupied: Array[Vector2] = get_active_pool_positions(0.45)
	for ep: Vector2 in extra_avoid:
		occupied.append(ep)
	# Only resolve against main-stage obstacle bounds when center_pos lies inside main stage
	# (prevents Pocket-Realm Trial sub-pools from teleporting back to Wisteria Shallows!)
	var use_stage_resolve: bool = (
		stage_ref != null
		and is_instance_valid(stage_ref)
		and stage_ref.camera_bounds.has_point(center_pos)
	)
	var best_pos: Vector2 = center_pos + Vector2(
		cos(base_ang) * splash_dist, sin(base_ang) * splash_dist * PERSPECTIVE_Y
	)
	if use_stage_resolve:
		best_pos = stage_ref.resolve_aoe_drop_position(best_pos, 16.0, sub_r)
	var best_sep: float = -1.0
	for off_ang: float in [0.0, 0.34, -0.34, 0.72, -0.72, 1.12]:
		var ang: float = base_ang + off_ang
		var cand: Vector2 = center_pos + Vector2(
			cos(ang) * splash_dist, sin(ang) * splash_dist * PERSPECTIVE_Y
		)
		if use_stage_resolve:
			cand = stage_ref.resolve_aoe_drop_position(cand, 16.0, sub_r)
		var min_d: float = INF
		for occ: Vector2 in occupied:
			min_d = minf(min_d, _elliptical_dist(cand, occ))
		if min_d > best_sep:
			best_sep = min_d
			best_pos = cand
	return best_pos


func _launch_flask(item: Dictionary) -> void:
	if _flask_states.is_empty():
		return
	var slot_i: int = _pick_free_flask_slot()
	var st: Dictionary = _flask_states[slot_i]
	var start_p: Vector2 = item.get("origin", Vector2.ZERO) as Vector2
	var tgt_p: Vector2 = item.get("target_pos", start_p + Vector2(120.0, 0.0)) as Vector2
	var is_sub: bool = bool(item.get("is_subpool", false))
	var dist: float = start_p.distance_to(tgt_p)
	var flight: float = float(item.get("flight_sec", SkillBalance.FLASK_FLIGHT_SEC))
	var arc_h: float = clampf(
		dist * 0.28, 30.0, 82.0
	) if not is_sub else clampf(dist * 0.34, 24.0, 46.0)
	var spin_dir: float = 1.0 if tgt_p.x >= start_p.x else -1.0

	st["active"] = true
	st["start_pos"] = start_p
	st["target_pos"] = tgt_p
	st["elapsed"] = 0.0
	st["flight_sec"] = maxf(0.14, flight)
	st["arc_height"] = arc_h
	st["spin_speed"] = spin_dir * (12.5 if not is_sub else 15.0)
	st["radius"] = float(item.get("radius", 62.0))
	st["duration"] = float(item.get("duration", SkillBalance.FLASK_BASE_DURATION_SEC))
	st["shatter_dmg"] = float(item.get("shatter_damage", 12.0))
	st["tick_dmg"] = float(item.get("tick_damage", 7.0))
	st["is_crit"] = bool(item.get("is_crit", false))
	st["knockback"] = float(item.get("knockback", 0.0))
	st["awakened"] = bool(item.get("awakened", false))
	st["is_subpool"] = is_sub

	var fr: Node2D = _flask_roots[slot_i]
	var fs: Sprite2D = _flask_sprites[slot_i]
	var sh: Sprite2D = _shadow_sprites[slot_i]
	fr.global_position = start_p.round()
	fr.visible = true
	fr.reset_physics_interpolation()
	fs.rotation = 0.0
	var s_scale: float = 0.72 if is_sub else (1.06 if bool(st["awakened"]) else 0.96)
	fs.scale = Vector2(s_scale, s_scale)
	fs.modulate = Color(1.06, 0.95, 0.78, 1.0) if bool(st["awakened"]) else Color.WHITE
	sh.global_position = start_p.round()
	sh.reset_physics_interpolation()
	sh.visible = true

	if not is_sub:
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_throw_sfx_msec >= 75:
			_last_throw_sfx_msec = now_ms
			AudioManager.play_sfx_named("oil_flask_throw", "SFX_Weapon", 0.07, -6.5)


func _tick_flasks(delta: float) -> void:
	for i: int in range(_flask_states.size()):
		var st: Dictionary = _flask_states[i]
		if not bool(st["active"]):
			continue
		var elapsed: float = float(st["elapsed"]) + delta
		var dur: float = float(st["flight_sec"])
		st["elapsed"] = elapsed
		var t: float = clampf(elapsed / dur, 0.0, 1.0)
		var start_p: Vector2 = st["start_pos"] as Vector2
		var tgt_p: Vector2 = st["target_pos"] as Vector2
		var ground_p: Vector2 = start_p.lerp(tgt_p, t)
		var arc_y: float = -4.0 * float(st["arc_height"]) * t * (1.0 - t)

		var fr: Node2D = _flask_roots[i]
		var fs: Sprite2D = _flask_sprites[i]
		var sh: Sprite2D = _shadow_sprites[i]
		fr.global_position = ground_p + Vector2(0.0, arc_y)
		fs.rotation += float(st["spin_speed"]) * delta
		sh.global_position = ground_p
		var sh_s: float = lerpf(0.66, 0.40, clampf(-arc_y / 72.0, 0.0, 1.0))
		sh.scale = Vector2(sh_s, sh_s)
		sh.modulate = Color(1.0, 1.0, 1.0, lerpf(0.52, 0.24, clampf(-arc_y / 72.0, 0.0, 1.0)))

		if elapsed >= dur:
			st["active"] = false
			fr.visible = false
			sh.visible = false
			_detonate_flask(st)


func _detonate_flask(st: Dictionary) -> void:
	var pos: Vector2 = (st["target_pos"] as Vector2).round()
	var radius: float = float(st["radius"])
	var duration: float = float(st["duration"])
	var shatter_dmg: float = float(st["shatter_dmg"])
	var tick_dmg: float = float(st["tick_dmg"])
	var is_crit: bool = bool(st["is_crit"])
	var kb: float = float(st["knockback"])
	var is_awk: bool = bool(st["awakened"])
	var is_sub: bool = bool(st["is_subpool"])

	_spawn_shatter_burst(pos, radius, is_awk, is_sub)
	_spawn_oil_pool(pos, radius, duration, tick_dmg, is_awk, is_sub)

	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_shatter_sfx_msec >= 90:
		_last_shatter_sfx_msec = now_ms
		var vol_db: float = -8.5 if is_sub else (-4.2 if is_awk else -5.4)
		AudioManager.play_sfx_named("oil_flask_shatter", "SFX_Impact", 0.06, vol_db)

	oil_flask_shattered.emit(pos, is_awk, is_sub)

	# Initial shatter burst damage (universal ground ellipse + bypass frontal shield!)
	var enemies: Array[EnemyBase] = _query_ellipse_enemies(pos, radius, 4.0, false).duplicate()
	for enemy: EnemyBase in enemies:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var push_vec: Vector2 = enemy.get_ground_global_position() - pos
		var push_dir: Vector2 = push_vec.normalized() if push_vec.length_squared() > 4.0 else Vector2.DOWN
		oil_flask_hit_requested.emit(
			enemy,
			shatter_dmg,
			is_crit,
			push_dir * kb,
			pos,
			false,
			is_awk
		)

	# Awakened ★ 不熄火海: main flask shatters into 2 non-recursive splashed sub-pools fanned into clear
	# ground!
	if is_awk and not is_sub:
		var base_ang: float = _rng.randf() * TAU
		var sub_r: float = radius * SkillBalance.FLASK_SUBPOOL_RADIUS_MULT
		var sub_dur: float = duration * SkillBalance.FLASK_SUBPOOL_DURATION_MULT
		var sub_tick: float = tick_dmg * SkillBalance.FLASK_SUBPOOL_TICK_DMG_RATIO
		var sub_shatter: float = shatter_dmg * 0.55
		var splash_dist: float = radius * SkillBalance.FLASK_SUBPOOL_SPLASH_DIST_MULT
		var sub_chosen: Array[Vector2] = [pos]
		for s_i: int in range(SkillBalance.FLASK_SUBPOOL_COUNT):
			var ang: float = base_ang + float(s_i) * PI + _rng.randf_range(-0.28, 0.28)
			var sub_pos: Vector2 = _find_clear_subpool_pos(pos, ang, splash_dist, sub_r, sub_chosen)
			sub_chosen.append(sub_pos)
			_launch_flask({
				"origin": pos + Vector2(0.0, -6.0),
				"target_pos": sub_pos,
				"flight_sec": 0.24,
				"radius": sub_r,
				"duration": sub_dur,
				"shatter_damage": sub_shatter,
				"tick_damage": sub_tick,
				"is_crit": false,
				"knockback": kb * 0.5,
				"awakened": true,
				"is_subpool": true,
			})


func _spawn_shatter_burst(pos: Vector2, radius: float, is_awk: bool, is_sub: bool) -> void:
	if _shatter_anims.is_empty():
		return
	var sa: AnimatedSprite2D = _shatter_anims[_next_shatter_idx % _shatter_anims.size()]
	_next_shatter_idx += 1
	var sc: float = clampf((radius / POOL_NATIVE_RADIUS) * (0.85 if is_sub else 1.02), 0.72, 1.32)
	sa.global_position = pos.round()
	sa.scale = Vector2(sc, sc)
	sa.flip_h = _rng.randf() < 0.5
	sa.modulate = Color(1.02, 0.94, 0.80, 0.96) if is_awk else Color(1.0, 0.96, 0.88, 0.92)
	sa.visible = true
	sa.reset_physics_interpolation()
	sa.frame = 0
	sa.play(&"shatter")


func _configure_pool_rect(idx: int, radius: float, is_awk: bool, seed_phase: float) -> void:
	var root_n: Node2D = _pool_roots[idx]
	var rect_n: ColorRect = _pool_anims[idx]
	var target_mat: Material = _pool_mat if _pool_mat != null else MAT_OIL_POOL
	if rect_n.material != target_mat:
		rect_n.material = target_mat
	var half_w: float = ceilf(radius + 20.0)
	var half_h: float = ceilf(radius * PERSPECTIVE_Y + 24.0)
	root_n.scale = Vector2.ONE
	rect_n.scale = Vector2.ONE
	rect_n.offset_left = -half_w
	rect_n.offset_top = -half_h
	rect_n.offset_right = half_w
	rect_n.offset_bottom = half_h
	rect_n.color = Color8(idx, 1 if is_awk else 0, 0, 255)
	_pool_params_a[idx].x = radius
	_pool_params_a[idx].y = half_w
	_pool_params_a[idx].z = half_h
	_pool_params_b[idx].z = seed_phase
	_pool_params_dirty = true


func _spawn_oil_pool(
	pos: Vector2,
	radius: float,
	duration: float,
	tick_dmg: float,
	is_awk: bool,
	is_sub: bool
) -> void:
	if _pool_states.is_empty():
		return
	var safe_dur: float = maxf(0.8, duration)

	# Anti-stacking merge: if a new pool lands heavily on top of a healthy existing pool,
	# pick the closest overlapping pool and refresh/flare it instead of double-stacking!
	var merge_idx: int = -1
	var merge_best_d: float = INF
	for i: int in range(_pool_states.size()):
		var ex: Dictionary = _pool_states[i]
		if not bool(ex["active"]) or float(ex["remaining"]) <= 0.35:
			continue
		var ex_r: float = float(ex["radius"])
		var merge_dist: float = (ex_r + radius) * SkillBalance.FLASK_MERGE_OVERLAP_RATIO
		var ed: float = _elliptical_dist(pos, ex["pos"] as Vector2)
		if ed < merge_dist and ed < merge_best_d:
			merge_best_d = ed
			merge_idx = i
	if merge_idx != -1:
		var ex_m: Dictionary = _pool_states[merge_idx]
		var new_r: float = maxf(float(ex_m["radius"]), radius)
		var new_awk: bool = bool(ex_m["awakened"]) or is_awk
		var new_max_rem: float = maxf(
			float(ex_m["max_remaining"]), safe_dur * SkillBalance.FLASK_KILL_REFRESH_CAP_MULT
		)
		ex_m["radius"] = new_r
		ex_m["awakened"] = new_awk
		ex_m["is_subpool"] = bool(ex_m["is_subpool"]) and is_sub
		ex_m["tick_dmg"] = maxf(float(ex_m["tick_dmg"]), maxf(1.0, tick_dmg))
		ex_m["max_remaining"] = new_max_rem
		ex_m["remaining"] = minf(new_max_rem, maxf(float(ex_m["remaining"]), safe_dur))
		ex_m["refresh_flash"] = 0.90
		_configure_pool_rect(merge_idx, new_r, new_awk, float(ex_m["seed_phase"]))
		_pool_params_b[merge_idx].x = 0.90
		_flush_pool_shader_params()
		return

	var max_cap: int = (
		SkillBalance.FLASK_MAX_ACTIVE_POOLS_AWAKENED
		if is_awk
		else SkillBalance.FLASK_MAX_ACTIVE_POOLS_NORMAL
	)
	var idx: int = _pick_free_pool_slot(max_cap)
	var st: Dictionary = _pool_states[idx]
	var seed_p: float = _rng.randf_range(0.0, TAU)
	st["active"] = true
	st["pos"] = pos
	st["radius"] = radius
	st["initial_dur"] = safe_dur
	st["remaining"] = safe_dur
	st["max_remaining"] = safe_dur * SkillBalance.FLASK_KILL_REFRESH_CAP_MULT
	st["elapsed"] = 0.0
	st["tick_dmg"] = maxf(1.0, tick_dmg)
	st["tick_timer"] = SkillBalance.FLASK_TICK_SEC * 0.55
	st["awakened"] = is_awk
	st["is_subpool"] = is_sub
	st["refresh_flash"] = 0.45 if is_awk else 0.20
	st["seed_phase"] = seed_p

	var root_n: Node2D = _pool_roots[idx]
	root_n.global_position = pos.round()
	root_n.visible = true
	root_n.reset_physics_interpolation()
	_configure_pool_rect(idx, radius, is_awk, seed_p)
	_pool_params_a[idx].w = 0.42
	_pool_params_b[idx].x = float(st["refresh_flash"])
	_pool_params_b[idx].y = 0.86
	_pool_params_dirty = true
	_flush_pool_shader_params()


func _tick_pools(delta: float) -> void:
	var live_pool_cnt: int = get_active_pool_count()
	var density_alpha_mult: float = clampf(1.0 - float(maxi(0, live_pool_cnt - 3)) * 0.06, 0.64, 1.0)
	for i: int in range(_pool_states.size()):
		var st: Dictionary = _pool_states[i]
		if not bool(st["active"]):
			continue
		var elapsed: float = float(st["elapsed"]) + delta
		var rem: float = float(st["remaining"]) - delta
		var flash: float = maxf(0.0, float(st["refresh_flash"]) - delta * 2.8)
		st["elapsed"] = elapsed
		st["remaining"] = rem
		st["refresh_flash"] = flash

		var root_n: Node2D = _pool_roots[i]
		var grow_t: float = clampf(elapsed / 0.16, 0.0, 1.0)
		var ease_g: float = 1.0 - (1.0 - grow_t) * (1.0 - grow_t)
		var cur_grow: float = lerpf(0.42, 1.0, ease_g)
		if rem < 0.45:
			var shrink_t: float = clampf(rem / 0.45, 0.0, 1.0)
			cur_grow *= lerpf(0.84, 1.0, shrink_t)
		root_n.scale = Vector2.ONE

		# Strict luminance cap (1:1 world-pixel blend_mix shader, NEVER obscures red telegraphs!)
		var fade_a: float = clampf(rem / 0.50, 0.0, 1.0)
		var is_awk: bool = bool(st["awakened"])
		var base_a: float = (0.90 if is_awk else 0.85) * fade_a * density_alpha_mult
		_pool_params_a[i].w = cur_grow
		_pool_params_b[i].x = flash
		_pool_params_b[i].y = base_a
		_pool_params_dirty = true

		var tick_t: float = float(st["tick_timer"]) - delta
		if tick_t <= 0.0 and rem > 0.08:
			st["tick_timer"] = SkillBalance.FLASK_TICK_SEC
			_resolve_pool_tick(st)
		else:
			st["tick_timer"] = tick_t

		if rem <= 0.0:
			st["active"] = false
			root_n.visible = false
	_flush_pool_shader_params()


func _resolve_pool_tick(st: Dictionary) -> void:
	var pos: Vector2 = st["pos"] as Vector2
	var radius: float = float(st["radius"])
	var tick_dmg: float = float(st["tick_dmg"])
	var is_awk: bool = bool(st["awakened"])
	var any_hit: bool = false
	var enemies: Array[EnemyBase] = _query_ellipse_enemies(pos, radius, 2.0, false).duplicate()
	var pool_budget: int = 48
	for enemy: EnemyBase in enemies:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var eid: int = enemy.get_instance_id()
		if _enemy_tick_icd.has(eid):
			continue
		var is_high_t: bool = enemy.enemy_data != null and enemy.enemy_data.tier >= EnemyData.Tier.ELITE
		if not is_high_t:
			if pool_budget <= 0:
				continue
			pool_budget -= 1
		_enemy_tick_icd[eid] = SkillBalance.FLASK_ENEMY_TICK_ICD_SEC
		any_hit = true
		oil_flask_hit_requested.emit(
			enemy,
			tick_dmg,
			false,
			Vector2.ZERO,
			pos,
			true,
			is_awk
		)
	if any_hit:
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_burn_sfx_msec >= 220:
			_last_burn_sfx_msec = now_ms
			AudioManager.play_sfx_named("oil_pool_burn", "SFX_Weapon", 0.08, -12.5)
