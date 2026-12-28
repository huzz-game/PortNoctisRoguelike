class_name StarPrismBeamField
extends Node2D
## Scene-First pooled instant-hit geometric refracting laser beam & Q Astrolabe Matrix
## for Shuoxing (High-Burst Mage) — `w11_star_prism` 「星轨折光射线」 & Q「浑天星阵」.
## Zero runtime Node.new(); all beam lines, Q corner prisms, and nova bursts are pre-authored in .tscn.

signal prism_beam_hit_requested(
	enemy: EnemyBase,
	damage: float,
	is_crit: bool,
	knockback: Vector2,
	origin: Vector2,
	weapon_id: StringName,
	bypass_front_block: bool
)
signal prism_beam_fired(origin: Vector2, empowered: bool)

const WEAPON_ID: StringName = &"w11_star_prism"
const BEAM_POOL_SIZE: int = 12
const NOVA_POOL_SIZE: int = 6
const PRISM_TURRET_COUNT: int = 4
const PRISM_TURRET_FRAMES_PATH: String = "res://assets/vfx/heroes/shuoxing_prism_turret_frames.tres"
const ARCANE_NOVA_FRAMES_PATH: String = "res://assets/vfx/heroes/shuoxing_arcane_nova_frames.tres"

var _spatial_grid: SpatialGrid = null
var _query_buf: Array[EnemyBase] = []
var _beam_outer: Array[Line2D] = []
var _beam_core: Array[Line2D] = []
var _beam_states: Array[Dictionary] = []
var _beam_cursor: int = 0

var _nova_sprites: Array[AnimatedSprite2D] = []
var _nova_cursor: int = 0

var _turret_sprites: Array[AnimatedSprite2D] = []
var _turret_positions: Array[Vector2] = []
var _matrix_timer: float = 0.0
var _matrix_center: Vector2 = Vector2.ZERO
var _turret_frames_loaded: bool = false
var _nova_frames_loaded: bool = false


func _ready() -> void:
	for i: int in range(BEAM_POOL_SIZE):
		var outer: Line2D = get_node_or_null("Beams/Beam%d/Outer" % i) as Line2D
		var core: Line2D = get_node_or_null("Beams/Beam%d/Core" % i) as Line2D
		if outer != null and core != null:
			outer.visible = false
			core.visible = false
			_beam_outer.append(outer)
			_beam_core.append(core)
			_beam_states.append({
				"active": false,
				"timer": 0.0,
				"duration": 0.24,
				"outer_w": 8.0,
				"core_w": 3.0,
			})
	for i: int in range(NOVA_POOL_SIZE):
		var ns: AnimatedSprite2D = get_node_or_null("Novas/Nova%d" % i) as AnimatedSprite2D
		if ns != null:
			ns.visible = false
			if not ns.animation_finished.is_connected(_on_nova_finished.bind(ns)):
				ns.animation_finished.connect(_on_nova_finished.bind(ns))
			_nova_sprites.append(ns)
	for i: int in range(PRISM_TURRET_COUNT):
		var ts: AnimatedSprite2D = get_node_or_null("Turrets/Turret%d" % i) as AnimatedSprite2D
		if ts != null:
			ts.visible = false
			_turret_sprites.append(ts)
	_try_bind_vfx_frames()


