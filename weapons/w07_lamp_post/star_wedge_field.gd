class_name StarWedgeField
extends Node2D
## Scene-First W07 Star-Wedge Ward Field controller (0 runtime node creation).
## Manages up to 6 floating spinning Star-Wedges, Y-sorted undulating middle-core energy beams
## with cross-hatch ground footprint shadow, closed-circuit racing Ignition Orb that escalates
## beams gold -> amber -> blazing solar-gold, and massive enclosed-polygon seal detonation.

signal wedge_hit_requested(
	hurtbox: HurtboxComponent, damage: float, is_crit: bool, knockback: Vector2, weapon_id: StringName,
	origin: Vector2
)
signal circuit_detonated(center_pos: Vector2, awakened: bool, poly_floor: PackedVector2Array)

const MAX_WEDGES_HARD: int = SkillBalance.WEDGE_MAX_HARD
const WEAPON_ID: StringName = &"w07_lamp_post"
const BEAM_TICK_INTERVAL: float = SkillBalance.WEDGE_BEAM_TICK_INTERVAL_SEC
const BEAM_HIT_WIDTH: float = 24.0
const SINGLE_WEDGE_RADIUS: float = 44.0
const MIN_WEDGE_SEPARATION: float = 88.0
const BEAM_SEGMENTS: int = 14
const DETONATION_HOLD_SEC: float = SkillBalance.WEDGE_DETONATION_HOLD_SEC
const IDLE_LIFETIME_SEC: float = SkillBalance.WEDGE_IDLE_LIFETIME_SEC
const MAX_STRIKE_SLOTS: int = 10
const STRIKE_DURATION_SEC: float = 0.56
const STRIKE_LANCE_HEIGHT: float = 112.0
const MAT_SPATIAL_VORTEX: ShaderMaterial = preload("res://assets/shaders/mat_spatial_vortex.tres")

# Deliberate 1.6x-1.85x tactical pacing scaled strictly by weapon level (Lv.1-5 + Awakened)
const LEVEL_MAX_WEDGES: Array[int] = SkillBalance.WEDGE_LEVEL_MAX_COUNT
const LEVEL_CIRCUIT_SEC: Array[float] = SkillBalance.WEDGE_LEVEL_CIRCUIT_SEC
const LEVEL_BEAM_MULT: Array[float] = SkillBalance.WEDGE_LEVEL_BEAM_MULT
const LEVEL_BURST_MULT: Array[float] = SkillBalance.WEDGE_LEVEL_BURST_MULT

const COL_GOLD_OUTER := Color(0.898, 0.549, 0.149, 0.90)
const COL_GOLD_CORE := Color(1.0, 0.933, 0.569, 0.98)
const COL_ORANGE_OUTER := Color(0.961, 0.620, 0.145, 0.94)
const COL_DANGER_OUTER := Color(1.0, 0.745, 0.196, 0.96)
const COL_DANGER_CORE := Color(1.0, 0.955, 0.760, 1.0)
const COL_BURST_CORE := Color(1.0, 0.980, 0.900, 1.0)

var stage_ref: StageFieldBase = null
var _spatial_grid: SpatialGrid = null
var _player_stats: StatBlock = null
var _combat_rng: RandomNumberGenerator = null
var _grid_scratch: Array[EnemyBase] = []
var _active_wedges: Array[StarWedge] = []
var _ordered_wedges: Array[StarWedge] = []
var _current_level: int = 1
var _is_awakened: bool = false
var _base_attack_damage: float = 18.0
var _crit_chance_flag: bool = false
var _area_mult: float = 1.0

var _is_racing: bool = false
var _circuit_elapsed: float = 0.0
var _circuit_duration: float = 2.40
var _is_detonating: bool = false
var _detonation_elapsed: float = 0.0
var _beam_tick_timer: float = 0.0
var _phase_counter: int = 0
var _idle_lifetime: float = 0.0
var _anim_time: float = 0.0
var _detonation_strikes: Array[Dictionary] = []
var _overlays_hidden: bool = false
var _ready_wedges_buf: Array[StarWedge] = []
var _straight_poly_buf: PackedVector2Array = PackedVector2Array()
var _wavy_poly_buf: PackedVector2Array = PackedVector2Array()
var _beam_pts_buf_a: PackedVector2Array = PackedVector2Array()
var _shadow_pts_buf_a: PackedVector2Array = PackedVector2Array()
var _beam_pts_buf_b: PackedVector2Array = PackedVector2Array()
var _shadow_pts_buf_b: PackedVector2Array = PackedVector2Array()
var _concat_pts_buf: PackedVector2Array = PackedVector2Array()
var _strike_tether_buf: PackedVector2Array = PackedVector2Array()
var _strike_bolt_buf: PackedVector2Array = PackedVector2Array()

