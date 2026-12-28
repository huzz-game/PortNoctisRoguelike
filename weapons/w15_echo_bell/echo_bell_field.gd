class_name EchoBellField
extends Node2D
## Scene-First W15 Echo-Bell / Awakened Eternal Requiem Bell controller (0 runtime node creation).
## Orchestrates the overhead floating golden-bronze bell spirit (condensation, pendulum chime
## strike, vertical acoustic light cone, awakened rune halo, pixel-ember dissolve), 4 pre-placed
## 3/4-perspective (SY=0.62) dual-tone pixel sonic wave slots, exact wave-crest synchronized
## sweeping hit & enemy-orb cutting detection, and Awakened 3-chime escalating waves + 3s Elite
## Resonance Vulnerability.

signal wave_hit_requested(
	enemy: EnemyBase,
	damage: float,
	is_crit: bool,
	knockback: Vector2,
	origin: Vector2,
	apply_vuln: bool
)
signal enemy_orb_cut(proj: CombatProjectile, world_pos: Vector2, outward_dir: Vector2)
signal bell_chime_pulsed(world_pos: Vector2, pulse_index: int, is_awakened: bool, is_finale: bool)

const WEAPON_ID: StringName = &"w15_echo_bell"
const PERSPECTIVE_Y: float = 0.62
const MAX_WAVE_SLOTS: int = 6
const SWEEP_BAND_BACK_PX: float = 20.0
const ORB_SWEEP_PAD_PX: float = 14.0
const ECHO_DELAY_SEC: float = 0.13
const ECHO_DURATION_SEC: float = 0.42
const ELITE_VULN_DURATION_SEC: float = SkillBalance.BELL_ELITE_VULN_DURATION_SEC
const ELITE_VULN_BONUS_PCT: float = SkillBalance.BELL_ELITE_VULN_BONUS_PCT
const MAT_BELL_SPIRIT: ShaderMaterial = preload(
	"res://weapons/w15_echo_bell/mat_echo_bell_spirit.tres"
)

# Awakened 3-chime escalating wave timings, radius multipliers, damage multipliers & tier flags
const AWAKENED_DELAYS: Array[float] = SkillBalance.BELL_AWAKENED_DELAYS
const AWAKENED_RADII: Array[float] = SkillBalance.BELL_AWAKENED_RADII
const AWAKENED_DMG_MULTS: Array[float] = SkillBalance.BELL_AWAKENED_DMG_MULTS
const AWAKENED_DURATIONS: Array[float] = SkillBalance.BELL_AWAKENED_DURATIONS
const AWAKENED_KB_MULTS: Array[float] = SkillBalance.BELL_AWAKENED_KB_MULTS

var _wave_states: Array[Dictionary] = []
var _pending_strikes: Array[Dictionary] = []
var _next_slot_idx: int = 0
var _seed_counter: int = 0
var _projectiles_ref: Array[CombatProjectile] = []
var _has_projectiles_ref: bool = false
var _spatial_grid: SpatialGrid = null
var _grid_scratch: Array[EnemyBase] = []
var _wave_mat: Material = null

# Overhead Bell Spirit animation state
var _spirit_active: bool = false
var _spirit_follow: Node2D = null
var _spirit_fallback_pos: Vector2 = Vector2.ZERO
var _spirit_elapsed: float = 0.0
var _spirit_total_sec: float = 0.66
var _spirit_dissolve_start: float = 0.44
var _spirit_level: int = 1
var _spirit_awakened: bool = false
var _spirit_swing_vel: float = 0.0
var _spirit_swing_ang: float = 0.0
var _spirit_flash: float = 0.0

