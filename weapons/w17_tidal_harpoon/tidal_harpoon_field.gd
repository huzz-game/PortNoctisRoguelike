class_name TidalHarpoonField
extends WeaponFieldBase
## Scene-First W17 Tidal Return Harpoon (潮汐回力叉) / Awakened Sea-God Halberd (★ 海神星戟).
## Round-2 Unanimous Ruling:
## - Fires barbed harpoon outward; stops cleanly on LAYER_WORLD high wall (Redline #022) or max
## range.
## - Pins far anchor point, then pulls along-line normal enemies AWAY from player toward the far
## anchor
##   (zero self-suicide pull of phosphor moths/elites into player!) while slicing the entire gold
## chain line.
## - Awakened (★ 海神星戟): Leaves 2s slowing/cutting tidal rift strip along the anchor line (cap 4
## strips, ICD 0.36s).

const WEAPON_ID: StringName = &"w17_tidal_harpoon"
const MAX_HARPOON_SLOTS: int = 6
const MAX_RIFT_SLOTS: int = 4

var _harpoons: Array[Dictionary] = []
var _rifts: Array[Dictionary] = []
var _head_nodes: Array[AnimatedSprite2D] = []
var _chain_nodes: Array[Sprite2D] = []
var _rift_nodes: Array[AnimatedSprite2D] = []
var _enemy_tick_icd: Dictionary = {}

@onready var _rift_layer: Node2D = $RiftLayer
@onready var _chain_layer: Node2D = $ChainLayer
@onready var _head_layer: Node2D = $HeadLayer


func _ready() -> void:
	_rng.seed = 1717331
	_bind_pools()
	reset_field()


func _bind_pools() -> void:
	_head_nodes.clear()
	_chain_nodes.clear()
	_harpoons.clear()
	for i: int in range(MAX_HARPOON_SLOTS):
		var hn: AnimatedSprite2D = _head_layer.get_node_or_null(
			"Head%d"
			% i
		) as AnimatedSprite2D if _head_layer != null else null
		var cn: Sprite2D = _chain_layer.get_node_or_null(
			"Chain%d"
			% i
		) as Sprite2D if _chain_layer != null else null
		if hn == null or cn == null:
			continue
		_head_nodes.append(hn)
		_chain_nodes.append(cn)
		_harpoons.append({
			"active": false,
			"phase": 0, # 0=outbound, 1=anchored_slice
			"start_pos": Vector2.ZERO,
			"pos": Vector2.ZERO,
			"anchor_pos": Vector2.ZERO,
			"dir": Vector2.RIGHT,
			"speed": 620.0,
			"max_dist": 340.0,
			"traveled": 0.0,
			"hold_left": 0.24,
			"damage": 20.0,
			"is_crit": false,
			"radius": 48.0,
			"knockback": 45.0,
			"awakened": false,
			"rift_duration": 2.0,
			"hit_out_ids": {},
		})
	_rift_nodes.clear()
	_rifts.clear()
	for i: int in range(MAX_RIFT_SLOTS):
		var rn: AnimatedSprite2D = _rift_layer.get_node_or_null(
			"Rift%d"
			% i
		) as AnimatedSprite2D if _rift_layer != null else null
		if rn == null:
			continue
		_rift_nodes.append(rn)
		_rifts.append({
			"active": false,
			"p0": Vector2.ZERO,
			"p1": Vector2.ZERO,
			"width": 44.0,
			"tick_dmg": 8.0,
			"life_left": 0.0,
			"tick_timer": 0.20,
		})


func reset_field() -> void:
	_enemy_tick_icd.clear()
	for i: int in range(_harpoons.size()):
		_harpoons[i]["active"] = false
		_head_nodes[i].stop()
		_head_nodes[i].visible = false
		_chain_nodes[i].visible = false
	for i: int in range(_rifts.size()):
		_rifts[i]["active"] = false
		_rift_nodes[i].stop()
		_rift_nodes[i].visible = false


func trigger_from_spec(spec: Dictionary) -> void:
	var launches: Array = spec.get("launches", []) as Array
	for raw_item: Variant in launches:
		if not (raw_item is Dictionary):
			continue
		_launch_harpoon(raw_item as Dictionary)