@onready var _zone_shadow: Polygon2D = $GroundZoneShadow
@onready var _ground_shadows: Array[Line2D] = [
	$GroundShadows/Shadow0 as Line2D,
	$GroundShadows/Shadow1 as Line2D,
	$GroundShadows/Shadow2 as Line2D,
	$GroundShadows/Shadow3 as Line2D,
	$GroundShadows/Shadow4 as Line2D,
	$GroundShadows/Shadow5 as Line2D,
]
@onready var _ground_casts: Array[Line2D] = [
	$GroundCasts/Cast0 as Line2D,
	$GroundCasts/Cast1 as Line2D,
	$GroundCasts/Cast2 as Line2D,
	$GroundCasts/Cast3 as Line2D,
	$GroundCasts/Cast4 as Line2D,
	$GroundCasts/Cast5 as Line2D,
]
@onready var _wedge_pool: Array[StarWedge] = [
	$WedgesLayer/Wedge0 as StarWedge,
	$WedgesLayer/Wedge1 as StarWedge,
	$WedgesLayer/Wedge2 as StarWedge,
	$WedgesLayer/Wedge3 as StarWedge,
	$WedgesLayer/Wedge4 as StarWedge,
	$WedgesLayer/Wedge5 as StarWedge,
]
@onready var _beam_slots: Array[Node2D] = [
	$BeamsLayer/BeamSlot0 as Node2D,
	$BeamsLayer/BeamSlot1 as Node2D,
	$BeamsLayer/BeamSlot2 as Node2D,
	$BeamsLayer/BeamSlot3 as Node2D,
	$BeamsLayer/BeamSlot4 as Node2D,
	$BeamsLayer/BeamSlot5 as Node2D,
]
@onready var _beam_outers: Array[Line2D] = [
	$BeamsLayer/BeamSlot0/Outer as Line2D,
	$BeamsLayer/BeamSlot1/Outer as Line2D,
	$BeamsLayer/BeamSlot2/Outer as Line2D,
	$BeamsLayer/BeamSlot3/Outer as Line2D,
	$BeamsLayer/BeamSlot4/Outer as Line2D,
	$BeamsLayer/BeamSlot5/Outer as Line2D,
]
@onready var _beam_cores: Array[Line2D] = [
	$BeamsLayer/BeamSlot0/Core as Line2D,
	$BeamsLayer/BeamSlot1/Core as Line2D,
	$BeamsLayer/BeamSlot2/Core as Line2D,
	$BeamsLayer/BeamSlot3/Core as Line2D,
	$BeamsLayer/BeamSlot4/Core as Line2D,
	$BeamsLayer/BeamSlot5/Core as Line2D,
]
@onready var _hot_split_slot: Node2D = $BeamsLayer/HotSplitSlot
@onready var _hot_split_outer: Line2D = $BeamsLayer/HotSplitSlot/Outer
@onready var _hot_split_core: Line2D = $BeamsLayer/HotSplitSlot/Core
@onready var _ignition_orb: Node2D = $DetonationLayer/IgnitionOrb
@onready var _orb_halo: Sprite2D = $DetonationLayer/IgnitionOrb/OrbHalo
@onready var _strike_slots: Array[Node2D] = [
	$DetonationLayer/DetonationStrikes/Strike0 as Node2D,
	$DetonationLayer/DetonationStrikes/Strike1 as Node2D,
	$DetonationLayer/DetonationStrikes/Strike2 as Node2D,
	$DetonationLayer/DetonationStrikes/Strike3 as Node2D,
	$DetonationLayer/DetonationStrikes/Strike4 as Node2D,
	$DetonationLayer/DetonationStrikes/Strike5 as Node2D,
	$DetonationLayer/DetonationStrikes/Strike6 as Node2D,
	$DetonationLayer/DetonationStrikes/Strike7 as Node2D,
	$DetonationLayer/DetonationStrikes/Strike8 as Node2D,
	$DetonationLayer/DetonationStrikes/Strike9 as Node2D,
]
var _strike_tether_outers: Array[Line2D] = []
var _strike_tether_cores: Array[Line2D] = []
var _strike_lance_outers: Array[Line2D] = []
var _strike_lance_cores: Array[Line2D] = []
var _strike_apex_stars: Array[Sprite2D] = []
var _strike_floor_flashes: Array[Sprite2D] = []
var _strike_bursts: Array[AnimatedSprite2D] = []


func _ready() -> void:
	for slot: Node2D in _strike_slots:
		_strike_tether_outers.append(slot.get_node("TetherOuter") as Line2D)
		_strike_tether_cores.append(slot.get_node("TetherCore") as Line2D)
		_strike_lance_outers.append(slot.get_node("LanceOuter") as Line2D)
		_strike_lance_cores.append(slot.get_node("LanceCore") as Line2D)
		_strike_apex_stars.append(slot.get_node("ApexStar") as Sprite2D)
		_strike_floor_flashes.append(slot.get_node("FloorFlash") as Sprite2D)
		var burst_sp: AnimatedSprite2D = slot.get_node("ImpactBurst") as AnimatedSprite2D
		_strike_bursts.append(burst_sp)
		if not burst_sp.animation_finished.is_connected(_on_strike_burst_finished):
			burst_sp.animation_finished.connect(_on_strike_burst_finished.bind(burst_sp))
	reset_field()


func _on_strike_burst_finished(burst_sp: AnimatedSprite2D) -> void:
	burst_sp.visible = false


func reset_field() -> void:
	_active_wedges.clear()
	_ordered_wedges.clear()
	_detonation_strikes.clear()
	_is_racing = false
	_is_detonating = false
	_circuit_elapsed = 0.0
	_detonation_elapsed = 0.0
	_beam_tick_timer = 0.0
	_idle_lifetime = 0.0
	for w: StarWedge in _wedge_pool:
		w.deactivate_immediate()
	_overlays_hidden = false
	_hide_all_overlay_visuals()


static func get_level_stats(level: int, awakened: bool) -> Dictionary:
	var idx: int = clampi(level - 1, 0, 4)
	if awakened:
		return {
			"max_wedges": SkillBalance.WEDGE_AWAKENED_MAX_COUNT,
			"circuit_sec": SkillBalance.WEDGE_AWAKENED_CIRCUIT_SEC,
			"beam_mult": SkillBalance.WEDGE_AWAKENED_BEAM_MULT,
			"burst_mult": SkillBalance.WEDGE_AWAKENED_BURST_MULT,
		}
	return {
		"max_wedges": LEVEL_MAX_WEDGES[idx],
		"circuit_sec": LEVEL_CIRCUIT_SEC[idx],
		"beam_mult": LEVEL_BEAM_MULT[idx],
		"burst_mult": LEVEL_BURST_MULT[idx],
	}


func summon_wedge(
	target_pos: Vector2,
	level: int,
	awakened: bool,
	base_attack_damage: float,
	is_crit: bool,
	area_mult: float = 1.0
) -> void:
	_current_level = clampi(level, 1, 5)
	_is_awakened = awakened
	_base_attack_damage = maxf(1.0, base_attack_damage)
	_crit_chance_flag = is_crit
	_area_mult = clampf(area_mult, 0.85, 2.2)

	var lstats: Dictionary = get_level_stats(_current_level, _is_awakened)
	var max_w: int = int(lstats["max_wedges"])
	_circuit_duration = float(lstats["circuit_sec"])

	if _is_detonating:
		_finish_detonation_and_clear()

	var alive: Array[StarWedge] = []
	for w: StarWedge in _active_wedges:
		if w.state != StarWedge.State.INACTIVE and w.state != StarWedge.State.DISSOLVING:
			alive.append(w)
	_active_wedges = alive

	var placed_pos: Vector2 = _find_separated_position(target_pos)
	var chosen: StarWedge = _acquire_wedge_slot(max_w)
	if chosen == null:
		return

	_phase_counter += 1
	chosen.spawn_at(placed_pos, float(_phase_counter) * 1.7)
	if not _active_wedges.has(chosen):
		_active_wedges.append(chosen)
	_idle_lifetime = 0.0
	_rebuild_ordered_polygon(chosen)

	if _ordered_wedges.size() >= 3:
		_is_racing = true
		_circuit_elapsed = 0.0
		_is_detonating = false


