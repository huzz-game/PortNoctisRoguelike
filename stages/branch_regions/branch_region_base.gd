class_name BranchRegionBase
extends StageFieldBase
## Shared Wave 3 Branch Region tactical mechanics base (R1-B/C, R2-B/C, R3-B/C).
## Implements each branch region's deterministic environmental rule with strict
## gl_compatibility performance budgets (zero runtime Node.new / instantiate).

const MAX_MIRROR_BOUNCE: int = 3
const MIRROR_IGNORE_WINDOW_SEC: float = 0.06
const OIL_CELL_COUNT: int = 24
const OIL_SPREAD_SPEED_PX: float = 420.0
const OIL_BURN_DURATION_SEC: float = 5.0
const TAR_BARREL_COUNT: int = 6
const TAR_BARREL_RESPAWN_SEC: float = 40.0
const SALT_TIDE_CYCLE_SEC: float = 90.0
const SALT_EBB_SEC: float = 45.0
const BEACON_CYCLE_SEC: float = 12.0
const BEACON_SWEEP_SEC: float = 6.0
const BEACON_HALF_CONE_RAD: float = deg_to_rad(18.0)
const BEACON_RANGE_PX: float = 900.0
const BELL_WAVE_INTERVAL_SEC: float = 45.0
const BELL_WAVE_PUSH_PX: float = 110.0
const PILLAR_COOLDOWN_SEC: float = 22.0
const PILLAR_HITS_REQUIRED: int = 3
const PILLAR_CLEAR_RADIUS_PX: float = 260.0
const DRILL_CYCLE_SEC: float = 35.0
const DRILL_OVERLOAD_SEC: float = 10.0
const DRILL_MAX_DROPS: int = 3

@export var branch_mechanic_id: StringName = &""

var _mech_time: float = 0.0
var _salt_vein_rounds: int = 0
var _salt_veins_broken: Array[bool] = [false, false, false]
var _beacon_angle_rad: float = 0.0
var _beacon_active: bool = false
var _gust_active: bool = false
var _oil_burn_timers: PackedFloat32Array = PackedFloat32Array()
var _oil_ignite_delays: PackedFloat32Array = PackedFloat32Array()
var _tar_barrel_cds: PackedFloat32Array = PackedFloat32Array()
var _pillar_hits: PackedInt32Array = PackedInt32Array()
var _pillar_cds: PackedFloat32Array = PackedFloat32Array()
var _bell_wave_timer: float = 0.0
var _drill_active_idx: int = 0
var _drill_overload_active: bool = false
var _drill_drop_counts: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	super._ready()
	_init_branch_state()
	# Branch seas share parent outpost bonuses passively; hide recycled main-region shack/label clutter
	var co: Node2D = get_node_or_null("CoastalOutpost") as Node2D
	if co != null:
		co.visible = false


func _init_branch_state() -> void:
	_mech_time = 0.0
	_oil_burn_timers.resize(OIL_CELL_COUNT)
	_oil_ignite_delays.resize(OIL_CELL_COUNT)
	for i: int in range(OIL_CELL_COUNT):
		_oil_burn_timers[i] = 0.0
		_oil_ignite_delays[i] = -1.0
	_tar_barrel_cds.resize(TAR_BARREL_COUNT)
	for b: int in range(TAR_BARREL_COUNT):
		_tar_barrel_cds[b] = 0.0
	_pillar_hits = PackedInt32Array([0, 0, 0, 0])
	_pillar_cds = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	_drill_drop_counts = PackedInt32Array([0, 0, 0])
	_bell_wave_timer = 0.0
	_drill_active_idx = 0
	_drill_overload_active = false


