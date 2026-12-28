class_name HearthPulseField
extends WeaponFieldBase
## Scene-First W09 Hearth Pulse (暖炉脉冲) / Awakened Harbor-Core Flare (★ 港心耀斑) controller.
## - Normal (Lv.1..5): 1:1 HD-128 directional molten fissure fan inside 2.5D tilted planes
##   (`z=-2, SY=0.62`) with per-frame concave polygon collision (`MeleeHitboxProfile` +
##   `MeleePolygonOps`), bypassing frontal shield (ground fissure).
## - Awakened (★ 港心耀斑): Every 3rd pulse erupts full Harbor-Core Flare (1.55x dmg, 1.25x radius)
##   and grants capped shield (+12, respects max_shield / 24 temp cap & 4s ICD, midnight sustain).

const WEAPON_ID: StringName = &"w09_hearth_pulse"
const FISSURE_HITBOX: MeleeHitboxProfile = preload(
	"res://weapons/w09_hearth_pulse/w09_fissure_hitbox.tres"
)
const MAX_FAN_SLOTS: int = 4
const MAX_FLARE_SLOTS: int = 2
const FAN_ANIM_FPS: float = 18.0

var _pulse_counter: int = 0
var _shield_icd_timer: float = 0.0
var _fan_idx: int = 0
var _flare_idx: int = 0
var _debug_draw_hitboxes: bool = false

var _fan_planes: Array[Node2D] = []
var _fan_nodes: Array[AnimatedSprite2D] = []
var _fan_states: Array[Dictionary] = []
var _flare_nodes: Array[AnimatedSprite2D] = []

@onready var _fan_layer: Node2D = $FanLayer
@onready var _flare_layer: Node2D = $FlareLayer
@onready var _debug_draw: MeleeHitboxDebugDraw = $HitboxDebugDraw


func _ready() -> void:
	_rng.seed = 9091141
	_bind_pools()
	reset_field()


func _bind_pools() -> void:
	_fan_planes.clear()
	_fan_nodes.clear()
	_fan_states.clear()
	if _fan_layer != null:
		for i: int in range(MAX_FAN_SLOTS):
			var plane: Node2D = _fan_layer.get_node_or_null("FanPlane%d" % i) as Node2D
			var sp: AnimatedSprite2D = (
				plane.get_node_or_null("Fan%d" % i) as AnimatedSprite2D
				if plane != null
				else null
			)
			if plane == null or sp == null:
				continue
			_fan_planes.append(plane)
			_fan_nodes.append(sp)
			_fan_states.append({"active": false})
	_flare_nodes.clear()
	if _flare_layer != null:
		for i: int in range(MAX_FLARE_SLOTS):
			var sp: AnimatedSprite2D = _flare_layer.get_node_or_null("Flare%d" % i) as AnimatedSprite2D
			if sp == null:
				continue
			if not sp.animation_finished.is_connected(_on_anim_done):
				sp.animation_finished.connect(_on_anim_done.bind(sp))
			_flare_nodes.append(sp)


func _on_anim_done(sp: AnimatedSprite2D) -> void:
	if is_instance_valid(sp):
		sp.visible = false


func set_debug_draw_hitboxes(enabled: bool) -> void:
	_debug_draw_hitboxes = enabled
	if not _debug_draw_hitboxes and _debug_draw != null:
		_debug_draw.clear_debug_polygons()


func reset_field() -> void:
	_pulse_counter = 0
	_shield_icd_timer = 0.0
	for i: int in range(_fan_nodes.size()):
		_fan_nodes[i].stop()
		_fan_nodes[i].visible = false
		_fan_states[i] = {"active": false}
	for sp: AnimatedSprite2D in _flare_nodes:
		sp.stop()
		sp.visible = false
	if _debug_draw != null:
		_debug_draw.clear_debug_polygons()