func get_dynamic_lights() -> Array[Dictionary]:
	var lights: Array[Dictionary] = []
	for w: StarWedge in _active_wedges:
		if w.visible and w.state != StarWedge.State.INACTIVE:
			lights.append({
				"position": w.get_core_global_position(),
				"radius": 96.0,
				"strength": 0.65,
			})
	return lights


func _physics_process(delta: float) -> void:
	_anim_time += delta
	if _active_wedges.is_empty():
		_hide_all_overlay_visuals()
		return

	_idle_lifetime += delta
	if not _is_racing and not _is_detonating and _idle_lifetime >= IDLE_LIFETIME_SEC:
		for w: StarWedge in _active_wedges:
			w.start_dissolve()
		_active_wedges.clear()
		_ordered_wedges.clear()
		_hide_all_overlay_visuals()
		return

	if _is_detonating:
		_detonation_elapsed += delta
		_update_detonation_visuals()
		if _detonation_elapsed >= DETONATION_HOLD_SEC:
			_finish_detonation_and_clear()
		return

	if _is_racing:
		var all_ready: bool = true
		for w: StarWedge in _ordered_wedges:
			if not w.is_ready_for_links():
				all_ready = false
				break
		if all_ready:
			_circuit_elapsed += delta
			if _circuit_elapsed >= _circuit_duration:
				_trigger_reseal_detonation()
				return

	_beam_tick_timer -= delta
	if _beam_tick_timer <= 0.0:
		_beam_tick_timer = BEAM_TICK_INTERVAL
		_apply_ongoing_beam_damage()

	_update_links_and_shadows()


func _find_separated_position(desired: Vector2) -> Vector2:
	var min_sep: float = MIN_WEDGE_SEPARATION * clampf(_area_mult, 0.9, 1.45)
	var candidate: Vector2 = desired
	if stage_ref != null:
		candidate = stage_ref.resolve_aoe_drop_position(candidate, 18.0, SINGLE_WEDGE_RADIUS * _area_mult)
	for attempt: int in range(8):
		var too_close: bool = false
		for w: StarWedge in _active_wedges:
			if candidate.distance_to(w.global_position) < min_sep:
				too_close = true
				break
		if not too_close:
			return candidate
		var ang: float = float(_phase_counter + attempt) * 1.18
		candidate = desired + Vector2(cos(ang), sin(ang) * 0.72) * (min_sep + float(attempt) * 16.0)
		if stage_ref != null:
			candidate = stage_ref.resolve_aoe_drop_position(
				candidate, 18.0, SINGLE_WEDGE_RADIUS * _area_mult
			)
	return candidate


func _acquire_wedge_slot(max_w: int) -> StarWedge:
	if _active_wedges.size() >= max_w and not _active_wedges.is_empty():
		var oldest: StarWedge = _active_wedges.pop_front() as StarWedge
		return oldest
	for w: StarWedge in _wedge_pool:
		if w.state == StarWedge.State.INACTIVE or w.state == StarWedge.State.DISSOLVING:
			return w
	return _wedge_pool[0]


func _rebuild_ordered_polygon(start_wedge: StarWedge) -> void:
	_ordered_wedges.clear()
	if _active_wedges.size() < 3:
		_ordered_wedges = _active_wedges.duplicate()
		return

	var centroid := Vector2.ZERO
	for w: StarWedge in _active_wedges:
		centroid += w.global_position
	centroid /= float(_active_wedges.size())

	var sorted_list: Array[StarWedge] = _active_wedges.duplicate()
	sorted_list.sort_custom(func(a: StarWedge, b: StarWedge) -> bool:
		return (a.global_position - centroid).angle() < (b.global_position - centroid).angle()
	)

	var start_idx: int = sorted_list.find(start_wedge)
	if start_idx > 0:
		for i: int in range(sorted_list.size()):
			_ordered_wedges.append(sorted_list[(start_idx + i) % sorted_list.size()])
	else:
		_ordered_wedges = sorted_list


func _apply_ongoing_beam_damage() -> void:
	var ready_wedges: Array[StarWedge] = []
	for w: StarWedge in _ordered_wedges:
		if w.is_ready_for_links():
			ready_wedges.append(w)
	if ready_wedges.is_empty():
		return

	var lstats: Dictionary = get_level_stats(_current_level, _is_awakened)
	var beam_dmg: float = _base_attack_damage * float(lstats["beam_mult"])
	var enemies: Array[EnemyBase] = _collect_wedge_candidates()

	if ready_wedges.size() == 1:
		var floor_origin: Vector2 = ready_wedges[0].get_floor_global_position()
		var core_origin: Vector2 = ready_wedges[0].get_core_global_position()
		for enemy: EnemyBase in enemies:
			if not is_instance_valid(enemy) or not enemy.visible:
				continue
			var hb: HurtboxComponent = enemy.get_hurtbox()
			if hb == null:
				continue
			var torso_pos: Vector2 = enemy.get_torso_global_position()
			var hurt_r: float = enemy.enemy_data.hurtbox_radius if enemy.enemy_data != null else 18.0
			var hit_ground: bool = enemy.is_within_ground_ellipse(
				floor_origin, SINGLE_WEDGE_RADIUS * _area_mult, 4.0
			)
			var hit_torso: bool = torso_pos.distance_to(
				core_origin
			) <= SINGLE_WEDGE_RADIUS * _area_mult + hurt_r * 0.5
			if hit_ground or hit_torso:
				wedge_hit_requested.emit(hb, beam_dmg, false, Vector2.ZERO, WEAPON_ID, core_origin)
		return

	var edge_count: int = 1 if ready_wedges.size() == 2 else ready_wedges.size()
	var hit_ids: Dictionary = {}
	for e_idx: int in range(edge_count):
		var fa: Vector2 = ready_wedges[e_idx].get_floor_global_position()
		var fb: Vector2 = ready_wedges[(e_idx + 1) % ready_wedges.size()].get_floor_global_position()
		var ca: Vector2 = ready_wedges[e_idx].get_core_global_position()
		var cb: Vector2 = ready_wedges[(e_idx + 1) % ready_wedges.size()].get_core_global_position()
		for enemy: EnemyBase in enemies:
			if not is_instance_valid(enemy) or not enemy.visible or hit_ids.has(enemy.get_instance_id()):
				continue
			var hb: HurtboxComponent = enemy.get_hurtbox()
			if hb == null:
				continue
			var foot_pos: Vector2 = enemy.get_ground_global_position()
			var foot_r: float = enemy.get_ground_footprint_radius()
			var torso_pos: Vector2 = enemy.get_torso_global_position()
			var hurt_r: float = enemy.enemy_data.hurtbox_radius if enemy.enemy_data != null else 18.0
			var closest_floor: Vector2 = Geometry2D.get_closest_point_to_segment(foot_pos, fa, fb)
			var closest_core: Vector2 = Geometry2D.get_closest_point_to_segment(torso_pos, ca, cb)
			if (
				foot_pos.distance_to(closest_floor) <= BEAM_HIT_WIDTH + foot_r * 0.65
				or torso_pos.distance_to(closest_core) <= BEAM_HIT_WIDTH + hurt_r * 0.45
			):
				hit_ids[enemy.get_instance_id()] = true
				wedge_hit_requested.emit(hb, beam_dmg, false, Vector2.ZERO, WEAPON_ID, closest_core)


