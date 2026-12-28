class_name ThunderSpireField
extends Node2D
## Scene-First W05 Thunder Spire (落雷星针) / Awakened Sky Thunder Prison (★ 天穹雷狱) controller.
## 100% Scene-First & 1:1 world-pixel shaders (ZERO GDScript _draw(), ZERO runtime node creation):
## - Normal (Lv.1..5): 0.62 shattered fractal ground shock-ring (z=-2) + upward spire discharge
## whips (z=+4)
## - Awakened (★ 天穹雷狱): dual-layer seamless 3D volumetric golden electric hemisphere (z=-2 back /
## z=+4 front)
##   on slam & overload finale, plus 0.55s pre-finale centripetal electric pull + tether chains (2B)
## - Full-height additive sky-to-ground thunderbolt (760px, ZERO mid-air cutoff, fires right at
## impact)
## - Persistent 1:1 pixel fractal ground zone (z=-3) with periodic ticks & silhouette-clipped armor
## lightning

signal thunder_hit_requested(
	enemy: EnemyBase,
	damage: float,
	is_crit: bool,
	knockback: Vector2,
	origin: Vector2,
	apply_paralysis: bool,
	is_slam: bool
)
signal thunder_slammed(world_pos: Vector2, is_awakened: bool, is_finale: bool)
signal thunder_pull_requested(enemy: EnemyBase, center: Vector2)

const WEAPON_ID: StringName = &"w05_thunder_spire"
const MAX_SPIRE_SLOTS: int = 14
const MAX_ZAP_SLOTS: int = 12
const MAX_TETHER_SLOTS: int = 16
const PERSPECTIVE_Y: float = 0.62
const DROP_SLAM_SEC: float = 0.085
const UNFOLD_END_SEC: float = 0.205
const STRIKE_DUR_SEC: float = 0.30
const BURST_DUR_SEC: float = 0.58
const DROP_START_Y: float = -165.0

const MAT_THUNDER_ZONE: ShaderMaterial = preload("res://assets/shaders/mat_thunder_zone_field.tres")
const MAT_THUNDER_BURST: ShaderMaterial = preload("res://assets/shaders/mat_thunder_burst_fx.tres")
const MAT_THUNDER_STRIKE: ShaderMaterial = preload(
	"res://assets/shaders/mat_thunder_sky_strike.tres"
)
const PARAM_SLOT_A: StringName = &"slot_params_a"
const PARAM_SLOT_B: StringName = &"slot_params_b"

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _spatial_grid: SpatialGrid = null
var _grid_scratch: Array[EnemyBase] = []
var _pending_drops: Array[Dictionary] = []
var _spire_states: Array[Dictionary] = []
var _enemy_tick_icd: Dictionary = {}
var _pull_best_by_eid: Dictionary = {}
var _tether_pts_buf: PackedVector2Array = PackedVector2Array()
var _zone_params_a: Array[Vector4] = []
var _zone_params_b: Array[Vector4] = []
var _burst_params_a: Array[Vector4] = []
var _burst_params_b: Array[Vector4] = []
var _strike_params_a: Array[Vector4] = []
var _zone_params_dirty: bool = false
var _burst_params_dirty: bool = false
var _strike_params_dirty: bool = false
var _next_zap_idx: int = 0
var _last_drop_sfx_msec: int = -1000
var _last_zap_sfx_msec: int = -1000
var _last_pull_sfx_msec: int = -1000
var _tether_clock: float = 0.0
var _pull_step_counter: int = 0

var _spire_nodes: Array[Dictionary] = []
var _zap_nodes: Array[AnimatedSprite2D] = []
var _tether_nodes: Array[Line2D] = []

@onready var _spire_pool: Node2D = $SpirePool
@onready var _zap_pool: Node2D = $ZapPool
@onready var _tether_pool: Node2D = $PullTetherPool


func _ready() -> void:
	_rng.seed = 5058821
	_bind_pools()
	reset_field()


