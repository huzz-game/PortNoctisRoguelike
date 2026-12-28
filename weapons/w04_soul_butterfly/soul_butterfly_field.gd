class_name SoulButterflyField
extends Node2D
## Scene-First W04 Soul Butterfly / Awakened Blazing Wing Swarm controller (0 runtime node creation)
## .
## Four-phase tactical loop distinct from W01 Homing Bolt & W06 Orbit Fire:
## 1) ESCORT: Butterflies dance in a figure-8 Lissajous weave around the player's lantern.
## 2) POUNCE: Prioritizes lowest-% HP wounded enemies with graceful sinusoidal flight.
## 3) LATCH & POP: Perches on target torso for 0.90s (3 wingbeat scale-sear ticks) then blooms in a
## 64x64 stardust burst!
## 4) SOUL SIPHON & AWAKENED SPLIT: Target kill or every 4th pop returns a healing Soul Wisp (1.5s
## ICD);
##    Awakened primary bursts split into 2 non-recursive mini daughter-butterflies!

signal butterfly_hit_requested(
	enemy: EnemyBase,
	damage: float,
	is_crit: bool,
	knockback: Vector2,
	origin_pos: Vector2,
	is_burst: bool
)
signal soul_heal_requested(heal_amount: float, wisp_pos: Vector2)

const WEAPON_ID: StringName = &"w04_soul_butterfly"
const PERSPECTIVE_Y: float = 0.62
const MAX_BUTTERFLY_SLOTS: int = 18
const MAX_BURST_SLOTS: int = 12
const MAX_WISP_SLOTS: int = 6

const STATE_ESCORT: int = 0
const STATE_POUNCE: int = 1
const STATE_LATCH: int = 2

const PERCH_OFFSETS: Array[Vector2] = [
	Vector2(-16.0, -10.0),
	Vector2(16.0, -8.0),
	Vector2(-12.0, 8.0),
	Vector2(14.0, 10.0),
	Vector2(0.0, -16.0),
	Vector2(0.0, 12.0),
]

var _player: PlayerController = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _spatial_grid: SpatialGrid = null
var _grid_scratch: Array[EnemyBase] = []
var _burst_scratch: Array[EnemyBase] = []
var _assigned_counts: Dictionary = {}

var _bf_states: Array[Dictionary] = []
var _burst_states: Array[Dictionary] = []
var _wisp_states: Array[Dictionary] = []

var _next_bf_idx: int = 0
var _next_burst_idx: int = 0
var _next_wisp_idx: int = 0
var _spawn_seq: int = 0
var _pop_counter: int = 0
var _soul_heal_icd: float = 0.0
var _last_flutter_sfx_msec: int = -9999
var _last_pop_sfx_msec: int = -9999

var _bf_roots: Array[Node2D] = []
var _bf_pivots: Array[Node2D] = []
var _bf_glows: Array[Sprite2D] = []
var _bf_anims: Array[AnimatedSprite2D] = []

var _burst_roots: Array[Node2D] = []
var _burst_anims: Array[AnimatedSprite2D] = []
var _pop_anims: Array[AnimatedSprite2D] = []

var _wisp_roots: Array[Node2D] = []
var _wisp_anims: Array[AnimatedSprite2D] = []


func _ready() -> void:
	_rng.seed = 4042026
	_cache_scene_slots()
	_init_state_tables()
	reset_field()


func bind_player(player: PlayerController) -> void:
	_player = player


func bind_spatial_grid(grid: SpatialGrid) -> void:
	_spatial_grid = grid


func _cache_scene_slots() -> void:
	var bf_layer: Node2D = $ButterfliesLayer as Node2D
	var burst_layer: Node2D = $BurstsLayer as Node2D
	var wisp_layer: Node2D = $WispsLayer as Node2D

	_bf_roots.clear()
	_bf_pivots.clear()
	_bf_glows.clear()
	_bf_anims.clear()
	for i: int in range(MAX_BUTTERFLY_SLOTS):
		var r: Node2D = bf_layer.get_node("Butterfly%d" % i) as Node2D
		var p: Node2D = r.get_node("WingPivot") as Node2D
		_bf_roots.append(r)
		_bf_pivots.append(p)
		_bf_glows.append(p.get_node("GlowSprite") as Sprite2D)
		_bf_anims.append(p.get_node("WingAnim") as AnimatedSprite2D)

	_burst_roots.clear()
	_burst_anims.clear()
	_pop_anims.clear()
	for i: int in range(MAX_BURST_SLOTS):
		var br: Node2D = burst_layer.get_node("Burst%d" % i) as Node2D
		_burst_roots.append(br)
		_burst_anims.append(br.get_node("BurstAnim") as AnimatedSprite2D)
		_pop_anims.append(br.get_node("PopAnim") as AnimatedSprite2D)

	_wisp_roots.clear()
	_wisp_anims.clear()
	for i: int in range(MAX_WISP_SLOTS):
		var wr: Node2D = wisp_layer.get_node("Wisp%d" % i) as Node2D
		_wisp_roots.append(wr)
		_wisp_anims.append(wr.get_node("WispAnim") as AnimatedSprite2D)