func _try_bind_vfx_frames() -> void:
	if not _turret_frames_loaded:
		var all_turrets_bound: bool = not _turret_sprites.is_empty()
		for ts: AnimatedSprite2D in _turret_sprites:
			if ts.sprite_frames == null:
				all_turrets_bound = false
				break
		if all_turrets_bound:
			_turret_frames_loaded = true
		elif ResourceLoader.exists(PRISM_TURRET_FRAMES_PATH):
			var tsf: SpriteFrames = load(PRISM_TURRET_FRAMES_PATH) as SpriteFrames
			if tsf != null:
				for ts: AnimatedSprite2D in _turret_sprites:
					ts.sprite_frames = tsf
				_turret_frames_loaded = true
	if not _nova_frames_loaded:
		var all_novas_bound: bool = not _nova_sprites.is_empty()
		for ns: AnimatedSprite2D in _nova_sprites:
			if ns.sprite_frames == null:
				all_novas_bound = false
				break
		if all_novas_bound:
			_nova_frames_loaded = true
		elif ResourceLoader.exists(ARCANE_NOVA_FRAMES_PATH):
			var nsf: SpriteFrames = load(ARCANE_NOVA_FRAMES_PATH) as SpriteFrames
			if nsf != null:
				for ns: AnimatedSprite2D in _nova_sprites:
					ns.sprite_frames = nsf
				_nova_frames_loaded = true


func bind_spatial_grid(grid: SpatialGrid) -> void:
	_spatial_grid = grid


func reset_field() -> void:
	for i: int in range(_beam_states.size()):
		_beam_states[i]["active"] = false
		_beam_outer[i].visible = false
		_beam_core[i].visible = false
	for ns: AnimatedSprite2D in _nova_sprites:
		ns.visible = false
		ns.stop()
	for ts: AnimatedSprite2D in _turret_sprites:
		ts.visible = false
		ts.stop()
	_turret_positions.clear()
	_matrix_timer = 0.0


func is_matrix_active() -> bool:
	return _matrix_timer > 0.0 and not _turret_positions.is_empty()


func get_active_beam_count() -> int:
	var c: int = 0
	for st: Dictionary in _beam_states:
		if bool(st["active"]):
			c += 1
	return c


func _physics_process(delta: float) -> void:
	for i: int in range(_beam_states.size()):
		var st: Dictionary = _beam_states[i]
		if not bool(st["active"]):
			continue
		var rem: float = float(st["timer"]) - delta
		st["timer"] = rem
		var dur: float = maxf(0.05, float(st["duration"]))
		var frac: float = clampf(rem / dur, 0.0, 1.0)
		var outer: Line2D = _beam_outer[i]
		var core: Line2D = _beam_core[i]
		outer.width = maxf(1.5, float(st["outer_w"]) * (0.35 + 0.65 * frac))
		core.width = maxf(1.0, float(st["core_w"]) * frac)
		outer.modulate.a = clampf(frac * 1.35, 0.0, 1.0)
		core.modulate.a = clampf(frac * 1.5, 0.0, 1.0)
		if rem <= 0.0:
			st["active"] = false
			outer.visible = false
			core.visible = false

	if _matrix_timer > 0.0:
		_matrix_timer = maxf(0.0, _matrix_timer - delta)
		var bob: float = sin(float(Time.get_ticks_msec()) * 0.006) * 3.0
		for i: int in range(mini(_turret_sprites.size(), _turret_positions.size())):
			var ts: AnimatedSprite2D = _turret_sprites[i]
			ts.global_position = _turret_positions[i] + Vector2(0.0, -18.0 + bob)
			ts.modulate.a = clampf(_matrix_timer / 0.45, 0.0, 1.0) if _matrix_timer < 0.45 else 1.0
		if _matrix_timer <= 0.0:
			for ts: AnimatedSprite2D in _turret_sprites:
				ts.visible = false
				ts.stop()
			_turret_positions.clear()