func _bind_pools() -> void:
	_spire_nodes.clear()
	_spire_states.clear()
	_zone_params_a.resize(MAX_SPIRE_SLOTS)
	_zone_params_b.resize(MAX_SPIRE_SLOTS)
	_burst_params_a.resize(MAX_SPIRE_SLOTS)
	_burst_params_b.resize(MAX_SPIRE_SLOTS)
	_strike_params_a.resize(MAX_SPIRE_SLOTS)
	for s_i: int in range(MAX_SPIRE_SLOTS):
		_zone_params_a[s_i] = Vector4.ZERO
		_zone_params_b[s_i] = Vector4.ZERO
		_burst_params_a[s_i] = Vector4.ZERO
		_burst_params_b[s_i] = Vector4.ZERO
		_strike_params_a[s_i] = Vector4.ZERO
	_tether_pts_buf.resize(5)
	if _spire_pool != null:
		for i: int in range(MAX_SPIRE_SLOTS):
			var root_n: Node2D = _spire_pool.get_node_or_null("Spire%d" % i) as Node2D
			if root_n == null:
				continue
			var zone_a: ColorRect = root_n.get_node("ZoneAnim") as ColorRect
			var burst_back: ColorRect = root_n.get_node("BurstBack") as ColorRect
			var shadow_s: Sprite2D = root_n.get_node("ShadowSprite") as Sprite2D
			var coil_a: AnimatedSprite2D = root_n.get_node("CoilAnim") as AnimatedSprite2D
			var burst_front: ColorRect = root_n.get_node("BurstFront") as ColorRect
			var strike_r: ColorRect = root_n.get_node("StrikeRect") as ColorRect
			zone_a.material = MAT_THUNDER_ZONE
			zone_a.color = Color8(i, 0, 0, 255)
			burst_back.material = MAT_THUNDER_BURST
			burst_back.color = Color8(i, 0, 0, 255)
			burst_front.material = MAT_THUNDER_BURST
			burst_front.color = Color8(i, 1, 0, 255)
			strike_r.material = MAT_THUNDER_STRIKE
			strike_r.color = Color8(i, 0, 0, 255)
			_spire_nodes.append({
				"root": root_n,
				"zone": zone_a,
				"burst_back": burst_back,
				"shadow": shadow_s,
				"coil": coil_a,
				"burst_front": burst_front,
				"strike": strike_r,
			})
			_spire_states.append({
				"active": false,
				"pos": Vector2.ZERO,
				"radius": 78.0,
				"duration": 2.60,
				"damage": 18.0,
				"is_crit": false,
				"knockback": 0.0,
				"awakened": false,
				"elapsed": 0.0,
				"slammed": false,
				"finale_done": false,
				"finale_hold": 0.0,
				"strike_elapsed": -1.0,
				"burst_elapsed": -1.0,
				"pull_sfx_played": false,
				"tick_interval": 0.42,
				"next_tick": 0.54,
				"flash_alpha": 0.0,
				"seed_phase": float(i) * 1.618,
			})

	_zap_nodes.clear()
	if _zap_pool != null:
		for i: int in range(MAX_ZAP_SLOTS):
			var z: AnimatedSprite2D = _zap_pool.get_node_or_null("Zap%d" % i) as AnimatedSprite2D
			if z == null:
				continue
			if not z.animation_finished.is_connected(_on_one_shot_finished.bind(z)):
				z.animation_finished.connect(_on_one_shot_finished.bind(z))
			_zap_nodes.append(z)

	_tether_nodes.clear()
	if _tether_pool != null:
		for i: int in range(MAX_TETHER_SLOTS):
			var ln: Line2D = _tether_pool.get_node_or_null("Tether%d" % i) as Line2D
			if ln == null:
				continue
			_tether_nodes.append(ln)


func _on_one_shot_finished(anim_node: AnimatedSprite2D) -> void:
	if is_instance_valid(anim_node):
		anim_node.visible = false


func _clear_all_tethers() -> void:
	for ln: Line2D in _tether_nodes:
		ln.clear_points()
		ln.visible = false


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
	_pending_drops.clear()
	_enemy_tick_icd.clear()
	_pull_best_by_eid.clear()
	_tether_clock = 0.0
	for i: int in range(_spire_states.size()):
		_spire_states[i]["active"] = false
		_spire_states[i]["finale_hold"] = 0.0
		_spire_states[i]["strike_elapsed"] = -1.0
		_spire_states[i]["burst_elapsed"] = -1.0
		_spire_states[i]["pull_sfx_played"] = false
		if i < MAX_SPIRE_SLOTS:
			_zone_params_a[i] = Vector4.ZERO
			_zone_params_b[i] = Vector4.ZERO
			_burst_params_a[i] = Vector4.ZERO
			_burst_params_b[i] = Vector4.ZERO
			_strike_params_a[i] = Vector4.ZERO
		if i < _spire_nodes.size():
			var n: Dictionary = _spire_nodes[i]
			(n["root"] as Node2D).visible = false
			var zn: ColorRect = n["zone"] as ColorRect
			var bb: ColorRect = n["burst_back"] as ColorRect
			var bf: ColorRect = n["burst_front"] as ColorRect
			var sr: ColorRect = n["strike"] as ColorRect
			zn.visible = false
			bb.visible = false
			bf.visible = false
			(n["shadow"] as Sprite2D).visible = false
			(n["coil"] as AnimatedSprite2D).stop()
			(n["coil"] as AnimatedSprite2D).visible = false
			sr.visible = false
	_zone_params_dirty = true
	_burst_params_dirty = true
	_strike_params_dirty = true
	_flush_shader_params()
	for z: AnimatedSprite2D in _zap_nodes:
		z.stop()
		z.visible = false
	_clear_all_tethers()