func _launch_harpoon(item: Dictionary) -> void:
	var slot_idx: int = -1
	for i: int in range(_harpoons.size()):
		if not bool(_harpoons[i]["active"]):
			slot_idx = i
			break
	if slot_idx < 0:
		slot_idx = 0

	var origin: Vector2 = item.get("origin", Vector2.ZERO) as Vector2
	var dir: Vector2 = (item.get("dir", Vector2.RIGHT) as Vector2).normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT
	var st: Dictionary = _harpoons[slot_idx]
	st["active"] = true
	st["phase"] = 0
	st["start_pos"] = origin
	st["pos"] = origin
	st["anchor_pos"] = origin
	st["dir"] = dir
	st["speed"] = float(item.get("speed", 620.0))
	st["max_dist"] = float(item.get("range", 340.0))
	st["traveled"] = 0.0
	st["hold_left"] = 0.24
	st["damage"] = float(item.get("damage", 20.0))
	st["is_crit"] = bool(item.get("is_crit", false))
	st["radius"] = float(item.get("radius", 48.0))
	st["knockback"] = float(item.get("knockback", 45.0))
	st["awakened"] = bool(item.get("awakened", false))
	st["rift_duration"] = float(item.get("rift_duration", SkillBalance.HARPOON_RIFT_DURATION_SEC))
	(st["hit_out_ids"] as Dictionary).clear()

	var hn: AnimatedSprite2D = _head_nodes[slot_idx]
	hn.global_position = origin
	hn.reset_physics_interpolation()
	hn.rotation = dir.angle()
	hn.visible = true
	hn.play(&"w17_harpoon_head")
	_chain_nodes[slot_idx].visible = true
	_sync_chain_visual(slot_idx)
	field_effect_requested.emit({"kind": &"harpoon_throw", "pos": origin})


func _physics_process(delta: float) -> void:
	# Decay rift ICD
	if not _enemy_tick_icd.is_empty():
		var dead_keys: Array = []
		for k: Variant in _enemy_tick_icd.keys():
			var rem: float = float(_enemy_tick_icd[k]) - delta
			if rem <= 0.0:
				dead_keys.append(k)
			else:
				_enemy_tick_icd[k] = rem
		for k: Variant in dead_keys:
			_enemy_tick_icd.erase(k)

	for i: int in range(_harpoons.size()):
		var st: Dictionary = _harpoons[i]
		if not bool(st["active"]):
			continue
		if int(st["phase"]) == 0:
			var prev_pos: Vector2 = st["pos"] as Vector2
			var dir: Vector2 = st["dir"] as Vector2
			var step_dist: float = float(st["speed"]) * delta
			var next_pos: Vector2 = prev_pos + dir * step_dist
			var hit_wall: bool = false
			if stage_ref != null and stage_ref.has_high_wall_near_segment(prev_pos, next_pos, 10.0):
				hit_wall = true
				next_pos = prev_pos
			st["pos"] = next_pos
			st["traveled"] = float(st["traveled"]) + step_dist
			_head_nodes[i].global_position = next_pos
			_sync_chain_visual(i)

			# Outbound piercing hit (0.45x)
			var out_dmg: float = float(st["damage"]) * SkillBalance.HARPOON_OUTBOUND_DMG_RATIO
			var hit_ids: Dictionary = st["hit_out_ids"] as Dictionary
			var near: Array[EnemyBase] = _query_circle_enemies(next_pos, 24.0, false)
			for enemy: EnemyBase in near:
				var eid: int = enemy.get_instance_id()
				if hit_ids.has(eid):
					continue
				hit_ids[eid] = true
				_emit_hit(
					enemy, out_dmg, bool(st["is_crit"]), dir * float(st["knockback"]),
					next_pos, WEAPON_ID, false, false, EnemyBase.SurfaceFxMode.NONE, true, false, false
				)

			if hit_wall or float(st["traveled"]) >= float(st["max_dist"]):
				st["phase"] = 1
				st["anchor_pos"] = next_pos
				_trigger_anchor_pull_slice(i)
		else:
			st["hold_left"] = float(st["hold_left"]) - delta
			var fade: float = clampf(float(st["hold_left"]) / 0.24, 0.0, 1.0)
			_head_nodes[i].modulate = Color(1.0, 1.0, 1.0, fade)
			_chain_nodes[i].modulate = Color(1.0, 0.96, 0.85, fade)
			if float(st["hold_left"]) <= 0.0:
				st["active"] = false
				_head_nodes[i].stop()
				_head_nodes[i].visible = false
				_head_nodes[i].modulate = Color.WHITE
				_chain_nodes[i].visible = false
				_chain_nodes[i].modulate = Color.WHITE

	# Tick awakened tidal rift strips
	for i: int in range(_rifts.size()):
		var rf: Dictionary = _rifts[i]
		if not bool(rf["active"]):
			continue
		rf["life_left"] = float(rf["life_left"]) - delta
		if float(rf["life_left"]) <= 0.0:
			rf["active"] = false
			_rift_nodes[i].stop()
			_rift_nodes[i].visible = false
			continue
		var fade: float = clampf(float(rf["life_left"]) / 0.40, 0.0, 1.0)
		_rift_nodes[i].modulate = Color(0.86, 0.96, 1.0, 0.72 * fade)
		rf["tick_timer"] = float(rf["tick_timer"]) - delta
		if float(rf["tick_timer"]) <= 0.0:
			rf["tick_timer"] = SkillBalance.HARPOON_RIFT_TICK_SEC
			var p0: Vector2 = rf["p0"] as Vector2
			var p1: Vector2 = rf["p1"] as Vector2
			var mid: Vector2 = (p0 + p1) * 0.5
			var half_len: float = p0.distance_to(p1) * 0.5 + float(rf["width"])
			var hits: Array[EnemyBase] = _query_circle_enemies(mid, half_len, false)
			for enemy: EnemyBase in hits:
				var closest: Vector2 = Geometry2D.get_closest_point_to_segment(enemy.global_position, p0, p1)
				if (
					enemy.global_position.distance_to(closest) <= float(rf["width"]) * 0.5
					+ enemy.get_ground_footprint_radius()
				):
					var eid: int = enemy.get_instance_id()
					if _enemy_tick_icd.has(eid):
						continue
					_enemy_tick_icd[eid] = SkillBalance.HARPOON_RIFT_ENEMY_ICD_SEC
					_emit_hit(
						enemy, float(rf["tick_dmg"]), false, Vector2.ZERO, closest, WEAPON_ID,
						true, true, EnemyBase.SurfaceFxMode.FROST, false, false, true
					)
					enemy.apply_oil_slow(
						0.55, SkillBalance.HARPOON_RIFT_SLOW_PCT, SkillBalance.HARPOON_RIFT_SLOW_PCT * 0.7,
						SkillBalance.HARPOON_RIFT_SLOW_PCT * 0.4
					)


