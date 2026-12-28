class_name TideHalberdField
extends WeaponFieldBase
## Scene-First W16 Tidebreaker Halberd (碎潮圣戟) / Awakened Abyss-Breaker Halberd (★ 破渊星戟).
## - Uses 1:1 native HD-128 pixel blade VFX inside 2.5D tilted planes (`scale.y = 0.62`) anchored
##   at the player's 3/5 raised-hand height, following the player smoothly while swinging.
## - Per-frame concave polygon hitboxes (`MeleeHitboxProfile` + `MeleePolygonOps`) evaluate exact
##   concave polygon-vs-circle collisions on each active frame as the blade sweeps/thrusts forward,
##   guaranteeing 1:1 visual-to-hitbox correspondence and single-hit dedup per enemy per strike.

const WEAPON_ID: StringName = &"w16_tidebreaker_halberd"
const SWEEP_HITBOX: MeleeHitboxProfile = preload(
	"res://weapons/w16_tidebreaker_halberd/w16_sweep_hitbox.tres"
)
const THRUST_HITBOX: MeleeHitboxProfile = preload(
	"res://weapons/w16_tidebreaker_halberd/w16_thrust_hitbox.tres"
)
const ANIM_FPS: float = 22.0
const DEFAULT_VISUAL_Y_OFFSET: float = -29.0
const Q_SPIN_DURATION_SEC: float = 5.0
const Q_WINDUP_LAST_SEC: float = 1.0
const Q_THROW_RELEASE_DELAY_SEC: float = 0.12
const Q_THROW_FLIGHT_SEC: float = 0.38
const Q_EMBED_CHARGE_SEC: float = 0.50
const Q_BLAST_AFTERGLOW_SEC: float = 0.42
## True physical battleaxe reach measured directly from the 192x192 hammer-throw frames
## (pivot boot at (96, 132), blazing crescent blade outer edge at ~92px horizontal reach).
const Q_AXE_HAFT_INNER_PX: float = 14.0
const Q_AXE_BLADE_REACH_PX: float = 92.0
const Q_AXE_BLADE_HALF_ARC: float = 0.42
const Q_WHIRL_TIP_OFFSETS: Array[Vector2] = [
	Vector2(76.0, -48.0), Vector2(82.0, -14.0), Vector2(46.0, 12.0), Vector2(-64.0, 2.0),
	Vector2(-82.0, -34.0), Vector2(-24.0, -68.0), Vector2(2.0, -76.0), Vector2(80.0, -34.0),
]

enum QPhase { NONE, WHIRLWIND, THROW_FLIGHT, EMBED_CHARGE, BLAST_AFTERGLOW }

var _strike_parity: int = 0
var _debug_draw_hitboxes: bool = false

var _sweep_state: Dictionary = {"active": false}
var _thrust_state: Dictionary = {"active": false}

var _q_phase: int = QPhase.NONE
var _q_in_windup_stage: bool = false
var _q_elapsed: float = 0.0
var _q_spin_duration: float = Q_SPIN_DURATION_SEC
var _q_spin_angle: float = 0.0
var _q_enemy_hit_cd: Dictionary = {}
var _q_whoosh_timer: float = 0.0
var _q_shield_timer: float = 0.0
var _q_whirl_radius: float = Q_AXE_BLADE_REACH_PX
var _q_blast_radius: float = 195.0
var _q_base_atk: float = 24.0
var _q_eff_armor: float = 8.0
var _q_area_mult: float = 1.0
var _q_throw_start: Vector2 = Vector2.ZERO
var _q_throw_target: Vector2 = Vector2.ZERO

@onready var _sweep_plane: Node2D = $SweepLayer/SweepPlane25D
@onready var _sweep_anim: AnimatedSprite2D = $SweepLayer/SweepPlane25D/SweepAnim
@onready var _thrust_plane: Node2D = $ThrustLayer/ThrustPlane25D
@onready var _thrust_anim: AnimatedSprite2D = $ThrustLayer/ThrustPlane25D/ThrustAnim
@onready var _burst_anim: AnimatedSprite2D = $ThrustLayer/FocalBurstAnim
@onready var _whirl_vortex_rect: ColorRect = get_node_or_null("WhirlwindLayer/WhirlwindVortexRect") as ColorRect
@onready var _whirl_sparks: CPUParticles2D = get_node_or_null("WhirlwindLayer/WhirlwindSparks") as CPUParticles2D
@onready var _impact_zone_rect: ColorRect = get_node_or_null("ImpactZoneRect") as ColorRect
@onready var _thrown_axe_shadow: Sprite2D = get_node_or_null("ThrownAxeShadow") as Sprite2D
@onready var _thrown_axe_sprite: Sprite2D = get_node_or_null("ThrownAxeLayer/ThrownAxeSprite") as Sprite2D
@onready var _thrown_axe_sparks: CPUParticles2D = get_node_or_null("ThrownAxeLayer/ThrownAxeSparks") as CPUParticles2D
@onready var _mega_blast_anim: AnimatedSprite2D = get_node_or_null("ThrownAxeLayer/MegaBlastAnim") as AnimatedSprite2D
@onready var _explosion_sparks: CPUParticles2D = get_node_or_null("ThrownAxeLayer/ExplosionSparks") as CPUParticles2D
@onready var _debug_draw: MeleeHitboxDebugDraw = $HitboxDebugDraw


func _ready() -> void:
	_rng.seed = 1616441
	for sp: AnimatedSprite2D in [_sweep_anim, _thrust_anim, _burst_anim, _mega_blast_anim]:
		if sp != null:
			sp.visible = false
	if _burst_anim != null and not _burst_anim.animation_finished.is_connected(_on_burst_done):
		_burst_anim.animation_finished.connect(_on_burst_done)
	if _mega_blast_anim != null and not _mega_blast_anim.animation_finished.is_connected(_on_mega_blast_done):
		_mega_blast_anim.animation_finished.connect(_on_mega_blast_done)
	reset_field()


func _on_burst_done() -> void:
	if is_instance_valid(_burst_anim):
		_burst_anim.visible = false


func _on_mega_blast_done() -> void:
	if is_instance_valid(_mega_blast_anim):
		_mega_blast_anim.visible = false


func is_aland_q_active() -> bool:
	return _q_phase != QPhase.NONE