func _flush_shader_params() -> void:
	if _zone_params_dirty:
		_zone_params_dirty = false
		MAT_THUNDER_ZONE.set_shader_parameter(PARAM_SLOT_A, _zone_params_a)
		MAT_THUNDER_ZONE.set_shader_parameter(PARAM_SLOT_B, _zone_params_b)
	if _burst_params_dirty:
		_burst_params_dirty = false
		MAT_THUNDER_BURST.set_shader_parameter(PARAM_SLOT_A, _burst_params_a)
		MAT_THUNDER_BURST.set_shader_parameter(PARAM_SLOT_B, _burst_params_b)
	if _strike_params_dirty:
		_strike_params_dirty = false
		MAT_THUNDER_STRIKE.set_shader_parameter(PARAM_SLOT_A, _strike_params_a)


func get_active_spire_count() -> int:
	var count: int = _pending_drops.size()
	for st: Dictionary in _spire_states:
		if bool(st["active"]) and float(st["finale_hold"]) <= 0.0:
			count += 1
	return count


func get_active_spire_positions(exclude_expiring_sec: float = 0.45) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	for item: Dictionary in _pending_drops:
		positions.append(item.get("target_pos", Vector2.ZERO) as Vector2)
	for st: Dictionary in _spire_states:
		if not bool(st["active"]) or float(st["finale_hold"]) > 0.0:
			continue
		var rem_sec: float = float(st["duration"]) - float(st["elapsed"])
		if rem_sec > exclude_expiring_sec:
			positions.append(st["pos"] as Vector2)
	return positions


func spawn_thunder_volley(drops: Array[Dictionary]) -> void:
	for entry: Dictionary in drops:
		var item: Dictionary = entry.duplicate()
		var delay_sec: float = float(item.get("delay", 0.0))
		if delay_sec <= 0.001:
			_launch_spire(item)
		else:
			_pending_drops.append(item)


func get_dynamic_lights() -> Array[Dictionary]:
	var lights: Array[Dictionary] = []
	for st: Dictionary in _spire_states:
		if not bool(st["active"]):
			continue
		var elapsed: float = float(st["elapsed"])
		var dur: float = float(st["duration"])
		var hold: float = float(st["finale_hold"])
		var is_awk: bool = bool(st["awakened"])
		var flash: float = float(st["flash_alpha"])
		var rad: float = float(st["radius"]) * (1.28 if is_awk else 1.18)
		var strength: float = 0.0
		if hold > 0.0:
			strength = 0.95 * clampf(hold / BURST_DUR_SEC, 0.0, 1.0)
		else:
			var rem: float = clampf(1.0 - elapsed / maxf(dur, 0.01), 0.0, 1.0)
			strength = (0.58 + 0.45 * flash) * minf(1.0, rem * 4.0)
		if strength > 0.05:
			lights.append({
				"position": st["pos"] as Vector2,
				"radius": rad,
				"strength": strength,
			})
	return lights


func _configure_burst_rects(
	slot_i: int,
	burst_back: ColorRect,
	burst_front: ColorRect,
	radius: float,
	is_dome: bool,
	seed_p: float
) -> void:
	var half_w: float = ceilf(radius + 26.0)
	var top_h: float = ceilf(radius + 14.0) if is_dome else maxf(
		ceilf(radius * PERSPECTIVE_Y + 18.0), 80.0
	)
	var bot_h: float = floorf(half_w * PERSPECTIVE_Y + 14.0)
	var dome_bit: int = 2 if is_dome else 0

	_burst_params_a[slot_i] = Vector4(radius, half_w, top_h, 0.01)
	_burst_params_b[slot_i] = Vector4(seed_p, 0.0, 0.0, 0.0)
	_burst_params_dirty = true

	for idx: int in range(2):
		var rect: ColorRect = burst_back if idx == 0 else burst_front
		if rect.material != MAT_THUNDER_BURST:
			rect.material = MAT_THUNDER_BURST
		rect.scale = Vector2.ONE
		rect.offset_left = -half_w
		rect.offset_right = half_w
		rect.offset_top = -top_h
		rect.offset_bottom = bot_h
		rect.color = Color8(slot_i, idx | dome_bit, 0, 255)
		rect.visible = true