func bind_spatial_grid(grid: SpatialGrid) -> void:
	_spatial_grid = grid


func bind_combat_context(stats: StatBlock, combat_rng: RandomNumberGenerator) -> void:
	_player_stats = stats
	_combat_rng = combat_rng


func _roll_detonation_damage(burst_mult: float) -> Dictionary:
	if _player_stats != null:
		return _player_stats.compute_hit_damage(burst_mult, _combat_rng)
	var raw_dmg: float = _base_attack_damage * burst_mult
	if _crit_chance_flag:
		return {
			"damage": maxf(1.0, round(raw_dmg * PlayerBalance.BASE_CRIT_DAMAGE)),
			"is_crit": true,
		}
	return {
		"damage": maxf(1.0, round(raw_dmg)),
		"is_crit": false,
	}


func _collect_wedge_candidates() -> Array[EnemyBase]:
	if _spatial_grid != null and not _ordered_wedges.is_empty():
		var min_p: Vector2 = _ordered_wedges[0].get_floor_global_position()
		var max_p: Vector2 = min_p
		for w: StarWedge in _ordered_wedges:
			var fp: Vector2 = w.get_floor_global_position()
			min_p.x = minf(min_p.x, fp.x)
			min_p.y = minf(min_p.y, fp.y)
			max_p.x = maxf(max_p.x, fp.x)
			max_p.y = maxf(max_p.y, fp.y)
		var pad: float = SINGLE_WEDGE_RADIUS * _area_mult + 48.0
		var box := Rect2(min_p - Vector2(pad, pad), (max_p - min_p) + Vector2(pad * 2.0, pad * 2.0))
		_spatial_grid.query_aabb(box, _grid_scratch)
		return _grid_scratch.duplicate()
	var out: Array[EnemyBase] = []
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase and (node as EnemyBase).visible:
			out.append(node as EnemyBase)
	return out


func _trigger_reseal_detonation() -> void:
	_is_racing = false
	_is_detonating = true
	_detonation_elapsed = 0.0
	_ignition_orb.visible = false

	var poly_floor := PackedVector2Array()
	var poly_core := PackedVector2Array()
	var centroid := Vector2.ZERO
	var core_centroid := Vector2.ZERO
	for w: StarWedge in _ordered_wedges:
		poly_floor.append(w.get_floor_global_position())
		poly_core.append(w.get_core_global_position())
		centroid += w.get_floor_global_position()
		core_centroid += w.get_core_global_position()
		w.pulse_detonation_flash()
	if not _ordered_wedges.is_empty():
		centroid /= float(_ordered_wedges.size())
		core_centroid /= float(_ordered_wedges.size())

	var lstats: Dictionary = get_level_stats(_current_level, _is_awakened)
	var det_roll: Dictionary = _roll_detonation_damage(float(lstats["burst_mult"]))
	var burst_dmg: float = float(det_roll["damage"])
	var burst_is_crit: bool = bool(det_roll["is_crit"])
	_detonation_strikes.clear()

	var det_candidates: Array[EnemyBase] = _collect_wedge_candidates()
	for enemy: EnemyBase in det_candidates:
		if not is_instance_valid(enemy) or not enemy.visible:
			continue
		var hb: HurtboxComponent = enemy.get_hurtbox()
		if hb == null:
			continue
		var foot_pos: Vector2 = enemy.get_ground_global_position()
		var foot_r: float = enemy.get_ground_footprint_radius()
		var torso_pos: Vector2 = enemy.get_torso_global_position()
		var hurt_r: float = enemy.enemy_data.hurtbox_radius if enemy.enemy_data != null else 18.0
		var inside: bool = (
			is_point_in_or_near_polygon(foot_pos, poly_floor, 16.0 + foot_r)
			or is_point_in_or_near_polygon(torso_pos, poly_core, 24.0 + hurt_r * 0.5)
		)
		if inside:
			var kb_dir: Vector2 = (core_centroid - torso_pos).normalized() * (
				45.0
				if _current_level >= 4
				else 20.0
			)
			wedge_hit_requested.emit(hb, burst_dmg, burst_is_crit, kb_dir, WEAPON_ID, core_centroid)
			if _detonation_strikes.size() < MAX_STRIKE_SLOTS:
				var s_idx: int = _detonation_strikes.size()
				_detonation_strikes.append({
					"target": enemy,
					"anchor_core": _find_nearest_wedge_core(enemy.global_position),
					"last_torso": enemy.get_torso_global_position(),
					"last_floor": enemy.global_position,
					"delay": minf(float(s_idx) * 0.025, 0.10),
					"burst_played": false,
					"phase": float(s_idx) * 1.93 + 0.7,
				})

	# Even when closing an empty ward, drop a central Alchemy Seal-Lance at the centroid!
	if _detonation_strikes.is_empty() and not _ordered_wedges.is_empty():
		_detonation_strikes.append({
			"target": null,
			"anchor_core": _find_nearest_wedge_core(centroid),
			"last_torso": centroid + Vector2(0.0, -18.0),
			"last_floor": centroid,
			"delay": 0.0,
			"burst_played": false,
			"phase": 1.15,
		})

	_update_detonation_visuals()
	circuit_detonated.emit(centroid, _is_awakened, poly_floor)