func _init_state_tables() -> void:
	_bf_states.clear()
	for i: int in range(MAX_BUTTERFLY_SLOTS):
		_bf_states.append({
			"active": false,
			"state": STATE_ESCORT,
			"pos": Vector2.ZERO,
			"vel": Vector2.RIGHT * 120.0,
			"elapsed": 0.0,
			"state_elapsed": 0.0,
			"min_escort_sec": SkillBalance.BUTTERFLY_MIN_ESCORT_SEC,
			"max_life_sec": 12.0,
			"orbit_angle": 0.0,
			"phase": 0.0,
			"speed": 310.0,
			"sense_range": 420.0,
			"damage": 20.0,
			"is_crit": false,
			"radius": 56.0,
			"knockback": 75.0,
			"awakened": false,
			"is_daughter": false,
			"scatter_hold": 0.0,
			"target_enemy": null,
			"perch_offset": Vector2.ZERO,
			"tick_timer": SkillBalance.BUTTERFLY_LATCH_TICK_SEC,
			"base_scale": 1.0,
		})

	_burst_states.clear()
	for i: int in range(MAX_BURST_SLOTS):
		_burst_states.append({
			"active": false,
			"pos": Vector2.ZERO,
			"elapsed": 0.0,
			"duration": 0.38,
		})

	_wisp_states.clear()
	for i: int in range(MAX_WISP_SLOTS):
		_wisp_states.append({
			"active": false,
			"pos": Vector2.ZERO,
			"vel": Vector2.UP * 140.0,
			"elapsed": 0.0,
			"heal_amount": 2.0,
			"phase": 0.0,
		})


func reset_field() -> void:
	_pop_counter = 0
	_soul_heal_icd = 0.0
	_assigned_counts.clear()
	for i: int in range(MAX_BUTTERFLY_SLOTS):
		if i < _bf_states.size():
			_bf_states[i]["active"] = false
			_bf_states[i]["target_enemy"] = null
		if i < _bf_roots.size() and _bf_roots[i] != null:
			_bf_roots[i].visible = false
		if i < _bf_anims.size() and _bf_anims[i] != null:
			_bf_anims[i].stop()
	for i: int in range(MAX_BURST_SLOTS):
		if i < _burst_states.size():
			_burst_states[i]["active"] = false
		if i < _burst_roots.size() and _burst_roots[i] != null:
			_burst_roots[i].visible = false
		if i < _burst_anims.size() and _burst_anims[i] != null:
			_burst_anims[i].stop()
		if i < _pop_anims.size() and _pop_anims[i] != null:
			_pop_anims[i].stop()
	for i: int in range(MAX_WISP_SLOTS):
		if i < _wisp_states.size():
			_wisp_states[i]["active"] = false
		if i < _wisp_roots.size() and _wisp_roots[i] != null:
			_wisp_roots[i].visible = false
		if i < _wisp_anims.size() and _wisp_anims[i] != null:
			_wisp_anims[i].stop()


func get_active_butterfly_count() -> int:
	var cnt: int = 0
	for st: Dictionary in _bf_states:
		if bool(st["active"]):
			cnt += 1
	return cnt


func get_latched_butterfly_count() -> int:
	var cnt: int = 0
	for st: Dictionary in _bf_states:
		if bool(st["active"]) and int(st["state"]) == STATE_LATCH:
			cnt += 1
	return cnt


func get_active_wisp_count() -> int:
	var cnt: int = 0
	for st: Dictionary in _wisp_states:
		if bool(st["active"]):
			cnt += 1
	return cnt


func get_active_burst_count() -> int:
	var cnt: int = 0
	for st: Dictionary in _burst_states:
		if bool(st["active"]):
			cnt += 1
	return cnt


func get_dynamic_lights() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(MAX_BURST_SLOTS):
		if out.size() >= 4:
			break
		var bst: Dictionary = _burst_states[i]
		if bool(bst["active"]):
			var a: float = 1.0 - clampf(float(bst["elapsed"]) / maxf(0.1, float(bst["duration"])), 0.0, 1.0)
			if a > 0.10:
				out.append({
					"position": bst["pos"] as Vector2,
					"radius": 88.0,
					"strength": 0.68 * a,
				})
	for i: int in range(MAX_WISP_SLOTS):
		if out.size() >= 6:
			break
		if bool(_wisp_states[i]["active"]):
			out.append({
				"position": _wisp_states[i]["pos"] as Vector2,
				"radius": 68.0,
				"strength": 0.55,
			})
	return out


func _get_escort_cap(level: int, awakened: bool) -> int:
	if awakened or level >= 5:
		return SkillBalance.BUTTERFLY_MAX_ESCORT_LV5
	if level >= 3:
		return SkillBalance.BUTTERFLY_MAX_ESCORT_LV3
	return SkillBalance.BUTTERFLY_MAX_ESCORT_LV1


