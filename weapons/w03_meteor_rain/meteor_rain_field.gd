class_name MeteorRainField
extends Node2D
## Scene-First W03 Meteor Rain / Awakened Starfall Cataclysm controller (0 runtime node creation).
## Single High-Sky Celestial Starlight Rift per volley ('一次施法一道高空破天星隙，多颗陨星同源扇出'):
## 1) One radiant golden-white starlight sky-rift tears open high in the upper heavens
## 2) All meteors in the volley (and Awakened crit companion meteors) pulse out from that single
## rift
## 3) Each meteor fans along its exact angle to smash dead-center onto its target monster's
## footprint.

signal meteor_hit_requested(
	enemy: EnemyBase,
	damage: float,
	is_crit: bool,
	knockback: Vector2,
	impact_pos: Vector2,
	is_aftershock: bool
)
signal crater_tick_requested(
	enemy: EnemyBase,
	damage: float,
	crater_pos: Vector2
)
signal meteor_impact_pulsed(
	world_pos: Vector2,
	radius: float,
	is_awakened: bool,
	is_aftershock: bool
)

const WEAPON_ID: StringName = &"w03_meteor_rain"
const PERSPECTIVE_Y: float = 0.62
const MAX_VOLLEY_RIFTS: int = 3
const MAX_METEOR_SLOTS: int = 10
const MAX_IMPACT_SLOTS: int = 10
const MAX_CRATER_SLOTS: int = 16
const BASE_VISUAL_RADIUS: float = 68.0
const FOOT_ANCHOR_OFFSET: Vector2 = Vector2(0.0, 2.0)
const RIFT_OPEN_SEC: float = 0.14
const RIFT_CLOSE_SEC: float = 0.24
const SKY_RIFT_HEAD_GAP_PX: float = 160.0
const SKY_RIFT_TOP_MARGIN_PX: float = 28.0
const SKY_RIFT_BOTTOM_MARGIN_PX: float = 220.0
const CRATER_COOL_TAIL_SEC: float = 1.45
const SCORCH_TOTAL_SEC: float = 2.15
const MOLTEN_CRATER_TEX: Texture2D = preload(
	"res://weapons/w03_meteor_rain/vfx_meteor_crater_96x64.png"
)
const STONE_SCORCH_TEX: Texture2D = preload(
	"res://weapons/w03_meteor_rain/vfx_meteor_scorch_80x56.png"
)

var stage_ref: StageFieldBase = null
var _spatial_grid: SpatialGrid = null
var _grid_scratch: Array[EnemyBase] = []
var _crater_mat: Material = null
var _pending_queue: Array[Dictionary] = []
var _rift_states: Array[Dictionary] = []
var _meteor_states: Array[Dictionary] = []
var _impact_states: Array[Dictionary] = []
var _crater_states: Array[Dictionary] = []

var _next_rift_idx: int = 0
var _next_meteor_idx: int = 0
var _next_impact_idx: int = 0
var _next_crater_idx: int = 0
var _seed_counter: int = 0
var _last_fall_sfx_msec: int = -9999
var _last_impact_sfx_msec: int = -9999

var _rift_roots: Array[Node2D] = []
var _rift_glows: Array[Sprite2D] = []
var _rift_anims: Array[AnimatedSprite2D] = []

var _target_slots: Array[Node2D] = []
var _target_shadows: Array[Sprite2D] = []
var _reticle_outers: Array[Sprite2D] = []
var _reticle_inners: Array[Sprite2D] = []

var _meteor_slots: Array[Node2D] = []
var _head_pivots: Array[Node2D] = []
var _meteor_anims: Array[AnimatedSprite2D] = []
var _meteor_ghosts: Array[AnimatedSprite2D] = []

var _impact_slots: Array[Node2D] = []
var _plume_anims: Array[AnimatedSprite2D] = []
var _shock_anims: Array[AnimatedSprite2D] = []

var _crater_slots: Array[Sprite2D] = []
var _crater_fire_pivots: Array[Node2D] = []
var _crater_fire_anims: Array[AnimatedSprite2D] = []


static func compute_elliptical_distance(origin: Vector2, world_pos: Vector2) -> float:
	var rel: Vector2 = world_pos - origin
	return Vector2(rel.x, rel.y / PERSPECTIVE_Y).length()


static func _sync_crater_packed_color(
	sp: Sprite2D, heat: float, weather: float, phase: float
) -> void:
	sp.self_modulate = Color(
		clampf(heat, 0.0, 1.0),
		clampf(1.0 - weather, 0.0, 1.0),
		clampf(fposmod(phase, TAU) / TAU, 0.0, 1.0),
		1.0
	)


func _ready() -> void:
	_cache_scene_slots()
	_init_state_tables()
	reset_field()