func _find_nearest_wedge_core(world_pos: Vector2) -> Vector2:
	var best_core: Vector2 = world_pos + Vector2(0.0, -28.0)
	var best_d2: float = INF
	for w: StarWedge in _ordered_wedges:
		var d2: float = w.get_floor_global_position().distance_squared_to(world_pos)
		if d2 < best_d2:
			best_d2 = d2
			best_core = w.get_core_global_position()
	return best_core


func _finish_detonation_and_clear() -> void:
	_is_detonating = false
	_is_racing = false
	for w: StarWedge in _active_wedges:
		w.start_dissolve()
	_active_wedges.clear()
	_ordered_wedges.clear()
	_detonation_strikes.clear()
	_hide_all_overlay_visuals()


static func is_point_in_or_near_polygon(
	pt: Vector2, poly: PackedVector2Array, border_pad: float
) -> bool:
	if poly.size() < 3:
		return false
	if Geometry2D.is_point_in_polygon(pt, poly):
		return true
	for i: int in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(pt, a, b)
		if pt.distance_to(closest) <= border_pad:
			return true
	return false


func _update_links_and_shadows() -> void:
	_hide_all_overlay_visuals()
	_ready_wedges_buf.clear()
	for w: StarWedge in _ordered_wedges:
		if w.is_ready_for_links():
			_ready_wedges_buf.append(w)
	var n: int = _ready_wedges_buf.size()
	if n < 2:
		return

	_overlays_hidden = false
	var edge_count: int = 1 if n == 2 else n
	var circuit_p: float = clampf(
		_circuit_elapsed / maxf(_circuit_duration, 0.1), 0.0, 1.0
	) if _is_racing else 0.0

	_straight_poly_buf.clear()
	_wavy_poly_buf.clear()
	if n >= 3:
		_straight_poly_buf.resize(n)
		for wi: int in range(n):
			var fp: Vector2 = _ready_wedges_buf[wi].get_floor_global_position() - global_position
			_straight_poly_buf[wi] = Vector2(round(fp.x), round(fp.y))

	for e_idx: int in range(mini(edge_count, MAX_WEDGES_HARD)):
		var fa: Vector2 = _ready_wedges_buf[e_idx].get_floor_global_position()
		var fb: Vector2 = _ready_wedges_buf[(e_idx + 1) % n].get_floor_global_position()
		var ca: Vector2 = _ready_wedges_buf[e_idx].get_core_global_position()
		var cb: Vector2 = _ready_wedges_buf[(e_idx + 1) % n].get_core_global_position()
		var floor_mid: Vector2 = (fa + fb) * 0.5

		var seg0: float = float(e_idx) / float(edge_count)
		var seg1: float = float(e_idx + 1) / float(edge_count)
		var edge_heat: float = 0.0
		if _is_racing:
			edge_heat = clampf((circuit_p - seg0) / maxf(seg1 - seg0, 0.01), 0.0, 1.0)

		# Y-sorted living undulating energy arc + vertically projected shadow sharing exact wave math!
		var slot: Node2D = _beam_slots[e_idx]
		var bo: Line2D = _beam_outers[e_idx]
		var bc: Line2D = _beam_cores[e_idx]
		slot.global_position = floor_mid
		slot.visible = true

		var amp: float = 1.8 + 1.8 * edge_heat
		var phase_off: float = float(e_idx) * 2.1
		var edge_shadow_is_concat: bool = false

		if _is_racing and circuit_p > seg0 and circuit_p < seg1:
			var local_u: float = (circuit_p - seg0) / maxf(seg1 - seg0, 0.001)
			var mid_core: Vector2 = ca.lerp(cb, local_u)
			var mid_floor: Vector2 = fa.lerp(fb, local_u)
			# Ahead of orb: warm gold undulating arc (fills buf A)
			_fill_wavy_beam_and_shadow(
				mid_core, cb, mid_floor, fb, floor_mid, 1.8, phase_off + 1.1, 9.5, false
			)
			bo.points = _beam_pts_buf_a
			bo.width = 7.5
			bo.default_color = COL_GOLD_OUTER
			bc.points = _beam_pts_buf_a
			bc.width = 2.8
			bc.default_color = COL_GOLD_CORE

			# Behind orb: escalated blazing orange/crimson undulating arc (fills independent buf B!)
			var h_col_o: Color = _sample_heat_outer(circuit_p)
			var h_col_c: Color = _sample_heat_core(circuit_p)
			_fill_wavy_beam_and_shadow(
				ca, mid_core, fa, mid_floor, floor_mid, amp + 1.2, phase_off, 9.5, true
			)
			_hot_split_slot.global_position = floor_mid
			_hot_split_slot.visible = true
			_hot_split_outer.points = _beam_pts_buf_b
			_hot_split_outer.width = 9.0
			_hot_split_outer.default_color = h_col_o
			_hot_split_core.points = _beam_pts_buf_b
			_hot_split_core.width = 3.5
			_hot_split_core.default_color = h_col_c

			_ignition_orb.global_position = mid_core
			_orb_halo.modulate = h_col_o
			_ignition_orb.visible = true

			_fill_concat_polylines(_shadow_pts_buf_b, _shadow_pts_buf_a)
			edge_shadow_is_concat = true
		else:
			var full_heat: float = circuit_p if (_is_racing and circuit_p >= seg1) else 0.0
			_fill_wavy_beam_and_shadow(
				ca, cb, fa, fb, floor_mid, 1.8 + full_heat * 2.2, phase_off, 9.5, false
			)
			bo.points = _beam_pts_buf_a
			bo.width = 7.5 + full_heat * 2.0
			bo.default_color = _sample_heat_outer(full_heat)
			bc.points = _beam_pts_buf_a
			bc.width = 2.8 + full_heat * 0.8
			bc.default_color = _sample_heat_core(full_heat)

		# Ground shadow strip + warm/danger cast centerline mirror the exact aerial wave
		var sh_line: Line2D = _ground_shadows[e_idx]
		var cast_line: Line2D = _ground_casts[e_idx]
		if edge_shadow_is_concat:
			sh_line.points = _concat_pts_buf
			cast_line.points = _concat_pts_buf
			if n >= 3 and _concat_pts_buf.size() >= 2:
				for pi: int in range(_concat_pts_buf.size() - 1):
					_wavy_poly_buf.append(_concat_pts_buf[pi])
		else:
			sh_line.points = _shadow_pts_buf_a
			cast_line.points = _shadow_pts_buf_a
			if n >= 3 and _shadow_pts_buf_a.size() >= 2:
				for pi: int in range(_shadow_pts_buf_a.size() - 1):
					_wavy_poly_buf.append(_shadow_pts_buf_a[pi])
		sh_line.default_color = Color(0.04, 0.035, 0.09, 0.48)
		sh_line.visible = true
		cast_line.default_color = Color(
			lerpf(0.84, 1.0, edge_heat),
			lerpf(0.56, 0.74, edge_heat),
			lerpf(0.18, 0.20, edge_heat),
			0.26 + 0.28 * edge_heat
		)
		cast_line.visible = true

	if n >= 3:
		_apply_wavy_zone_polygon(_wavy_poly_buf, _straight_poly_buf)
		_zone_shadow.modulate = Color(clampf(circuit_p, 0.0, 1.0), 0.0, 0.0, 1.0)
		_zone_shadow.visible = true