func _update_burst_rects(
	slot_i: int,
	burst_back: ColorRect,
	burst_front: ColorRect,
	st: Dictionary,
	delta: float
) -> void:
	var b_el: float = float(st["burst_elapsed"])
	if b_el < 0.0:
		return
	b_el += delta
	st["burst_elapsed"] = b_el
	if b_el >= BURST_DUR_SEC:
		st["burst_elapsed"] = -1.0
		burst_back.visible = false
		burst_front.visible = false
	else:
		var prog: float = clampf(b_el / BURST_DUR_SEC, 0.01, 0.995)
		_burst_params_a[slot_i].w = prog
		_burst_params_dirty = true


func _update_strike_rect(slot_i: int, strike_r: ColorRect, st: Dictionary, delta: float) -> void:
	var s_el: float = float(st["strike_elapsed"])
	if s_el < 0.0:
		return
	s_el += delta
	st["strike_elapsed"] = s_el
	if s_el >= STRIKE_DUR_SEC:
		st["strike_elapsed"] = -1.0
		strike_r.visible = false
	else:
		_strike_params_a[slot_i].x = clampf(s_el / STRIKE_DUR_SEC, 0.01, 0.995)
		_strike_params_dirty = true


func _physics_process(delta: float) -> void:
	_tick_enemy_icd(delta)
	_tether_clock += delta
	_pull_step_counter += 1
	var is_dense_horde: bool = _spatial_grid != null and _spatial_grid.get_count() > 110
	var do_pull_step: bool = (not is_dense_horde) or ((_pull_step_counter % 3) == 1)
	if do_pull_step and not _pull_best_by_eid.is_empty():
		_pull_best_by_eid.clear()

	if not _pending_drops.is_empty():
		var idx: int = _pending_drops.size() - 1
		while idx >= 0:
			var item: Dictionary = _pending_drops[idx]
			var rem: float = float(item.get("delay", 0.0)) - delta
			item["delay"] = rem
			if rem <= 0.0:
				_pending_drops.remove_at(idx)
				_launch_spire(item)
			idx -= 1

	var live_zone_cnt: int = get_active_spire_count()
	var density_alpha_mult: float = clampf(1.0 - float(maxi(0, live_zone_cnt - 3)) * 0.08, 0.58, 1.0)

	for i: int in range(_spire_states.size()):
		var st: Dictionary = _spire_states[i]
		if not bool(st["active"]):
			continue
		var nodes: Dictionary = _spire_nodes[i]
		var root_n: Node2D = nodes["root"] as Node2D
		var zone_a: ColorRect = nodes["zone"] as ColorRect
		var burst_back: ColorRect = nodes["burst_back"] as ColorRect
		var shadow_s: Sprite2D = nodes["shadow"] as Sprite2D
		var coil_a: AnimatedSprite2D = nodes["coil"] as AnimatedSprite2D
		var burst_front: ColorRect = nodes["burst_front"] as ColorRect
		var strike_r: ColorRect = nodes["strike"] as ColorRect

		_update_strike_rect(i, strike_r, st, delta)
		_update_burst_rects(i, burst_back, burst_front, st, delta)

		# Post-expiration hold so awakened 3D golden dome overload finale finishes cleanly
		var hold: float = float(st["finale_hold"])
		if hold > 0.0:
			hold -= delta
			st["finale_hold"] = hold
			if hold <= 0.0:
				st["active"] = false
				root_n.visible = false
				zone_a.visible = false
				burst_back.visible = false
				burst_front.visible = false
				strike_r.visible = false
				coil_a.stop()
			continue

		var elapsed: float = float(st["elapsed"]) + delta
		st["elapsed"] = elapsed
		var dur: float = float(st["duration"])
		var is_awk: bool = bool(st["awakened"])
		var radius: float = float(st["radius"])
		var seed_p: float = float(st["seed_phase"])
		st["flash_alpha"] = maxf(0.0, float(st["flash_alpha"]) - delta * 3.8)

		# 1. Vertical spire drop kinematics (0.00 -> DROP_SLAM_SEC) with growing contact shadow
		if elapsed < DROP_SLAM_SEC:
			var dp: float = clampf(elapsed / DROP_SLAM_SEC, 0.0, 1.0)
			coil_a.position = Vector2(0.0, floor(lerpf(DROP_START_Y, 0.0, dp * dp)))
			var drop_alpha: float = clampf(0.28 + dp * 0.95, 0.0, 1.0)
			coil_a.modulate = (
				Color(1.12, 1.02, 0.80, drop_alpha) if is_awk else Color(1.0, 1.0, 1.0, drop_alpha)
			)
			shadow_s.visible = true
			var sh_s: float = lerpf(0.26, 0.72, dp)
			shadow_s.scale = Vector2(sh_s, sh_s)
			shadow_s.modulate = Color(1.0, 1.0, 1.0, lerpf(0.25, 0.85, dp))
			zone_a.visible = false
		else:
			coil_a.position = Vector2.ZERO
			shadow_s.scale = Vector2(0.72, 0.72)

		# 2. Impact slam right when the spire touches ground: full-height sky strike + A/B burst!
		if not bool(st["slammed"]) and elapsed >= DROP_SLAM_SEC:
			st["slammed"] = true
			st["flash_alpha"] = 1.0
			st["strike_elapsed"] = 0.0
			if strike_r.material != MAT_THUNDER_STRIKE:
				strike_r.material = MAT_THUNDER_STRIKE
			strike_r.scale = Vector2.ONE
			strike_r.color = Color8(i, 1 if is_awk else 0, 0, 255)
			_strike_params_a[i] = Vector4(0.01, seed_p, 0.0, 0.0)
			_strike_params_dirty = true
			strike_r.visible = true

			st["burst_elapsed"] = 0.0
			_configure_burst_rects(i, burst_back, burst_front, radius, is_awk, seed_p)

			var now_msec: int = Time.get_ticks_msec()
			if now_msec - _last_drop_sfx_msec >= 65:
				_last_drop_sfx_msec = now_msec
				AudioManager.play_sfx_named("thunder_drop", "SFX_Weapon", 0.07, -4.5 if is_awk else -6.0)
			_resolve_spire_slam(st)

		# 3. True 1:1 world-pixel persistent zone unfold & Awakened pre-finale collapse-pull (2B)
		if elapsed >= DROP_SLAM_SEC:
			zone_a.visible = true
			shadow_s.visible = true
			var unfold_p: float = clampf(
				(elapsed - DROP_SLAM_SEC) / maxf(UNFOLD_END_SEC - DROP_SLAM_SEC, 0.001), 0.0, 1.0
			)
			var ease_u: float = 1.0 - pow(1.0 - unfold_p, 3.0)
			var cur_u: float = lerpf(0.24, 1.0, ease_u)
			var rem_sec: float = maxf(0.0, dur - elapsed)
			var rem: float = clampf(rem_sec / maxf(dur, 0.01), 0.0, 1.0)
			var pull_p: float = 0.0
			if is_awk and rem_sec <= SkillBalance.THUNDER_AWAKENED_PULL_LEAD_SEC and rem_sec > 0.0:
				pull_p = clampf(
					1.0 - rem_sec / maxf(SkillBalance.THUNDER_AWAKENED_PULL_LEAD_SEC, 0.01), 0.0, 1.0
				)
			var fade: float = 1.0 if is_awk else minf(1.0, rem * 4.5)
			var pulse: float = 1.0 + 0.14 * float(st["flash_alpha"]) + 0.18 * pull_p
			var floor_alpha: float = fade * (0.90 if is_awk else 0.86) * density_alpha_mult
			zone_a.scale = Vector2.ONE
			_zone_params_a[i].w = cur_u
			_zone_params_b[i].x = maxf(float(st["flash_alpha"]), pull_p * 0.75)
			_zone_params_b[i].y = floor_alpha
			_zone_params_b[i].w = pull_p
			_zone_params_dirty = true
			shadow_s.modulate = Color(1.0, 1.0, 1.0, fade * 0.85)
			coil_a.modulate = Color(
				pulse * (1.10 if is_awk else 1.0),
				pulse * (1.02 if is_awk else 1.0),
				pulse * (0.84 if is_awk else 1.0),
				fade
			)

			# Awakened 2B pre-finale centripetal electric pull + golden tether chains
			if pull_p > 0.0:
				if not bool(st["pull_sfx_played"]):
					st["pull_sfx_played"] = true
					var pull_msec: int = Time.get_ticks_msec()
					if pull_msec - _last_pull_sfx_msec >= 180:
						_last_pull_sfx_msec = pull_msec
						AudioManager.play_sfx_named("thunder_field", "SFX_Weapon", 0.06, -7.5)
				if do_pull_step:
					_collect_awakened_pull_candidates(st, _pull_best_by_eid)

		# 4. Periodic electric ticks inside THIS standalone circle
		var tick_iv: float = float(st["tick_interval"])
		var next_tick: float = float(st["next_tick"])
		if bool(st["slammed"]) and elapsed < dur - 0.10 and elapsed >= next_tick:
			st["next_tick"] = next_tick + tick_iv
			st["flash_alpha"] = 0.80
			_resolve_spire_tick(st)

		# 5. Expiration (+ Awakened 3D Golden Hemisphere Overload Finale!)
		if elapsed >= dur:
			zone_a.visible = false
			shadow_s.visible = false
			coil_a.visible = false
			coil_a.stop()
			if is_awk and not bool(st["finale_done"]):
				st["finale_done"] = true
				st["finale_hold"] = BURST_DUR_SEC + 0.02
				st["burst_elapsed"] = 0.0
				_configure_burst_rects(i, burst_back, burst_front, radius * 1.04, true, seed_p + 3.14)
				var fin_msec: int = Time.get_ticks_msec()
				if fin_msec - _last_drop_sfx_msec >= 65:
					_last_drop_sfx_msec = fin_msec
					AudioManager.play_sfx_named("thunder_drop", "SFX_Weapon", 0.05, -3.5)
				_resolve_awakened_finale(st)
			else:
				st["active"] = false
				root_n.visible = false
				burst_back.visible = false
				burst_front.visible = false
				strike_r.visible = false

	_flush_shader_params()

	if do_pull_step:
		# Dispatch nearest-spire collapse pull & golden tether chains (zero slot-index overwrite!)
		var tether_used: int = 0
		var step_seed: float = floor(_tether_clock * 15.0)
		for eid_key: Variant in _pull_best_by_eid.keys():
			var rec: Dictionary = _pull_best_by_eid[eid_key] as Dictionary
			var enemy: EnemyBase = rec["enemy"] as EnemyBase
			var center: Vector2 = rec["center"] as Vector2
			if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
				continue
			thunder_pull_requested.emit(enemy, center)
			if tether_used < _tether_nodes.size() and not enemy.is_behavior_unstoppable():
				var ln: Line2D = _tether_nodes[tether_used]
				tether_used += 1
				_update_tether_line(
					ln,
					center + Vector2(0.0, -42.0),
					enemy.get_torso_global_position(),
					step_seed + float(tether_used) * 7.3
				)
		if not _pull_best_by_eid.is_empty():
			_pull_best_by_eid.clear()

		# Hide any unused static tether Line2Ds so they never smear across frames
		for ti: int in range(tether_used, _tether_nodes.size()):
			var unused_ln: Line2D = _tether_nodes[ti]
			if unused_ln.visible:
				unused_ln.clear_points()
				unused_ln.visible = false