func _cache_scene_slots() -> void:
	var targets_layer: Node2D = $TargetsLayer as Node2D
	var rifts_layer: Node2D = $RiftsLayer as Node2D
	var meteors_layer: Node2D = $MeteorsLayer as Node2D
	var impacts_layer: Node2D = $ImpactsLayer as Node2D
	var craters_layer: Node2D = $CratersLayer as Node2D

	_rift_roots.clear()
	_rift_glows.clear()
	_rift_anims.clear()
	for i: int in range(MAX_VOLLEY_RIFTS):
		var r_root: Node2D = rifts_layer.get_node("VolleyRift%d" % i) as Node2D
		_rift_roots.append(r_root)
		_rift_glows.append(r_root.get_node("RiftGlow") as Sprite2D)
		_rift_anims.append(r_root.get_node("RiftAnim") as AnimatedSprite2D)

	_target_slots.clear()
	_target_shadows.clear()
	_reticle_outers.clear()
	_reticle_inners.clear()
	_meteor_slots.clear()
	_head_pivots.clear()
	_meteor_anims.clear()
	_meteor_ghosts.clear()

	for i: int in range(MAX_METEOR_SLOTS):
		var t_slot: Node2D = targets_layer.get_node("Target%d" % i) as Node2D
		_target_slots.append(t_slot)
		_target_shadows.append(t_slot.get_node("ShadowSprite") as Sprite2D)
		_reticle_outers.append(t_slot.get_node("ReticleOuter") as Sprite2D)
		_reticle_inners.append(t_slot.get_node("InnerPivot/ReticleInner") as Sprite2D)

		var m_slot: Node2D = meteors_layer.get_node("Meteor%d" % i) as Node2D
		var h_piv: Node2D = m_slot.get_node("HeadPivot") as Node2D
		_meteor_slots.append(m_slot)
		_head_pivots.append(h_piv)
		_meteor_anims.append(h_piv.get_node("MeteorAnim") as AnimatedSprite2D)
		_meteor_ghosts.append(h_piv.get_node("MeteorGhost") as AnimatedSprite2D)

	_impact_slots.clear()
	_plume_anims.clear()
	_shock_anims.clear()
	for i: int in range(MAX_IMPACT_SLOTS):
		var imp_slot: Node2D = impacts_layer.get_node("Impact%d" % i) as Node2D
		_impact_slots.append(imp_slot)
		_plume_anims.append(imp_slot.get_node("PlumeAnim") as AnimatedSprite2D)
		_shock_anims.append(imp_slot.get_node("ShockAnim") as AnimatedSprite2D)

	_crater_slots.clear()
	_crater_fire_pivots.clear()
	_crater_fire_anims.clear()
	for i: int in range(MAX_CRATER_SLOTS):
		var c_sp: Sprite2D = craters_layer.get_node("Crater%d" % i) as Sprite2D
		_crater_slots.append(c_sp)
		_crater_fire_pivots.append(c_sp.get_node("FirePivot") as Node2D)
		_crater_fire_anims.append(c_sp.get_node("FirePivot/FireAnim") as AnimatedSprite2D)


func _init_state_tables() -> void:
	_rift_states.clear()
	for i: int in range(MAX_VOLLEY_RIFTS):
		_rift_states.append({
			"active": false,
			"pos": Vector2.ZERO,
			"elapsed": 0.0,
			"hold_until": 0.40,
			"base_scale": 1.35,
			"pulse": 0.0,
		})

	_meteor_states.clear()
	for i: int in range(MAX_METEOR_SLOTS):
		_meteor_states.append({
			"active": false,
			"rift_idx": 0,
			"target_enemy": null,
			"start_pos": Vector2.ZERO,
			"target_pos": Vector2.ZERO,
			"head_scale": 1.0,
			"elapsed": 0.0,
			"duration": SkillBalance.METEOR_STRIKE_DELAY_SEC,
			"damage": 24.0,
			"is_crit": false,
			"radius": BASE_VISUAL_RADIUS,
			"knockback": 135.0,
			"awakened": false,
			"is_aftershock": false,
			"phase": 0.0,
		})

	_impact_states.clear()
	for i: int in range(MAX_IMPACT_SLOTS):
		_impact_states.append({
			"active": false,
			"elapsed": 0.0,
			"duration": 0.42,
		})

	_crater_states.clear()
	for i: int in range(MAX_CRATER_SLOTS):
		_crater_states.append({
			"active": false,
			"burning": false,
			"pos": Vector2.ZERO,
			"elapsed": 0.0,
			"burn_duration": SkillBalance.METEOR_CRATER_DURATION_SEC,
			"total_duration": SkillBalance.METEOR_CRATER_DURATION_SEC + CRATER_COOL_TAIL_SEC,
			"tick_timer": SkillBalance.METEOR_CRATER_TICK_SEC,
			"tick_damage": 10.0,
			"radius": 60.0,
			"heat": 0.0,
			"weather": 0.0,
			"phase": 0.0,
		})


func bind_spatial_grid(grid: SpatialGrid) -> void:
	_spatial_grid = grid


func _query_ellipse_enemies(center: Vector2, radius: float, pad: float) -> Array[EnemyBase]:
	if _spatial_grid != null:
		_spatial_grid.query_ellipse_ground(center, radius, PERSPECTIVE_Y, pad, _grid_scratch, true)
		return _grid_scratch
	_grid_scratch.clear()
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase:
			var e: EnemyBase = node as EnemyBase
			if e.visible and e.is_within_ground_ellipse(center, radius, pad, PERSPECTIVE_Y):
				_grid_scratch.append(e)
	return _grid_scratch


func reset_field() -> void:
	_pending_queue.clear()
	if _crater_mat == null and not _crater_slots.is_empty() and _crater_slots[0].material != null:
		_crater_mat = _crater_slots[0].material
	for i: int in range(MAX_VOLLEY_RIFTS):
		if i < _rift_states.size():
			_rift_states[i]["active"] = false
		if i < _rift_roots.size() and _rift_roots[i] != null:
			_rift_roots[i].visible = false
		if i < _rift_anims.size() and _rift_anims[i] != null:
			_rift_anims[i].stop()

	for i: int in range(MAX_METEOR_SLOTS):
		if i < _meteor_states.size():
			_meteor_states[i]["active"] = false
			_meteor_states[i]["target_enemy"] = null
		if i < _target_slots.size() and _target_slots[i] != null:
			_target_slots[i].visible = false
		if i < _meteor_slots.size() and _meteor_slots[i] != null:
			_meteor_slots[i].visible = false
		if i < _meteor_anims.size() and _meteor_anims[i] != null:
			_meteor_anims[i].stop()
		if i < _meteor_ghosts.size() and _meteor_ghosts[i] != null:
			_meteor_ghosts[i].stop()

	for i: int in range(MAX_IMPACT_SLOTS):
		if i < _impact_states.size():
			_impact_states[i]["active"] = false
		if i < _impact_slots.size() and _impact_slots[i] != null:
			_impact_slots[i].visible = false
		if i < _plume_anims.size() and _plume_anims[i] != null:
			_plume_anims[i].stop()
		if i < _shock_anims.size() and _shock_anims[i] != null:
			_shock_anims[i].stop()

	for i: int in range(MAX_CRATER_SLOTS):
		if i < _crater_states.size():
			_crater_states[i]["active"] = false
		if i < _crater_fire_anims.size() and _crater_fire_anims[i] != null:
			_crater_fire_anims[i].stop()
		if i < _crater_slots.size() and _crater_slots[i] != null:
			_crater_slots[i].visible = false