func spawn_butterfly_volley(spec: Dictionary) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = spec.get("player") as PlayerController
	var origin: Vector2 = spec.get(
		"origin",
		_player.get_weapon_anchor_global() if _player != null else Vector2.ZERO
	) as Vector2
	var count: int = maxi(1, int(spec.get("count", 1)))
	var level: int = maxi(1, int(spec.get("level", 1)))
	var awakened: bool = bool(spec.get("awakened", false))
	var damage: float = float(spec.get("damage", 20.0))
	var is_crit: bool = bool(spec.get("is_crit", false))
	var speed: float = float(spec.get("speed", 310.0))
	var sense_range: float = float(spec.get("sense_range", 380.0))
	var radius: float = float(spec.get("radius", 42.0))
	var knockback: float = float(spec.get("knockback", 65.0))

	var max_escort: int = _get_escort_cap(level, awakened)
	var fallback_enemies: Array[Node] = []
	if _spatial_grid == null:
		fallback_enemies = get_tree().get_nodes_in_group("enemies")
	_rebuild_assigned_counts()
	var has_nearby_enemy: bool = _pick_wounded_enemy(
		origin, sense_range * 1.15, fallback_enemies, null
	) != null
	var escort_indices: Array[int] = _get_sorted_escort_indices()

	if not has_nearby_enemy:
		# No enemies in range: strictly cap idle escort butterflies per level (no stockpiling / no face
		# clutter!)
		var free_slots: int = maxi(0, max_escort - escort_indices.size())
		if free_slots <= 0:
			for e_idx: int in escort_indices:
				_bf_states[e_idx]["elapsed"] = minf(float(_bf_states[e_idx]["elapsed"]), 4.0)
			return
		count = mini(count, free_slots)
	else:
		# Enemies present: release oldest overflowing escort butterflies to pounce immediately!
		var overflow_escorts: int = (escort_indices.size() + count) - max_escort
		for k: int in range(maxi(0, overflow_escorts)):
			if k >= escort_indices.size():
				break
			var old_idx: int = escort_indices[k]
			_try_dispatch_butterfly_pounce(old_idx, fallback_enemies, true)

	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_flutter_sfx_msec >= 110:
		_last_flutter_sfx_msec = now_msec
		AudioManager.play_sfx_named("butterfly_flutter", "SFX_Weapon", 0.06, -5.2)

	var base_escort_ang: float = (
		float(_bf_states[escort_indices[0]]["orbit_angle"])
		if not escort_indices.is_empty()
		else float(_spawn_seq) * 0.65
	)
	var existing_escorts: int = escort_indices.size()
	for i: int in range(count):
		var slot_rank: int = existing_escorts + i
		var orbit_ang: float = base_escort_ang + (TAU * float(slot_rank) / float(maxi(max_escort, 1)))
		var launch_pos: Vector2 = origin + Vector2(cos(orbit_ang) * 28.0, sin(orbit_ang) * 18.0)
		_spawn_single_butterfly(
			launch_pos,
			STATE_ESCORT,
			orbit_ang,
			Vector2(cos(orbit_ang), sin(orbit_ang)) * 120.0,
			SkillBalance.BUTTERFLY_MIN_ESCORT_SEC + float(i) * 0.07,
			speed * (1.16 if awakened else 1.0),
			sense_range,
			damage,
			is_crit,
			radius,
			knockback,
			awakened,
			false,
			0.0,
			null
		)


func _spawn_single_butterfly(
	origin: Vector2,
	initial_state: int,
	orbit_ang: float,
	init_vel: Vector2,
	min_escort: float,
	speed: float,
	sense_range: float,
	damage: float,
	is_crit: bool,
	radius: float,
	knockback: float,
	awakened: bool,
	is_daughter: bool,
	scatter_hold: float,
	preset_target: EnemyBase
) -> int:
	var idx: int = _acquire_butterfly_slot()
	var st: Dictionary = _bf_states[idx]
	if bool(st["active"]) and int(st["state"]) != STATE_ESCORT:
		_dec_assigned(st["target_enemy"] as EnemyBase)
	_spawn_seq += 1
	var phase: float = float(_spawn_seq) * 1.618
	var b_scale: float = 0.62 if is_daughter else (0.92 if awakened else 0.82)

	st["active"] = true
	st["state"] = initial_state
	st["pos"] = origin
	st["vel"] = init_vel
	st["elapsed"] = 0.0
	st["state_elapsed"] = 0.0
	st["min_escort_sec"] = min_escort
	st["max_life_sec"] = 3.2 if is_daughter else 12.0
	st["orbit_angle"] = orbit_ang
	st["phase"] = phase
	st["speed"] = speed
	st["sense_range"] = sense_range
	st["damage"] = damage
	st["is_crit"] = is_crit
	st["radius"] = radius
	st["knockback"] = knockback
	st["awakened"] = awakened
	st["is_daughter"] = is_daughter
	st["scatter_hold"] = scatter_hold
	st["target_enemy"] = preset_target
	if initial_state != STATE_ESCORT and preset_target != null:
		_inc_assigned(preset_target)
	st["perch_offset"] = PERCH_OFFSETS[_spawn_seq % PERCH_OFFSETS.size()]
	st["tick_timer"] = SkillBalance.BUTTERFLY_LATCH_TICK_SEC
	st["base_scale"] = b_scale

	var root_n: Node2D = _bf_roots[idx]
	root_n.global_position = origin.round()
	root_n.visible = true
	root_n.reset_physics_interpolation()

	var anim: AnimatedSprite2D = _bf_anims[idx]
	anim.flip_v = false
	_apply_butterfly_pose(idx, init_vel, 0.0, Vector2(b_scale, b_scale))
	anim.speed_scale = 1.35 if is_daughter else 1.05
	anim.modulate = (
		Color(1.06, 0.96, 0.78, 0.96)
		if is_daughter
		else (Color(1.08, 1.02, 0.92, 1.0) if awakened else Color(1.0, 1.0, 1.0, 0.98))
	)
	anim.frame = _spawn_seq % 7
	anim.play(&"flutter")

	_bf_glows[idx].modulate = Color(1.0, 0.90, 0.52, 0.30 if awakened else 0.22)
	return idx