func _collect_awakened_pull_candidates(
	st: Dictionary,
	best_by_eid: Dictionary
) -> void:
	var center: Vector2 = st["pos"] as Vector2
	var radius: float = float(st["radius"])
	var candidates: Array[EnemyBase] = _query_ellipse_enemies(center, radius, 6.0, false)
	for enemy: EnemyBase in candidates:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var eid: int = enemy.get_instance_id()
		var rel: Vector2 = enemy.get_ground_global_position() - center
		var edist_sq: float = Vector2(rel.x, rel.y / PERSPECTIVE_Y).length_squared()
		if not best_by_eid.has(eid) or edist_sq < float((best_by_eid[eid] as Dictionary)["dist_sq"]):
			best_by_eid[eid] = {"enemy": enemy, "center": center, "dist_sq": edist_sq}


func _update_tether_line(ln: Line2D, p0_global: Vector2, p1_global: Vector2, seed_v: float) -> void:
	var p0: Vector2 = ln.to_local(p0_global)
	var p1: Vector2 = ln.to_local(p1_global)
	var delta_v: Vector2 = p1 - p0
	var dist: float = delta_v.length()
	if dist < 4.0:
		ln.clear_points()
		ln.visible = false
		return
	var perp: Vector2 = Vector2(-delta_v.y, delta_v.x) / dist
	if _tether_pts_buf.size() != 5:
		_tether_pts_buf.resize(5)
	_tether_pts_buf[0] = p0
	_tether_pts_buf[4] = p1
	for k: int in range(1, 4):
		var u: float = float(k) / 4.0
		var h: float = sin(seed_v * 19.3 + float(k) * 41.7) * 43758.5453
		var jitter: float = ((h - floor(h)) - 0.5) * 11.0 * sin(u * PI)
		var pt: Vector2 = p0.lerp(p1, u) + perp * jitter
		_tether_pts_buf[k] = Vector2(floor(pt.x), floor(pt.y))
	ln.points = _tether_pts_buf
	ln.visible = true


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