func trigger_meteor_volley(strikes: Array[Dictionary]) -> void:
	if strikes.is_empty():
		return

	# Open ONE grand radiant starlight sky-rift high in the upper sky for this entire volley!
	var rift_pos: Vector2 = _compute_high_sky_rift_pos(strikes)
	var max_delay: float = 0.0
	var any_awakened: bool = false
	for item: Dictionary in strikes:
		max_delay = maxf(max_delay, float(item.get("delay", 0.0)))
		if bool(item.get("awakened", false)):
			any_awakened = true

	var rift_idx: int = _open_volley_rift(
		rift_pos,
		RIFT_OPEN_SEC + max_delay + 0.30,
		1.48 if any_awakened else 1.32
	)

	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_fall_sfx_msec >= 90:
		_last_fall_sfx_msec = now_msec
		AudioManager.play_sfx_named("meteor_fall", "SFX_Weapon", 0.05, -4.5)

	for item: Dictionary in strikes:
		var copy_item: Dictionary = item.duplicate()
		copy_item["rift_idx"] = rift_idx
		copy_item["rift_pos"] = rift_pos
		# Wait 0.12s for the high starlight rift to crack wide open before the 1st meteor bursts out!
		copy_item["delay"] = RIFT_OPEN_SEC * 0.85 + float(item.get("delay", 0.0))
		_pending_queue.append(copy_item)


func _compute_high_sky_rift_pos(strikes: Array[Dictionary]) -> Vector2:
	var sum_pos: Vector2 = Vector2.ZERO
	var min_head_y: float = INF
	var highest_head_x: float = 0.0
	for item: Dictionary in strikes:
		var p: Vector2 = item.get("target_pos", Vector2.ZERO) as Vector2
		var te: EnemyBase = item.get("target_enemy") as EnemyBase
		var head_y: float = p.y - 60.0
		if te != null and is_instance_valid(te) and te.visible:
			p = te.global_position + FOOT_ANCHOR_OFFSET
			var spr_off_y: float = te.enemy_data.sprite_offset_y if te.enemy_data != null else -24.0
			# Exact top of monster head & HP bar in EnemyBase: global_position.y + sprite_offset_y * 2.0 -
			# 10.0
			head_y = te.global_position.y + spr_off_y * 2.0 - 10.0
		sum_pos += p
		if head_y < min_head_y:
			min_head_y = head_y
			highest_head_x = p.x
	var avg_pos: Vector2 = sum_pos / float(strikes.size())

	var vp: Viewport = get_viewport()
	var cam: Camera2D = vp.get_camera_2d() if vp != null else null
	if cam != null:
		var cam_c: Vector2 = cam.get_screen_center_position()
		var zx: float = maxf(cam.zoom.x, 0.25)
		var zy: float = maxf(cam.zoom.y, 0.25)
		var half_w: float = 640.0 / zx
		var half_h: float = 360.0 / zy

		# Dynamically track 160px above the highest target monster's actual head/HP-bar top!
		var top_limit: float = cam_c.y - half_h + (SKY_RIFT_TOP_MARGIN_PX / zy)
		var bottom_limit: float = maxf(top_limit, cam_c.y + half_h - (SKY_RIFT_BOTTOM_MARGIN_PX / zy))
		var desired_rift_y: float = min_head_y - SKY_RIFT_HEAD_GAP_PX
		var rift_y: float = clampf(desired_rift_y, top_limit, bottom_limit)

		var min_x: float = cam_c.x - half_w + (96.0 / zx)
		var max_x: float = cam_c.x + half_w - (96.0 / zx)
		var rift_x: float = clampf(avg_pos.x - 50.0, min_x, max_x)

		# If a tall Elite/Boss walks near the very top screen edge where vertical gap < 160px,
		# slide X sideways so Euclidean distance to its head still preserves the full 160px gap!
		var vert_gap: float = maxf(0.0, min_head_y - rift_y)
		if vert_gap < SKY_RIFT_HEAD_GAP_PX - 8.0:
			var needed_dx: float = sqrt(
				maxf(0.0, SKY_RIFT_HEAD_GAP_PX * SKY_RIFT_HEAD_GAP_PX - vert_gap * vert_gap)
			)
			if absf(rift_x - highest_head_x) < needed_dx:
				var left_cand: float = highest_head_x - needed_dx
				var right_cand: float = highest_head_x + needed_dx
				if left_cand >= min_x:
					rift_x = left_cand
				elif right_cand <= max_x:
					rift_x = right_cand
				else:
					rift_x = min_x if (highest_head_x - min_x) >= (max_x - highest_head_x) else max_x

		# Avoid overlapping the top-center 15:00 timer plaque when rift rises into the top 64px strip
		if rift_y < cam_c.y - half_h + (64.0 / zy) and absf(rift_x - cam_c.x) < (124.0 / zx):
			var sign_dir: float = -1.0 if rift_x <= cam_c.x else 1.0
			rift_x = clampf(cam_c.x + sign_dir * (128.0 / zx), min_x, max_x)

		return Vector2(rift_x, rift_y).round()

	return Vector2(avg_pos.x - 50.0, min_head_y - SKY_RIFT_HEAD_GAP_PX).round()


func _open_volley_rift(pos: Vector2, hold_until: float, base_scale: float) -> int:
	var idx: int = _acquire_rift_slot()
	var st: Dictionary = _rift_states[idx]
	st["active"] = true
	st["pos"] = pos
	st["elapsed"] = 0.0
	st["hold_until"] = maxf(RIFT_OPEN_SEC + 0.16, hold_until)
	st["base_scale"] = base_scale
	st["pulse"] = 0.22

	var root_n: Node2D = _rift_roots[idx]
	root_n.global_position = pos
	root_n.rotation = -0.16
	root_n.scale = Vector2(base_scale * 1.45, base_scale * 0.06)
	root_n.modulate = Color(1.06, 1.03, 0.96, 0.95)
	root_n.visible = true
	root_n.reset_physics_interpolation()

	var anim: AnimatedSprite2D = _rift_anims[idx]
	anim.frame = 0
	anim.play(&"rift")

	var glow: Sprite2D = _rift_glows[idx]
	glow.rotation = 0.0
	glow.modulate.a = 0.65
	return idx