func _update_detonation_visuals() -> void:
	_overlays_hidden = false
	var dp: float = clampf(_detonation_elapsed / DETONATION_HOLD_SEC, 0.0, 1.0)
	var fade: float = 1.0 - dp * dp
	var surge: float = maxf(0.0, 1.0 - dp * 2.2)

	_hot_split_slot.visible = false
	_ignition_orb.visible = false

	var n: int = _ordered_wedges.size()
	var edge_lim: int = mini(n, MAX_WEDGES_HARD)
	_straight_poly_buf.clear()
	_wavy_poly_buf.clear()
	if edge_lim > 0:
		_straight_poly_buf.resize(edge_lim)
	for e_idx: int in range(edge_lim):
		var fa: Vector2 = _ordered_wedges[e_idx].get_floor_global_position()
		var fb: Vector2 = _ordered_wedges[(e_idx + 1) % n].get_floor_global_position()
		var ca: Vector2 = _ordered_wedges[e_idx].get_core_global_position()
		var cb: Vector2 = _ordered_wedges[(e_idx + 1) % n].get_core_global_position()
		var floor_mid: Vector2 = (fa + fb) * 0.5
		var fp: Vector2 = fa - global_position
		_straight_poly_buf[e_idx] = Vector2(round(fp.x), round(fp.y))

		# Wild crackling high-energy wavy plasma arcs + synchronized ground shadow on climax
		var det_amp: float = lerpf(10.5, 3.5, dp)
		_fill_wavy_beam_and_shadow(
			ca, cb, fa, fb, floor_mid, det_amp, float(e_idx) * 2.7, 18.0, false
		)

		var slot: Node2D = _beam_slots[e_idx]
		slot.global_position = floor_mid
		slot.visible = true
		var bo: Line2D = _beam_outers[e_idx]
		var bc: Line2D = _beam_cores[e_idx]
		bo.points = _beam_pts_buf_a
		bo.width = lerpf(12.5, 6.0, dp)
		bo.default_color = Color(COL_DANGER_OUTER.r, COL_DANGER_OUTER.g, COL_DANGER_OUTER.b, fade)
		bc.points = _beam_pts_buf_a
		bc.width = lerpf(5.0, 2.0, dp)
		bc.default_color = Color(COL_BURST_CORE.r, COL_BURST_CORE.g, COL_BURST_CORE.b, fade)

		var sh_line: Line2D = _ground_shadows[e_idx]
		sh_line.points = _shadow_pts_buf_a
		sh_line.default_color = Color(0.04, 0.035, 0.09, 0.48 * fade)
		sh_line.visible = true

		var cast_line: Line2D = _ground_casts[e_idx]
		cast_line.points = _shadow_pts_buf_a
		cast_line.default_color = Color(1.0, 0.76, 0.22, 0.56 * fade)
		cast_line.visible = true

		if n >= 3 and _shadow_pts_buf_a.size() >= 2:
			for pi: int in range(_shadow_pts_buf_a.size() - 1):
				_wavy_poly_buf.append(_shadow_pts_buf_a[pi])

	if n >= 3:
		_apply_wavy_zone_polygon(_wavy_poly_buf, _straight_poly_buf)
		_zone_shadow.modulate = Color(1.0, clampf(surge, 0.0, 1.0), 0.0, fade)
		_zone_shadow.visible = true

	_update_detonation_strikes()