@onready var _wave_slots: Array[Node2D] = [
	$WavesLayer/WaveSlot0 as Node2D,
	$WavesLayer/WaveSlot1 as Node2D,
	$WavesLayer/WaveSlot2 as Node2D,
	$WavesLayer/WaveSlot3 as Node2D,
	$WavesLayer/WaveSlot4 as Node2D,
	$WavesLayer/WaveSlot5 as Node2D,
]
@onready var _main_waves: Array[ColorRect] = [
	$WavesLayer/WaveSlot0/MainWave as ColorRect,
	$WavesLayer/WaveSlot1/MainWave as ColorRect,
	$WavesLayer/WaveSlot2/MainWave as ColorRect,
	$WavesLayer/WaveSlot3/MainWave as ColorRect,
	$WavesLayer/WaveSlot4/MainWave as ColorRect,
	$WavesLayer/WaveSlot5/MainWave as ColorRect,
]
@onready var _echo_waves: Array[ColorRect] = [
	$WavesLayer/WaveSlot0/EchoWave as ColorRect,
	$WavesLayer/WaveSlot1/EchoWave as ColorRect,
	$WavesLayer/WaveSlot2/EchoWave as ColorRect,
	$WavesLayer/WaveSlot3/EchoWave as ColorRect,
	$WavesLayer/WaveSlot4/EchoWave as ColorRect,
	$WavesLayer/WaveSlot5/EchoWave as ColorRect,
]
@onready var _bell_spirit_root: Node2D = $BellSpiritRoot
@onready var _bell_pivot: Node2D = $BellSpiritRoot/BellPivot
@onready var _bell_sprite: AnimatedSprite2D = $BellSpiritRoot/BellPivot/BellSprite
@onready var _side_waves: AnimatedSprite2D = $BellSpiritRoot/SideWavesSprite


static func compute_wave_radius(progress: float, max_radius: float) -> float:
	var p: float = clampf(progress, 0.0, 1.0)
	var ease_p: float = 1.0 - pow(1.0 - p, 2.35)
	return lerpf(max_radius * 0.10, max_radius, ease_p)


static func compute_elliptical_distance(origin: Vector2, world_pos: Vector2) -> float:
	var rel: Vector2 = world_pos - origin
	return Vector2(rel.x, rel.y / PERSPECTIVE_Y).length()


static func _pack_wave_color(
	progress: float, tier_lvl: float, is_echo: bool, seed_phase: float, max_rad: float
) -> Color:
	var code: int = clampi(int(roundf(tier_lvl)), 1, 7) + (8 if is_echo else 0)
	return Color(
		clampf(progress, 0.0, 1.0),
		(float(code) + 0.5) / 32.0,
		clampf(fposmod(seed_phase, TAU) / TAU, 0.0, 1.0),
		clampf(max_rad / 510.0, 0.0, 1.0)
	)


func _ready() -> void:
	_init_wave_slots()
	reset_field()


func _init_wave_slots() -> void:
	_wave_states.clear()
	for i: int in range(MAX_WAVE_SLOTS):
		_wave_states.append({
			"active": false,
			"follow": null,
			"origin": Vector2.ZERO,
			"elapsed": 0.0,
			"duration": 0.36,
			"max_radius": 155.0,
			"prev_radius": 0.0,
			"curr_radius": 0.0,
			"damage": 18.0,
			"is_crit": false,
			"knockback": 220.0,
			"tier_level": 1.0,
			"is_awakened": false,
			"is_finale": false,
			"seed_phase": 0.0,
			"hit_enemy_ids": {},
			"cut_proj_ids": {},
		})


func bind_projectiles_ref(projectiles: Array[CombatProjectile]) -> void:
	_projectiles_ref = projectiles
	_has_projectiles_ref = true


func bind_spatial_grid(grid: SpatialGrid) -> void:
	_spatial_grid = grid