func _trigger_anchor_pull_slice(idx: int) -> void:
	var st: Dictionary = _harpoons[idx]
	var p0: Vector2 = st["start_pos"] as Vector2
	var p1: Vector2 = st["anchor_pos"] as Vector2
	var slice_dmg: float = float(st["damage"]) * SkillBalance.HARPOON_PULL_SLICE_DMG_RATIO
	var width: float = maxf(36.0, float(st["radius"]))
	var mid: Vector2 = (p0 + p1) * 0.5
	var scan_r: float = p0.distance_to(p1) * 0.5 + width
	var hits: Array[EnemyBase] = _query_circle_enemies(mid, scan_r, false)

	for enemy: EnemyBase in hits:
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(enemy.global_position, p0, p1)
		if enemy.global_position.distance_to(closest) > width + enemy.get_ground_footprint_radius():
			continue
		# Pull enemies AWAY from player toward the far anchor point (zero self-suicide!)
		var to_anchor: Vector2 = p1 - enemy.global_position
		var pull_kb: Vector2 = to_anchor.normalized() * minf(
			190.0, to_anchor.length() * 2.4
		) if to_anchor.length() > 16.0 else Vector2.ZERO
		if enemy.enemy_data != null and enemy.enemy_data.tier != EnemyData.Tier.NORMAL:
			pull_kb *= 0.25
		_emit_hit(
			enemy, slice_dmg, bool(st["is_crit"]), pull_kb, p1, WEAPON_ID,
			true, false, EnemyBase.SurfaceFxMode.NONE, true, false, false
		)

	if bool(st["awakened"]) and p0.distance_to(p1) >= 48.0:
		_spawn_tidal_rift(
			p0, p1, width * 0.9, float(st["damage"]) * SkillBalance.HARPOON_RIFT_TICK_MULT,
			float(st["rift_duration"])
		)

	field_effect_requested.emit({
		"kind": &"harpoon_anchor",
		"pos": p1,
		"awakened": bool(st["awakened"]),
		"trauma": 0.055 if bool(st["awakened"]) else 0.035,
	})


func _spawn_tidal_rift(p0: Vector2, p1: Vector2, width: float, tick_dmg: float, dur: float) -> void:
	var pick: int = 0
	var lowest_life: float = 1e9
	for i: int in range(_rifts.size()):
		if not bool(_rifts[i]["active"]):
			pick = i
			break
		if float(_rifts[i]["life_left"]) < lowest_life:
			lowest_life = float(_rifts[i]["life_left"])
			pick = i
	var rf: Dictionary = _rifts[pick]
	rf["active"] = true
	rf["p0"] = p0
	rf["p1"] = p1
	rf["width"] = width
	rf["tick_dmg"] = tick_dmg
	rf["life_left"] = dur
	rf["tick_timer"] = 0.18
	var rn: AnimatedSprite2D = _rift_nodes[pick]
	var delta_v: Vector2 = p1 - p0
	rn.global_position = (p0 + p1) * 0.5
	rn.reset_physics_interpolation()
	rn.rotation = delta_v.angle()
	rn.scale = Vector2(maxf(0.6, delta_v.length() / 82.0), clampf(width / 32.0, 0.85, 2.0))
	rn.modulate = Color(0.86, 0.96, 1.0, 0.72)
	rn.visible = true
	rn.play(&"w17_tidal_rift")


func _sync_chain_visual(idx: int) -> void:
	var st: Dictionary = _harpoons[idx]
	var p0: Vector2 = st["start_pos"] as Vector2
	var p1: Vector2 = st["pos"] as Vector2
	var delta_v: Vector2 = p1 - p0
	var dist: float = delta_v.length()
	var cn: Sprite2D = _chain_nodes[idx]
	if dist < 4.0:
		cn.visible = false
		return
	cn.visible = true
	cn.global_position = (p0 + p1) * 0.5
	cn.rotation = delta_v.angle()
	cn.scale = Vector2(dist / 54.0, 1.0)
