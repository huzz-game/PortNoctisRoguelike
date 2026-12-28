class_name MoltenMineField
extends WeaponFieldBase
## Scene-First W10 Molten Star-Mine (熔金星雷) / Awakened Chain Mine Array (★ 连环星雷阵).
## - Hard cap: 8 active mines normal / 10 awakened (oldest detonates early on overflow).
## - Trigger: 2-frame staggered spatial scan; arms after 0.30s; snaps toward enemies within 52px.
## - Awakened: Amber fuse line chains up to 5 nearby mines (0.08s stagger) with per-target
## diminishing
##   multi-hit cap (2.0x single mine dmg) and leaves 2.4s molten scorch patches (z=-3, ICD=0.36s).

const WEAPON_ID: StringName = &"w10_molten_mine"
const MAX_MINE_SLOTS: int = 10
const MAX_BLAST_SLOTS: int = 8
const MAX_SCORCH_SLOTS: int = 8

var _mines: Array[Dictionary] = []
var _scorches: Array[Dictionary] = []
var _mine_nodes: Array[AnimatedSprite2D] = []
var _fuse_nodes: Array[Sprite2D] = []
var _blast_nodes: Array[AnimatedSprite2D] = []
var _scorch_nodes: Array[AnimatedSprite2D] = []
var _blast_idx: int = 0
var _scan_parity: int = 0
var _enemy_tick_icd: Dictionary = {}
var _chain_hit_acc: Dictionary = {}
var _chain_reset_timer: float = 0.0

@onready var _mine_layer: Node2D = $MineLayer
@onready var _fuse_layer: Node2D = $FuseLayer
@onready var _scorch_layer: Node2D = $ScorchLayer
@onready var _blast_layer: Node2D = $BlastLayer


func _ready() -> void:
	_rng.seed = 1010551
	_bind_pools()
	reset_field()


func _bind_pools() -> void:
	_mine_nodes.clear()
	_fuse_nodes.clear()
	_mines.clear()
	for i: int in range(MAX_MINE_SLOTS):
		var mn: AnimatedSprite2D = _mine_layer.get_node_or_null(
			"Mine%d"
			% i
		) as AnimatedSprite2D if _mine_layer != null else null
		var fn: Sprite2D = _fuse_layer.get_node_or_null(
			"Fuse%d"
			% i
		) as Sprite2D if _fuse_layer != null else null
		if mn == null:
			continue
		_mine_nodes.append(mn)
		_fuse_nodes.append(fn)
		_mines.append({
			"active": false,
			"pos": Vector2.ZERO,
			"damage": 18.0,
			"is_crit": false,
			"radius": 68.0,
			"knockback": 95.0,
			"awakened": false,
			"arm_left": 0.30,
			"life_left": 7.5,
			"detonate_delay": -1.0,
			"chain_rem": 0,
			"order_id": 0,
		})
	_scorch_nodes.clear()
	_scorches.clear()
	for i: int in range(MAX_SCORCH_SLOTS):
		var sn: AnimatedSprite2D = _scorch_layer.get_node_or_null(
			"Scorch%d"
			% i
		) as AnimatedSprite2D if _scorch_layer != null else null
		if sn == null:
			continue
		_scorch_nodes.append(sn)
		_scorches.append({
			"active": false,
			"pos": Vector2.ZERO,
			"radius": 52.0,
			"tick_dmg": 6.0,
			"life_left": 0.0,
			"tick_timer": 0.25,
		})
	_blast_nodes.clear()
	for i: int in range(MAX_BLAST_SLOTS):
		var bn: AnimatedSprite2D = _blast_layer.get_node_or_null(
			"Blast%d"
			% i
		) as AnimatedSprite2D if _blast_layer != null else null
		if bn == null:
			continue
		if not bn.animation_finished.is_connected(_on_blast_done):
			bn.animation_finished.connect(_on_blast_done.bind(bn))
		_blast_nodes.append(bn)


func _on_blast_done(sp: AnimatedSprite2D) -> void:
	if is_instance_valid(sp):
		sp.visible = false