func get_aland_q_phase() -> int:
	return _q_phase


func activate_aland_whirlwind_throw(spec: Dictionary) -> void:
	_q_phase = QPhase.WHIRLWIND
	_q_in_windup_stage = false
	_q_elapsed = 0.0
	_q_spin_duration = maxf(0.5, float(spec.get("duration", Q_SPIN_DURATION_SEC)))
	_q_base_atk = maxf(1.0, float(spec.get("attack", 24.0)))
	_q_eff_armor = maxf(0.0, float(spec.get("armor", 8.0)))
	_q_area_mult = maxf(0.6, float(spec.get("area_mult", 1.0)))
	# True WYSIWYG reach locked tightly to the drawn 192x192 spinning battleaxe blade (NO inflated fake circle!)
	_q_whirl_radius = Q_AXE_BLADE_REACH_PX
	_q_blast_radius = clampf(195.0 * _q_area_mult * (1.0 + _q_eff_armor * 0.014), 165.0, 320.0)
	_q_spin_angle = fposmod(
		player_ref.get_facing_vector().angle()
		if player_ref != null and is_instance_valid(player_ref)
		else 0.0,
		TAU
	)
	_q_enemy_hit_cd.clear()
	_q_whoosh_timer = 0.02
	_q_shield_timer = 1.0
	# Cancel any mid-swing primary strike and hand off to full-body 360-deg hammer-throw spin!
	_sweep_state = {"active": false}
	_thrust_state = {"active": false}
	for sp: Node2D in [_sweep_anim, _thrust_anim]:
		if sp != null:
			sp.visible = false
	if _whirl_vortex_rect != null:
		_whirl_vortex_rect.visible = false
	if _thrown_axe_sprite != null:
		_thrown_axe_sprite.visible = false
	if _thrown_axe_shadow != null:
		_thrown_axe_shadow.visible = false
	if _impact_zone_rect != null:
		_impact_zone_rect.visible = false
	if _thrown_axe_sparks != null:
		_thrown_axe_sparks.emitting = false
	if player_ref != null and is_instance_valid(player_ref):
		player_ref.begin_full_body_override(&"axe_whirlwind", fposmod(_q_spin_angle / TAU, 1.0))
	_sync_whirlwind_visuals(0.0)
	if _whirl_sparks != null:
		_whirl_sparks.emitting = true
	if player_ref != null and is_instance_valid(player_ref):
		field_effect_requested.emit({
			"kind": &"aland_axe_whirlwind",
			"pos": player_ref.global_position,
			"pitch": 0.90,
			"trauma": 0.22,
		})


func set_debug_draw_hitboxes(enabled: bool) -> void:
	_debug_draw_hitboxes = enabled
	if not _debug_draw_hitboxes and _debug_draw != null:
		_debug_draw.clear_debug_polygons()


func is_debug_draw_hitboxes_enabled() -> bool:
	return _debug_draw_hitboxes


func reset_field() -> void:
	_strike_parity = 0
	_sweep_state = {"active": false}
	_thrust_state = {"active": false}
	_q_phase = QPhase.NONE
	_q_in_windup_stage = false
	_q_elapsed = 0.0
	_q_enemy_hit_cd.clear()
	for sp: AnimatedSprite2D in [_sweep_anim, _thrust_anim, _burst_anim, _mega_blast_anim]:
		if sp != null:
			sp.stop()
			sp.visible = false
	for spr: Node2D in [
		_thrown_axe_sprite,
		_thrown_axe_shadow,
	]:
		if spr != null:
			spr.visible = false
	if player_ref != null and is_instance_valid(player_ref) and player_ref.get_character_id() == &"aland":
		player_ref.end_full_body_override()
		player_ref.set_weapon_stance(&"armed")
	if _whirl_vortex_rect != null:
		_whirl_vortex_rect.visible = false
	if _impact_zone_rect != null:
		_impact_zone_rect.visible = false
	for pt: CPUParticles2D in [_whirl_sparks, _thrown_axe_sparks, _explosion_sparks]:
		if pt != null:
			pt.emitting = false
	if _debug_draw != null:
		_debug_draw.clear_debug_polygons()


func _physics_process(delta: float) -> void:
	if _q_phase != QPhase.NONE:
		_tick_aland_q_state(delta)

	var dbg_polys: Array[PackedVector2Array] = []
	var dbg_pivot: Vector2 = Vector2.ZERO
	var has_dbg_pivot: bool = false

	if bool(_sweep_state.get("active", false)):
		_tick_active_strike(_sweep_state, _sweep_plane, _sweep_anim, SWEEP_HITBOX, true, delta)
		if _debug_draw_hitboxes and bool(_sweep_state.get("active", false)):
			var s_polys: Array[PackedVector2Array] = MeleePolygonOps.build_world_debug_polygons(
				SWEEP_HITBOX,
				int(_sweep_state["frame"]),
				_sweep_state["visual_origin"] as Vector2,
				float(_sweep_state["aim_angle"]),
				float(_sweep_state["scale"])
			)
			for sp_p: PackedVector2Array in s_polys:
				dbg_polys.append(sp_p)
			dbg_pivot = _sweep_state["visual_origin"] as Vector2
			has_dbg_pivot = true

	if bool(_thrust_state.get("active", false)):
		_tick_active_strike(_thrust_state, _thrust_plane, _thrust_anim, THRUST_HITBOX, false, delta)
		if _debug_draw_hitboxes and bool(_thrust_state.get("active", false)):
			var t_polys: Array[PackedVector2Array] = MeleePolygonOps.build_world_debug_polygons(
				THRUST_HITBOX,
				int(_thrust_state["frame"]),
				_thrust_state["visual_origin"] as Vector2,
				float(_thrust_state["aim_angle"]),
				float(_thrust_state["scale"])
			)
			for tp_p: PackedVector2Array in t_polys:
				dbg_polys.append(tp_p)
			dbg_pivot = _thrust_state["visual_origin"] as Vector2
			has_dbg_pivot = true

	if _debug_draw_hitboxes and _q_phase == QPhase.WHIRLWIND and player_ref != null and is_instance_valid(player_ref):
		dbg_polys.append(_build_whirlwind_axe_debug_polygon(player_ref.global_position, _q_spin_angle))
		dbg_pivot = player_ref.global_position
		has_dbg_pivot = true

	if _debug_draw != null:
		if _debug_draw_hitboxes and not dbg_polys.is_empty():
			_debug_draw.set_debug_polygons(dbg_polys, dbg_pivot, has_dbg_pivot)
		else:
			_debug_draw.clear_debug_polygons()