func fire_refracting_beam(spec: Dictionary) -> void:
	_try_bind_vfx_frames()
	var origin: Vector2 = spec.get("origin", Vector2.ZERO) as Vector2
	var aim_dir: Vector2 = (spec.get("dir", Vector2.RIGHT) as Vector2).normalized()
	if aim_dir.length_squared() < 0.001:
		aim_dir = Vector2.RIGHT
	var base_dmg: float = float(spec.get("damage", 20.0))
	var is_crit: bool = bool(spec.get("is_crit", false))
	var empowered: bool = bool(spec.get("empowered", false))
	var range_px: float = float(spec.get("range", 580.0))
	var bounces: int = maxi(0, int(spec.get("bounces", 1)))
	var bounce_bonus_pct: float = float(spec.get("bounce_bonus_pct", 0.15))
	var beam_half_w: float = 20.0 if empowered else 13.0
	if empowered:
		is_crit = true

	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(origin)
	var hit_ids: Dictionary = {}

	# Segment 0: primary piercing raycast (clipped by Layer 1 high walls)
	var end0: Vector2 = _clip_ray_to_walls(origin, origin + aim_dir * range_px)
	var first_hits: Array[EnemyBase] = _collect_enemies_along_segment(origin, end0, beam_half_w, hit_ids)
	var last_anchor: Vector2 = end0
	var seg0_stop: Vector2 = end0
	for enemy: EnemyBase in first_hits:
		var eid: int = enemy.get_instance_id()
		hit_ids[eid] = true
		prism_beam_hit_requested.emit(enemy, base_dmg, is_crit, Vector2.ZERO, origin, WEAPON_ID, empowered)
		seg0_stop = enemy.get_torso_global_position()
		last_anchor = seg0_stop
		if empowered:
			_spawn_nova_at(seg0_stop, 0.72)
	pts.append(seg0_stop if not first_hits.is_empty() else end0)

	# Geometric refractions: each +1 pierce adds 1 bounce with +15% escalating burst damage!
	var cur_anchor: Vector2 = last_anchor
	var cur_bounce_idx: int = 0
	var used_turrets: Dictionary = {}
	var total_bounces: int = bounces + (2 if is_matrix_active() else 0)
	while cur_bounce_idx < total_bounces:
		cur_bounce_idx += 1
		var bounce_dmg: float = base_dmg * (1.0 + float(cur_bounce_idx) * bounce_bonus_pct)
		var next_enemy: EnemyBase = _find_nearest_unhit_enemy(cur_anchor, 310.0, hit_ids)
		if next_enemy != null:
			var next_pos: Vector2 = next_enemy.get_torso_global_position()
			var seg_hits: Array[EnemyBase] = _collect_enemies_along_segment(cur_anchor, next_pos, beam_half_w * 0.9, hit_ids)
			if not seg_hits.has(next_enemy):
				seg_hits.append(next_enemy)
			for se: EnemyBase in seg_hits:
				hit_ids[se.get_instance_id()] = true
				prism_beam_hit_requested.emit(se, bounce_dmg, is_crit, Vector2.ZERO, cur_anchor, WEAPON_ID, empowered)
			if empowered:
				_spawn_nova_at(next_pos, 0.58)
			pts.append(next_pos)
			cur_anchor = next_pos
		elif is_matrix_active():
			# Rebound through Q Astrolabe Corner Prisms for full-screen crisscross laser web!
			var next_t_idx: int = _pick_next_turret(cur_anchor, used_turrets)
			if next_t_idx < 0:
				break
			used_turrets[next_t_idx] = true
			var tpos: Vector2 = _turret_positions[next_t_idx] + Vector2(0.0, -18.0)
			var seg_hits_t: Array[EnemyBase] = _collect_enemies_along_segment(cur_anchor, tpos, beam_half_w + 4.0, hit_ids)
			for ste: EnemyBase in seg_hits_t:
				hit_ids[ste.get_instance_id()] = true
				prism_beam_hit_requested.emit(ste, bounce_dmg, true, Vector2.ZERO, cur_anchor, WEAPON_ID, true)
			pts.append(tpos)
			cur_anchor = tpos
		else:
			break

	_emit_beam_visual(pts, empowered)
	prism_beam_fired.emit(origin, empowered)