func get_active_crater_count() -> int:
	var cnt: int = 0
	for st: Dictionary in _crater_states:
		if (
			bool(st["active"])
			and bool(st["burning"])
			and float(st["elapsed"]) < float(st["burn_duration"])
		):
			cnt += 1
	return cnt


func get_visible_ground_scar_count() -> int:
	var cnt: int = 0
	for st: Dictionary in _crater_states:
		if bool(st["active"]):
			cnt += 1
	return cnt


func get_in_flight_meteor_count() -> int:
	var cnt: int = _pending_queue.size()
	for st: Dictionary in _meteor_states:
		if bool(st["active"]):
			cnt += 1
	return cnt


func get_dynamic_lights() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(MAX_VOLLEY_RIFTS):
		var rst: Dictionary = _rift_states[i]
		if not bool(rst["active"]) or not _rift_roots[i].visible:
			continue
		var a: float = clampf(_rift_roots[i].modulate.a, 0.0, 1.0)
		if a > 0.05:
			out.append({
				"position": rst["pos"] as Vector2,
				"radius": 145.0 * float(rst["base_scale"]),
				"strength": 1.0 * a,
			})
	for i: int in range(MAX_IMPACT_SLOTS):
		if bool(_impact_states[i]["active"]) and _impact_slots[i].visible:
			var ia: float = clampf(_plume_anims[i].modulate.a, 0.0, 1.0)
			if ia > 0.08:
				out.append({
					"position": _impact_slots[i].global_position,
					"radius": 125.0,
					"strength": 0.95 * ia,
				})
	for i: int in range(MAX_METEOR_SLOTS):
		if out.size() >= 6:
			break
		if bool(_meteor_states[i]["active"]) and _meteor_slots[i].visible:
			out.append({
				"position": _meteor_slots[i].global_position,
				"radius": 92.0,
				"strength": 0.85,
			})
	for i: int in range(MAX_CRATER_SLOTS):
		if out.size() >= 9:
			break
		var cst: Dictionary = _crater_states[i]
		if bool(cst["active"]) and float(cst["heat"]) > 0.18:
			var flicker: float = 0.90 + 0.12 * sin(float(cst["elapsed"]) * 13.0 + float(cst["phase"]))
			out.append({
				"position": cst["pos"] as Vector2,
				"radius": 96.0 if bool(cst["burning"]) else 72.0,
				"strength": (0.62 if bool(cst["burning"]) else 0.44) * float(cst["heat"]) * flicker,
			})
	return out


func _physics_process(delta: float) -> void:
	_tick_rifts(delta)
	_tick_pending_queue(delta)
	_tick_meteors(delta)
	_tick_impacts(delta)
	_tick_craters(delta)


func _tick_rifts(delta: float) -> void:
	for i: int in range(MAX_VOLLEY_RIFTS):
		var st: Dictionary = _rift_states[i]
		if not bool(st["active"]):
			continue
		var elapsed: float = float(st["elapsed"]) + delta
		var hold_until: float = float(st["hold_until"])
		var base_s: float = float(st["base_scale"])
		var pulse: float = maxf(0.0, float(st["pulse"]) - delta * 2.4)
		st["elapsed"] = elapsed
		st["pulse"] = pulse

		var root_n: Node2D = _rift_roots[i]
		var glow: Sprite2D = _rift_glows[i]
		glow.rotation += delta * 1.6

		if elapsed < RIFT_OPEN_SEC:
			var u: float = elapsed / RIFT_OPEN_SEC
			var ease_u: float = 1.0 - pow(1.0 - u, 2.8)
			root_n.scale = Vector2(
				lerpf(1.48, 1.05, ease_u) * base_s,
				lerpf(0.06, 1.08, ease_u) * base_s
			)
			root_n.modulate.a = lerpf(0.75, 1.0, ease_u)
			glow.modulate.a = 0.65 * ease_u
		elif elapsed < hold_until:
			var boost: float = 1.0 + pulse * 0.28 + 0.05 * sin(elapsed * 22.0)
			root_n.scale = Vector2(1.05 * base_s * boost, 1.08 * base_s * boost)
			root_n.modulate.a = 1.0
			glow.modulate.a = 0.55 + pulse * 0.35
		elif elapsed < hold_until + RIFT_CLOSE_SEC:
			var cu: float = (elapsed - hold_until) / RIFT_CLOSE_SEC
			root_n.scale = Vector2(
				lerpf(1.05, 0.38, cu) * base_s,
				lerpf(1.08, 0.04, cu) * base_s
			)
			root_n.modulate.a = 1.0 - cu
			glow.modulate.a = 0.55 * (1.0 - cu)
		else:
			st["active"] = false
			_rift_anims[i].stop()
			root_n.visible = false


func _tick_pending_queue(delta: float) -> void:
	if _pending_queue.is_empty():
		return
	var idx: int = _pending_queue.size() - 1
	while idx >= 0:
		var entry: Dictionary = _pending_queue[idx]
		var rem: float = float(entry.get("delay", 0.0)) - delta
		if rem <= 0.0:
			_pending_queue.remove_at(idx)
			_launch_meteor_strike(entry)
		else:
			entry["delay"] = rem
		idx -= 1