func _physics_process(delta: float) -> void:
	if _soul_heal_icd > 0.0:
		_soul_heal_icd = maxf(0.0, _soul_heal_icd - delta)
	var fallback_enemies: Array[Node] = []
	if _spatial_grid == null:
		fallback_enemies = get_tree().get_nodes_in_group("enemies")
	_tick_butterflies(delta, fallback_enemies)
	_tick_bursts(delta)
	_tick_wisps(delta)


func _tick_butterflies(delta: float, enemies: Array[Node]) -> void:
	_rebuild_assigned_counts()
	var player_center: Vector2 = (
		_player.get_body_center_global()
		if (_player != null and is_instance_valid(_player))
		else global_position
	)

	for i: int in range(MAX_BUTTERFLY_SLOTS):
		var st: Dictionary = _bf_states[i]
		if not bool(st["active"]):
			continue

		var elapsed: float = float(st["elapsed"]) + delta
		var state_el: float = float(st["state_elapsed"]) + delta
		st["elapsed"] = elapsed
		st["state_elapsed"] = state_el

		var cur_state: int = int(st["state"])
		var b_scale: float = float(st["base_scale"])
		var phase: float = float(st["phase"])

		if cur_state == STATE_ESCORT:
			if elapsed >= float(st["max_life_sec"]):
				_deactivate_butterfly(i)
				continue
			var ang: float = float(st["orbit_angle"]) + delta * 1.75
			st["orbit_angle"] = ang
			# Outer-perimeter undulating halo orbit (keeps center >= 58px clear of Yao's sprite & HP bar!)
			var rad_x: float = 72.0 + sin(ang * 2.0 + phase) * 9.0
			var rad_y: float = (45.0 + cos(ang * 2.0 + phase) * 5.0)
			var halo_offset: Vector2 = Vector2(
				cos(ang) * rad_x,
				sin(ang) * rad_y + sin(elapsed * 6.5 + phase) * 5.0 - 4.0
			)
			var desired_pos: Vector2 = player_center + halo_offset
			var cur_pos: Vector2 = st["pos"] as Vector2
			var next_pos: Vector2 = cur_pos.lerp(desired_pos, clampf(delta * 8.5, 0.0, 1.0))
			var step_vel: Vector2 = (next_pos - cur_pos) / maxf(delta, 0.001)
			st["pos"] = next_pos
			if step_vel.length_squared() > 16.0:
				st["vel"] = step_vel

			_bf_roots[i].global_position = next_pos.round()
			var s_pulse: float = b_scale * (1.0 + 0.06 * sin(elapsed * 12.0 + phase))
			_apply_butterfly_pose(
				i,
				st["vel"] as Vector2,
				0.10 * sin(elapsed * 11.0 + phase),
				Vector2(s_pulse, s_pulse)
			)

			if state_el >= float(st["min_escort_sec"]):
				_try_dispatch_butterfly_pounce(i, enemies, false)

		elif cur_state == STATE_POUNCE:
			var is_daughter: bool = bool(st["is_daughter"])
			var scatter_rem: float = float(st["scatter_hold"]) - delta
			st["scatter_hold"] = maxf(0.0, scatter_rem)

			var target: EnemyBase = st["target_enemy"] as EnemyBase
			if (
				target == null
				or not is_instance_valid(target)
				or not target.visible
				or target.is_amber_frozen()
			):
				if target != null and is_instance_valid(target):
					_dec_assigned(target)
				target = _pick_wounded_enemy(
					st["pos"] as Vector2,
					float(st["sense_range"]) * 1.25,
					enemies,
					null
				)
				st["target_enemy"] = target
				if target != null:
					_inc_assigned(target)
				if target == null and scatter_rem <= 0.0:
					if is_daughter or state_el > 1.8:
						_detonate_butterfly(i, st["pos"] as Vector2, null, false)
					else:
						st["state"] = STATE_ESCORT
						st["state_elapsed"] = 0.0
						st["min_escort_sec"] = 0.22
					continue

			var cur_pos: Vector2 = st["pos"] as Vector2
			var spd: float = float(st["speed"])
			var next_vel: Vector2 = st["vel"] as Vector2

			if scatter_rem > 0.0:
				next_vel = next_vel.normalized() * spd
			elif target != null:
				var aim_pt: Vector2 = target.get_torso_global_position() + (st["perch_offset"] as Vector2)
				var to_aim: Vector2 = aim_pt - cur_pos
				var dist: float = to_aim.length()
				if dist <= (22.0 if is_daughter else 18.0):
					if is_daughter:
						# Daughter mini-butterflies pop immediately on contact (non-recursive!)
						_detonate_butterfly(i, aim_pt, target, false)
					else:
						# Primary butterflies latch onto target torso and fan stardust scales!
						st["state"] = STATE_LATCH
						st["state_elapsed"] = 0.0
						st["tick_timer"] = SkillBalance.BUTTERFLY_LATCH_TICK_SEC * 0.5
						_bf_anims[i].speed_scale = 1.60
					continue
				var dir: Vector2 = to_aim / maxf(dist, 0.001)
				var perp: Vector2 = Vector2(-dir.y, dir.x)
				var weave: float = sin(elapsed * 14.0 + phase) * clampf(dist * 0.35, 0.0, 56.0)
				var desired_vel: Vector2 = (dir * spd + perp * weave).normalized() * spd
				next_vel = next_vel.lerp(desired_vel, clampf(delta * 11.0, 0.0, 1.0))

			var new_pos: Vector2 = cur_pos + next_vel * delta
			st["pos"] = new_pos
			st["vel"] = next_vel
			_bf_roots[i].global_position = new_pos.round()
			_apply_butterfly_pose(
				i,
				next_vel,
				0.08 * sin(elapsed * 15.0 + phase),
				Vector2(b_scale * 1.06, b_scale * 0.96)
			)

			if state_el >= 3.0:
				_detonate_butterfly(i, new_pos, target, false)

		elif cur_state == STATE_LATCH:
			var target: EnemyBase = st["target_enemy"] as EnemyBase
			var perch_off: Vector2 = st["perch_offset"] as Vector2
			if target == null or not is_instance_valid(target) or not target.visible:
				# Target died while butterfly was perched -> immediate stardust burst + guaranteed soul return!
				_detonate_butterfly(i, st["pos"] as Vector2, null, true)
				continue

			if target.is_dead_fast():
				_detonate_butterfly(i, target.get_torso_global_position(), target, true)
				continue

			var torso_pos: Vector2 = target.get_torso_global_position()
			var flutter_bob: Vector2 = Vector2(
				sin(elapsed * 20.0 + phase) * 2.5,
				cos(elapsed * 17.0 + phase) * 2.5
			)
			var latch_pos: Vector2 = torso_pos + perch_off + flutter_bob
			st["pos"] = latch_pos
			_bf_roots[i].global_position = latch_pos.round()

			var inward_dir: Vector2 = torso_pos - latch_pos
			if absf(inward_dir.x) < 4.0:
				inward_dir.x = -8.0 if perch_off.x > 0.0 else 8.0
			var pulse_s: float = b_scale * (1.08 + 0.14 * sin(state_el * 18.0))
			_apply_butterfly_pose(
				i,
				inward_dir,
				0.14 * sin(elapsed * 22.0 + phase),
				Vector2(pulse_s, pulse_s)
			)

			var t_rem: float = float(st["tick_timer"]) - delta
			if t_rem <= 0.0:
				t_rem += SkillBalance.BUTTERFLY_LATCH_TICK_SEC
				var tick_dmg: float = maxf(
					1.0, round(float(st["damage"]) * SkillBalance.BUTTERFLY_LATCH_TICK_MULT)
				)
				butterfly_hit_requested.emit(
					target,
					tick_dmg,
					false,
					Vector2.ZERO,
					latch_pos,
					false
				)
				if target.is_dead_fast():
					_detonate_butterfly(i, torso_pos, target, true)
					continue
			st["tick_timer"] = t_rem

			if state_el >= SkillBalance.BUTTERFLY_LATCH_DURATION_SEC:
				_detonate_butterfly(i, torso_pos, target, false)