func _physics_process(delta: float) -> void:
	if _shield_icd_timer > 0.0:
		_shield_icd_timer = maxf(0.0, _shield_icd_timer - delta)

	var dbg_polys: Array[PackedVector2Array] = []
	var total_frames: int = FISSURE_HITBOX.get_frame_count()
	for i: int in range(_fan_states.size()):
		var st: Dictionary = _fan_states[i]
		if not bool(st.get("active", false)):
			continue
		var next_elapsed: float = float(st["elapsed"]) + delta
		st["elapsed"] = next_elapsed
		var f_idx: int = int(floor(next_elapsed * FAN_ANIM_FPS))
		if f_idx >= total_frames:
			st["active"] = false
			_fan_nodes[i].visible = false
			continue
		st["frame"] = f_idx
		_fan_nodes[i].frame = f_idx
		_evaluate_fan_frame(st, f_idx)
		if _debug_draw_hitboxes:
			var f_polys: Array[PackedVector2Array] = MeleePolygonOps.build_world_debug_polygons(
				FISSURE_HITBOX,
				f_idx,
				st["origin"] as Vector2,
				float(st["aim_angle"]),
				float(st["scale"])
			)
			for fp: PackedVector2Array in f_polys:
				dbg_polys.append(fp)

	if _debug_draw != null:
		if _debug_draw_hitboxes and not dbg_polys.is_empty():
			_debug_draw.set_debug_polygons(dbg_polys)
		else:
			_debug_draw.clear_debug_polygons()


func trigger_from_spec(spec: Dictionary) -> void:
	var origin: Vector2 = spec.get("origin", Vector2.ZERO) as Vector2
	var aim_dir: Vector2 = (spec.get("dir", Vector2.RIGHT) as Vector2).normalized()
	if aim_dir.length_squared() < 0.001:
		aim_dir = Vector2.RIGHT
	var base_damage: float = float(spec.get("damage", 24.0))
	var is_crit: bool = bool(spec.get("is_crit", false))
	var radius: float = float(spec.get("radius", 155.0))
	var kb_mag: float = float(spec.get("knockback", 135.0))
	var awakened: bool = bool(spec.get("awakened", false))

	_pulse_counter += 1
	var is_flare: bool = awakened and (_pulse_counter % SkillBalance.HEARTH_FLARE_EVERY_N == 0)

	if is_flare:
		var flare_r: float = radius * SkillBalance.HEARTH_FLARE_RADIUS_MULT
		var flare_dmg: float = base_damage * SkillBalance.HEARTH_FLARE_DMG_MULT
		_play_flare_visual(origin, flare_r)
		var hits: Array[EnemyBase] = _query_ellipse_enemies(origin, flare_r, 8.0, false)
		for enemy: EnemyBase in hits:
			var push_dir: Vector2 = (enemy.global_position - origin).normalized()
			if push_dir.length_squared() < 0.001:
				push_dir = aim_dir
			_emit_hit(
				enemy,
				flare_dmg,
				is_crit,
				push_dir * kb_mag * 1.2,
				origin,
				WEAPON_ID,
				true,
				false,
				EnemyBase.SurfaceFxMode.BURN,
				false,
				false,
				true
			)
		var grant_shield: bool = _shield_icd_timer <= 0.0
		if grant_shield:
			_shield_icd_timer = SkillBalance.HEARTH_FLARE_SHIELD_ICD_SEC
		field_effect_requested.emit({
			"kind": &"hearth_flare",
			"pos": origin,
			"grant_shield": grant_shield,
			"shield_amount": SkillBalance.HEARTH_FLARE_SHIELD_GAIN,
			"temp_shield_cap": SkillBalance.HEARTH_FLARE_TEMP_SHIELD_CAP,
			"trauma": 0.10,
		})
	else:
		_start_fan_pulse(origin, aim_dir, radius, base_damage, is_crit, kb_mag)
		field_effect_requested.emit({
			"kind": &"hearth_pulse",
			"pos": origin,
			"trauma": 0.045,
		})