func _launch_meteor_strike(spec: Dictionary) -> void:
	var slot_idx: int = _acquire_meteor_slot()
	var st: Dictionary = _meteor_states[slot_idx]
	_seed_counter += 1

	var target_enemy: EnemyBase = spec.get("target_enemy") as EnemyBase
	var target_pos: Vector2 = spec.get("target_pos", Vector2.ZERO) as Vector2
	if target_enemy != null and is_instance_valid(target_enemy) and target_enemy.visible:
		target_pos = target_enemy.global_position + FOOT_ANCHOR_OFFSET

	var rift_idx: int = clampi(int(spec.get("rift_idx", 0)), 0, MAX_VOLLEY_RIFTS - 1)
	var start_pos: Vector2 = spec.get(
		"rift_pos", target_pos + Vector2(-50.0, -(SKY_RIFT_HEAD_GAP_PX + 60.0))
	) as Vector2
	if bool(_rift_states[rift_idx]["active"]):
		start_pos = _rift_states[rift_idx]["pos"] as Vector2
		# Pulse the shared starlight sky-rift each time a meteor shoots out of it!
		_rift_states[rift_idx]["pulse"] = 0.28
		_rift_states[rift_idx]["hold_until"] = maxf(
			float(_rift_states[rift_idx]["hold_until"]),
			float(_rift_states[rift_idx]["elapsed"]) + 0.26
		)
	else:
		# Re-open rift if an aftershock fires right as the parent volley rift finished closing
		rift_idx = _open_volley_rift(start_pos, 0.28, 1.18)

	var radius: float = maxf(28.0, float(spec.get("radius", BASE_VISUAL_RADIUS)))
	var is_aftershock: bool = bool(spec.get("is_aftershock", false))
	var awakened: bool = bool(spec.get("awakened", false))
	var flight_dur: float = maxf(
		0.18,
		float(spec.get("flight_sec", SkillBalance.METEOR_STRIKE_DELAY_SEC)) - RIFT_OPEN_SEC * 0.85
	)
	if is_aftershock:
		flight_dur *= 0.82

	var ring_scale: float = radius / BASE_VISUAL_RADIUS
	var head_scale: float = (0.86 if is_aftershock else 1.16) * clampf(ring_scale, 0.88, 1.32)

	st["active"] = true
	st["rift_idx"] = rift_idx
	st["target_enemy"] = target_enemy
	st["start_pos"] = start_pos
	st["target_pos"] = target_pos
	st["head_scale"] = head_scale
	st["elapsed"] = 0.0
	st["duration"] = flight_dur
	st["damage"] = float(spec.get("damage", 24.0))
	st["is_crit"] = bool(spec.get("is_crit", false))
	st["radius"] = radius
	st["knockback"] = float(spec.get("knockback", 135.0))
	st["awakened"] = awakened
	st["is_aftershock"] = is_aftershock
	st["crater_duration"] = float(spec.get("crater_duration", SkillBalance.METEOR_CRATER_DURATION_SEC))
	st["phase"] = float(_seed_counter) * 1.37

	var t_slot: Node2D = _target_slots[slot_idx]
	t_slot.global_position = target_pos.round()
	t_slot.scale = Vector2(ring_scale, ring_scale)
	t_slot.visible = true
	t_slot.reset_physics_interpolation()

	var shadow: Sprite2D = _target_shadows[slot_idx]
	shadow.scale = Vector2(0.32, 0.32)
	shadow.modulate.a = 0.14

	var outer_ret: Sprite2D = _reticle_outers[slot_idx]
	outer_ret.scale = Vector2(1.60, 1.60)
	outer_ret.modulate = Color(1.0, 0.90, 0.52, 0.32)

	var inner_ret: Sprite2D = _reticle_inners[slot_idx]
	inner_ret.rotation = st["phase"] as float
	inner_ret.scale = Vector2(1.20, 1.20)
	inner_ret.modulate = Color(1.0, 0.94, 0.62, 0.28)

	var vel_dir: Vector2 = (target_pos - start_pos).normalized()
	if vel_dir.length_squared() < 0.01:
		vel_dir = Vector2.DOWN

	var m_slot: Node2D = _meteor_slots[slot_idx]
	m_slot.global_position = start_pos.round()
	m_slot.visible = true
	m_slot.reset_physics_interpolation()

	var h_piv: Node2D = _head_pivots[slot_idx]
	h_piv.scale = Vector2.ONE * (head_scale * 0.30)
	h_piv.rotation = vel_dir.angle() - PI * 0.25

	var m_anim: AnimatedSprite2D = _meteor_anims[slot_idx]
	m_anim.frame = _seed_counter % 7
	m_anim.play(&"fall")

	var m_ghost: AnimatedSprite2D = _meteor_ghosts[slot_idx]
	m_ghost.frame = (_seed_counter + 2) % 7
	m_ghost.play(&"fall")
	m_ghost.modulate = Color(1.0, 0.82, 0.38, 0.0)


func _tick_meteors(delta: float) -> void:
	for i: int in range(MAX_METEOR_SLOTS):
		var st: Dictionary = _meteor_states[i]
		if not bool(st["active"]):
			continue

		var elapsed: float = float(st["elapsed"]) + delta
		var duration: float = float(st["duration"])
		st["elapsed"] = elapsed
		var raw_t: float = clampf(elapsed / duration, 0.0, 1.0)
		var fall_t: float = pow(raw_t, 1.54)

		var start_pos: Vector2 = st["start_pos"] as Vector2
		var target_enemy: EnemyBase = st["target_enemy"] as EnemyBase
		var target_pos: Vector2 = st["target_pos"] as Vector2
		if (
			raw_t <= 0.82
			and target_enemy != null
			and is_instance_valid(target_enemy)
			and target_enemy.visible
		):
			target_pos = target_enemy.global_position + FOOT_ANCHOR_OFFSET
			if stage_ref != null and stage_ref.get_clearance_at(target_pos) < 42.0:
				target_pos = stage_ref.resolve_aoe_drop_position(target_pos, 18.0, float(st["radius"]))
			st["target_pos"] = target_pos

		var cur_pos: Vector2 = start_pos.lerp(target_pos, fall_t)
		var head_scale: float = float(st["head_scale"])

		_target_slots[i].global_position = target_pos.round()
		var m_slot: Node2D = _meteor_slots[i]
		m_slot.global_position = cur_pos.round()

		var vel_dir: Vector2 = (target_pos - start_pos).normalized()
		if vel_dir.length_squared() > 0.01:
			_head_pivots[i].rotation = vel_dir.angle() - PI * 0.25

		var emerge_scale: float = head_scale * lerpf(0.30, 1.0, clampf(raw_t / 0.24, 0.0, 1.0))
		_head_pivots[i].scale = Vector2(emerge_scale, emerge_scale)
		_meteor_ghosts[i].modulate.a = 0.42 * clampf((raw_t - 0.14) / 0.20, 0.0, 1.0)

		var outer_ret: Sprite2D = _reticle_outers[i]
		var out_s: float = lerpf(1.60, 1.38, raw_t)
		outer_ret.scale = Vector2(out_s, out_s)
		outer_ret.modulate.a = lerpf(0.32, 0.82, raw_t)

		var inner_ret: Sprite2D = _reticle_inners[i]
		inner_ret.rotation += delta * 1.85
		var in_s: float = lerpf(1.20, 0.62, raw_t)
		inner_ret.scale = Vector2(in_s, in_s)
		inner_ret.modulate.a = lerpf(0.28, 0.78, raw_t)

		var shadow: Sprite2D = _target_shadows[i]
		var sh_scale: float = lerpf(0.32, 1.60, fall_t)
		shadow.scale = Vector2(sh_scale, sh_scale)
		shadow.modulate.a = lerpf(0.14, 0.58, fall_t)

		if raw_t >= 1.0:
			st["active"] = false
			_target_slots[i].visible = false
			m_slot.visible = false
			_meteor_anims[i].stop()
			_meteor_ghosts[i].stop()
			_resolve_meteor_impact(st)