func trigger_from_spec(spec: Dictionary) -> void:
	# While Q Hammer-Throw is active (whirlwind, flight, embedded charge, or blast), suppress primary swings
	if _q_phase != QPhase.NONE:
		return
	var origin: Vector2 = spec.get("origin", Vector2.ZERO) as Vector2
	var visual_y_offset: float = float(spec.get("visual_y_offset", DEFAULT_VISUAL_Y_OFFSET))
	var follow_player: bool = bool(spec.get("follow_player", true))
	var aim_dir: Vector2 = (spec.get("dir", Vector2.RIGHT) as Vector2).normalized()
	if aim_dir.length_squared() < 0.001:
		aim_dir = Vector2.RIGHT
	var base_damage: float = float(spec.get("damage", 28.0))
	var is_crit: bool = bool(spec.get("is_crit", false))
	var radius: float = float(spec.get("radius", 86.0))
	var kb_mag: float = float(spec.get("knockback", 120.0))
	var awakened: bool = bool(spec.get("awakened", false))

	_strike_parity += 1
	var is_heavy_cleave: bool = (_strike_parity % 2 == 0)
	_start_wide_sweep(
		origin,
		visual_y_offset,
		follow_player,
		aim_dir,
		base_damage,
		is_crit,
		radius,
		kb_mag,
		awakened,
		is_heavy_cleave
	)


func _start_wide_sweep(
	origin: Vector2,
	visual_y_offset: float,
	follow_player: bool,
	aim_dir: Vector2,
	base_damage: float,
	is_crit: bool,
	radius: float,
	kb_mag: float,
	awakened: bool,
	is_heavy_cleave: bool = false
) -> void:
	# Tightly hug Aland's battleaxe reach (~86px base) with 1:1 visual-to-hitbox scaling
	var scale_f: float = clampf(radius / maxf(SWEEP_HITBOX.reference_reach_px, 1.0), 0.52, 1.85)
	var visual_origin: Vector2 = origin + Vector2(0.0, visual_y_offset)
	var dmg_ratio: float = (
		SkillBalance.HALBERD_THRUST_DMG_RATIO if is_heavy_cleave else SkillBalance.HALBERD_SWEEP_DMG_RATIO
	)
	_sweep_state = {
		"active": true,
		"elapsed": 0.0,
		"frame": 0,
		"origin": origin,
		"visual_origin": visual_origin,
		"visual_y_offset": visual_y_offset,
		"follow_player": follow_player,
		"aim_dir": aim_dir,
		"aim_angle": aim_dir.angle(),
		"scale": scale_f,
		"radius": radius,
		"reach": radius,
		"damage": base_damage * dmg_ratio,
		"base_damage": base_damage,
		"is_crit": is_crit,
		"kb_mag": kb_mag,
		"awakened": awakened,
		"is_heavy_cleave": is_heavy_cleave,
		"burst_fired": false,
		"hit_ids": {},
	}
	if _sweep_plane != null and _sweep_anim != null:
		_sweep_plane.global_position = visual_origin
		_sweep_plane.reset_physics_interpolation()
		_sweep_anim.rotation = aim_dir.angle()
		_sweep_anim.scale = Vector2(scale_f, -scale_f if is_heavy_cleave else scale_f)
		_sweep_anim.animation = &"w16_halberd_sweep"
		_sweep_anim.frame = 0
		_sweep_anim.visible = true
		_sweep_anim.stop()
	if player_ref != null and is_instance_valid(player_ref) and player_ref.supports_upper_action():
		var sweep_dur: float = clampf(float(SWEEP_HITBOX.get_frame_count()) / ANIM_FPS, 0.24, 0.30)
		player_ref.trigger_upper_action(
			&"axe_slash",
			aim_dir,
			sweep_dur,
			PlayerController.UpperActionPriority.PRIMARY_ATTACK,
			is_heavy_cleave
		)

	# Evaluate frame 0 immediately so zero-latency impacts register on startup frame
	_evaluate_sweep_frame(_sweep_state, 0)
	if awakened:
		_cut_enemy_orbs_in_sector(origin, aim_dir, radius * 1.08, SkillBalance.HALBERD_SWEEP_HALF_COS)

	field_effect_requested.emit({
		"kind": &"halberd_sweep",
		"pos": origin,
		"awakened": awakened,
		"trauma": (0.075 if awakened else 0.05) if is_heavy_cleave else (0.05 if awakened else 0.035),
	})


func _start_heavy_thrust(
	origin: Vector2,
	visual_y_offset: float,
	follow_player: bool,
	aim_dir: Vector2,
	base_damage: float,
	is_crit: bool,
	reach: float,
	kb_mag: float,
	awakened: bool
) -> void:
	var scale_f: float = clampf(reach / maxf(THRUST_HITBOX.reference_reach_px, 1.0), 0.72, 2.2)
	var visual_origin: Vector2 = origin + Vector2(0.0, visual_y_offset)
	_thrust_state = {
		"active": true,
		"elapsed": 0.0,
		"frame": 0,
		"origin": origin,
		"visual_origin": visual_origin,
		"visual_y_offset": visual_y_offset,
		"follow_player": follow_player,
		"aim_dir": aim_dir,
		"aim_angle": aim_dir.angle(),
		"scale": scale_f,
		"radius": reach,
		"reach": reach,
		"damage": base_damage * SkillBalance.HALBERD_THRUST_DMG_RATIO,
		"base_damage": base_damage,
		"is_crit": is_crit,
		"kb_mag": kb_mag,
		"awakened": awakened,
		"burst_fired": false,
		"hit_ids": {},
	}
	if _thrust_plane != null and _thrust_anim != null:
		_thrust_plane.global_position = visual_origin
		_thrust_plane.reset_physics_interpolation()
		_thrust_anim.rotation = aim_dir.angle()
		_thrust_anim.scale = Vector2(scale_f, scale_f)
		_thrust_anim.animation = &"w16_halberd_thrust"
		_thrust_anim.frame = 0
		_thrust_anim.visible = true
		_thrust_anim.stop()
	if player_ref != null and is_instance_valid(player_ref) and player_ref.supports_upper_action():
		var thrust_dur: float = clampf(float(THRUST_HITBOX.get_frame_count()) / ANIM_FPS, 0.24, 0.30)
		player_ref.trigger_upper_action(
			&"axe_slash", aim_dir, thrust_dur, PlayerController.UpperActionPriority.PRIMARY_ATTACK, true
		)

	# Evaluate frame 0 immediately for instant front-block break responsiveness
	_evaluate_thrust_frame(_thrust_state, 0)

	field_effect_requested.emit({
		"kind": &"halberd_thrust",
		"pos": origin + aim_dir * (reach * 0.7),
		"awakened": awakened,
		"trauma": 0.08 if awakened else 0.055,
	})