func reset_field() -> void:
	_enemy_tick_icd.clear()
	_chain_hit_acc.clear()
	_chain_reset_timer = 0.0
	for i: int in range(_mines.size()):
		_mines[i]["active"] = false
		_mine_nodes[i].stop()
		_mine_nodes[i].visible = false
		if i < _fuse_nodes.size() and _fuse_nodes[i] != null:
			_fuse_nodes[i].visible = false
	for i: int in range(_scorches.size()):
		_scorches[i]["active"] = false
		_scorch_nodes[i].stop()
		_scorch_nodes[i].visible = false
	for bn: AnimatedSprite2D in _blast_nodes:
		bn.stop()
		bn.visible = false


func get_active_mine_count() -> int:
	var c: int = 0
	for st: Dictionary in _mines:
		if bool(st["active"]):
			c += 1
	return c


var _order_seq: int = 0


func trigger_from_spec(spec: Dictionary) -> void:
	var placements: Array = spec.get("placements", []) as Array
	var awakened: bool = bool(spec.get("awakened", false))
	var max_allowed: int = (
		SkillBalance.MINE_MAX_ACTIVE_AWAKENED
		if awakened
		else SkillBalance.MINE_MAX_ACTIVE_NORMAL
	)
	for raw_item: Variant in placements:
		if not (raw_item is Dictionary):
			continue
		var item: Dictionary = raw_item as Dictionary
		var pos: Vector2 = item.get("pos", Vector2.ZERO) as Vector2
		if stage_ref != null:
			pos = stage_ref.resolve_aoe_drop_position(pos, 20.0, float(item.get("radius", 68.0)))
		_place_single_mine(pos, item, awakened, max_allowed)
	_refresh_chain_fuses()


func _place_single_mine(pos: Vector2, item: Dictionary, awakened: bool, max_allowed: int) -> void:
	var slot_idx: int = -1
	var active_count: int = 0
	var oldest_idx: int = 0
	var oldest_order: int = 1 << 30
	for i: int in range(mini(_mines.size(), max_allowed)):
		var cur_st: Dictionary = _mines[i]
		if bool(cur_st["active"]):
			active_count += 1
			var ord_id: int = int(cur_st["order_id"])
			if ord_id < oldest_order:
				oldest_order = ord_id
				oldest_idx = i
		elif slot_idx < 0:
			slot_idx = i
	if slot_idx < 0 or active_count >= max_allowed:
		_detonate_mine(oldest_idx, 0)
		slot_idx = oldest_idx

	_order_seq += 1
	var st: Dictionary = _mines[slot_idx]
	st["active"] = true
	st["pos"] = pos
	st["damage"] = float(item.get("damage", 18.0))
	st["is_crit"] = bool(item.get("is_crit", false))
	st["radius"] = float(item.get("radius", 68.0))
	st["knockback"] = float(item.get("knockback", 95.0))
	st["awakened"] = awakened
	st["arm_left"] = SkillBalance.MINE_ARM_DELAY_SEC
	st["life_left"] = float(item.get("duration", SkillBalance.MINE_BASE_DURATION_SEC))
	st["detonate_delay"] = -1.0
	st["chain_rem"] = SkillBalance.MINE_CHAIN_MAX_LINKS - 1 if awakened else 0
	st["order_id"] = _order_seq

	var mn: AnimatedSprite2D = _mine_nodes[slot_idx]
	mn.global_position = pos
	mn.reset_physics_interpolation()
	mn.modulate = Color(1.0, 0.96, 0.86, 0.92)
	mn.visible = true
	mn.play(&"w10_star_mine")
	field_effect_requested.emit({"kind": &"mine_place", "pos": pos})