func _resolve_meteor_impact(st: Dictionary) -> void:
	var target_pos: Vector2 = st["target_pos"] as Vector2
	var start_pos: Vector2 = st["start_pos"] as Vector2
	var rift_idx: int = int(st["rift_idx"])
	var primary_enemy: EnemyBase = st["target_enemy"] as EnemyBase
	var radius: float = float(st["radius"])
	var damage: float = float(st["damage"])
	var is_crit: bool = bool(st["is_crit"])
	var knockback: float = float(st["knockback"])
	var awakened: bool = bool(st["awakened"])
	var is_aftershock: bool = bool(st["is_aftershock"])

	_spawn_impact_burst(target_pos, radius, awakened, is_aftershock)

	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_impact_sfx_msec >= 85:
		_last_impact_sfx_msec = now_msec
		var imp_db: float = -5.8 if is_aftershock else (-2.2 if awakened else -3.0)
		AudioManager.play_sfx_named("meteor_impact", "SFX_Impact", 0.06, imp_db)

	meteor_impact_pulsed.emit(target_pos, radius, awakened, is_aftershock)

	var hit_enemies: Array[EnemyBase] = _query_ellipse_enemies(target_pos, radius, 4.0).duplicate()
	var impact_budget: int = 56
	for enemy: EnemyBase in hit_enemies:
		if not is_instance_valid(enemy) or not enemy.visible:
			continue
		var is_high_tier: bool = (
			enemy.enemy_data != null
			and enemy.enemy_data.tier >= EnemyData.Tier.ELITE
		)
		if not is_high_tier:
			if impact_budget <= 0:
				continue
			impact_budget -= 1
		var push_vec: Vector2 = enemy.get_ground_global_position() - target_pos
		var push_dir: Vector2 = (
			push_vec.normalized() if push_vec.length_squared() > 4.0 else Vector2.DOWN
		)
		meteor_hit_requested.emit(
			enemy,
			damage,
			is_crit,
			push_dir * knockback,
			target_pos,
			is_aftershock
		)

	if awakened and not is_aftershock:
		_spawn_ground_crater(
			target_pos,
			radius * 0.90,
			true,
			damage * SkillBalance.METEOR_CRATER_TICK_MULT,
			float(st["phase"]),
			false,
			float(st.get("crater_duration", SkillBalance.METEOR_CRATER_DURATION_SEC))
		)
		if is_crit:
			var next_enemy: EnemyBase = _pick_aftershock_enemy(target_pos, primary_enemy)
			var next_pos: Vector2 = target_pos
			if next_enemy != null:
				next_pos = next_enemy.global_position + FOOT_ANCHOR_OFFSET
				if stage_ref != null:
					next_pos = stage_ref.resolve_aoe_drop_position(
						next_pos, 16.0, radius * SkillBalance.METEOR_AFTERSHOCK_RADIUS_MULT
					)
			# Companion meteor ALSO shoots out from the SAME shared high starlight rift!
			_pending_queue.append({
				"rift_idx": rift_idx,
				"rift_pos": start_pos,
				"target_enemy": next_enemy,
				"target_pos": next_pos,
				"delay": 0.08,
				"flight_sec": SkillBalance.METEOR_STRIKE_DELAY_SEC * 0.78,
				"damage": damage * SkillBalance.METEOR_AFTERSHOCK_MULT,
				"is_crit": false,
				"radius": radius * SkillBalance.METEOR_AFTERSHOCK_RADIUS_MULT,
				"knockback": knockback * 0.65,
				"awakened": true,
				"is_aftershock": true,
			})
	else:
		# Every meteor impact (including Lv.1-5 unawakened & companion strikes) leaves a physical stone
		# scar!
		_spawn_ground_crater(
			target_pos,
			radius * (0.64 if is_aftershock else 0.82),
			false,
			0.0,
			float(st["phase"]),
			is_aftershock
		)


func _pick_aftershock_enemy(
	origin_pos: Vector2,
	primary_enemy: EnemyBase
) -> EnemyBase:
	var best_neighbor: EnemyBase = null
	var best_d: float = 180.0
	var pool: Array[EnemyBase] = []
	if _spatial_grid != null:
		_spatial_grid.query_circle_ground(origin_pos, 184.0, _grid_scratch, true)
		pool = _grid_scratch
	else:
		_grid_scratch.clear()
		for node: Node in get_tree().get_nodes_in_group("enemies"):
			if node is EnemyBase:
				_grid_scratch.append(node as EnemyBase)
		pool = _grid_scratch
	for cand: EnemyBase in pool:
		if not is_instance_valid(cand) or not cand.visible or cand == primary_enemy:
			continue
		var d: float = origin_pos.distance_to(cand.global_position + FOOT_ANCHOR_OFFSET)
		if d < best_d:
			best_d = d
			best_neighbor = cand
	if best_neighbor != null:
		return best_neighbor
	if primary_enemy != null and is_instance_valid(primary_enemy) and primary_enemy.visible:
		return primary_enemy
	return null