func _start_fan_pulse(
	origin: Vector2,
	aim_dir: Vector2,
	radius: float,
	base_damage: float,
	is_crit: bool,
	kb_mag: float
) -> void:
	if _fan_nodes.is_empty():
		return
	var idx: int = _fan_idx
	_fan_idx = (_fan_idx + 1) % _fan_nodes.size()
	var scale_f: float = clampf(radius / maxf(FISSURE_HITBOX.reference_reach_px, 1.0), 0.72, 2.4)
	var plane: Node2D = _fan_planes[idx]
	var sp: AnimatedSprite2D = _fan_nodes[idx]
	plane.global_position = origin
	plane.reset_physics_interpolation()
	sp.rotation = aim_dir.angle()
	sp.scale = Vector2(scale_f, scale_f)
	sp.modulate = Color(1.0, 0.94, 0.84, 0.78)
	sp.animation = &"w09_hearth_fissure"
	sp.frame = 0
	sp.visible = true
	sp.stop()

	var st: Dictionary = {
		"active": true,
		"elapsed": 0.0,
		"frame": 0,
		"origin": origin,
		"aim_dir": aim_dir,
		"aim_angle": aim_dir.angle(),
		"scale": scale_f,
		"radius": radius,
		"damage": base_damage,
		"is_crit": is_crit,
		"kb_mag": kb_mag,
		"hit_ids": {},
	}
	_fan_states[idx] = st
	_evaluate_fan_frame(st, 0)


func _evaluate_fan_frame(st: Dictionary, frame_idx: int) -> void:
	if not FISSURE_HITBOX.has_active_polygons(frame_idx):
		return
	var origin: Vector2 = st["origin"] as Vector2
	var aim_dir: Vector2 = st["aim_dir"] as Vector2
	var aim_angle: float = float(st["aim_angle"])
	var scale_f: float = float(st["scale"])
	var radius: float = float(st["radius"])
	var base_damage: float = float(st["damage"])
	var is_crit: bool = bool(st["is_crit"])
	var kb_mag: float = float(st["kb_mag"])
	var hit_ids: Dictionary = st["hit_ids"] as Dictionary

	var candidates: Array[EnemyBase] = _query_ellipse_enemies(origin, radius * 1.15, 16.0, false)
	for enemy: EnemyBase in candidates:
		var eid: int = enemy.spawn_serial_id if enemy.spawn_serial_id > 0 else enemy.get_instance_id()
		if hit_ids.has(eid):
			continue
		if not MeleePolygonOps.circle_intersects_frame_profile(
			FISSURE_HITBOX,
			frame_idx,
			enemy.global_position,
			enemy.get_ground_footprint_radius(),
			origin,
			aim_angle,
			scale_f
		):
			continue
		hit_ids[eid] = true
		var rel: Vector2 = enemy.global_position - origin
		var ell_rel: Vector2 = Vector2(rel.x, rel.y / PERSPECTIVE_Y)
		var push_dir: Vector2 = ell_rel.normalized() if ell_rel.length_squared() > 0.01 else aim_dir
		_emit_hit(
			enemy,
			base_damage,
			is_crit,
			push_dir * kb_mag,
			origin,
			WEAPON_ID,
			true,
			false,
			EnemyBase.SurfaceFxMode.BURN,
			false,
			false,
			false
		)


func _play_flare_visual(origin: Vector2, radius: float) -> void:
	if _flare_nodes.is_empty():
		return
	var sp: AnimatedSprite2D = _flare_nodes[_flare_idx]
	_flare_idx = (_flare_idx + 1) % _flare_nodes.size()
	sp.global_position = origin
	sp.reset_physics_interpolation()
	var s: float = clampf(radius / 52.0, 1.1, 3.6)
	sp.scale = Vector2(s, s)
	sp.modulate = Color(1.0, 0.95, 0.85, 0.72)
	sp.visible = true
	sp.stop()
	sp.frame = 0
	sp.play(&"w09_hearth_flare")