func _physics_process(delta: float) -> void:
	if _chain_reset_timer > 0.0:
		_chain_reset_timer -= delta
		if _chain_reset_timer <= 0.0:
			_chain_hit_acc.clear()

	# Decay per-enemy scorch ICD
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

	_scan_parity = (_scan_parity + 1) & 1
	var fuses_dirty: bool = false
	for i: int in range(_mines.size()):
		var st: Dictionary = _mines[i]
		if not bool(st["active"]):
			continue
		var det_d: float = float(st["detonate_delay"])
		if det_d >= 0.0:
			det_d -= delta
			st["detonate_delay"] = det_d
			if det_d <= 0.0:
				_detonate_mine(i, int(st["chain_rem"]))
				fuses_dirty = true
			continue

		st["life_left"] = float(st["life_left"]) - delta
		if float(st["life_left"]) <= 0.0:
			_detonate_mine(i, 0)
			fuses_dirty = true
			continue

		if float(st["arm_left"]) > 0.0:
			st["arm_left"] = maxf(0.0, float(st["arm_left"]) - delta)
			continue

		# 2-frame staggered spatial scan to keep hot path O(M/2)
		if (i & 1) != _scan_parity:
			continue
		var pos: Vector2 = st["pos"] as Vector2
		var near: Array[EnemyBase] = _query_ellipse_enemies(
			pos, SkillBalance.MINE_TRIGGER_RADIUS_PX, 6.0, false
		)
		if not near.is_empty():
			# Magnetic snap slightly toward trigger enemy
			var target_e: EnemyBase = near[0]
			st["pos"] = pos.lerp(target_e.global_position, 0.35)
			_detonate_mine(i, int(st["chain_rem"]))
			fuses_dirty = true

	if fuses_dirty:
		_refresh_chain_fuses()

	# Tick awakened scorch patches
	for i: int in range(_scorches.size()):
		var sc: Dictionary = _scorches[i]
		if not bool(sc["active"]):
			continue
		sc["life_left"] = float(sc["life_left"]) - delta
		if float(sc["life_left"]) <= 0.0:
			sc["active"] = false
			_scorch_nodes[i].stop()
			_scorch_nodes[i].visible = false
			continue
		var fade: float = clampf(float(sc["life_left"]) / 0.45, 0.0, 1.0)
		_scorch_nodes[i].modulate = Color(1.0, 0.90, 0.72, 0.62 * fade)
		sc["tick_timer"] = float(sc["tick_timer"]) - delta
		if float(sc["tick_timer"]) <= 0.0:
			sc["tick_timer"] = SkillBalance.MINE_SCORCH_TICK_SEC
			var spos: Vector2 = sc["pos"] as Vector2
			var srad: float = float(sc["radius"])
			var sdmg: float = float(sc["tick_dmg"])
			var hits: Array[EnemyBase] = _query_ellipse_enemies(spos, srad, 4.0, false)
			for enemy: EnemyBase in hits:
				var eid: int = enemy.get_instance_id()
				if _enemy_tick_icd.has(eid):
					continue
				_enemy_tick_icd[eid] = SkillBalance.MINE_ENEMY_TICK_ICD_SEC
				_emit_hit(
					enemy, sdmg, false, Vector2.ZERO, spos, WEAPON_ID,
					true, true, EnemyBase.SurfaceFxMode.BURN, false, false, true
				)


func _detonate_mine(idx: int, chain_rem: int) -> void:
	var st: Dictionary = _mines[idx]
	if not bool(st["active"]):
		return
	st["active"] = false
	_mine_nodes[idx].stop()
	_mine_nodes[idx].visible = false
	if idx < _fuse_nodes.size() and _fuse_nodes[idx] != null:
		_fuse_nodes[idx].visible = false

	var pos: Vector2 = st["pos"] as Vector2
	var base_dmg: float = float(st["damage"])
	var is_crit: bool = bool(st["is_crit"])
	var radius: float = float(st["radius"])
	var kb: float = float(st["knockback"])
	var awakened: bool = bool(st["awakened"])

	_play_blast_visual(pos, radius)
	_chain_reset_timer = 0.55

	var hits: Array[EnemyBase] = _query_ellipse_enemies(pos, radius, 8.0, false)
	for enemy: EnemyBase in hits:
		var eid: int = enemy.get_instance_id()
		var prev_ratio: float = float(_chain_hit_acc.get(eid, 0.0))
		var step_mult: float = 1.0
		if prev_ratio >= 1.99:
			step_mult = 0.0
		elif prev_ratio >= 1.49:
			step_mult = 0.15
		elif prev_ratio >= 0.99:
			step_mult = 0.50
		var allowed: float = minf(step_mult, maxf(0.0, SkillBalance.MINE_MULTI_HIT_CAP_MULT - prev_ratio))
		if allowed <= 0.01:
			continue
		_chain_hit_acc[eid] = prev_ratio + allowed
		var push: Vector2 = (enemy.global_position - pos).normalized() * kb
		_emit_hit(
			enemy, base_dmg * allowed, is_crit, push, pos, WEAPON_ID,
			true, false, EnemyBase.SurfaceFxMode.BURN, false, false, awakened
		)

	if awakened:
		_spawn_scorch_patch(pos, radius * 0.78, base_dmg * SkillBalance.MINE_SCORCH_TICK_MULT)
		if chain_rem > 0:
			var best_next: int = -1
			var best_d2: float = SkillBalance.MINE_CHAIN_LINK_DIST_PX * SkillBalance.MINE_CHAIN_LINK_DIST_PX
			for j: int in range(_mines.size()):
				var ost: Dictionary = _mines[j]
				if not bool(ost["active"]) or float(ost["detonate_delay"]) >= 0.0:
					continue
				var d2: float = pos.distance_squared_to(ost["pos"] as Vector2)
				if d2 <= best_d2:
					best_d2 = d2
					best_next = j
			if best_next >= 0:
				_mines[best_next]["detonate_delay"] = SkillBalance.MINE_CHAIN_STEP_DELAY_SEC
				_mines[best_next]["chain_rem"] = chain_rem - 1

	field_effect_requested.emit({
		"kind": &"mine_blast",
		"pos": pos,
		"awakened": awakened,
		"trauma": 0.06 if awakened else 0.04,
	})