func _detonate_butterfly(
	idx: int,
	burst_pos: Vector2,
	primary_target: EnemyBase,
	target_already_died: bool
) -> void:
	var st: Dictionary = _bf_states[idx]
	var damage: float = float(st["damage"])
	var is_crit: bool = bool(st["is_crit"])
	var radius: float = float(st["radius"])
	var knockback: float = float(st["knockback"])
	var awakened: bool = bool(st["awakened"])
	var is_daughter: bool = bool(st["is_daughter"])
	var spd: float = float(st["speed"])
	var sense_range: float = float(st["sense_range"])

	_deactivate_butterfly(idx)
	_spawn_burst_vfx(burst_pos, radius, awakened, is_daughter)

	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_pop_sfx_msec >= 85:
		_last_pop_sfx_msec = now_msec
		var pop_db: float = -6.8 if is_daughter else (-3.6 if awakened else -4.2)
		AudioManager.play_sfx_named("butterfly_pop", "SFX_Impact", 0.06, pop_db)

	var killed_any: bool = target_already_died
	var fallback_enemies: Array[Node] = []
	var hit_pool: Array[EnemyBase] = []
	if _spatial_grid != null:
		_spatial_grid.query_ellipse_torso(burst_pos, radius, PERSPECTIVE_Y, 18.0, _burst_scratch)
		hit_pool = _burst_scratch.duplicate()
		if (
			primary_target != null
			and is_instance_valid(primary_target)
			and primary_target.visible
			and not hit_pool.has(primary_target)
		):
			hit_pool.append(primary_target)
	else:
		fallback_enemies = get_tree().get_nodes_in_group("enemies")
		for node: Node in fallback_enemies:
			if node is EnemyBase and (node as EnemyBase).visible:
				hit_pool.append(node as EnemyBase)
	for enemy: EnemyBase in hit_pool:
		if not is_instance_valid(enemy) or not enemy.visible:
			continue
		var torso_p: Vector2 = enemy.get_torso_global_position()
		var rel: Vector2 = torso_p - burst_pos
		var ellip_d: float = Vector2(rel.x, rel.y / PERSPECTIVE_Y).length()
		if ellip_d <= radius + 16.0 or enemy == primary_target:
			var push_dir: Vector2 = rel.normalized() if rel.length_squared() > 4.0 else Vector2.UP
			var was_alive: bool = not enemy.is_dead_fast()
			butterfly_hit_requested.emit(
				enemy,
				damage,
				is_crit and not is_daughter,
				push_dir * (knockback * (0.45 if is_daughter else 1.0)),
				burst_pos,
				true
			)
			if was_alive and enemy.is_dead_fast():
				killed_any = true

	# Anti-cheese Soul-Siphon Return: triggers on target kill OR every 4th primary butterfly pop, gated
	# by 1.5s ICD!
	if not is_daughter:
		_pop_counter += 1
		if (
			(killed_any or _pop_counter >= SkillBalance.BUTTERFLY_SOUL_POP_THRESHOLD)
			and _soul_heal_icd <= 0.0
		):
			_pop_counter = 0
			_soul_heal_icd = SkillBalance.BUTTERFLY_SOUL_HEAL_ICD_SEC
			var heal_amt: float = (
				SkillBalance.BUTTERFLY_SOUL_HEAL_AWAKENED
				if awakened
				else SkillBalance.BUTTERFLY_SOUL_HEAL_NORMAL
			)
			_spawn_returning_soul_wisp(burst_pos, heal_amt)

	# ★ Awakened Blazing Wing Swarm: primary burst splits into 2 nimble daughter mini-butterflies
	# (non-recursive!)
	if awakened and not is_daughter:
		var base_ang: float = _rng.randf() * TAU
		var split_dmg: float = maxf(1.0, round(damage * SkillBalance.BUTTERFLY_SPLIT_DMG_MULT))
		for s_i: int in range(SkillBalance.BUTTERFLY_SPLIT_COUNT):
			var out_ang: float = base_ang + float(s_i) * PI + _rng.randf_range(-0.35, 0.35)
			var out_vel: Vector2 = Vector2(cos(out_ang), sin(out_ang)) * (spd * 1.12)
			var next_target: EnemyBase = _pick_wounded_enemy(
				burst_pos, sense_range * 1.15, fallback_enemies, primary_target
			)
			_spawn_single_butterfly(
				burst_pos,
				STATE_POUNCE,
				out_ang,
				out_vel,
				0.0,
				spd * 1.18,
				sense_range,
				split_dmg,
				false,
				radius * 0.76,
				knockback * 0.5,
				true,
				true,
				0.14,
				next_target
			)