func step_branch_mechanics(delta: float) -> Dictionary:
	_mech_time += delta
	var events: Dictionary = {"mechanic": String(branch_mechanic_id)}
	match branch_mechanic_id:
		&"r1b_salt_tide":
			var phase_t: float = fmod(_mech_time, SALT_TIDE_CYCLE_SEC)
			var is_ebb: bool = phase_t < SALT_EBB_SEC
			events["is_ebb_salt_crystal"] = is_ebb
			events["player_speed_mult"] = 1.25 if is_ebb else 0.85
			events["aquatic_speed_mult"] = 1.0 if is_ebb else 1.18
			events["warning_active"] = (
				(phase_t >= SALT_EBB_SEC - 5.0 and phase_t < SALT_EBB_SEC)
				or (phase_t >= SALT_TIDE_CYCLE_SEC - 5.0)
			)
		&"r1c_beacon_beam":
			var cyc_t: float = fmod(_mech_time, BEACON_CYCLE_SEC)
			_beacon_active = cyc_t < BEACON_SWEEP_SEC
			_beacon_angle_rad = (cyc_t / BEACON_SWEEP_SEC) * TAU if _beacon_active else 0.0
			var gust_t: float = fmod(_mech_time, 25.0)
			_gust_active = gust_t >= 21.0
			var beam_poly: Polygon2D = _find_mechanic_child(&"BeaconBeamPoly") as Polygon2D
			if beam_poly != null:
				beam_poly.visible = _beacon_active
				beam_poly.rotation = _beacon_angle_rad
			events["beacon_active"] = _beacon_active
			events["beacon_angle_rad"] = _beacon_angle_rad
			events["gust_active"] = _gust_active
			events["gust_push_px_s"] = 75.0 if _gust_active else 0.0
		&"r2b_oil_river":
			var burning_count: int = 0
			for i: int in range(OIL_CELL_COUNT):
				if _oil_ignite_delays[i] >= 0.0:
					_oil_ignite_delays[i] -= delta
					if _oil_ignite_delays[i] <= 0.0:
						_oil_ignite_delays[i] = -1.0
						_oil_burn_timers[i] = OIL_BURN_DURATION_SEC
				if _oil_burn_timers[i] > 0.0:
					_oil_burn_timers[i] = maxf(0.0, _oil_burn_timers[i] - delta)
					burning_count += 1
			for b: int in range(TAR_BARREL_COUNT):
				if _tar_barrel_cds[b] > 0.0:
					_tar_barrel_cds[b] = maxf(0.0, _tar_barrel_cds[b] - delta)
			events["burning_cells"] = burning_count
			events["total_cells"] = OIL_CELL_COUNT
		&"r2c_mute_bell":
			_bell_wave_timer += delta
			var triggered_wave: bool = false
			if _bell_wave_timer >= BELL_WAVE_INTERVAL_SEC:
				_bell_wave_timer -= BELL_WAVE_INTERVAL_SEC
				triggered_wave = true
			for p: int in range(4):
				if _pillar_cds[p] > 0.0:
					_pillar_cds[p] = maxf(0.0, _pillar_cds[p] - delta)
			events["bell_wave_triggered"] = triggered_wave
			events["bell_wave_push_px"] = BELL_WAVE_PUSH_PX if triggered_wave else 0.0
			events["bell_wave_warning"] = _bell_wave_timer >= BELL_WAVE_INTERVAL_SEC - 3.0
		&"r3b_mirror_gallery":
			events["max_mirror_bounce"] = MAX_MIRROR_BOUNCE
			events["mirror_wall_count"] = get_mirror_walls().size()
		&"r3c_siphon_drills":
			var d_t: float = fmod(_mech_time, DRILL_CYCLE_SEC)
			_drill_overload_active = d_t >= (DRILL_CYCLE_SEC - DRILL_OVERLOAD_SEC)
			_drill_active_idx = int(floor(_mech_time / DRILL_CYCLE_SEC)) % 3
			events["overload_active"] = _drill_overload_active
			events["overload_warning"] = (
				d_t >= (DRILL_CYCLE_SEC - DRILL_OVERLOAD_SEC - 2.5) and not _drill_overload_active
			)
			events["active_drill_idx"] = _drill_active_idx
	return events


func is_point_in_beacon_beam(world_pos: Vector2) -> bool:
	if branch_mechanic_id != &"r1c_beacon_beam" or not _beacon_active:
		return false
	var origin: Vector2 = Vector2(1440.0, 770.0)
	var lh: Node2D = _find_mechanic_child(&"RuinedLighthouse") as Node2D
	if lh != null:
		origin = lh.global_position
	var delta_v: Vector2 = world_pos - origin
	var dist: float = delta_v.length()
	if dist <= 1.0 or dist > BEACON_RANGE_PX:
		return false
	var beam_dir: Vector2 = Vector2.RIGHT.rotated(_beacon_angle_rad)
	var cos_ang: float = clampf(delta_v.normalized().dot(beam_dir), -1.0, 1.0)
	return cos_ang >= cos(BEACON_HALF_CONE_RAD)


func break_salt_vein(vein_idx: int) -> Dictionary:
	if vein_idx < 0 or vein_idx >= _salt_veins_broken.size():
		return {"ok": false}
	if _salt_veins_broken[vein_idx] or _salt_vein_rounds >= 2:
		return {"ok": false, "reason": "depleted"}
	_salt_veins_broken[vein_idx] = true
	var all_broken: bool = true
	for b: bool in _salt_veins_broken:
		if not b:
			all_broken = false
			break
	if all_broken:
		_salt_vein_rounds += 1
		if _salt_vein_rounds < 2:
			_salt_veins_broken = [false, false, false]
	return {"ok": true, "star_cores": 6, "material_id": &"m_r1_01_phosphor", "round": _salt_vein_rounds}