func reset_field() -> void:
	_pending_strikes.clear()
	_next_slot_idx = 0
	_spirit_active = false
	_spirit_follow = null
	if (
		_wave_mat == null
		and not _main_waves.is_empty()
		and _main_waves[0] != null
		and _main_waves[0].material != null
	):
		_wave_mat = _main_waves[0].material
	if _bell_spirit_root != null:
		_bell_spirit_root.visible = false
	if _side_waves != null:
		_side_waves.stop()
		_side_waves.visible = false
	for i: int in range(MAX_WAVE_SLOTS):
		if i < _wave_states.size():
			_wave_states[i]["active"] = false
			_wave_states[i]["follow"] = null
			(_wave_states[i]["hit_enemy_ids"] as Dictionary).clear()
			(_wave_states[i]["cut_proj_ids"] as Dictionary).clear()
		if i < _wave_slots.size() and _wave_slots[i] != null:
			_wave_slots[i].visible = false
		if i < _main_waves.size() and _main_waves[i] != null:
			_main_waves[i].visible = false
		if i < _echo_waves.size() and _echo_waves[i] != null:
			_echo_waves[i].visible = false


func trigger_bell_wave(
	follow_target: Node2D,
	origin_pos: Vector2,
	level: int,
	awakened: bool,
	damage: float,
	is_crit: bool,
	max_radius: float,
	knockback: float
) -> void:
	var lvl: int = clampi(level, 1, 5)
	_start_bell_spirit(follow_target, origin_pos, lvl, awakened)

	if awakened:
		# Eternal Requiem Bell: 3 escalating chime waves (0.06s -> 0.24s -> 0.44s)
		for idx: int in range(3):
			_pending_strikes.append({
				"delay": AWAKENED_DELAYS[idx],
				"follow": follow_target,
				"fallback_pos": origin_pos,
				"damage": damage * AWAKENED_DMG_MULTS[idx],
				"is_crit": is_crit,
				"max_radius": max_radius * AWAKENED_RADII[idx],
				"duration": AWAKENED_DURATIONS[idx],
				"knockback": knockback * AWAKENED_KB_MULTS[idx],
				"tier_level": 7.0 if idx == 2 else 6.0,
				"is_awakened": true,
				"is_finale": idx == 2,
				"pulse_index": idx,
			})
	else:
		# Standard Lv.1..5 single chime after 0.065s anticipation lift
		var lvl_rad_mult: float = 1.0 + float(lvl - 1) * 0.055
		var wave_dur: float = 0.46 + float(lvl - 1) * 0.025
		_pending_strikes.append({
			"delay": 0.065,
			"follow": follow_target,
			"fallback_pos": origin_pos,
			"damage": damage,
			"is_crit": is_crit,
			"max_radius": max_radius * lvl_rad_mult,
			"duration": wave_dur,
			"knockback": knockback * (1.0 + float(lvl - 1) * 0.06),
			"tier_level": float(lvl),
			"is_awakened": false,
			"is_finale": false,
			"pulse_index": 0,
		})


func get_active_wave_count() -> int:
	var count: int = 0
	for st: Dictionary in _wave_states:
		if bool(st["active"]):
			count += 1
	return count


func get_pending_strike_count() -> int:
	return _pending_strikes.size()


func _physics_process(delta: float) -> void:
	_process_pending_strikes(delta)
	_process_active_waves(delta)
	_process_bell_spirit(delta)