func _spawn_impact_burst(pos: Vector2, radius: float, awakened: bool, is_aftershock: bool) -> void:
	var idx: int = _acquire_impact_slot()
	var st: Dictionary = _impact_states[idx]
	st["active"] = true
	st["elapsed"] = 0.0
	st["duration"] = 0.40

	var imp_scale: float = clampf(
		(radius / BASE_VISUAL_RADIUS) * (0.84 if is_aftershock else 1.12), 0.75, 1.68
	)
	if awakened and not is_aftershock:
		imp_scale *= 1.08

	var slot: Node2D = _impact_slots[idx]
	slot.global_position = pos.round()
	slot.scale = Vector2(imp_scale, imp_scale)
	slot.visible = true
	slot.reset_physics_interpolation()

	var plume: AnimatedSprite2D = _plume_anims[idx]
	plume.modulate = Color(1.0, 1.0, 1.0, 0.98)
	plume.frame = 0
	plume.play(&"plume")

	var shock: AnimatedSprite2D = _shock_anims[idx]
	shock.modulate = Color(1.0, 0.94, 0.68, 0.92 if awakened else 0.82)
	shock.frame = 0
	shock.play(&"shock")


func _tick_impacts(delta: float) -> void:
	for i: int in range(MAX_IMPACT_SLOTS):
		var st: Dictionary = _impact_states[i]
		if not bool(st["active"]):
			continue
		var elapsed: float = float(st["elapsed"]) + delta
		var duration: float = float(st["duration"])
		st["elapsed"] = elapsed
		var fade_alpha: float = 1.0 - clampf((elapsed - duration * 0.58) / (duration * 0.42), 0.0, 1.0)
		_plume_anims[i].modulate.a = fade_alpha * 0.98
		_shock_anims[i].modulate.a = fade_alpha * 0.90
		if elapsed >= duration:
			st["active"] = false
			_plume_anims[i].stop()
			_shock_anims[i].stop()
			_impact_slots[i].visible = false


func _spawn_ground_crater(
	pos: Vector2,
	radius: float,
	burning: bool,
	tick_damage: float,
	phase: float,
	is_minor: bool,
	custom_burn_dur: float = SkillBalance.METEOR_CRATER_DURATION_SEC
) -> void:
	var idx: int = _acquire_crater_slot()
	var st: Dictionary = _crater_states[idx]
	var burn_dur: float = maxf(0.5, custom_burn_dur) if burning else 0.0
	var total_dur: float = (
		burn_dur + CRATER_COOL_TAIL_SEC
		if burning
		else (SCORCH_TOTAL_SEC * (0.72 if is_minor else 1.0))
	)
	var init_heat: float = 1.0 if burning else 0.88

	st["active"] = true
	st["burning"] = burning
	st["pos"] = pos
	st["elapsed"] = 0.0
	st["burn_duration"] = burn_dur
	st["total_duration"] = total_dur
	st["tick_timer"] = SkillBalance.METEOR_CRATER_TICK_SEC
	st["tick_damage"] = maxf(1.0, tick_damage) if burning else 0.0
	st["radius"] = radius
	st["heat"] = init_heat
	st["weather"] = 0.0
	st["phase"] = fmod(absf(phase), TAU)

	var crater_sp: Sprite2D = _crater_slots[idx]
	if _crater_mat != null and crater_sp.material != _crater_mat:
		crater_sp.material = _crater_mat
	# Primary meteors (both normal & awakened) use the molten-veined crater so normal impacts visibly
	# glow with fiery cracks!
	crater_sp.texture = STONE_SCORCH_TEX if is_minor else MOLTEN_CRATER_TEX
	var tex_ref_w: float = 70.0 if is_minor else (86.0 if burning else 98.0)
	var c_scale: float = clampf((radius * 2.0) / tex_ref_w, 0.68, 1.75)
	var flip_flag: bool = (int(round(phase * 10.0)) % 2) == 0
	crater_sp.global_position = pos.round()
	crater_sp.scale = Vector2(c_scale, c_scale)
	crater_sp.flip_h = flip_flag
	crater_sp.reset_physics_interpolation()
	_sync_crater_packed_color(crater_sp, init_heat, 0.0, float(st["phase"]))
	crater_sp.visible = true

	var f_piv: Node2D = _crater_fire_pivots[idx]
	var f_anim: AnimatedSprite2D = _crater_fire_anims[idx]
	# Keep flame wisps compact & restrained: subtle low licks on Awakened DoT, tiny fleeting
	# post-impact sparks on Normal!
	var fire_sx: float = 0.66 if burning else (0.36 if is_minor else 0.46)
	var fire_sy: float = 0.44 if burning else (0.24 if is_minor else 0.30)
	f_piv.scale = Vector2(fire_sx, fire_sy)
	f_piv.visible = not is_minor
	f_anim.flip_h = not flip_flag
	f_anim.modulate = Color(1.0, 1.0, 1.0, 0.76 if burning else 0.58)
	f_anim.animation = &"scorch_fire"
	f_anim.frame = int(round(phase * 7.0)) % 7
	if f_piv.visible:
		f_anim.play()
	else:
		f_anim.stop()