func ignite_oil_cell(start_idx: int) -> int:
	if start_idx < 0 or start_idx >= OIL_CELL_COUNT:
		return 0
	var ignited: int = 0
	var step_delay: float = 64.0 / OIL_SPREAD_SPEED_PX
	var river_end: int = 12 if start_idx < 12 else OIL_CELL_COUNT
	for i: int in range(start_idx, river_end):
		var d: float = float(i - start_idx) * step_delay
		if i == start_idx:
			_oil_burn_timers[i] = OIL_BURN_DURATION_SEC
			_oil_ignite_delays[i] = -1.0
		elif _oil_ignite_delays[i] < 0.0 or d < _oil_ignite_delays[i]:
			_oil_ignite_delays[i] = d
		ignited += 1
	AudioManager.play_sfx_named("oil_ignite", "SFX_Impact", 0.05, -2.5)
	return ignited


func _find_mechanic_child(child_name: StringName) -> Node:
	var mech: Node = get_node_or_null("MechanicLayer")
	if mech == null:
		return null
	for ch: Node in mech.get_children():
		if ch.name == child_name:
			return ch
	return null


func get_oil_cell_count() -> int:
	var grp: Node = _find_mechanic_child(&"OilCells")
	return grp.get_child_count() if grp != null else OIL_CELL_COUNT


func hit_resonance_pillar(pillar_idx: int) -> Dictionary:
	if pillar_idx < 0 or pillar_idx >= 4:
		return {"triggered": false}
	if _pillar_cds[pillar_idx] > 0.0:
		return {"triggered": false, "reason": "cooldown"}
	_pillar_hits[pillar_idx] += 1
	if _pillar_hits[pillar_idx] >= PILLAR_HITS_REQUIRED:
		_pillar_hits[pillar_idx] = 0
		_pillar_cds[pillar_idx] = PILLAR_COOLDOWN_SEC
		AudioManager.play_sfx_named("beacon_bell", "SFX_Priority", 0.03, -2.0)
		return {
			"triggered": true,
			"clear_radius": PILLAR_CLEAR_RADIUS_PX,
			"stun_sec": 2.0,
		}
	return {"triggered": false, "hits": _pillar_hits[pillar_idx]}


func get_mirror_walls() -> Array[StaticBody2D]:
	var out: Array[StaticBody2D] = []
	var grp: Node = _find_mechanic_child(&"MirrorWalls")
	if grp == null:
		return out
	for child: Node in grp.get_children():
		if child is StaticBody2D and bool(child.get_meta("is_mirror_wall", true)):
			out.append(child as StaticBody2D)
	return out


static func try_reflect_projectile(
	proj_state: Dictionary, mirror_id: int, surface_normal: Vector2, now_sec: float
) -> Dictionary:
	var bounces: int = int(proj_state.get("mirror_bounces", 0))
	if bounces >= MAX_MIRROR_BOUNCE:
		return {"reflected": false, "reason": "max_bounce_reached", "bounces": bounces}
	var last_id: int = int(proj_state.get("last_mirror_id", -1))
	var last_t: float = float(proj_state.get("last_mirror_time", -99.0))
	if last_id == mirror_id and (now_sec - last_t) < MIRROR_IGNORE_WINDOW_SEC:
		return {"reflected": false, "reason": "ignore_window", "bounces": bounces}
	var vel: Vector2 = proj_state.get("velocity", Vector2.RIGHT) as Vector2
	var n: Vector2 = surface_normal.normalized()
	if n.length_squared() < 0.01:
		n = Vector2.UP
	var new_vel: Vector2 = vel.bounce(n)
	var next_bounces: int = bounces + 1
	var is_friendly: bool = bool(proj_state.get("is_friendly", true))
	var dmg_mult: float = float(proj_state.get("damage_mult", 1.0))
	if is_friendly:
		dmg_mult *= 1.20
	proj_state["velocity"] = new_vel
	proj_state["mirror_bounces"] = next_bounces
	proj_state["last_mirror_id"] = mirror_id
	proj_state["last_mirror_time"] = now_sec
	proj_state["damage_mult"] = dmg_mult
	AudioManager.play_sfx_named("mirror_reflect", "SFX_Impact", 0.04, -3.0)
	return {
		"reflected": true,
		"velocity": new_vel,
		"bounces": next_bounces,
		"damage_mult": dmg_mult,
	}


func break_siphon_drill_valve(drill_idx: int) -> Dictionary:
	if drill_idx < 0 or drill_idx >= 3:
		return {"ok": false}
	_drill_overload_active = false
	var drop_cores: int = 0
	var drop_coil: int = 0
	if _drill_drop_counts[drill_idx] < DRILL_MAX_DROPS:
		_drill_drop_counts[drill_idx] += 1
		drop_cores = 14
		drop_coil = 1
	AudioManager.play_sfx_named("drill_break", "SFX_Priority", 0.04, -2.0)
	return {
		"ok": true,
		"stun_radius": 280.0,
		"stun_sec": 2.5,
		"star_cores": drop_cores,
		"material_id": &"m_r3_03_siphon_coil" if drop_coil > 0 else &"",
		"drops_used": _drill_drop_counts[drill_idx],
	}