func _start_bell_spirit(
	follow_target: Node2D, fallback_pos: Vector2, level: int, awakened: bool
) -> void:
	_spirit_active = true
	_spirit_follow = follow_target
	_spirit_fallback_pos = fallback_pos
	_spirit_elapsed = 0.0
	_spirit_level = level
	_spirit_awakened = awakened
	_spirit_dissolve_start = 0.82 if awakened else 0.54
	_spirit_total_sec = 1.08 if awakened else 0.78
	_spirit_swing_ang = 0.08
	_spirit_swing_vel = 0.0
	_spirit_flash = 0.40

	if _bell_spirit_root != null:
		_bell_spirit_root.visible = true
		var base_pos: Vector2 = (
			_spirit_follow.global_position
			if _spirit_follow != null and is_instance_valid(_spirit_follow)
			else _spirit_fallback_pos
		)
		_bell_spirit_root.global_position = Vector2(round(base_pos.x), round(base_pos.y))
		_bell_spirit_root.reset_physics_interpolation()

	var pivot_y: float = -82.0 if awakened else (-81.0 if level >= 5 else -80.0)
	if _bell_pivot != null:
		_bell_pivot.position = Vector2(0.0, pivot_y)
		_bell_pivot.scale = Vector2.ONE
		_bell_pivot.rotation = _spirit_swing_ang
	if _side_waves != null:
		_side_waves.stop()
		_side_waves.visible = false
		_side_waves.position = Vector2(0.0, pivot_y + 9.0)
		_side_waves.scale = Vector2.ONE
		_side_waves.modulate = Color.WHITE

	if _bell_sprite != null:
		if _bell_sprite.material != MAT_BELL_SPIRIT:
			_bell_sprite.material = MAT_BELL_SPIRIT
		_bell_sprite.play(&"idle")
		_bell_sprite.set_instance_shader_parameter(&"emerge_hide", 0.88)
		_bell_sprite.set_instance_shader_parameter(&"dissolve_progress", 0.0)
		_bell_sprite.set_instance_shader_parameter(&"flash_amount", 0.40)
		_bell_sprite.set_instance_shader_parameter(
			&"awakened_glow", 1.0 if awakened else (0.35 if level >= 5 else 0.0)
		)


func _process_pending_strikes(delta: float) -> void:
	if _pending_strikes.is_empty():
		return
	var remaining: Array[Dictionary] = []
	for strike: Dictionary in _pending_strikes:
		var rem_delay: float = float(strike["delay"]) - delta
		if rem_delay <= 0.0:
			_fire_strike(strike)
		else:
			strike["delay"] = rem_delay
			remaining.append(strike)
	_pending_strikes = remaining


func _fire_strike(strike: Dictionary) -> void:
	var follow_var: Variant = strike.get("follow")
	var follow_node: Node2D = (
		follow_var as Node2D
		if follow_var != null and is_instance_valid(follow_var)
		else null
	)
	var origin: Vector2 = (
		follow_node.global_position
		if follow_node != null
		else (strike["fallback_pos"] as Vector2)
	)
	var pulse_idx: int = int(strike["pulse_index"])
	var is_awakened: bool = bool(strike["is_awakened"])
	var is_finale: bool = bool(strike["is_finale"])
	var max_rad: float = float(strike["max_radius"])
	var tier_lvl: float = float(strike["tier_level"])

	# Play native 7-frame bell ringing animation + crisp lateral ((( bell ))) sound waves!
	var swing_sign: float = -1.0 if (pulse_idx % 2 == 0) else 1.0
	_spirit_swing_vel = swing_sign * (4.2 if is_finale else (3.6 if is_awakened else 3.0))
	_spirit_flash = 0.90 if is_finale else 0.72
	if _bell_sprite != null:
		_bell_sprite.stop()
		_bell_sprite.frame = 0
		_bell_sprite.play(&"ring")

	if _side_waves != null:
		_side_waves.visible = true
		_side_waves.modulate = Color.WHITE
		_side_waves.stop()
		_side_waves.play(&"awakened" if is_awakened else &"normal")
		_side_waves.frame = 0

	# Acquire next ring-buffered wave slot (zero allocation)
	var slot_idx: int = _next_slot_idx
	_next_slot_idx = (_next_slot_idx + 1) % MAX_WAVE_SLOTS
	_seed_counter += 1

	var st: Dictionary = _wave_states[slot_idx]
	st["active"] = true
	st["follow"] = follow_node
	st["origin"] = origin
	st["elapsed"] = 0.0
	st["duration"] = float(strike["duration"])
	st["max_radius"] = max_rad
	st["prev_radius"] = 0.0
	st["curr_radius"] = compute_wave_radius(0.0, max_rad)
	st["damage"] = float(strike["damage"])
	st["is_crit"] = bool(strike["is_crit"])
	st["knockback"] = float(strike["knockback"])
	st["tier_level"] = tier_lvl
	st["is_awakened"] = is_awakened
	st["is_finale"] = is_finale
	st["seed_phase"] = float(_seed_counter) * 0.785398
	(st["hit_enemy_ids"] as Dictionary).clear()
	(st["cut_proj_ids"] as Dictionary).clear()

	var slot_node: Node2D = _wave_slots[slot_idx]
	var main_rect: ColorRect = _main_waves[slot_idx]
	var echo_rect: ColorRect = _echo_waves[slot_idx]
	var half_side: float = ceilf(max_rad * 1.10)

	slot_node.global_position = Vector2(round(origin.x), round(origin.y))
	slot_node.visible = true
	slot_node.reset_physics_interpolation()

	if _wave_mat != null:
		if main_rect.material != _wave_mat:
			main_rect.material = _wave_mat
		if echo_rect.material != _wave_mat:
			echo_rect.material = _wave_mat
	main_rect.offset_left = -half_side
	main_rect.offset_top = -half_side
	main_rect.offset_right = half_side
	main_rect.offset_bottom = half_side
	main_rect.visible = true
	main_rect.color = _pack_wave_color(0.0, tier_lvl, false, float(st["seed_phase"]), max_rad)

	echo_rect.offset_left = -half_side
	echo_rect.offset_top = -half_side
	echo_rect.offset_right = half_side
	echo_rect.offset_bottom = half_side
	echo_rect.visible = false
	echo_rect.color = _pack_wave_color(
		0.0, tier_lvl, true, float(st["seed_phase"]) + 0.35, max_rad * 0.94
	)

	bell_chime_pulsed.emit(origin, pulse_idx, is_awakened, is_finale)