func _pick_free_spire_slot() -> int:
	for i: int in range(_spire_states.size()):
		if not bool(_spire_states[i]["active"]):
			return i
	var oldest_idx: int = 0
	var best_progress: float = -1.0
	for i: int in range(_spire_states.size()):
		var st: Dictionary = _spire_states[i]
		var dur: float = maxf(0.1, float(st["duration"]))
		var prog: float = float(st["elapsed"]) / dur
		if float(st["finale_hold"]) > 0.0:
			prog += 2.0
		if prog > best_progress:
			best_progress = prog
			oldest_idx = i
	return oldest_idx


func _is_too_close_to_active_spire(pos: Vector2, min_sep: float) -> bool:
	for st: Dictionary in _spire_states:
		if not bool(st["active"]) or float(st["finale_hold"]) > 0.0:
			continue
		var rel: Vector2 = pos - (st["pos"] as Vector2)
		var edist: float = Vector2(rel.x, rel.y / PERSPECTIVE_Y).length()
		if edist < min_sep:
			return true
	return false


func _launch_spire(item: Dictionary) -> void:
	if _spire_states.is_empty():
		return
	var slot_i: int = _pick_free_spire_slot()
	var pos: Vector2 = item.get("target_pos", Vector2.ZERO) as Vector2
	var spire_r: float = float(item.get("radius", 78.0))
	var min_sep: float = spire_r * SkillBalance.THUNDER_ACTIVE_ZONE_SEP_MULT * 0.90
	var tgt_ref: Variant = item.get("target_enemy", null)
	if tgt_ref != null and is_instance_valid(tgt_ref) and tgt_ref is EnemyBase:
		var tgt: EnemyBase = tgt_ref as EnemyBase
		if tgt.visible and not tgt.is_amber_frozen():
			var live_pos: Vector2 = tgt.global_position + Vector2(0.0, 2.0)
			if not _is_too_close_to_active_spire(live_pos, min_sep):
				pos = live_pos
	pos = Vector2(floor(pos.x), floor(pos.y))

	var is_awk: bool = bool(item.get("awakened", false))
	var tick_iv: float = (
		SkillBalance.THUNDER_TICK_SEC_AWAKENED if is_awk else SkillBalance.THUNDER_TICK_SEC_NORMAL
	)
	var st: Dictionary = _spire_states[slot_i]
	st["active"] = true
	st["pos"] = pos
	st["radius"] = spire_r
	st["duration"] = float(item.get("duration", 2.60))
	st["damage"] = float(item.get("damage", 18.0))
	st["is_crit"] = bool(item.get("is_crit", false))
	st["knockback"] = float(item.get("knockback", 0.0))
	st["awakened"] = is_awk
	st["elapsed"] = 0.0
	st["slammed"] = false
	st["finale_done"] = false
	st["finale_hold"] = 0.0
	st["strike_elapsed"] = -1.0
	st["burst_elapsed"] = -1.0
	st["pull_sfx_played"] = false
	st["tick_interval"] = tick_iv
	st["next_tick"] = DROP_SLAM_SEC + tick_iv
	st["flash_alpha"] = 1.0

	var nodes: Dictionary = _spire_nodes[slot_i]
	var root_n: Node2D = nodes["root"] as Node2D
	var zone_a: ColorRect = nodes["zone"] as ColorRect
	var burst_back: ColorRect = nodes["burst_back"] as ColorRect
	var shadow_s: Sprite2D = nodes["shadow"] as Sprite2D
	var coil_a: AnimatedSprite2D = nodes["coil"] as AnimatedSprite2D
	var burst_front: ColorRect = nodes["burst_front"] as ColorRect
	var strike_r: ColorRect = nodes["strike"] as ColorRect

	root_n.global_position = pos
	root_n.visible = true
	root_n.reset_physics_interpolation()

	var half_w: float = ceilf(spire_r + 18.0)
	var half_h: float = ceilf(spire_r * PERSPECTIVE_Y + 14.0)
	var seed_p: float = _rng.randf_range(0.0, TAU)
	st["seed_phase"] = seed_p
	zone_a.visible = false
	if zone_a.material != MAT_THUNDER_ZONE:
		zone_a.material = MAT_THUNDER_ZONE
	zone_a.scale = Vector2.ONE
	zone_a.offset_left = -half_w
	zone_a.offset_top = -half_h
	zone_a.offset_right = half_w
	zone_a.offset_bottom = half_h
	zone_a.color = Color8(slot_i, 1 if is_awk else 0, 0, 255)
	_zone_params_a[slot_i] = Vector4(spire_r, half_w, half_h, 0.24)
	_zone_params_b[slot_i] = Vector4(1.0, 0.0, seed_p, 0.0)
	_zone_params_dirty = true
	_flush_shader_params()

	burst_back.visible = false
	burst_front.visible = false
	strike_r.visible = false

	shadow_s.visible = true
	shadow_s.scale = Vector2(0.26, 0.26)
	shadow_s.modulate = Color(1.0, 1.0, 1.0, 0.25)

	coil_a.visible = true
	coil_a.position = Vector2(0.0, DROP_START_Y)
	coil_a.scale = Vector2.ONE
	coil_a.modulate = Color(1.12, 1.02, 0.80, 0.28) if is_awk else Color(1.0, 1.0, 1.0, 0.28)
	coil_a.frame = _rng.randi_range(0, 8)
	coil_a.play(&"coil")