func _update_detonation_strikes() -> void:
	for si: int in range(_strike_slots.size()):
		var slot: Node2D = _strike_slots[si]
		if si >= _detonation_strikes.size():
			slot.visible = false
			continue
		var entry: Dictionary = _detonation_strikes[si]
		var delay: float = float(entry["delay"])
		var local_t: float = _detonation_elapsed - delay
		if local_t < 0.0 or local_t >= STRIKE_DURATION_SEC:
			slot.visible = false
			continue

		var target_var: Variant = entry["target"]
		if target_var != null and is_instance_valid(target_var) and target_var is EnemyBase:
			var enemy: EnemyBase = target_var as EnemyBase
			if enemy.visible:
				entry["last_torso"] = enemy.get_torso_global_position()
				entry["last_floor"] = enemy.global_position

		var anchor_core: Vector2 = entry["anchor_core"] as Vector2
		var torso_pos: Vector2 = entry["last_torso"] as Vector2
		var floor_pos: Vector2 = entry["last_floor"] as Vector2
		var phase: float = float(entry["phase"])

		var sp: float = clampf(local_t / STRIKE_DURATION_SEC, 0.0, 1.0)
		var drop_p: float = clampf(local_t / 0.065, 0.0, 1.0)
		var decay: float = pow(1.0 - sp, 1.4)
		var flash_boost: float = 1.0 + maxf(0.0, 1.0 - sp * 5.0) * 0.65

		var apex_pos: Vector2 = floor_pos + Vector2(0.0, -STRIKE_LANCE_HEIGHT)
		var lance_tip: Vector2 = apex_pos.lerp(floor_pos, drop_p)
		var tether_tip: Vector2 = anchor_core.lerp(torso_pos, clampf(local_t / 0.055, 0.25, 1.0))

		# 1. Converging crimson-gold Wedge Tether snapping from nearest Star-Wedge core to enemy torso
		_fill_wavy_local_only(
			anchor_core, tether_tip, global_position, lerpf(8.0, 1.8, sp), phase, 24.0
		)
		var to_line: Line2D = _strike_tether_outers[si]
		var tc_line: Line2D = _strike_tether_cores[si]
		to_line.points = _strike_tether_buf
		to_line.width = maxf(1.0, 7.5 * decay * flash_boost)
		to_line.default_color = Color(
			COL_DANGER_OUTER.r, COL_DANGER_OUTER.g, COL_DANGER_OUTER.b, 0.96 * decay
		)
		tc_line.points = _strike_tether_buf
		tc_line.width = maxf(0.6, 3.0 * decay * flash_boost)
		tc_line.default_color = Color(COL_BURST_CORE.r, COL_BURST_CORE.g, COL_BURST_CORE.b, decay)

		# 2. Sharp jagged crimson-white Alchemy Star-Seal Bolt plunging from overhead spatial rift!
		_fill_jagged_seal_bolt(
			apex_pos, lance_tip, global_position, lerpf(9.5, 3.0, sp), phase
		)
		var lo_line: Line2D = _strike_lance_outers[si]
		var lc_line: Line2D = _strike_lance_cores[si]
		lo_line.points = _strike_bolt_buf
		lo_line.width = maxf(1.2, 11.0 * decay * flash_boost)
		lo_line.default_color = Color(
			COL_DANGER_OUTER.r,
			lerpf(0.64, COL_DANGER_OUTER.g, clampf(sp * 2.0, 0.0, 1.0)),
			COL_DANGER_OUTER.b,
			0.96 * decay
		)
		lc_line.points = _strike_bolt_buf
		lc_line.width = maxf(0.8, 4.4 * decay * flash_boost)
		lc_line.default_color = Color(
			COL_BURST_CORE.r, COL_BURST_CORE.g, COL_BURST_CORE.b, minf(1.0, decay * 1.25)
		)

		# 3. Overhead 3/4 miniature Star-Wedge Spatial Rift (same Kamui vortex lore as summoning!)
		var apex_sp: Sprite2D = _strike_apex_stars[si]
		if apex_sp.material != MAT_SPATIAL_VORTEX:
			apex_sp.material = MAT_SPATIAL_VORTEX
		apex_sp.position = Vector2(
			round(apex_pos.x - global_position.x), round(apex_pos.y - global_position.y)
		)
		var rift_open: float = sin(clampf(sp / 0.25, 0.0, 1.0) * PI * 0.5) if sp < 0.25 else maxf(
			0.0, 1.0 - pow((sp - 0.25) / 0.75, 1.3)
		)
		apex_sp.set_instance_shader_parameter(&"open_progress", rift_open)
		apex_sp.scale = Vector2(0.56, 0.35)
		apex_sp.modulate = Color(1.0, 0.72, 0.42, clampf(rift_open * 1.2, 0.0, 0.96))

		var floor_sp: Sprite2D = _strike_floor_flashes[si]
		floor_sp.position = Vector2(
			round(floor_pos.x - global_position.x), round(floor_pos.y - global_position.y)
		)
		floor_sp.visible = drop_p >= 0.80
		var fl_s: float = lerpf(1.5, 0.55, sp)
		floor_sp.scale = Vector2(fl_s, fl_s * 0.62)
		floor_sp.modulate = Color(1.0, 0.86, 0.52, 0.92 * decay)

		# 4. Trigger crisp 48-color pixelfx cross-star burst on impact once!
		if drop_p >= 0.75 and not bool(entry["burst_played"]):
			entry["burst_played"] = true
			var burst_sp: AnimatedSprite2D = _strike_bursts[si]
			burst_sp.position = Vector2(
				round(torso_pos.x - global_position.x), round(torso_pos.y - global_position.y)
			)
			burst_sp.rotation = fmod(phase, TAU)
			burst_sp.scale = Vector2(0.82, 0.82)
			burst_sp.modulate = Color(1.0, 0.96, 0.82, 0.98)
			burst_sp.visible = true
			burst_sp.stop()
			burst_sp.frame = 0
			burst_sp.play(&"crit_hit")

		_overlays_hidden = false
		slot.visible = true


func _fill_jagged_seal_bolt(
	world_a: Vector2,
	world_b: Vector2,
	origin: Vector2,
	amplitude: float,
	phase_seed: float
) -> void:
	var delta_v: Vector2 = world_b - world_a
	var length: float = delta_v.length()
	if length < 4.0:
		_strike_bolt_buf.resize(2)
		_strike_bolt_buf[0] = Vector2(round(world_a.x - origin.x), round(world_a.y - origin.y))
		_strike_bolt_buf[1] = Vector2(round(world_b.x - origin.x), round(world_b.y - origin.y))
		return
	var perp: Vector2 = Vector2(-delta_v.y, delta_v.x) / length
	# Stepped 18Hz re-snapping gives razor-crisp pixel lightning crackle instead of a smooth noodle
	var step_tick: float = floor(_anim_time * 18.0)
	var segs: int = 7
	_strike_bolt_buf.resize(segs + 1)
	for i: int in range(segs + 1):
		var u: float = float(i) / float(segs)
		var env: float = sin(u * PI)
		var zig: float = 1.0 if ((i + int(step_tick)) % 2 == 0) else -1.0
		var jitter: float = 0.55 + 0.45 * absf(sin(float(i) * 2.71 + step_tick * 1.37 + phase_seed))
		var pt_world: Vector2 = world_a.lerp(world_b, u) + perp * (zig * jitter * amplitude * env)
		_strike_bolt_buf[i] = Vector2(round(pt_world.x - origin.x), round(pt_world.y - origin.y))