func _process_active_waves(delta: float) -> void:
	var enemies_cache: Array[Node] = []
	var enemies_queried: bool = false

	for i: int in range(MAX_WAVE_SLOTS):
		var st: Dictionary = _wave_states[i]
		if not bool(st["active"]):
			continue

		var elapsed: float = float(st["elapsed"]) + delta
		st["elapsed"] = elapsed
		var main_dur: float = maxf(float(st["duration"]), 0.08)
		var max_rad: float = float(st["max_radius"])
		var main_p: float = clampf(elapsed / main_dur, 0.0, 1.0)

		var main_rect: ColorRect = _main_waves[i]
		var echo_rect: ColorRect = _echo_waves[i]
		var slot_node: Node2D = _wave_slots[i]

		var follow_var: Variant = st.get("follow")
		if follow_var != null and is_instance_valid(follow_var):
			var follow_node: Node2D = follow_var as Node2D
			if follow_node != null:
				var live_origin: Vector2 = follow_node.global_position
				st["origin"] = live_origin
				slot_node.global_position = live_origin

		if elapsed <= main_dur + 0.02:
			var prev_r: float = float(st["curr_radius"])
			var curr_r: float = compute_wave_radius(main_p, max_rad)
			st["prev_radius"] = prev_r
			st["curr_radius"] = curr_r
			main_rect.visible = true
			main_rect.color = _pack_wave_color(
				main_p, float(st["tier_level"]), false, float(st["seed_phase"]), max_rad
			)

			if _spatial_grid == null and not enemies_queried:
				enemies_cache = get_tree().get_nodes_in_group("enemies")
				enemies_queried = true
			_sweep_wave_hits(st, prev_r, curr_r, enemies_cache)
		else:
			main_rect.visible = false

		# Staggered secondary Echo arc ring (starts after ECHO_DELAY_SEC)
		var echo_t: float = elapsed - ECHO_DELAY_SEC
		if echo_t >= 0.0 and echo_t <= ECHO_DURATION_SEC:
			var echo_p: float = clampf(echo_t / ECHO_DURATION_SEC, 0.0, 1.0)
			if _wave_mat != null and echo_rect.material != _wave_mat:
				echo_rect.material = _wave_mat
			echo_rect.visible = true
			echo_rect.color = _pack_wave_color(
				echo_p, float(st["tier_level"]), true, float(st["seed_phase"]) + 0.35, max_rad * 0.94
			)
		else:
			echo_rect.visible = false

		if elapsed >= maxf(main_dur, ECHO_DELAY_SEC + ECHO_DURATION_SEC):
			st["active"] = false
			st["follow"] = null
			slot_node.visible = false
			main_rect.visible = false
			echo_rect.visible = false