func _tick_craters(delta: float) -> void:
	var need_enemies: bool = false
	for i: int in range(MAX_CRATER_SLOTS):
		var st: Dictionary = _crater_states[i]
		if not bool(st["active"]):
			continue
		var elapsed: float = float(st["elapsed"]) + delta
		var total_dur: float = float(st["total_duration"])
		st["elapsed"] = elapsed
		if elapsed >= total_dur:
			st["active"] = false
			st["heat"] = 0.0
			st["weather"] = 1.0
			_crater_fire_anims[i].stop()
			_crater_fire_pivots[i].visible = false
			_crater_slots[i].visible = false
			continue

		var burning: bool = bool(st["burning"])
		var heat_val: float = 0.0
		var weather_val: float = 0.0
		var fire_die_u: float = 0.0
		var fire_sx: float = 0.66 if burning else 0.46
		var fire_sy: float = 0.44 if burning else 0.30
		if burning:
			var burn_dur: float = maxf(0.1, float(st["burn_duration"]))
			if elapsed < burn_dur:
				var burn_u: float = clampf(elapsed / burn_dur, 0.0, 1.0)
				heat_val = lerpf(1.0, 0.82, burn_u)
				weather_val = smoothstep(0.90, 1.0, burn_u) * 0.06
				fire_die_u = 0.0
				var t_rem: float = float(st["tick_timer"]) - delta
				st["tick_timer"] = t_rem
				if t_rem <= 0.0:
					need_enemies = true
			else:
				var tail_u: float = clampf((elapsed - burn_dur) / CRATER_COOL_TAIL_SEC, 0.0, 1.0)
				fire_die_u = smoothstep(0.0, 0.46, tail_u)
				heat_val = 0.82 * (1.0 - smoothstep(0.0, 0.62, tail_u))
				weather_val = lerpf(0.06, 1.0, smoothstep(0.08, 1.0, tail_u))
		else:
			var life_u: float = clampf(elapsed / maxf(0.1, total_dur), 0.0, 1.0)
			# Normal (0 DoT): tiny sparks vanish quickly (0.08..0.28 = ~0.55s) so it NEVER misleads as
			# persistent DoT,
			# while glowing fiery orange-gold cracks cool gracefully across 0.12..0.68!
			fire_die_u = smoothstep(0.08, 0.28, life_u)
			heat_val = 0.88 * (1.0 - smoothstep(0.12, 0.68, life_u))
			weather_val = smoothstep(0.44, 1.0, life_u)

		st["heat"] = heat_val
		st["weather"] = weather_val
		_sync_crater_packed_color(_crater_slots[i], heat_val, weather_val, float(st["phase"]))

		var f_piv: Node2D = _crater_fire_pivots[i]
		if fire_die_u >= 0.995 or (_crater_slots[i].texture == STONE_SCORCH_TEX):
			if f_piv.visible:
				_crater_fire_anims[i].stop()
				f_piv.visible = false
		else:
			f_piv.visible = true
			f_piv.scale = Vector2(
				fire_sx * lerpf(1.0, 0.65, fire_die_u),
				fire_sy * lerpf(1.0, 0.18, fire_die_u)
			)
			_crater_fire_anims[i].modulate.a = (0.76 if burning else 0.58) * (1.0 - fire_die_u)

	if not need_enemies:
		return

	var ticked_eids: Dictionary = {}
	for i: int in range(MAX_CRATER_SLOTS):
		var st: Dictionary = _crater_states[i]
		if not bool(st["active"]) or not bool(st["burning"]):
			continue
		if float(st["elapsed"]) >= float(st["burn_duration"]) or float(st["tick_timer"]) > 0.0:
			continue
		st["tick_timer"] = float(st["tick_timer"]) + SkillBalance.METEOR_CRATER_TICK_SEC
		var c_pos: Vector2 = st["pos"] as Vector2
		var c_rad: float = float(st["radius"])
		var tick_dmg: float = float(st["tick_damage"])
		var crater_hits: Array[EnemyBase] = _query_ellipse_enemies(c_pos, c_rad, 2.0).duplicate()
		var crater_budget: int = 48
		for enemy: EnemyBase in crater_hits:
			if not is_instance_valid(enemy) or not enemy.visible:
				continue
			var eid: int = enemy.get_instance_id()
			if ticked_eids.has(eid):
				continue
			var is_high_t: bool = enemy.enemy_data != null and enemy.enemy_data.tier >= EnemyData.Tier.ELITE
			if not is_high_t:
				if crater_budget <= 0:
					continue
				crater_budget -= 1
			ticked_eids[eid] = true
			crater_tick_requested.emit(enemy, tick_dmg, c_pos)


func _acquire_rift_slot() -> int:
	for step: int in range(MAX_VOLLEY_RIFTS):
		var idx: int = (_next_rift_idx + step) % MAX_VOLLEY_RIFTS
		if not bool(_rift_states[idx]["active"]):
			_next_rift_idx = (idx + 1) % MAX_VOLLEY_RIFTS
			return idx
	var fallback: int = _next_rift_idx
	_next_rift_idx = (_next_rift_idx + 1) % MAX_VOLLEY_RIFTS
	return fallback


func _acquire_meteor_slot() -> int:
	for step: int in range(MAX_METEOR_SLOTS):
		var idx: int = (_next_meteor_idx + step) % MAX_METEOR_SLOTS
		if not bool(_meteor_states[idx]["active"]):
			_next_meteor_idx = (idx + 1) % MAX_METEOR_SLOTS
			return idx
	var fallback: int = _next_meteor_idx
	_next_meteor_idx = (_next_meteor_idx + 1) % MAX_METEOR_SLOTS
	return fallback


func _acquire_impact_slot() -> int:
	for step: int in range(MAX_IMPACT_SLOTS):
		var idx: int = (_next_impact_idx + step) % MAX_IMPACT_SLOTS
		if not bool(_impact_states[idx]["active"]):
			_next_impact_idx = (idx + 1) % MAX_IMPACT_SLOTS
			return idx
	var fallback: int = _next_impact_idx
	_next_impact_idx = (_next_impact_idx + 1) % MAX_IMPACT_SLOTS
	return fallback


func _acquire_crater_slot() -> int:
	for step: int in range(MAX_CRATER_SLOTS):
		var idx: int = (_next_crater_idx + step) % MAX_CRATER_SLOTS
		if not bool(_crater_states[idx]["active"]):
			_next_crater_idx = (idx + 1) % MAX_CRATER_SLOTS
			return idx
	# Prefer recycling the most weathered non-burning scar if all 16 slots are busy
	var best_idx: int = _next_crater_idx
	var best_score: float = -1.0
	for i: int in range(MAX_CRATER_SLOTS):
		var st: Dictionary = _crater_states[i]
		var score: float = float(st["weather"]) + (0.0 if bool(st["burning"]) else 1.0)
		if score > best_score:
			best_score = score
			best_idx = i
	_next_crater_idx = (best_idx + 1) % MAX_CRATER_SLOTS
	return best_idx