func _spawn_zap_hit(world_pos: Vector2, is_awk: bool) -> void:
	if _zap_nodes.is_empty():
		return
	var z: AnimatedSprite2D = _zap_nodes[_next_zap_idx % _zap_nodes.size()]
	_next_zap_idx += 1
	z.global_position = Vector2(floor(world_pos.x), floor(world_pos.y))
	z.rotation = _rng.randf_range(-0.45, 0.45)
	z.flip_h = _rng.randf() < 0.5
	var s: float = 0.66 if is_awk else 0.54
	z.scale = Vector2(s, s)
	z.reset_physics_interpolation()
	z.modulate = Color(1.0, 0.94, 0.64, 1.0) if is_awk else Color(1.0, 0.96, 0.78, 0.95)
	z.visible = true
	z.frame = 0
	z.play(&"zap")


func _resolve_spire_slam(st: Dictionary) -> void:
	var center: Vector2 = st["pos"] as Vector2
	var radius: float = float(st["radius"])
	var dmg: float = float(st["damage"])
	var is_crit: bool = bool(st["is_crit"])
	var kb_mag: float = float(st["knockback"])
	var is_awk: bool = bool(st["awakened"])

	var enemies: Array[EnemyBase] = _query_ellipse_enemies(center, radius, 4.0, false).duplicate()
	var zaps_shown: int = 0
	var slam_budget: int = 56
	for enemy: EnemyBase in enemies:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var is_high_t: bool = enemy.enemy_data != null and enemy.enemy_data.tier >= EnemyData.Tier.ELITE
		if not is_high_t:
			if slam_budget <= 0:
				continue
			slam_budget -= 1
		var push_dir: Vector2 = enemy.get_ground_global_position() - center
		push_dir = push_dir.normalized() if push_dir.length_squared() > 1.0 else Vector2.RIGHT
		thunder_hit_requested.emit(enemy, dmg, is_crit, push_dir * kb_mag, center, true, true)
		if zaps_shown < 4 and is_instance_valid(enemy):
			zaps_shown += 1
			_spawn_zap_hit(enemy.get_torso_global_position(), is_awk)

	thunder_slammed.emit(center, is_awk, false)