func _sweep_wave_hits(
	st: Dictionary,
	prev_r: float,
	curr_r: float,
	enemies_cache: Array[Node]
) -> void:
	var origin: Vector2 = st["origin"] as Vector2
	var hit_ids: Dictionary = st["hit_enemy_ids"] as Dictionary
	var cut_ids: Dictionary = st["cut_proj_ids"] as Dictionary
	var inner_bound: float = maxf(0.0, prev_r - SWEEP_BAND_BACK_PX)
	var dmg: float = float(st["damage"])
	var is_crit: bool = bool(st["is_crit"])
	var kb_mag: float = float(st["knockback"])
	var is_awakened: bool = bool(st["is_awakened"])

	# 1) Synchronized wave-crest enemy sweep (uses universal 2.5D ground footprint contract)
	if _spatial_grid != null:
		_spatial_grid.query_wave_ring_ground(
			origin, inner_bound, curr_r, 4.0, PERSPECTIVE_Y, _grid_scratch
		)
	else:
		_grid_scratch.clear()
		for node: Node in enemies_cache:
			if node is EnemyBase:
				var e_fb: EnemyBase = node as EnemyBase
				if is_instance_valid(e_fb) and e_fb.visible and e_fb.enemy_data != null:
					if e_fb.is_in_ground_wave_ring(origin, inner_bound, curr_r, 4.0, PERSPECTIVE_Y):
						_grid_scratch.append(e_fb)

	var cand_idx: int = _grid_scratch.size() - 1
	while cand_idx >= 0:
		if cand_idx >= _grid_scratch.size():
			cand_idx = _grid_scratch.size() - 1
			continue
		var enemy: EnemyBase = _grid_scratch[cand_idx]
		cand_idx -= 1
		if not is_instance_valid(enemy) or not enemy.visible or enemy.enemy_data == null:
			continue
		var eid: int = enemy.get_instance_id()
		if hit_ids.has(eid):
			continue
		hit_ids[eid] = true
		var push_dir: Vector2 = enemy.get_ground_global_position() - origin
		if push_dir.length_squared() < 0.01:
			push_dir = Vector2.RIGHT
		else:
			push_dir = push_dir.normalized()
		var apply_vuln: bool = is_awakened and enemy.enemy_data.tier >= EnemyData.Tier.ELITE
		wave_hit_requested.emit(enemy, dmg, is_crit, push_dir * kb_mag, origin, apply_vuln)

	# 2) Synchronized wave-crest enemy cuttable projectile slicing (zero array .duplicate()
	# allocation!)
	if _has_projectiles_ref:
		var p_idx: int = _projectiles_ref.size() - 1
		while p_idx >= 0:
			if p_idx >= _projectiles_ref.size():
				p_idx = _projectiles_ref.size() - 1
				continue
			var proj_r: CombatProjectile = _projectiles_ref[p_idx]
			p_idx -= 1
			if (
				proj_r == null
				or not is_instance_valid(proj_r)
				or not proj_r.visible
				or not proj_r.is_enemy
				or not proj_r.cuttable
			):
				continue
			var pid_r: int = proj_r.get_instance_id()
			if cut_ids.has(pid_r):
				continue
			var p_pos_r: Vector2 = proj_r.global_position
			var p_dist_r: float = compute_elliptical_distance(origin, p_pos_r)
			if p_dist_r <= curr_r + ORB_SWEEP_PAD_PX and p_dist_r >= inner_bound - ORB_SWEEP_PAD_PX:
				cut_ids[pid_r] = true
				var out_dir_r: Vector2 = p_pos_r - origin
				out_dir_r = out_dir_r.normalized() if out_dir_r.length_squared() > 0.01 else Vector2.RIGHT
				enemy_orb_cut.emit(proj_r, p_pos_r, out_dir_r)
	else:
		for p_var: Variant in get_tree().get_nodes_in_group("projectiles"):
			if not is_instance_valid(p_var) or not (p_var is CombatProjectile):
				continue
			var proj: CombatProjectile = p_var as CombatProjectile
			if not proj.visible or not proj.is_enemy or not proj.cuttable:
				continue
			var pid: int = proj.get_instance_id()
			if cut_ids.has(pid):
				continue
			var p_pos: Vector2 = proj.global_position
			var p_dist: float = compute_elliptical_distance(origin, p_pos)
			if p_dist <= curr_r + ORB_SWEEP_PAD_PX and p_dist >= inner_bound - ORB_SWEEP_PAD_PX:
				cut_ids[pid] = true
				var out_dir: Vector2 = (p_pos - origin)
				out_dir = out_dir.normalized() if out_dir.length_squared() > 0.01 else Vector2.RIGHT
				enemy_orb_cut.emit(proj, p_pos, out_dir)