func _rebuild_assigned_counts() -> void:
	_assigned_counts.clear()
	for st: Dictionary in _bf_states:
		if bool(st["active"]) and int(st["state"]) != STATE_ESCORT:
			var te: EnemyBase = st["target_enemy"] as EnemyBase
			if te != null and is_instance_valid(te):
				var eid: int = te.get_instance_id()
				_assigned_counts[eid] = int(_assigned_counts.get(eid, 0)) + 1


func _inc_assigned(enemy: EnemyBase) -> void:
	if enemy != null and is_instance_valid(enemy):
		var eid: int = enemy.get_instance_id()
		_assigned_counts[eid] = int(_assigned_counts.get(eid, 0)) + 1


func _dec_assigned(enemy: EnemyBase) -> void:
	if enemy != null and is_instance_valid(enemy):
		var eid: int = enemy.get_instance_id()
		var prev: int = int(_assigned_counts.get(eid, 0))
		if prev <= 1:
			_assigned_counts.erase(eid)
		else:
			_assigned_counts[eid] = prev - 1


func _try_dispatch_butterfly_pounce(
	bf_idx: int,
	enemies: Array[Node],
	force_search_wide: bool
) -> bool:
	var st: Dictionary = _bf_states[bf_idx]
	if not bool(st["active"]) or int(st["state"]) != STATE_ESCORT:
		return false
	var search_r: float = float(st["sense_range"]) * (1.45 if force_search_wide else 1.05)
	var target: EnemyBase = _pick_wounded_enemy(st["pos"] as Vector2, search_r, enemies, null)
	if target == null:
		return false
	st["state"] = STATE_POUNCE
	st["state_elapsed"] = 0.0
	st["target_enemy"] = target
	_inc_assigned(target)
	return true