func fire_blink_cut_beam(start_pos: Vector2, end_pos: Vector2, damage: float) -> void:
	_try_bind_vfx_frames()
	var p0: Vector2 = start_pos + Vector2(0.0, -24.0)
	var p1: Vector2 = end_pos + Vector2(0.0, -24.0)
	var hit_ids: Dictionary = {}
	var hits: Array[EnemyBase] = _collect_enemies_along_segment(p0, p1, 22.0, hit_ids)
	for enemy: EnemyBase in hits:
		hit_ids[enemy.get_instance_id()] = true
		prism_beam_hit_requested.emit(enemy, damage, true, Vector2.ZERO, p0, WEAPON_ID, true)
	var pts: PackedVector2Array = PackedVector2Array([p0, p1])
	_emit_beam_visual(pts, true)
	_spawn_nova_at(p1, 0.72)


func activate_astrolabe_matrix(center_pos: Vector2, duration: float, burst_damage: float) -> void:
	_try_bind_vfx_frames()
	_matrix_center = center_pos
	_matrix_timer = maxf(1.5, duration)
	var offsets: Array[Vector2] = [
		Vector2(0.0, -118.0),
		Vector2(188.0, 0.0),
		Vector2(0.0, 118.0),
		Vector2(-188.0, 0.0),
	]
	_turret_positions.clear()
	for i: int in range(PRISM_TURRET_COUNT):
		var tp: Vector2 = center_pos + offsets[i]
		_turret_positions.append(tp)
		if i < _turret_sprites.size():
			var ts: AnimatedSprite2D = _turret_sprites[i]
			ts.global_position = tp + Vector2(0.0, -18.0)
			ts.visible = true
			ts.modulate = Color(0.88, 0.98, 1.0, 1.0)
			if ts.sprite_frames != null and ts.sprite_frames.has_animation(&"default"):
				ts.play(&"default")

	# Immediate Starfall Arcane Nova burst in center of the diamond!
	_spawn_nova_at(center_pos + Vector2(0.0, -18.0), 1.45)
	var hit_ids: Dictionary = {}
	var burst_enemies: Array[EnemyBase] = _collect_enemies_in_ellipse(center_pos, 225.0)
	for enemy: EnemyBase in burst_enemies:
		hit_ids[enemy.get_instance_id()] = true
		prism_beam_hit_requested.emit(enemy, burst_damage, true, Vector2.ZERO, center_pos, WEAPON_ID, true)

	# Draw glowing diamond perimeter laser lattice connecting all 4 corner prisms
	var ring_pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(PRISM_TURRET_COUNT):
		ring_pts.append(_turret_positions[i] + Vector2(0.0, -18.0))
	ring_pts.append(_turret_positions[0] + Vector2(0.0, -18.0))
	_emit_beam_visual(ring_pts, true, 0.42)


func _emit_beam_visual(pts: PackedVector2Array, empowered: bool, duration: float = 0.24) -> void:
	if _beam_states.is_empty() or pts.size() < 2:
		return
	var idx: int = _beam_cursor % _beam_states.size()
	_beam_cursor = (_beam_cursor + 1) % _beam_states.size()
	var st: Dictionary = _beam_states[idx]
	var outer: Line2D = _beam_outer[idx]
	var core: Line2D = _beam_core[idx]
	var outer_w: float = 11.0 if empowered else 6.0
	var core_w: float = 4.5 if empowered else 2.4
	st["active"] = true
	st["timer"] = duration
	st["duration"] = duration
	st["outer_w"] = outer_w
	st["core_w"] = core_w
	outer.points = pts
	core.points = pts
	outer.width = outer_w
	core.width = core_w
	outer.default_color = Color(0.56, 0.94, 1.0, 0.96) if not empowered else Color(0.76, 0.96, 1.0, 1.0)
	core.default_color = Color(0.96, 0.99, 1.0, 1.0) if not empowered else Color(1.0, 0.96, 0.78, 1.0)
	outer.modulate = Color.WHITE
	core.modulate = Color.WHITE
	outer.visible = true
	core.visible = true