func _resolve_spire_tick(st: Dictionary) -> void:
	var center: Vector2 = st["pos"] as Vector2
	var radius: float = float(st["radius"])
	var is_awk: bool = bool(st["awakened"])
	var tick_mult: float = (
		SkillBalance.THUNDER_TICK_DMG_MULT_AWAKENED
		if is_awk
		else SkillBalance.THUNDER_TICK_DMG_MULT_NORMAL
	)
	var tick_dmg: float = float(st["damage"]) * tick_mult

	var any_hit: bool = false
	var enemies: Array[EnemyBase] = _query_ellipse_enemies(center, radius, 2.0, false).duplicate()
	var tick_budget: int = 48
	for enemy: EnemyBase in enemies:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var eid: int = enemy.get_instance_id()
		if _enemy_tick_icd.has(eid):
			continue
		var is_high_t: bool = enemy.enemy_data != null and enemy.enemy_data.tier >= EnemyData.Tier.ELITE
		if not is_high_t:
			if tick_budget <= 0:
				continue
			tick_budget -= 1
		_enemy_tick_icd[eid] = SkillBalance.THUNDER_ENEMY_TICK_ICD_SEC
		any_hit = true
		thunder_hit_requested.emit(enemy, tick_dmg, false, Vector2.ZERO, center, true, false)

	if any_hit:
		var now_msec: int = Time.get_ticks_msec()
		if now_msec - _last_zap_sfx_msec >= 160:
			_last_zap_sfx_msec = now_msec
			AudioManager.play_sfx_named("thunder_field", "SFX_Weapon", 0.09, -10.0)


func _resolve_awakened_finale(st: Dictionary) -> void:
	var center: Vector2 = st["pos"] as Vector2
	var radius: float = float(st["radius"])
	var finale_dmg: float = float(st["damage"]) * SkillBalance.THUNDER_AWAKENED_FINALE_MULT
	var kb_mag: float = maxf(
		float(st["knockback"]) * 1.45, SkillBalance.THUNDER_AWAKENED_FINALE_KNOCKBACK
	)
	var enemies: Array[EnemyBase] = _query_ellipse_enemies(center, radius, 6.0, false).duplicate()
	var zaps_shown: int = 0
	for enemy: EnemyBase in enemies:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var push_dir: Vector2 = enemy.get_ground_global_position() - center
		push_dir = push_dir.normalized() if push_dir.length_squared() > 1.0 else Vector2.RIGHT
		thunder_hit_requested.emit(
			enemy, finale_dmg, bool(st["is_crit"]), push_dir * kb_mag, center, true, true
		)
		if zaps_shown < 4 and is_instance_valid(enemy):
			zaps_shown += 1
			_spawn_zap_hit(enemy.get_torso_global_position(), true)
	thunder_slammed.emit(center, true, true)