func _pick_wounded_enemy(
	origin: Vector2,
	max_range: float,
	enemies: Array[Node],
	avoid_enemy: EnemyBase
) -> EnemyBase:
	var best: EnemyBase = null
	var best_score: float = -1e9
	var cand_list: Array[EnemyBase] = []
	if _spatial_grid != null:
		_spatial_grid.query_circle_torso(origin, max_range, _grid_scratch, false)
		cand_list = _grid_scratch
	else:
		_grid_scratch.clear()
		for node: Node in enemies:
			if node is EnemyBase:
				_grid_scratch.append(node as EnemyBase)
		cand_list = _grid_scratch
	for cand: EnemyBase in cand_list:
		if not is_instance_valid(cand) or not cand.visible or cand.is_amber_frozen():
			continue
		if cand.is_dead_fast():
			continue
		var d: float = origin.distance_to(cand.get_torso_global_position())
		if d > max_range:
			continue
		var hp_ratio: float = cand.get_hp_ratio()
		var crowd_pen: float = float(int(_assigned_counts.get(cand.get_instance_id(), 0))) * 65.0
		var avoid_pen: float = 95.0 if cand == avoid_enemy else 0.0
		# Execute priority: strongly favor wounded / low-% HP monsters while spreading across distinct
		# targets!
		var score: float = (1.0 - hp_ratio) * 190.0 - d * 0.34 - crowd_pen - avoid_pen
		if score > best_score:
			best_score = score
			best = cand
	return best


func _spawn_burst_vfx(pos: Vector2, radius: float, awakened: bool, is_daughter: bool) -> void:
	var idx: int = _acquire_burst_slot()
	var bst: Dictionary = _burst_states[idx]
	bst["active"] = true
	bst["pos"] = pos
	bst["elapsed"] = 0.0
	bst["duration"] = 0.38

	var b_scale: float = clampf((radius / 56.0) * (0.78 if is_daughter else 1.15), 0.72, 1.75)
	if awakened and not is_daughter:
		b_scale *= 1.08

	var root_n: Node2D = _burst_roots[idx]
	root_n.global_position = pos.round()
	root_n.scale = Vector2(b_scale, b_scale)
	root_n.rotation = _rng.randf_range(-0.22, 0.22)
	root_n.visible = true
	root_n.reset_physics_interpolation()

	var b_anim: AnimatedSprite2D = _burst_anims[idx]
	b_anim.modulate = Color(1.0, 1.0, 1.0, 0.98)
	b_anim.frame = 0
	b_anim.play(&"burst")

	var p_anim: AnimatedSprite2D = _pop_anims[idx]
	p_anim.modulate = Color(1.0, 0.96, 0.80, 0.92)
	p_anim.frame = 0
	p_anim.play(&"pop")


func _tick_bursts(delta: float) -> void:
	for i: int in range(MAX_BURST_SLOTS):
		var bst: Dictionary = _burst_states[i]
		if not bool(bst["active"]):
			continue
		var el: float = float(bst["elapsed"]) + delta
		var dur: float = float(bst["duration"])
		bst["elapsed"] = el
		var fade_a: float = 1.0 - clampf((el - dur * 0.55) / (dur * 0.45), 0.0, 1.0)
		_burst_anims[i].modulate.a = fade_a * 0.98
		_pop_anims[i].modulate.a = fade_a * 0.90
		if el >= dur:
			bst["active"] = false
			_burst_anims[i].stop()
			_pop_anims[i].stop()
			_burst_roots[i].visible = false


func _spawn_returning_soul_wisp(origin: Vector2, heal_amount: float) -> void:
	var idx: int = _acquire_wisp_slot()
	var wst: Dictionary = _wisp_states[idx]
	wst["active"] = true
	wst["pos"] = origin
	wst["vel"] = Vector2(0.0, -130.0).rotated(_rng.randf_range(-0.6, 0.6))
	wst["elapsed"] = 0.0
	wst["heal_amount"] = heal_amount
	wst["phase"] = _rng.randf() * TAU

	var root_n: Node2D = _wisp_roots[idx]
	root_n.global_position = origin.round()
	root_n.scale = Vector2(1.08, 1.08)
	root_n.visible = true
	root_n.reset_physics_interpolation()

	var w_anim: AnimatedSprite2D = _wisp_anims[idx]
	w_anim.modulate = Color(1.0, 1.0, 1.0, 0.98)
	w_anim.frame = 0
	w_anim.play(&"wisp")