func _fill_wavy_local_only(
	world_a: Vector2,
	world_b: Vector2,
	origin: Vector2,
	amplitude: float,
	phase_offset: float,
	speed: float
) -> void:
	var delta_v: Vector2 = world_b - world_a
	var length: float = delta_v.length()
	if length < 2.0:
		_strike_tether_buf.resize(2)
		_strike_tether_buf[0] = Vector2(round(world_a.x - origin.x), round(world_a.y - origin.y))
		_strike_tether_buf[1] = Vector2(round(world_b.x - origin.x), round(world_b.y - origin.y))
		return
	var perp: Vector2 = Vector2(-delta_v.y, delta_v.x) / length
	var segs: int = maxi(4, mini(10, int(ceil(length / 18.0))))
	_strike_tether_buf.resize(segs + 1)
	for i: int in range(segs + 1):
		var u: float = float(i) / float(segs)
		var env: float = sin(u * PI)
		var wave: float = sin(u * PI * 3.0 + _anim_time * speed + phase_offset) * 0.68 \
			+ sin(u * PI * 7.0 - _anim_time * (speed * 1.45) + phase_offset * 1.9) * 0.32
		var pt_world: Vector2 = world_a.lerp(world_b, u) + perp * (wave * amplitude * env)
		_strike_tether_buf[i] = Vector2(round(pt_world.x - origin.x), round(pt_world.y - origin.y))


func _fill_wavy_beam_and_shadow(
	core_a: Vector2,
	core_b: Vector2,
	floor_a: Vector2,
	floor_b: Vector2,
	beam_origin: Vector2,
	amplitude: float,
	phase_offset: float,
	speed: float = 9.5,
	use_alt_buf: bool = false
) -> void:
	var delta_v: Vector2 = core_b - core_a
	var length: float = delta_v.length()
	if length < 2.0:
		if use_alt_buf:
			_beam_pts_buf_b.resize(2)
			_beam_pts_buf_b[0] = core_a - beam_origin
			_beam_pts_buf_b[1] = core_b - beam_origin
			_shadow_pts_buf_b.resize(2)
			_shadow_pts_buf_b[0] = floor_a - global_position
			_shadow_pts_buf_b[1] = floor_b - global_position
		else:
			_beam_pts_buf_a.resize(2)
			_beam_pts_buf_a[0] = core_a - beam_origin
			_beam_pts_buf_a[1] = core_b - beam_origin
			_shadow_pts_buf_a.resize(2)
			_shadow_pts_buf_a[0] = floor_a - global_position
			_shadow_pts_buf_a[1] = floor_b - global_position
		return
	var perp: Vector2 = Vector2(-delta_v.y, delta_v.x) / length
	var segs: int = maxi(4, mini(BEAM_SEGMENTS, int(ceil(length / 16.0))))
	var pt_count: int = segs + 1
	if use_alt_buf:
		_beam_pts_buf_b.resize(pt_count)
		_shadow_pts_buf_b.resize(pt_count)
	else:
		_beam_pts_buf_a.resize(pt_count)
		_shadow_pts_buf_a.resize(pt_count)
	for i: int in range(pt_count):
		var u: float = float(i) / float(segs)
		var env: float = sin(u * PI)
		var wave: float = sin(u * PI * 3.0 + _anim_time * speed + phase_offset) * 0.72 \
			+ sin(u * PI * 6.0 - _anim_time * (speed * 1.4) + phase_offset * 1.7) * 0.28
		var offset: Vector2 = perp * (wave * amplitude * env)
		var b_world: Vector2 = core_a.lerp(core_b, u) + offset
		var s_world: Vector2 = floor_a.lerp(floor_b, u) + offset
		var b_pt := Vector2(round(b_world.x - beam_origin.x), round(b_world.y - beam_origin.y))
		var s_pt := Vector2(round(s_world.x - global_position.x), round(s_world.y - global_position.y))
		if use_alt_buf:
			_beam_pts_buf_b[i] = b_pt
			_shadow_pts_buf_b[i] = s_pt
		else:
			_beam_pts_buf_a[i] = b_pt
			_shadow_pts_buf_a[i] = s_pt


func _fill_concat_polylines(first: PackedVector2Array, second: PackedVector2Array) -> void:
	_concat_pts_buf.clear()
	for p: Vector2 in first:
		_concat_pts_buf.append(p)
	for i: int in range(second.size()):
		if (
			i == 0
			and not _concat_pts_buf.is_empty()
			and _concat_pts_buf[_concat_pts_buf.size() - 1].distance_squared_to(second[0]) < 0.25
		):
			continue
		_concat_pts_buf.append(second[i])


func _apply_wavy_zone_polygon(
	wavy_poly: PackedVector2Array, fallback_poly: PackedVector2Array
) -> void:
	if wavy_poly.size() >= 3 and Geometry2D.triangulate_polygon(wavy_poly).size() >= 3:
		_zone_shadow.polygon = wavy_poly
	else:
		_zone_shadow.polygon = fallback_poly


func _sample_heat_outer(heat: float) -> Color:
	if heat <= 0.02:
		return COL_GOLD_OUTER
	if heat < 0.45:
		return COL_GOLD_OUTER.lerp(COL_ORANGE_OUTER, heat / 0.45)
	return COL_ORANGE_OUTER.lerp(COL_DANGER_OUTER, (heat - 0.45) / 0.55)


func _sample_heat_core(heat: float) -> Color:
	if heat <= 0.02:
		return COL_GOLD_CORE
	if heat < 0.45:
		return COL_GOLD_CORE.lerp(Color(1.0, 0.78, 0.42, 0.98), heat / 0.45)
	return Color(1.0, 0.78, 0.42, 0.98).lerp(COL_DANGER_CORE, (heat - 0.45) / 0.55)


func _hide_all_overlay_visuals() -> void:
	if _overlays_hidden:
		return
	_overlays_hidden = true
	if _zone_shadow != null:
		_zone_shadow.visible = false
	if _hot_split_slot != null:
		_hot_split_slot.visible = false
	if _ignition_orb != null:
		_ignition_orb.visible = false
	for l: Line2D in _ground_shadows:
		if l != null:
			l.visible = false
	for l: Line2D in _ground_casts:
		if l != null:
			l.visible = false
	for s: Node2D in _beam_slots:
		if s != null:
			s.visible = false
	for si: int in range(_strike_slots.size()):
		if _strike_slots[si] != null:
			_strike_slots[si].visible = false
		if si < _strike_bursts.size() and _strike_bursts[si] != null:
			_strike_bursts[si].stop()
			_strike_bursts[si].visible = false