func _process_bell_spirit(delta: float) -> void:
	if not _spirit_active:
		return

	_spirit_elapsed += delta
	if _bell_spirit_root != null:
		var anchor: Vector2 = (
			_spirit_follow.global_position
			if _spirit_follow != null and is_instance_valid(_spirit_follow)
			else _spirit_fallback_pos
		)
		var float_bob: float = sin(_spirit_elapsed * 9.5) * 1.5
		_bell_spirit_root.global_position = Vector2(anchor.x, anchor.y + float_bob)

	# Spring-damped pendulum physics for authentic bell ring swing (kept compact inside ((( )))
	# brackets)
	var spring_acc: float = -185.0 * _spirit_swing_ang - 11.5 * _spirit_swing_vel
	_spirit_swing_vel += spring_acc * delta
	_spirit_swing_ang = clampf(_spirit_swing_ang + _spirit_swing_vel * delta, -0.20, 0.20)
	if _bell_pivot != null:
		_bell_pivot.rotation = _spirit_swing_ang

	# Materialization (0..0.065s) -> Active -> Starlight Dissolve
	# (_spirit_dissolve_start.._spirit_total_sec)
	var emerge_r: float = clampf(_spirit_elapsed / 0.065, 0.12, 1.0)
	var dissolve_p: float = 0.0
	if _spirit_elapsed > _spirit_dissolve_start:
		dissolve_p = clampf(
			(_spirit_elapsed - _spirit_dissolve_start) / maxf(
				_spirit_total_sec - _spirit_dissolve_start, 0.08
			),
			0.0,
			1.0
		)
	_spirit_flash = maxf(0.0, _spirit_flash - delta * 4.4)

	if _bell_sprite != null:
		_bell_sprite.set_instance_shader_parameter(&"emerge_hide", 1.0 - emerge_r)
		_bell_sprite.set_instance_shader_parameter(&"dissolve_progress", dissolve_p)
		_bell_sprite.set_instance_shader_parameter(&"flash_amount", _spirit_flash)
	if _side_waves != null and _side_waves.visible:
		_side_waves.modulate.a = 1.0 - dissolve_p

	if _spirit_elapsed >= _spirit_total_sec:
		_spirit_active = false
		if _bell_spirit_root != null:
			_bell_spirit_root.visible = false
		if _side_waves != null:
			_side_waves.stop()
			_side_waves.visible = false


func _on_side_waves_finished() -> void:
	if _side_waves != null:
		_side_waves.visible = false