func _spawn_scorch_patch(pos: Vector2, radius: float, tick_dmg: float) -> void:
	var pick: int = 0
	var lowest_life: float = 1e9
	for i: int in range(_scorches.size()):
		if not bool(_scorches[i]["active"]):
			pick = i
			break
		if float(_scorches[i]["life_left"]) < lowest_life:
			lowest_life = float(_scorches[i]["life_left"])
			pick = i
	var sc: Dictionary = _scorches[pick]
	sc["active"] = true
	sc["pos"] = pos
	sc["radius"] = radius
	sc["tick_dmg"] = tick_dmg
	sc["life_left"] = SkillBalance.MINE_SCORCH_DURATION_SEC
	sc["tick_timer"] = 0.25
	var sn: AnimatedSprite2D = _scorch_nodes[pick]
	sn.global_position = pos
	sn.reset_physics_interpolation()
	var s: float = clampf(radius / 26.0, 0.9, 2.6)
	sn.scale = Vector2(s, s)
	sn.modulate = Color(1.0, 0.90, 0.72, 0.62)
	sn.visible = true
	sn.play(&"w09_hearth_flare")


func _play_blast_visual(pos: Vector2, radius: float) -> void:
	if _blast_nodes.is_empty():
		return
	var bn: AnimatedSprite2D = _blast_nodes[_blast_idx]
	_blast_idx = (_blast_idx + 1) % _blast_nodes.size()
	bn.global_position = pos
	bn.reset_physics_interpolation()
	var s: float = clampf(radius / 38.0, 1.0, 2.8)
	bn.scale = Vector2(s, s)
	bn.visible = true
	bn.stop()
	bn.frame = 0
	bn.play(&"w10_mine_blast")


func _refresh_chain_fuses() -> void:
	# Chain-only amber fuse lines connecting sequential awakened mines (K-1 max, never K^2!)
	for fn: Sprite2D in _fuse_nodes:
		if fn != null:
			fn.visible = false
	var ordered: Array[int] = []
	for i: int in range(_mines.size()):
		if bool(_mines[i]["active"]) and bool(_mines[i]["awakened"]):
			ordered.append(i)
	ordered.sort_custom(
		func(a: int, b: int) -> bool: return int(_mines[a]["order_id"]) < int(_mines[b]["order_id"])
	)
	for k: int in range(1, ordered.size()):
		var prev_idx: int = ordered[k - 1]
		var cur_idx: int = ordered[k]
		if cur_idx >= _fuse_nodes.size() or _fuse_nodes[cur_idx] == null:
			continue
		var p0: Vector2 = _mines[prev_idx]["pos"] as Vector2
		var p1: Vector2 = _mines[cur_idx]["pos"] as Vector2
		var delta_v: Vector2 = p1 - p0
		var dist: float = delta_v.length()
		if dist < 8.0 or dist > SkillBalance.MINE_CHAIN_LINK_DIST_PX * 1.15:
			continue
		var fn: Sprite2D = _fuse_nodes[cur_idx]
		fn.global_position = (p0 + p1) * 0.5
		fn.rotation = delta_v.angle()
		fn.scale = Vector2(dist / 54.0, 0.72)
		fn.modulate = Color(1.0, 0.85, 0.45, 0.64)
		fn.visible = true