func _tick_wisps(delta: float) -> void:
	var goal_pos: Vector2 = (
		_player.get_weapon_anchor_global()
		if (_player != null and is_instance_valid(_player))
		else global_position
	)
	for i: int in range(MAX_WISP_SLOTS):
		var wst: Dictionary = _wisp_states[i]
		if not bool(wst["active"]):
			continue
		var el: float = float(wst["elapsed"]) + delta
		wst["elapsed"] = el
		var cur_pos: Vector2 = wst["pos"] as Vector2
		var to_goal: Vector2 = goal_pos - cur_pos
		var dist: float = to_goal.length()
		if dist <= 16.0 or el >= 2.2:
			wst["active"] = false
			_wisp_anims[i].stop()
			_wisp_roots[i].visible = false
			soul_heal_requested.emit(float(wst["heal_amount"]), goal_pos)
			continue

		var dir: Vector2 = to_goal / maxf(dist, 0.001)
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var spd: float = lerpf(210.0, 420.0, clampf(el / 0.65, 0.0, 1.0))
		var desired_vel: Vector2 = (dir * spd + perp * sin(el * 12.0 + float(wst["phase"])) * 48.0)
		var next_vel: Vector2 = (wst["vel"] as Vector2).lerp(desired_vel, clampf(delta * 10.0, 0.0, 1.0))
		var next_pos: Vector2 = cur_pos + next_vel * delta
		wst["pos"] = next_pos
		wst["vel"] = next_vel
		_wisp_roots[i].global_position = next_pos.round()
		if next_vel.length_squared() > 4.0:
			_wisp_roots[i].rotation = next_vel.angle()


func _get_sorted_escort_indices() -> Array[int]:
	var indices: Array[int] = []
	for i: int in range(MAX_BUTTERFLY_SLOTS):
		if bool(_bf_states[i]["active"]) and int(_bf_states[i]["state"]) == STATE_ESCORT:
			indices.append(i)
	indices.sort_custom(
		func(a: int, b: int) -> bool:
			return float(_bf_states[a]["elapsed"]) > float(_bf_states[b]["elapsed"])
	)
	return indices


func _apply_butterfly_pose(
	idx: int,
	dir_vec: Vector2,
	flutter_tilt: float,
	scale_vec: Vector2
) -> void:
	var anim: AnimatedSprite2D = _bf_anims[idx]
	var piv: Node2D = _bf_pivots[idx]
	if absf(dir_vec.x) > 6.0:
		anim.flip_h = dir_vec.x < 0.0
	var sign_x: float = -1.0 if anim.flip_h else 1.0
	var bank: float = clampf(dir_vec.y / maxf(absf(dir_vec.x), 90.0), -0.42, 0.42) * sign_x
	piv.rotation = bank + flutter_tilt
	piv.scale = scale_vec


func _deactivate_butterfly(idx: int) -> void:
	var st: Dictionary = _bf_states[idx]
	if bool(st["active"]) and int(st["state"]) != STATE_ESCORT:
		_dec_assigned(st["target_enemy"] as EnemyBase)
	st["active"] = false
	st["target_enemy"] = null
	_bf_anims[idx].stop()
	_bf_roots[idx].visible = false


func _acquire_butterfly_slot() -> int:
	for step: int in range(MAX_BUTTERFLY_SLOTS):
		var idx: int = (_next_bf_idx + step) % MAX_BUTTERFLY_SLOTS
		if not bool(_bf_states[idx]["active"]):
			_next_bf_idx = (idx + 1) % MAX_BUTTERFLY_SLOTS
			return idx
	var fallback: int = _next_bf_idx
	_next_bf_idx = (_next_bf_idx + 1) % MAX_BUTTERFLY_SLOTS
	return fallback


func _acquire_burst_slot() -> int:
	for step: int in range(MAX_BURST_SLOTS):
		var idx: int = (_next_burst_idx + step) % MAX_BURST_SLOTS
		if not bool(_burst_states[idx]["active"]):
			_next_burst_idx = (idx + 1) % MAX_BURST_SLOTS
			return idx
	var fallback: int = _next_burst_idx
	_next_burst_idx = (_next_burst_idx + 1) % MAX_BURST_SLOTS
	return fallback


func _acquire_wisp_slot() -> int:
	for step: int in range(MAX_WISP_SLOTS):
		var idx: int = (_next_wisp_idx + step) % MAX_WISP_SLOTS
		if not bool(_wisp_states[idx]["active"]):
			_next_wisp_idx = (idx + 1) % MAX_WISP_SLOTS
			return idx
	var fallback: int = _next_wisp_idx
	_next_wisp_idx = (_next_wisp_idx + 1) % MAX_WISP_SLOTS
	return fallback