func _tick_active_strike(
	st: Dictionary,
	plane: Node2D,
	anim: AnimatedSprite2D,
	profile: MeleeHitboxProfile,
	is_sweep: bool,
	delta: float
) -> void:
	var next_elapsed: float = float(st["elapsed"]) + delta
	st["elapsed"] = next_elapsed
	var total_frames: int = profile.get_frame_count()
	var frame_idx: int = int(floor(next_elapsed * ANIM_FPS))
	if frame_idx >= total_frames:
		st["active"] = false
		if anim != null:
			anim.visible = false
		return

	if bool(st.get("follow_player", true)) and player_ref != null and is_instance_valid(player_ref):
		var new_origin: Vector2 = player_ref.global_position
		st["origin"] = new_origin
		st["visual_origin"] = new_origin + Vector2(0.0, float(st["visual_y_offset"]))
		if plane != null:
			plane.global_position = st["visual_origin"] as Vector2

	st["frame"] = frame_idx
	if anim != null:
		anim.frame = frame_idx

	if is_sweep:
		_evaluate_sweep_frame(st, frame_idx)
		if (
			bool(st.get("is_heavy_cleave", false))
			and bool(st.get("awakened", false))
			and not bool(st.get("burst_fired", false))
			and frame_idx >= 2
		):
			st["burst_fired"] = true
			_fire_awakened_thrust_burst(st)
	else:
		_evaluate_thrust_frame(st, frame_idx)
		if bool(st.get("awakened", false)) and not bool(st.get("burst_fired", false)) and frame_idx >= 2:
			st["burst_fired"] = true
			_fire_awakened_thrust_burst(st)


func _evaluate_sweep_frame(st: Dictionary, frame_idx: int) -> void:
	if not SWEEP_HITBOX.has_active_polygons(frame_idx):
		return
	var origin: Vector2 = st["origin"] as Vector2
	var aim_dir: Vector2 = st["aim_dir"] as Vector2
	var aim_angle: float = float(st["aim_angle"])
	var scale_f: float = float(st["scale"])
	var radius: float = float(st["radius"])
	var dmg: float = float(st["damage"])
	var is_crit: bool = bool(st["is_crit"])
	var kb_mag: float = float(st["kb_mag"])
	var is_heavy_cleave: bool = bool(st.get("is_heavy_cleave", false))
	var hit_ids: Dictionary = st["hit_ids"] as Dictionary

	var focal_pos: Vector2 = origin + aim_dir * (radius * 0.72)
	var candidates: Array[EnemyBase] = _query_ellipse_enemies(origin, radius * 1.15, 16.0, false)
	for enemy: EnemyBase in candidates:
		var eid: int = enemy.spawn_serial_id if enemy.spawn_serial_id > 0 else enemy.get_instance_id()
		if hit_ids.has(eid):
			continue
		var in_poly: bool = MeleePolygonOps.circle_intersects_frame_profile(
			SWEEP_HITBOX,
			frame_idx,
			enemy.global_position,
			enemy.get_ground_footprint_radius(),
			origin,
			aim_angle,
			scale_f
		)
		if not in_poly:
			# Close-range interior cleave check on active swing frames so enemies hugging the axe blade never slip inside the crescent arc
			var in_close_blade: bool = false
			if frame_idx <= 4:
				var rel_e: Vector2 = enemy.global_position - origin
				var eff_dist: float = Vector2(rel_e.x, rel_e.y / PERSPECTIVE_Y).length()
				if eff_dist <= radius * 0.92 + enemy.get_ground_footprint_radius():
					if rel_e.length_squared() < 16.0 or rel_e.normalized().dot(aim_dir) >= SkillBalance.HALBERD_SWEEP_HALF_COS:
						in_close_blade = true
			if not in_close_blade:
				continue
		hit_ids[eid] = true
		var final_dmg: float = dmg
		var is_boss: bool = (
			enemy.enemy_data != null
			and (
				enemy.enemy_data.tier == EnemyData.Tier.BOSS
				or enemy.enemy_data.tier == EnemyData.Tier.MINI_BOSS
			)
		)
		if is_heavy_cleave and is_boss:
			final_dmg *= SkillBalance.HALBERD_BOSS_BONUS_MULT
			var has_shield_syn: bool = (
				player_ref != null
				and player_ref.stats != null
				and player_ref.stats.is_shield_active
			)
			if has_shield_syn or enemy.is_bell_vulnerable():
				final_dmg *= SkillBalance.HALBERD_SHIELD_OR_VULN_BOSS_MULT
		var to_focal: Vector2 = focal_pos - enemy.global_position
		var kb_vec: Vector2 = aim_dir * kb_mag * (0.95 if is_heavy_cleave else 0.55)
		if (
			not is_heavy_cleave
			and to_focal.length() > 14.0
			and enemy.enemy_data != null
			and enemy.enemy_data.tier == EnemyData.Tier.NORMAL
		):
			kb_vec = to_focal.normalized() * minf(kb_mag * 0.75, to_focal.length() * 2.2)
		_emit_hit(
			enemy, final_dmg, is_crit, kb_vec, origin, WEAPON_ID,
			is_heavy_cleave, false, EnemyBase.SurfaceFxMode.NONE, is_heavy_cleave, is_heavy_cleave and not is_boss, false
		)