func _spawn_nova_at(world_pos: Vector2, scale_mult: float = 1.0) -> void:
	if _nova_sprites.is_empty():
		return
	var ns: AnimatedSprite2D = _nova_sprites[_nova_cursor % _nova_sprites.size()]
	_nova_cursor = (_nova_cursor + 1) % _nova_sprites.size()
	if ns.sprite_frames == null or not ns.sprite_frames.has_animation(&"default"):
		return
	ns.global_position = world_pos.round()
	ns.scale = Vector2(scale_mult, scale_mult)
	ns.visible = true
	ns.frame = 0
	ns.play(&"default")


func _on_nova_finished(ns: AnimatedSprite2D) -> void:
	if ns != null:
		ns.visible = false


func _clip_ray_to_walls(p0: Vector2, p1: Vector2) -> Vector2:
	if not is_inside_tree() or get_world_2d() == null:
		return p1
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(p0, p1, StageBalance.LAYER_WORLD)
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		return hit["position"] as Vector2
	return p1


func _collect_enemies_along_segment(
	p0: Vector2, p1: Vector2, half_width: float, exclude_ids: Dictionary
) -> Array[EnemyBase]:
	var seg: Vector2 = p1 - p0
	var seg_len_sq: float = maxf(1.0, seg.length_squared())
	var center: Vector2 = (p0 + p1) * 0.5
	var query_r: float = seg.length() * 0.5 + half_width + 48.0
	var cands: Array[EnemyBase] = _query_candidates(center, query_r)
	var scored: Array[Dictionary] = []
	for enemy: EnemyBase in cands:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		if exclude_ids.has(enemy.get_instance_id()):
			continue
		var ep: Vector2 = enemy.get_torso_global_position()
		var t: float = clampf((ep - p0).dot(seg) / seg_len_sq, 0.0, 1.0)
		var closest: Vector2 = p0 + seg * t
		var er: float = enemy.get_hurtbox_radius() if enemy.has_method("get_hurtbox_radius") else 14.0
		if ep.distance_to(closest) <= half_width + er:
			scored.append({"enemy": enemy, "t": t})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	var out: Array[EnemyBase] = []
	for s: Dictionary in scored:
		out.append(s["enemy"] as EnemyBase)
	return out


func _collect_enemies_in_ellipse(center: Vector2, radius: float) -> Array[EnemyBase]:
	var out: Array[EnemyBase] = []
	var cands: Array[EnemyBase] = _query_candidates(center, radius + 36.0)
	for enemy: EnemyBase in cands:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var d: Vector2 = enemy.global_position - center
		var ed: float = Vector2(d.x, d.y / 0.62).length()
		if ed <= radius:
			out.append(enemy)
	return out


func _find_nearest_unhit_enemy(from_pos: Vector2, max_range: float, exclude_ids: Dictionary) -> EnemyBase:
	var best: EnemyBase = null
	var best_d_sq: float = max_range * max_range
	for enemy: EnemyBase in _query_candidates(from_pos, max_range):
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		if exclude_ids.has(enemy.get_instance_id()):
			continue
		var d_sq: float = from_pos.distance_squared_to(enemy.get_torso_global_position())
		if d_sq < best_d_sq:
			best_d_sq = d_sq
			best = enemy
	return best


func _pick_next_turret(from_pos: Vector2, used: Dictionary) -> int:
	var best_idx: int = -1
	var best_d_sq: float = INF
	for i: int in range(_turret_positions.size()):
		if used.has(i):
			continue
		var d_sq: float = from_pos.distance_squared_to(_turret_positions[i])
		if d_sq > 400.0 and d_sq < best_d_sq:
			best_d_sq = d_sq
			best_idx = i
	return best_idx


func _query_candidates(center: Vector2, radius: float) -> Array[EnemyBase]:
	if _spatial_grid != null:
		_spatial_grid.query_circle_torso(center, radius, _query_buf, false)
		return _query_buf.duplicate()
	var out: Array[EnemyBase] = []
	if get_tree() != null:
		for n: Node in get_tree().get_nodes_in_group("enemies"):
			if n is EnemyBase:
				out.append(n as EnemyBase)
	return out