func _evaluate_thrust_frame(st: Dictionary, frame_idx: int) -> void:
	if not THRUST_HITBOX.has_active_polygons(frame_idx):
		return
	var origin: Vector2 = st["origin"] as Vector2
	var aim_dir: Vector2 = st["aim_dir"] as Vector2
	var aim_angle: float = float(st["aim_angle"])
	var scale_f: float = float(st["scale"])
	var reach: float = float(st["reach"])
	var dmg: float = float(st["damage"])
	var is_crit: bool = bool(st["is_crit"])
	var kb_mag: float = float(st["kb_mag"])
	var hit_ids: Dictionary = st["hit_ids"] as Dictionary

	var query_center: Vector2 = origin + Vector2(aim_dir.x, aim_dir.y * PERSPECTIVE_Y) * (reach * 0.52)
	var candidates: Array[EnemyBase] = _query_circle_enemies(query_center, reach * 0.72 + 48.0, false)
	for enemy: EnemyBase in candidates:
		var eid: int = enemy.spawn_serial_id if enemy.spawn_serial_id > 0 else enemy.get_instance_id()
		if hit_ids.has(eid):
			continue
		if not MeleePolygonOps.circle_intersects_frame_profile(
			THRUST_HITBOX,
			frame_idx,
			enemy.global_position,
			enemy.get_ground_footprint_radius(),
			origin,
			aim_angle,
			scale_f
		):
			continue
		hit_ids[eid] = true
		var final_dmg: float = dmg
		var is_boss: bool = (
			enemy.enemy_data != null
			and (
				enemy.enemy_data.tier == EnemyData.Tier.BOSS
				or enemy.enemy_data.tier == EnemyData.Tier.MINI_BOSS
			)
		)
		if is_boss:
			final_dmg *= SkillBalance.HALBERD_BOSS_BONUS_MULT
			var has_shield_syn: bool = (
				player_ref != null
				and player_ref.stats != null
				and player_ref.stats.is_shield_active
			)
			if has_shield_syn or enemy.is_bell_vulnerable():
				final_dmg *= SkillBalance.HALBERD_SHIELD_OR_VULN_BOSS_MULT
		_emit_hit(
			enemy,
			final_dmg,
			is_crit,
			aim_dir * kb_mag * 1.25,
			origin,
			WEAPON_ID,
			true,
			false,
			EnemyBase.SurfaceFxMode.NONE,
			true,
			not is_boss,
			false
		)


func _fire_awakened_thrust_burst(st: Dictionary) -> void:
	var origin: Vector2 = st["origin"] as Vector2
	var aim_dir: Vector2 = st["aim_dir"] as Vector2
	var reach: float = float(st["reach"])
	var base_damage: float = float(st.get("base_damage", 28.0))
	var is_crit: bool = bool(st["is_crit"])
	var kb_mag: float = float(st["kb_mag"])
	var focal_pos: Vector2 = origin + Vector2(aim_dir.x, aim_dir.y * PERSPECTIVE_Y) * (reach * 0.85)
	if _burst_anim != null:
		_burst_anim.global_position = focal_pos + Vector2(0.0, float(st["visual_y_offset"]) * 0.65)
		_burst_anim.reset_physics_interpolation()
		_burst_anim.scale = Vector2(1.45, 1.45)
		_burst_anim.visible = true
		_burst_anim.stop()
		_burst_anim.frame = 0
		_burst_anim.play(&"w10_mine_blast")
	var burst_r: float = SkillBalance.HALBERD_AWAKENED_BURST_RADIUS_PX
	var burst_dmg: float = base_damage * SkillBalance.HALBERD_AWAKENED_BURST_MULT
	var b_hits: Array[EnemyBase] = _query_ellipse_enemies(focal_pos, burst_r, 6.0, false)
	for enemy: EnemyBase in b_hits:
		var push: Vector2 = (enemy.global_position - focal_pos).normalized() * (kb_mag * 0.8)
		_emit_hit(
			enemy, burst_dmg, is_crit, push, focal_pos, WEAPON_ID,
			true, false, EnemyBase.SurfaceFxMode.BURN, true, false, false
		)


func _sample_whirlwind_tip_offset(angle_rad: float) -> Vector2:
	var n: int = Q_WHIRL_TIP_OFFSETS.size()
	var f_pos: float = fposmod(angle_rad / TAU, 1.0) * float(n)
	var i0: int = int(floor(f_pos)) % n
	var i1: int = (i0 + 1) % n
	var frac: float = f_pos - floor(f_pos)
	return Q_WHIRL_TIP_OFFSETS[i0].lerp(Q_WHIRL_TIP_OFFSETS[i1], frac)


func _build_whirlwind_axe_debug_polygon(ppos: Vector2, blade_angle: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var steps: int = 6
	var a_start: float = blade_angle - Q_AXE_BLADE_HALF_ARC
	var a_end: float = blade_angle + Q_AXE_BLADE_HALF_ARC
	for i: int in range(steps + 1):
		var a: float = lerpf(a_start, a_end, float(i) / float(steps))
		pts.append(ppos + Vector2(cos(a) * _q_whirl_radius, sin(a) * _q_whirl_radius * PERSPECTIVE_Y))
	for i: int in range(steps, -1, -1):
		var a: float = lerpf(a_start, a_end, float(i) / float(steps))
		pts.append(ppos + Vector2(cos(a) * Q_AXE_HAFT_INNER_PX, sin(a) * Q_AXE_HAFT_INNER_PX * PERSPECTIVE_Y))
	return pts


func _is_angle_in_swept_arc(test_ang: float, arc_start: float, sweep_span: float, half_pad: float) -> bool:
	var total_span: float = sweep_span + half_pad * 2.0
	if total_span >= TAU:
		return true
	var delta_from_start: float = fposmod(test_ang - (arc_start - half_pad), TAU)
	return delta_from_start <= total_span


func _sync_whirlwind_visuals(_spin_progress: float) -> void:
	if player_ref == null or not is_instance_valid(player_ref):
		return
	# Never draw an artificial outer circle; the 192x192 spinning battleaxe itself defines the strike zone!
	if _whirl_vortex_rect != null:
		_whirl_vortex_rect.visible = false
	if _whirl_sparks != null:
		var tip_world: Vector2 = player_ref.global_position + _sample_whirlwind_tip_offset(_q_spin_angle)
		_whirl_sparks.global_position = tip_world
		_whirl_sparks.amount = 28 if _q_in_windup_stage else 14


func _pick_axe_throw_target() -> Vector2:
	var ppos: Vector2 = player_ref.global_position if player_ref != null and is_instance_valid(player_ref) else Vector2.ZERO
	var fdir: Vector2 = player_ref.get_facing_vector() if player_ref != null and is_instance_valid(player_ref) else Vector2.RIGHT
	var candidates: Array[EnemyBase] = _query_ellipse_enemies(ppos, 340.0, 24.0, false)
	var best_pos: Vector2 = ppos + Vector2(fdir.x, fdir.y * PERSPECTIVE_Y).normalized() * 220.0
	var best_score: float = -1.0
	for enemy: EnemyBase in candidates:
		if not is_instance_valid(enemy) or not enemy.visible:
			continue
		var dist_p: float = enemy.global_position.distance_to(ppos)
		if dist_p < 48.0 or dist_p > 340.0:
			continue
		var cluster_score: float = 1.0
		for other: EnemyBase in candidates:
			if is_instance_valid(other) and other.visible and other.global_position.distance_to(enemy.global_position) <= 135.0:
				cluster_score += 1.0
		if cluster_score > best_score:
			best_score = cluster_score
			best_pos = enemy.global_position
	if stage_ref != null and stage_ref.has_method("clamp_position_to_arena"):
		best_pos = stage_ref.call("clamp_position_to_arena", best_pos) as Vector2
	return best_pos.round()


func _tick_aland_q_state(delta: float) -> void:
	_q_elapsed += delta
	match _q_phase:
		QPhase.WHIRLWIND:
			if player_ref == null or not is_instance_valid(player_ref) or player_ref.get_character_id() != &"aland":
				reset_field()
				return
			var prog: float = clampf(_q_elapsed / maxf(_q_spin_duration, 0.1), 0.0, 1.0)
			# Stage 1 (0..4s): accelerating 192x192 Olympic V-pose hammer-throw spin;
			# Stage 2 (final 1.0s): peak-RPM overdrive windup on the SAME seamless 16-frame animation before 5s release!
			var in_final_windup: bool = (_q_spin_duration > Q_WINDUP_LAST_SEC + 0.1) and (_q_elapsed >= _q_spin_duration - Q_WINDUP_LAST_SEC)
			if in_final_windup and not _q_in_windup_stage:
				_q_in_windup_stage = true
				player_ref.play_empower_absorb_feedback(Color(1.0, 0.90, 0.44, 1.0))
				field_effect_requested.emit({
					"kind": &"aland_axe_whirlwind",
					"pos": player_ref.global_position,
					"pitch": 1.48,
					"trauma": 0.16,
				})
			var prev_angle: float = _q_spin_angle
			var omega: float = (
				lerpf(3.4 * TAU, 5.2 * TAU, clampf((_q_elapsed - (_q_spin_duration - Q_WINDUP_LAST_SEC)) / Q_WINDUP_LAST_SEC, 0.0, 1.0))
				if _q_in_windup_stage
				else lerpf(1.35 * TAU, 3.4 * TAU, prog * prog)
			)
			var delta_angle: float = omega * delta
			_q_spin_angle = fposmod(prev_angle + delta_angle, TAU)
			player_ref.set_full_body_override_phase(_q_spin_angle / TAU)
			_sync_whirlwind_visuals(prog)

			var ppos: Vector2 = player_ref.global_position
			_cut_enemy_orbs_in_sector(ppos, Vector2(cos(_q_spin_angle), sin(_q_spin_angle)), _q_whirl_radius * 1.04, 0.25)

			# Tick per-enemy blade-hit cooldowns so every monster is struck at the EXACT moment the spinning axe blade sweeps through it
			var expired_ids: Array = []
			for eid_k: Variant in _q_enemy_hit_cd.keys():
				var rem: float = float(_q_enemy_hit_cd[eid_k]) - delta
				if rem <= 0.0:
					expired_ids.append(eid_k)
				else:
					_q_enemy_hit_cd[eid_k] = rem
			for eid_k: Variant in expired_ids:
				_q_enemy_hit_cd.erase(eid_k)

			var spin_dmg: float = _q_base_atk * (1.15 + prog * 0.50) * (1.0 + _q_eff_armor * 0.018)
			var per_enemy_cd: float = 0.16 if _q_in_windup_stage else lerpf(0.28, 0.18, prog)
			var hits: Array[EnemyBase] = _query_ellipse_enemies(ppos, _q_whirl_radius, 8.0, false)
			for enemy: EnemyBase in hits:
				var eid: int = enemy.spawn_serial_id if enemy.spawn_serial_id > 0 else enemy.get_instance_id()
				if _q_enemy_hit_cd.has(eid):
					continue
				var rel: Vector2 = enemy.global_position - ppos
				var dist_25d: float = Vector2(rel.x, rel.y / PERSPECTIVE_Y).length()
				if dist_25d > _q_whirl_radius + enemy.get_ground_footprint_radius():
					continue
				if dist_25d > 24.0:
					var e_ang: float = atan2(rel.y / PERSPECTIVE_Y, rel.x)
					if not _is_angle_in_swept_arc(e_ang, prev_angle, delta_angle, Q_AXE_BLADE_HALF_ARC):
						continue
				_q_enemy_hit_cd[eid] = per_enemy_cd
				var push_d: Vector2 = rel.normalized() if rel.length_squared() > 1.0 else Vector2(cos(_q_spin_angle), sin(_q_spin_angle))
				var tang: Vector2 = Vector2(-push_d.y, push_d.x)
				var launch_spd: float = 350.0 if _q_in_windup_stage else lerpf(240.0, 300.0, prog)
				var launch_vel: Vector2 = push_d * launch_spd + tang * (launch_spd * 0.42)
				var peak_h: float = 74.0 if _q_in_windup_stage else lerpf(48.0, 62.0, prog)
				var arc_dur: float = 0.62 if _q_in_windup_stage else 0.52
				var spin_sign: float = 1.0 if push_d.x >= 0.0 else -1.0
				_emit_hit(
					enemy, spin_dmg, _q_in_windup_stage or prog > 0.65, (push_d * 105.0 + tang * 65.0), ppos, WEAPON_ID,
					true, false, EnemyBase.SurfaceFxMode.NONE, false, false, false
				)
				if is_instance_valid(enemy) and enemy.visible:
					enemy.launch_parabolic_arc(launch_vel, peak_h, arc_dur, spin_sign * 11.5)

			_q_whoosh_timer -= delta
			if _q_whoosh_timer <= 0.0:
				_q_whoosh_timer = lerpf(0.34, 0.17, prog)
				field_effect_requested.emit({
					"kind": &"aland_axe_whirlwind",
					"pos": ppos,
					"pitch": lerpf(0.86, 1.38, prog),
					"trauma": 0.025,
				})

			_q_shield_timer -= delta
			if _q_shield_timer <= 0.0:
				_q_shield_timer = 1.0
				var hc_s: HealthComponent = player_ref.get_health_component()
				if hc_s != null and not hc_s.is_dead:
					hc_s.add_shield(hc_s.max_hp * 0.04, true, maxf(hc_s.max_shield, hc_s.max_hp * 0.65))

			if _q_elapsed >= _q_spin_duration:
				_begin_q_axe_throw()

		QPhase.THROW_FLIGHT:
			# Wait for exact hand-release frame of upper_axe_throw so zero double-axe ever appears!
			if _q_elapsed < Q_THROW_RELEASE_DELAY_SEC:
				if _thrown_axe_sprite != null:
					_thrown_axe_sprite.visible = false
				if _thrown_axe_shadow != null:
					_thrown_axe_shadow.visible = false
				if _thrown_axe_sparks != null:
					_thrown_axe_sparks.emitting = false
				return
			var flight_t: float = _q_elapsed - Q_THROW_RELEASE_DELAY_SEC
			var air_dur: float = maxf(Q_THROW_FLIGHT_SEC - Q_THROW_RELEASE_DELAY_SEC, 0.12)
			var t: float = clampf(flight_t / air_dur, 0.0, 1.0)
			var ground_pos: Vector2 = _q_throw_start.lerp(_q_throw_target, t)
			var arc_h: float = 4.0 * 88.0 * t * (1.0 - t)
			var axe_pos: Vector2 = ground_pos + Vector2(0.0, -24.0 - arc_h)
			if _thrown_axe_sprite != null:
				_thrown_axe_sprite.global_position = axe_pos
				_thrown_axe_sprite.rotation += 19.0 * delta
				_thrown_axe_sprite.scale = Vector2(1.26, 1.26)
				_thrown_axe_sprite.visible = true
			if _thrown_axe_shadow != null:
				_thrown_axe_shadow.global_position = ground_pos
				var sh_sc: float = lerpf(1.45, 0.82, clampf(arc_h / 88.0, 0.0, 1.0))
				_thrown_axe_shadow.scale = Vector2(sh_sc, sh_sc)
				_thrown_axe_shadow.visible = true
			if _thrown_axe_sparks != null:
				_thrown_axe_sparks.global_position = axe_pos
				_thrown_axe_sparks.emitting = true
			if t >= 1.0:
				_begin_q_embed_charge()

		QPhase.EMBED_CHARGE:
			var p: float = clampf(_q_elapsed / Q_EMBED_CHARGE_SEC, 0.0, 1.0)
			if _thrown_axe_sprite != null:
				var jitter_amp: float = lerpf(1.2, 4.2, p)
				var jx: float = sin(_q_elapsed * 95.0) * jitter_amp
				var jy: float = cos(_q_elapsed * 82.0) * jitter_amp * 0.5
				_thrown_axe_sprite.global_position = _q_throw_target + Vector2(jx, -24.0 + jy)
				var glow: float = lerpf(1.05, 1.85, p * p)
				_thrown_axe_sprite.modulate = Color(glow, glow * 0.96, lerpf(1.0, 0.72, p), 1.0)
			if _impact_zone_rect != null:
				_impact_zone_rect.set_instance_shader_parameter(&"mode", 0.0)
				_impact_zone_rect.set_instance_shader_parameter(&"progress", p)
				_impact_zone_rect.set_instance_shader_parameter(&"fade_alpha", 1.0)
			if _q_elapsed >= Q_EMBED_CHARGE_SEC:
				_trigger_q_mega_explosion()

		QPhase.BLAST_AFTERGLOW:
			var bp: float = clampf(_q_elapsed / Q_BLAST_AFTERGLOW_SEC, 0.0, 1.0)
			if _impact_zone_rect != null:
				_impact_zone_rect.set_instance_shader_parameter(&"mode", 1.0)
				_impact_zone_rect.set_instance_shader_parameter(&"progress", bp)
				_impact_zone_rect.set_instance_shader_parameter(&"fade_alpha", 1.0 - bp * 0.85)
			if _q_elapsed >= Q_BLAST_AFTERGLOW_SEC:
				if _impact_zone_rect != null:
					_impact_zone_rect.visible = false
				_q_phase = QPhase.NONE
				_q_elapsed = 0.0
				if player_ref != null and is_instance_valid(player_ref) and player_ref.get_character_id() == &"aland":
					player_ref.set_weapon_stance(&"armed")
					player_ref.play_empower_absorb_feedback(Color(1.0, 0.88, 0.40, 1.0))


func _begin_q_axe_throw() -> void:
	_q_phase = QPhase.THROW_FLIGHT
	_q_elapsed = 0.0
	if _whirl_vortex_rect != null:
		_whirl_vortex_rect.visible = false
	if _whirl_sparks != null:
		_whirl_sparks.emitting = false
	_q_throw_start = (
		player_ref.global_position
		if player_ref != null and is_instance_valid(player_ref)
		else Vector2.ZERO
	)
	_q_throw_target = _pick_axe_throw_target()
	if player_ref != null and is_instance_valid(player_ref):
		player_ref.end_full_body_override()
		var throw_dir: Vector2 = (_q_throw_target - _q_throw_start).normalized()
		if throw_dir.length_squared() < 0.01:
			throw_dir = player_ref.get_facing_vector()
		player_ref.set_facing_cardinal(throw_dir)
		player_ref.set_weapon_stance(&"unarmed")
		player_ref.trigger_upper_action(
			&"axe_throw", throw_dir, 0.24, PlayerController.UpperActionPriority.SKILL_CAST, false
		)
	if _thrown_axe_sprite != null:
		_thrown_axe_sprite.offset = Vector2.ZERO
		_thrown_axe_sprite.modulate = Color.WHITE
		_thrown_axe_sprite.global_position = _q_throw_start + Vector2(0.0, -28.0)
		_thrown_axe_sprite.visible = false
	if _thrown_axe_sparks != null:
		_thrown_axe_sparks.global_position = _q_throw_start + Vector2(0.0, -28.0)
		_thrown_axe_sparks.emitting = false
	field_effect_requested.emit({
		"kind": &"aland_axe_throw",
		"pos": _q_throw_start,
		"target_pos": _q_throw_target,
		"trauma": 0.24,
	})


func _begin_q_embed_charge() -> void:
	_q_phase = QPhase.EMBED_CHARGE
	_q_elapsed = 0.0
	if _thrown_axe_sprite != null:
		_thrown_axe_sprite.global_position = _q_throw_target + Vector2(0.0, -24.0)
		_thrown_axe_sprite.rotation = PI * 0.5 + 0.14
		_thrown_axe_sprite.offset = Vector2(-12.0, 0.0)
		_thrown_axe_sprite.scale = Vector2(1.32, 1.32)
		_thrown_axe_sprite.visible = true
	if _thrown_axe_shadow != null:
		_thrown_axe_shadow.global_position = _q_throw_target
		_thrown_axe_shadow.scale = Vector2(1.6, 1.6)
		_thrown_axe_shadow.visible = true
	if _thrown_axe_sparks != null:
		_thrown_axe_sparks.global_position = _q_throw_target + Vector2(0.0, -14.0)
		_thrown_axe_sparks.emitting = true
	if _impact_zone_rect != null:
		var half_w: float = ceilf(_q_blast_radius + 18.0)
		var half_h: float = ceilf(_q_blast_radius * PERSPECTIVE_Y + 18.0)
		_impact_zone_rect.position = _q_throw_target - Vector2(half_w, half_h)
		_impact_zone_rect.size = Vector2(half_w * 2.0, half_h * 2.0)
		_impact_zone_rect.set_instance_shader_parameter(&"effect_radius_px", _q_blast_radius)
		_impact_zone_rect.set_instance_shader_parameter(&"rect_half_w", half_w)
		_impact_zone_rect.set_instance_shader_parameter(&"rect_half_h", half_h)
		_impact_zone_rect.set_instance_shader_parameter(&"mode", 0.0)
		_impact_zone_rect.set_instance_shader_parameter(&"progress", 0.0)
		_impact_zone_rect.set_instance_shader_parameter(&"fade_alpha", 1.0)
		_impact_zone_rect.visible = true
	# Landing slam impact + brief 0.6s pin-stun so enemies feel the axe smash into the earth!
	var slam_dmg: float = _q_base_atk * 1.45 * (1.0 + _q_eff_armor * 0.02)
	var slam_hits: Array[EnemyBase] = _query_ellipse_enemies(_q_throw_target, _q_blast_radius * 0.72, 10.0, false)
	for enemy: EnemyBase in slam_hits:
		enemy.apply_marrow_stun(0.6, 1.5)
		_emit_hit(
			enemy, slam_dmg, false, Vector2.ZERO, _q_throw_target, WEAPON_ID,
			true, false, EnemyBase.SurfaceFxMode.NONE, true, true, false
		)
	field_effect_requested.emit({
		"kind": &"aland_axe_land",
		"pos": _q_throw_target,
		"trauma": 0.22,
	})


func _trigger_q_mega_explosion() -> void:
	_q_phase = QPhase.BLAST_AFTERGLOW
	_q_elapsed = 0.0
	if _thrown_axe_sprite != null:
		_thrown_axe_sprite.visible = false
		_thrown_axe_sprite.modulate = Color.WHITE
		_thrown_axe_sprite.offset = Vector2.ZERO
	if _thrown_axe_shadow != null:
		_thrown_axe_shadow.visible = false
	if _thrown_axe_sparks != null:
		_thrown_axe_sparks.emitting = false
	if _mega_blast_anim != null:
		_mega_blast_anim.global_position = _q_throw_target + Vector2(0.0, -22.0)
		_mega_blast_anim.reset_physics_interpolation()
		var blast_sc: float = clampf((_q_blast_radius / 165.0) * 2.15, 1.85, 2.85)
		_mega_blast_anim.scale = Vector2(blast_sc, blast_sc)
		_mega_blast_anim.modulate = Color(1.0, 0.94, 0.66, 0.96)
		_mega_blast_anim.visible = true
		_mega_blast_anim.stop()
		_mega_blast_anim.frame = 0
		_mega_blast_anim.play(&"w10_mine_blast")
	if _explosion_sparks != null:
		_explosion_sparks.global_position = _q_throw_target + Vector2(0.0, -18.0)
		_explosion_sparks.restart()
		_explosion_sparks.emitting = true
	if _impact_zone_rect != null:
		_impact_zone_rect.set_instance_shader_parameter(&"mode", 1.0)
		_impact_zone_rect.set_instance_shader_parameter(&"progress", 0.0)
		_impact_zone_rect.set_instance_shader_parameter(&"fade_alpha", 1.0)
		_impact_zone_rect.visible = true
	# Shatter all enemy light orbs + massive armor-scaled guaranteed-crit explosion!
	_cut_enemy_orbs_in_sector(_q_throw_target, Vector2.RIGHT, _q_blast_radius * 1.18, -1.0)
	var mega_dmg: float = _q_base_atk * 5.2 * (1.0 + _q_eff_armor * 0.03)
	var blast_hits: Array[EnemyBase] = _query_ellipse_enemies(_q_throw_target, _q_blast_radius, 12.0, false)
	for enemy: EnemyBase in blast_hits:
		var rel: Vector2 = enemy.global_position - _q_throw_target
		var push: Vector2 = rel.normalized() if rel.length_squared() > 1.0 else Vector2.RIGHT
		enemy.apply_marrow_stun(1.4, 2.0)
		_emit_hit(
			enemy, mega_dmg, true, push * 340.0, _q_throw_target, WEAPON_ID,
			true, false, EnemyBase.SurfaceFxMode.BURN, true, true, false
		)
	field_effect_requested.emit({
		"kind": &"aland_axe_explode",
		"pos": _q_throw_target,
		"radius": _q_blast_radius,
		"trauma": 0.50,
	})
