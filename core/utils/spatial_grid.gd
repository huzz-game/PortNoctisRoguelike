class_name SpatialGrid
extends RefCounted
## Zero-allocation O(1) spatial hash grid + 2-pass PBD circle separation for 250+ horde scale.
## Supports arbitrary world coordinates (including Pocket Trials at 8000,8000) via open-bucket
## integer cell hashing, fast 2.5D ground-ellipse / wave-ring / swept-segment queries, and
## mass-weighted anti-pancake hard separation without physics-server broadphase cascades.

const CELL_SIZE: float = 48.0
const INV_CELL_SIZE: float = 1.0 / CELL_SIZE
const BUCKET_COUNT: int = 1024
const BUCKET_MASK: int = BUCKET_COUNT - 1
const INITIAL_CAPACITY: int = 384

const FLAG_FROZEN: int = 1
const FLAG_NO_PUSH: int = 2
const FLAG_BOSS: int = 4
const FLAG_FLYING: int = 8

var _head: PackedInt32Array = PackedInt32Array()
var _next: PackedInt32Array = PackedInt32Array()
var _cell_x: PackedInt32Array = PackedInt32Array()
var _cell_y: PackedInt32Array = PackedInt32Array()
var _pos_x: PackedFloat32Array = PackedFloat32Array()
var _pos_y: PackedFloat32Array = PackedFloat32Array()
var _torso_x: PackedFloat32Array = PackedFloat32Array()
var _torso_y: PackedFloat32Array = PackedFloat32Array()
var _foot_r: PackedFloat32Array = PackedFloat32Array()
var _footprint_r: PackedFloat32Array = PackedFloat32Array()
var _hurt_r: PackedFloat32Array = PackedFloat32Array()
var _hurt_half_seg: PackedFloat32Array = PackedFloat32Array()
var _inv_mass: PackedFloat32Array = PackedFloat32Array()
var _tier_weight: PackedFloat32Array = PackedFloat32Array()
var _flags: PackedInt32Array = PackedInt32Array()
var _enemies: Array[EnemyBase] = []

var _count: int = 0
var _max_footprint_r: float = 24.0
var _max_hurt_r: float = 28.0
var _max_hurt_reach_y: float = 48.0
var _max_foot_below_hit_y: float = 48.0
var _max_foot_above_hit_y: float = 16.0
var _hit_indices: PackedInt32Array = PackedInt32Array()
var _hit_t: PackedFloat32Array = PackedFloat32Array()
var _bound_source: Array[EnemyBase] = []
var _has_bound_source: bool = false
var _dirty: bool = true
var _rebuilt_phys_frame: int = -1


func _init() -> void:
	_head.resize(BUCKET_COUNT)
	_head.fill(-1)
	_ensure_capacity(INITIAL_CAPACITY)


func bind_enemy_source(source_ref: Array[EnemyBase]) -> void:
	_bound_source = source_ref
	_has_bound_source = true
	_dirty = true


func mark_dirty() -> void:
	_dirty = true


func _ensure_fresh() -> void:
	if not _has_bound_source:
		return
	if (
		_dirty
		or not Engine.is_in_physics_frame()
		or _rebuilt_phys_frame != Engine.get_physics_frames()
	):
		rebuild(_bound_source)


func _ensure_capacity(cap: int) -> void:
	if _next.size() >= cap:
		return
	var new_cap: int = maxi(cap, _next.size() * 2)
	_next.resize(new_cap)
	_cell_x.resize(new_cap)
	_cell_y.resize(new_cap)
	_pos_x.resize(new_cap)
	_pos_y.resize(new_cap)
	_torso_x.resize(new_cap)
	_torso_y.resize(new_cap)
	_foot_r.resize(new_cap)
	_footprint_r.resize(new_cap)
	_hurt_r.resize(new_cap)
	_hurt_half_seg.resize(new_cap)
	_inv_mass.resize(new_cap)
	_tier_weight.resize(new_cap)
	_flags.resize(new_cap)
	_enemies.resize(new_cap)


func _hash_cell(cx: int, cy: int) -> int:
	return ((cx * 73856093) ^ (cy * 19349663)) & BUCKET_MASK


func get_count() -> int:
	return _count


func get_active_enemies_slice() -> Array[EnemyBase]:
	var out: Array[EnemyBase] = []
	out.resize(_count)
	for i: int in range(_count):
		out[i] = _enemies[i]
	return out


func rebuild(source_enemies: Array[EnemyBase]) -> void:
	_bound_source = source_enemies
	_has_bound_source = true
	_dirty = false
	_rebuilt_phys_frame = Engine.get_physics_frames()
	_head.fill(-1)
	var src_n: int = source_enemies.size()
	if src_n > _next.size():
		_ensure_capacity(src_n + 64)

	var idx: int = 0
	var max_fp: float = 16.0
	var max_hr: float = 18.0
	var max_reach_y: float = 36.0
	var max_below_y: float = 36.0
	var max_above_y: float = 12.0

	for i: int in range(src_n):
		var e: EnemyBase = source_enemies[i]
		if e == null or not is_instance_valid(e) or not e.visible or e.enemy_data == null:
			continue
		var data: EnemyData = e.enemy_data
		var gp: Vector2 = e.global_position
		var tp := Vector2(gp.x, gp.y + data.hurtbox_offset_y)
		var fr: float = data.foot_radius
		var hr: float = data.hurtbox_radius
		var fp_r: float = maxf(fr, hr * 0.65)
		var hseg: float = maxf(0.0, data.hurtbox_height * 0.5 - hr)

		var flg: int = e.get_spatial_flags_fast()

		var inv_m: float = 1.0
		var tw: float = 1.0
		if data.tier == EnemyData.Tier.BOSS:
			inv_m = 0.0
			tw = 3.2
		elif data.tier == EnemyData.Tier.MINI_BOSS:
			inv_m = 0.18
			tw = 2.6
		elif data.tier == EnemyData.Tier.ELITE:
			inv_m = 0.34
			tw = 2.0

		var cx: int = int(floor(gp.x * INV_CELL_SIZE))
		var cy: int = int(floor(gp.y * INV_CELL_SIZE))
		var h: int = ((cx * 73856093) ^ (cy * 19349663)) & BUCKET_MASK

		_enemies[idx] = e
		_cell_x[idx] = cx
		_cell_y[idx] = cy
		_pos_x[idx] = gp.x
		_pos_y[idx] = gp.y
		_torso_x[idx] = tp.x
		_torso_y[idx] = tp.y
		_foot_r[idx] = fr
		_footprint_r[idx] = fp_r
		_hurt_r[idx] = hr
		_hurt_half_seg[idx] = hseg
		_inv_mass[idx] = inv_m
		_tier_weight[idx] = tw
		_flags[idx] = flg

		_next[idx] = _head[h]
		_head[h] = idx

		if fp_r > max_fp:
			max_fp = fp_r
		if hr > max_hr:
			max_hr = hr
		var span_v: float = hseg + hr
		var reach_y: float = absf(gp.y - tp.y) + span_v
		if reach_y > max_reach_y:
			max_reach_y = reach_y
		var below_y: float = (gp.y - tp.y) + span_v
		if below_y > max_below_y:
			max_below_y = below_y
		var above_y: float = (tp.y - gp.y) + span_v
		if above_y > max_above_y:
			max_above_y = above_y
		idx += 1

	for clear_i: int in range(idx, _count):
		_enemies[clear_i] = null
	_count = idx
	_max_footprint_r = max_fp
	_max_hurt_r = max_hr
	_max_hurt_reach_y = max_reach_y
	_max_foot_below_hit_y = max_below_y
	_max_foot_above_hit_y = max_above_y


func resolve_pbd_separation(
	passes: int,
	stage_ref: StageFieldBase = null,
	player_pos: Vector2 = Vector2(-99999.0, -99999.0),
	player_standoff_r: float = 0.0
) -> void:
	if _count <= 1 and player_standoff_r <= 0.0:
		return

	var has_player: bool = player_standoff_r > 0.0 and player_pos.x > -50000.0
	var max_pair_checks: int = 7 if _count > 150 else 12
	for _p: int in range(passes):
		for i: int in range(_count):
			var flg_a: int = _flags[i]
			var inv_a: float = _inv_mass[i]
			var ax: float = _pos_x[i]
			var ay: float = _pos_y[i]
			var ra: float = _foot_r[i]
			var cx: int = _cell_x[i]
			var cy: int = _cell_y[i]

			if has_player and (flg_a & FLAG_NO_PUSH) == 0 and inv_a > 0.0:
				var pdx: float = ax - player_pos.x
				var pdy: float = ay - player_pos.y
				var min_p: float = player_standoff_r + ra * 0.82
				var pd_sq: float = pdx * pdx + pdy * pdy
				if pd_sq < min_p * min_p:
					if pd_sq > 0.0001:
						var pd: float = sqrt(pd_sq)
						var push_p: float = min_p - pd
						ax += (pdx / pd) * push_p
						ay += (pdy / pd) * push_p
					else:
						ax += min_p
					_pos_x[i] = ax
					_pos_y[i] = ay

			# 5-cell half-space stencil: same cell (j > i) + 4 forward neighbor cells (all j)
			# visits every unordered pair {a, b} in adjacent 3x3 cells once; cap per-body pair checks
			# so extreme 250-body single-spot clumping stays strictly O(N).
			var pair_checks: int = 0
			for step_idx: int in range(5):
				if pair_checks >= max_pair_checks:
					break
				var nx: int = cx
				var ny: int = cy
				var same_cell: bool = false
				if step_idx == 0:
					same_cell = true
				elif step_idx == 1:
					nx = cx + 1
				elif step_idx == 2:
					nx = cx - 1
					ny = cy + 1
				elif step_idx == 3:
					ny = cy + 1
				else:
					nx = cx + 1
					ny = cy + 1
				var h: int = ((nx * 73856093) ^ (ny * 19349663)) & BUCKET_MASK
				var j: int = _head[h]
				while j != -1:
					if (not same_cell or j > i) and _cell_x[j] == nx and _cell_y[j] == ny:
						pair_checks += 1
						var flg_b: int = _flags[j]
						var can_a: bool = (flg_a & FLAG_NO_PUSH) == 0 and inv_a > 0.0
						var inv_b: float = _inv_mass[j]
						var can_b: bool = (flg_b & FLAG_NO_PUSH) == 0 and inv_b > 0.0
						if can_a or can_b:
							var bx: float = _pos_x[j]
							var by: float = _pos_y[j]
							var dx: float = ax - bx
							var dy: float = ay - by
							var min_d: float = (ra + _foot_r[j]) * 0.92
							var d_sq: float = dx * dx + dy * dy
							if d_sq < min_d * min_d:
								var nx_dir: float = 1.0
								var ny_dir: float = 0.0
								var pen: float = min_d
								if d_sq > 0.0001:
									var d: float = sqrt(d_sq)
									nx_dir = dx / d
									ny_dir = dy / d
									pen = min_d - d
								else:
									var ang: float = float((i * 7 + j * 13) & 15) * (TAU / 16.0)
									nx_dir = cos(ang)
									ny_dir = sin(ang)
								var w_a: float = inv_a if can_a else 0.0
								var w_b: float = inv_b if can_b else 0.0
								var w_sum: float = w_a + w_b
								if w_sum > 0.0001:
									var corr: float = pen * 0.65 / w_sum
									if can_a:
										ax += nx_dir * (corr * w_a)
										ay += ny_dir * (corr * w_a)
										_pos_x[i] = ax
										_pos_y[i] = ay
									if can_b:
										_pos_x[j] = bx - nx_dir * (corr * w_b)
										_pos_y[j] = by - ny_dir * (corr * w_b)
						if pair_checks >= max_pair_checks:
							break
					j = _next[j]

	var check_stage: bool = stage_ref != null and is_instance_valid(stage_ref)
	var stage_bounds: Rect2 = stage_ref.camera_bounds if check_stage else Rect2()
	for i: int in range(_count):
		if (_flags[i] & FLAG_NO_PUSH) != 0 or _inv_mass[i] <= 0.0:
			continue
		var e: EnemyBase = _enemies[i]
		if e == null or not is_instance_valid(e):
			continue
		var old_p: Vector2 = e.global_position
		var new_p := Vector2(_pos_x[i], _pos_y[i])
		if old_p.distance_squared_to(new_p) <= 0.01:
			continue
		if check_stage and (_flags[i] & FLAG_FLYING) == 0 and stage_bounds.has_point(new_p):
			var min_clr: float = _foot_r[i] * 0.65
			var clr: float = stage_ref.get_clearance_at(new_p)
			if clr < min_clr:
				var grad: Vector2 = stage_ref.get_clearance_gradient(new_p)
				new_p += grad * (min_clr - clr + 1.0)
				_pos_x[i] = new_p.x
				_pos_y[i] = new_p.y
		var delta_p: Vector2 = new_p - old_p
		e.global_position = new_p
		_torso_x[i] += delta_p.x
		_torso_y[i] += delta_p.y


func compute_boids_and_squads(
	player_pos: Vector2,
	squad_pos_sum: Dictionary,
	squad_vel_sum: Dictionary,
	squad_count: Dictionary
) -> void:
	if _count == 0:
		return
	squad_pos_sum.clear()
	squad_vel_sum.clear()
	squad_count.clear()

	for i: int in range(_count):
		var member: EnemyBase = _enemies[i]
		var sid: int = member.squad_id
		if sid >= 0:
			var gp := Vector2(_pos_x[i], _pos_y[i])
			squad_pos_sum[sid] = (squad_pos_sum.get(sid, Vector2.ZERO) as Vector2) + gp
			squad_vel_sum[sid] = (squad_vel_sum.get(sid, Vector2.ZERO) as Vector2) + member.velocity
			squad_count[sid] = int(squad_count.get(sid, 0)) + 1

	var sep_r: float = MonsterBalance.BOIDS_SEPARATION_RADIUS_PX
	var neigh_r: float = MonsterBalance.BOIDS_NEIGHBOR_RADIUS_PX
	var neigh_r_sq: float = neigh_r * neigh_r
	var fade_r: float = MonsterBalance.SQUAD_SLOT_FADE_NEAR_PLAYER_PX

	for i: int in range(_count):
		var a: EnemyBase = _enemies[i]
		var flg_a: int = _flags[i]
		if (flg_a & FLAG_BOSS) != 0 or a.enemy_data.trait_flee_treasure:
			a.boids_steer = Vector2.ZERO
			continue
		var ax: float = _pos_x[i]
		var ay: float = _pos_y[i]
		var ra: float = _foot_r[i]
		var sid_a: int = a.squad_id
		var cx: int = _cell_x[i]
		var cy: int = _cell_y[i]

		var sep_vec := Vector2.ZERO
		var align_vec := Vector2.ZERO
		var align_cnt: int = 0
		var neigh_checked: int = 0

		# 3x3 cell neighborhood covers max(BOIDS_NEIGHBOR_RADIUS_PX=72, pair_sep<=76) cleanly in O(1)
		for ny: int in range(cy - 1, cy + 2):
			if neigh_checked >= 10:
				break
			for nx: int in range(cx - 1, cx + 2):
				if neigh_checked >= 10:
					break
				var h: int = ((nx * 73856093) ^ (ny * 19349663)) & BUCKET_MASK
				var j: int = _head[h]
				while j != -1:
					if j != i and _cell_x[j] == nx and _cell_y[j] == ny:
						var dx: float = ax - _pos_x[j]
						var dy: float = ay - _pos_y[j]
						var d_sq: float = dx * dx + dy * dy
						var pair_sep: float = maxf(sep_r, ra + _foot_r[j] + 8.0)
						if d_sq > 0.001 and d_sq < pair_sep * pair_sep:
							var d: float = sqrt(d_sq)
							var push: float = (pair_sep - d) / pair_sep
							sep_vec += Vector2(dx / d, dy / d) * push
							neigh_checked += 1
						if sid_a >= 0 and d_sq < neigh_r_sq:
							var b: EnemyBase = _enemies[j]
							if b.squad_id == sid_a:
								align_vec += b.velocity
								align_cnt += 1
						if neigh_checked >= 10:
							break
					j = _next[j]

		var steer: Vector2 = sep_vec * MonsterBalance.BOIDS_SEPARATION_WEIGHT
		if align_cnt > 0:
			var avg_v: Vector2 = align_vec / float(align_cnt)
			if avg_v.length_squared() > 4.0:
				steer += avg_v.normalized() * MonsterBalance.BOIDS_ALIGNMENT_WEIGHT

		if sid_a >= 0:
			var s_cnt: int = int(squad_count.get(sid_a, 0))
			if s_cnt >= 2:
				var pos_a := Vector2(ax, ay)
				var centroid: Vector2 = (squad_pos_sum.get(sid_a, pos_a) as Vector2) / float(s_cnt)
				var dist_player: float = pos_a.distance_to(player_pos)
				var slot_fade: float = clampf((dist_player - 56.0) / maxf(fade_r - 56.0, 1.0), 0.0, 1.0)
				if slot_fade > 0.01:
					var desired_slot: Vector2 = centroid + a.squad_slot_offset
					var to_slot: Vector2 = desired_slot - pos_a
					var slot_dist: float = to_slot.length()
					if slot_dist > 4.0:
						var coh_strength: float = clampf(slot_dist / 48.0, 0.0, 1.0) * slot_fade
						steer += (to_slot / slot_dist) * (MonsterBalance.BOIDS_COHESION_WEIGHT * coh_strength)

		if steer.length_squared() > 1.32:
			steer = steer.normalized() * 1.15
		a.boids_steer = steer


func query_circle_ground(
	center: Vector2,
	radius: float,
	out: Array[EnemyBase],
	include_frozen: bool = true
) -> void:
	_ensure_fresh()
	out.clear()
	if _count == 0:
		return
	var reach: float = radius + _max_footprint_r
	var cx0: int = int(floor((center.x - reach) * INV_CELL_SIZE))
	var cx1: int = int(floor((center.x + reach) * INV_CELL_SIZE))
	var cy0: int = int(floor((center.y - reach) * INV_CELL_SIZE))
	var cy1: int = int(floor((center.y + reach) * INV_CELL_SIZE))
	if (cx1 - cx0 + 1) * (cy1 - cy0 + 1) >= _count:
		for j: int in range(_count):
			if include_frozen or (_flags[j] & FLAG_FROZEN) == 0:
				var dx: float = _pos_x[j] - center.x
				var dy: float = _pos_y[j] - center.y
				var thresh: float = radius + _footprint_r[j]
				if dx * dx + dy * dy <= thresh * thresh:
					var e: EnemyBase = _enemies[j]
					if (
						e != null
						and is_instance_valid(e)
						and e.visible
						and (include_frozen or not e.is_amber_frozen())
					):
						out.append(e)
		return

	for cy: int in range(cy0, cy1 + 1):
		for cx: int in range(cx0, cx1 + 1):
			var j: int = _head[((cx * 73856093) ^ (cy * 19349663)) & BUCKET_MASK]
			while j != -1:
				if _cell_x[j] == cx and _cell_y[j] == cy:
					if include_frozen or (_flags[j] & FLAG_FROZEN) == 0:
						var dx: float = _pos_x[j] - center.x
						var dy: float = _pos_y[j] - center.y
						var thresh: float = radius + _footprint_r[j]
						if dx * dx + dy * dy <= thresh * thresh:
							var e: EnemyBase = _enemies[j]
							if (
								e != null
								and is_instance_valid(e)
								and e.visible
								and (include_frozen or not e.is_amber_frozen())
							):
								out.append(e)
				j = _next[j]


func query_ellipse_ground(
	center: Vector2,
	radius_x: float,
	perspective_y: float,
	extra_pad: float,
	out: Array[EnemyBase],
	include_frozen: bool = true
) -> void:
	_ensure_fresh()
	out.clear()
	if _count == 0:
		return
	var sy: float = maxf(0.1, perspective_y)
	var inv_sy: float = 1.0 / sy
	var max_rx: float = radius_x + _max_footprint_r + extra_pad
	var max_ry: float = max_rx * sy + 4.0
	var cx0: int = int(floor((center.x - max_rx) * INV_CELL_SIZE))
	var cx1: int = int(floor((center.x + max_rx) * INV_CELL_SIZE))
	var cy0: int = int(floor((center.y - max_ry) * INV_CELL_SIZE))
	var cy1: int = int(floor((center.y + max_ry) * INV_CELL_SIZE))

	for cy: int in range(cy0, cy1 + 1):
		for cx: int in range(cx0, cx1 + 1):
			var j: int = _head[((cx * 73856093) ^ (cy * 19349663)) & BUCKET_MASK]
			while j != -1:
				if _cell_x[j] == cx and _cell_y[j] == cy:
					if include_frozen or (_flags[j] & FLAG_FROZEN) == 0:
						var dx: float = _pos_x[j] - center.x
						var dy: float = (_pos_y[j] - center.y) * inv_sy
						var thresh: float = radius_x + _footprint_r[j] + extra_pad
						if dx * dx + dy * dy <= thresh * thresh:
							var e: EnemyBase = _enemies[j]
							if (
								e != null
								and is_instance_valid(e)
								and e.visible
								and (include_frozen or not e.is_amber_frozen())
							):
								out.append(e)
				j = _next[j]


func query_wave_ring_ground(
	center: Vector2,
	inner_r: float,
	outer_r: float,
	extra_pad: float,
	perspective_y: float,
	out: Array[EnemyBase]
) -> void:
	_ensure_fresh()
	out.clear()
	if _count == 0:
		return
	var sy: float = maxf(0.1, perspective_y)
	var inv_sy: float = 1.0 / sy
	var max_rx: float = outer_r + _max_footprint_r + extra_pad
	var max_ry: float = max_rx * sy + 4.0
	var cx0: int = int(floor((center.x - max_rx) * INV_CELL_SIZE))
	var cx1: int = int(floor((center.x + max_rx) * INV_CELL_SIZE))
	var cy0: int = int(floor((center.y - max_ry) * INV_CELL_SIZE))
	var cy1: int = int(floor((center.y + max_ry) * INV_CELL_SIZE))

	for cy: int in range(cy0, cy1 + 1):
		for cx: int in range(cx0, cx1 + 1):
			var j: int = _head[((cx * 73856093) ^ (cy * 19349663)) & BUCKET_MASK]
			while j != -1:
				if _cell_x[j] == cx and _cell_y[j] == cy:
					var pad: float = _footprint_r[j] + extra_pad
					var hi: float = outer_r + pad
					var lo: float = maxf(0.0, inner_r - pad)
					var dx: float = _pos_x[j] - center.x
					var dy: float = (_pos_y[j] - center.y) * inv_sy
					var d_sq: float = dx * dx + dy * dy
					if d_sq <= hi * hi and d_sq >= lo * lo:
						var e: EnemyBase = _enemies[j]
						if e != null and is_instance_valid(e) and e.visible:
							out.append(e)
				j = _next[j]


func query_circle_torso(
	center: Vector2,
	radius: float,
	out: Array[EnemyBase],
	include_frozen: bool = true
) -> void:
	_ensure_fresh()
	out.clear()
	if _count == 0:
		return
	var rx: float = radius + _max_hurt_r
	var ry: float = radius + _max_hurt_reach_y
	var cx0: int = int(floor((center.x - rx) * INV_CELL_SIZE))
	var cx1: int = int(floor((center.x + rx) * INV_CELL_SIZE))
	var cy0: int = int(floor((center.y - ry) * INV_CELL_SIZE))
	var cy1: int = int(floor((center.y + ry) * INV_CELL_SIZE))
	var r_sq: float = radius * radius
	if (cx1 - cx0 + 1) * (cy1 - cy0 + 1) >= _count:
		for j: int in range(_count):
			if include_frozen or (_flags[j] & FLAG_FROZEN) == 0:
				var dx: float = _torso_x[j] - center.x
				var dy: float = _torso_y[j] - center.y
				if dx * dx + dy * dy <= r_sq:
					var e: EnemyBase = _enemies[j]
					if (
						e != null
						and is_instance_valid(e)
						and e.visible
						and (include_frozen or not e.is_amber_frozen())
					):
						out.append(e)
		return

	for cy: int in range(cy0, cy1 + 1):
		for cx: int in range(cx0, cx1 + 1):
			var j: int = _head[((cx * 73856093) ^ (cy * 19349663)) & BUCKET_MASK]
			while j != -1:
				if _cell_x[j] == cx and _cell_y[j] == cy:
					if include_frozen or (_flags[j] & FLAG_FROZEN) == 0:
						var dx: float = _torso_x[j] - center.x
						var dy: float = _torso_y[j] - center.y
						if dx * dx + dy * dy <= r_sq:
							var e: EnemyBase = _enemies[j]
							if (
								e != null
								and is_instance_valid(e)
								and e.visible
								and (include_frozen or not e.is_amber_frozen())
							):
								out.append(e)
				j = _next[j]


func query_ellipse_torso(
	center: Vector2,
	radius_x: float,
	perspective_y: float,
	extra_pad: float,
	out: Array[EnemyBase]
) -> void:
	_ensure_fresh()
	out.clear()
	if _count == 0:
		return
	var sy: float = maxf(0.1, perspective_y)
	var inv_sy: float = 1.0 / sy
	var thresh: float = radius_x + extra_pad
	var thresh_sq: float = thresh * thresh
	var rx: float = thresh + _max_hurt_r
	var ry: float = thresh * sy + _max_hurt_reach_y
	var cx0: int = int(floor((center.x - rx) * INV_CELL_SIZE))
	var cx1: int = int(floor((center.x + rx) * INV_CELL_SIZE))
	var cy0: int = int(floor((center.y - ry) * INV_CELL_SIZE))
	var cy1: int = int(floor((center.y + ry) * INV_CELL_SIZE))

	for cy: int in range(cy0, cy1 + 1):
		for cx: int in range(cx0, cx1 + 1):
			var j: int = _head[((cx * 73856093) ^ (cy * 19349663)) & BUCKET_MASK]
			while j != -1:
				if _cell_x[j] == cx and _cell_y[j] == cy:
					var dx: float = _torso_x[j] - center.x
					var dy: float = (_torso_y[j] - center.y) * inv_sy
					if dx * dx + dy * dy <= thresh_sq:
						var e: EnemyBase = _enemies[j]
						if e != null and is_instance_valid(e) and e.visible:
							out.append(e)
				j = _next[j]


func query_aabb(rect: Rect2, out: Array[EnemyBase]) -> void:
	_ensure_fresh()
	out.clear()
	if _count == 0:
		return
	var pad_x: float = _max_footprint_r + 16.0
	var pad_y: float = _max_hurt_reach_y + 16.0
	var cx0: int = int(floor((rect.position.x - pad_x) * INV_CELL_SIZE))
	var cx1: int = int(floor((rect.end.x + pad_x) * INV_CELL_SIZE))
	var cy0: int = int(floor((rect.position.y - pad_y) * INV_CELL_SIZE))
	var cy1: int = int(floor((rect.end.y + pad_y) * INV_CELL_SIZE))

	for cy: int in range(cy0, cy1 + 1):
		for cx: int in range(cx0, cx1 + 1):
			var j: int = _head[((cx * 73856093) ^ (cy * 19349663)) & BUCKET_MASK]
			while j != -1:
				if _cell_x[j] == cx and _cell_y[j] == cy:
					var e: EnemyBase = _enemies[j]
					if e != null and is_instance_valid(e) and e.visible:
						out.append(e)
				j = _next[j]


func count_weighted_neighbors_sq(center: Vector2, radius: float, exclude_idx_pos: Vector2) -> float:
	_ensure_fresh()
	if _count == 0:
		return 0.0
	var cx0: int = int(floor((center.x - radius) * INV_CELL_SIZE))
	var cx1: int = int(floor((center.x + radius) * INV_CELL_SIZE))
	var cy0: int = int(floor((center.y - radius) * INV_CELL_SIZE))
	var cy1: int = int(floor((center.y + radius) * INV_CELL_SIZE))
	var r_sq: float = radius * radius
	var total: float = 0.0

	for cy: int in range(cy0, cy1 + 1):
		for cx: int in range(cx0, cx1 + 1):
			var j: int = _head[((cx * 73856093) ^ (cy * 19349663)) & BUCKET_MASK]
			while j != -1:
				if _cell_x[j] == cx and _cell_y[j] == cy and (_flags[j] & FLAG_FROZEN) == 0:
					var gx: float = _pos_x[j]
					var gy: float = _pos_y[j] + 2.0
					if absf(gx - exclude_idx_pos.x) > 0.01 or absf(gy - exclude_idx_pos.y) > 0.01:
						var dx: float = gx - center.x
						var dy: float = gy - center.y
						if dx * dx + dy * dy <= r_sq:
							var e: EnemyBase = _enemies[j]
							if e != null and is_instance_valid(e) and e.visible and not e.is_amber_frozen():
								total += _tier_weight[j]
				j = _next[j]
	return total


## Sweeps projectile segment `p0 -> p1` (radius `proj_r`) against enemy vertical torso capsules,
## returning hit enemies ordered front-to-back along the ray so `pierce == 0` always hits first!
func query_segment_hurtboxes(
	p0: Vector2,
	p1: Vector2,
	proj_r: float,
	out: Array[EnemyBase],
	max_hits: int = 8
) -> void:
	out.clear()
	if _count == 0:
		return
	var cap_hits: int = maxi(1, max_hits)
	var ax: float = p0.x
	var ay: float = p0.y
	var bx: float = p1.x
	var by: float = p1.y
	var seg_min_x: float = ax if ax <= bx else bx
	var seg_max_x: float = bx if ax <= bx else ax
	var seg_min_y: float = ay if ay <= by else by
	var seg_max_y: float = by if ay <= by else ay
	var cx0: int = int(floor((seg_min_x - proj_r - _max_hurt_r) * INV_CELL_SIZE))
	var cx1: int = int(floor((seg_max_x + proj_r + _max_hurt_r) * INV_CELL_SIZE))
	var cy0: int = int(floor((seg_min_y - proj_r - _max_foot_above_hit_y) * INV_CELL_SIZE))
	var cy1: int = int(floor((seg_max_y + proj_r + _max_foot_below_hit_y) * INV_CELL_SIZE))

	var seg_dx: float = bx - ax
	var seg_dy: float = by - ay
	var seg_len_sq: float = seg_dx * seg_dx + seg_dy * seg_dy
	var has_len: bool = seg_len_sq > 0.0001
	var inv_len_sq: float = (1.0 / seg_len_sq) if has_len else 0.0
	var has_dx: bool = absf(seg_dx) > 0.001
	var inv_dx: float = (1.0 / seg_dx) if has_dx else 0.0

	_hit_indices.clear()
	_hit_t.clear()
	var worst_t: float = 2.0

	for cy: int in range(cy0, cy1 + 1):
		for cx: int in range(cx0, cx1 + 1):
			var j: int = _head[((cx * 73856093) ^ (cy * 19349663)) & BUCKET_MASK]
			while j != -1:
				if _cell_x[j] == cx and _cell_y[j] == cy:
					var sum_r: float = _hurt_r[j] + proj_r
					var tx: float = _torso_x[j]
					if tx + sum_r >= seg_min_x and tx - sum_r <= seg_max_x:
						var ty: float = _torso_y[j]
						var hseg: float = _hurt_half_seg[j]
						var reach_v: float = hseg + sum_r
						if ty + reach_v >= seg_min_y and ty - reach_v <= seg_max_y:
							var rad_sq: float = sum_r * sum_r
							var best_t: float = -1.0
							var t_cand: float = 0.0
							var found_fast: bool = false
							if has_len:
								if has_dx:
									var t_x: float = clampf((tx - ax) * inv_dx, 0.0, 1.0)
									var py_tx: float = ay + t_x * seg_dy
									var cy_cl: float = clampf(py_tx, ty - hseg, ty + hseg)
									var rx0: float = (ax + t_x * seg_dx) - tx
									var ry0: float = py_tx - cy_cl
									if rx0 * rx0 + ry0 * ry0 <= rad_sq:
										var t_pr: float = clampf(
											((tx - ax) * seg_dx + (cy_cl - ay) * seg_dy) * inv_len_sq, 0.0, 1.0
										)
										best_t = minf(t_x, t_pr)
										found_fast = true
								if not found_fast:
									var t_mid: float = clampf(((tx - ax) * seg_dx + (ty - ay) * seg_dy) * inv_len_sq, 0.0, 1.0)
									var near_y: float = clampf(ay + t_mid * seg_dy, ty - hseg, ty + hseg)
									t_cand = clampf(((tx - ax) * seg_dx + (near_y - ay) * seg_dy) * inv_len_sq, 0.0, 1.0)
							if not found_fast:
								var px_c: float = ax + t_cand * seg_dx
								var py_c: float = ay + t_cand * seg_dy
								var qy_c: float = clampf(py_c, ty - hseg, ty + hseg)
								var ddx_c: float = px_c - tx
								var ddy_c: float = py_c - qy_c
								if ddx_c * ddx_c + ddy_c * ddy_c <= rad_sq:
									best_t = t_cand
							if best_t >= 0.0 and (_hit_indices.size() < cap_hits or best_t < worst_t):
								var e: EnemyBase = _enemies[j]
								if e != null and is_instance_valid(e) and e.visible:
									if _hit_indices.size() < cap_hits:
										_hit_indices.append(j)
										_hit_t.append(best_t)
										if _hit_indices.size() == cap_hits:
											worst_t = -1.0
											for wt_i: int in range(cap_hits):
												if _hit_t[wt_i] > worst_t:
													worst_t = _hit_t[wt_i]
									else:
										var max_slot: int = 0
										var max_val: float = _hit_t[0]
										for wt_i: int in range(1, cap_hits):
											if _hit_t[wt_i] > max_val:
												max_val = _hit_t[wt_i]
												max_slot = wt_i
										_hit_indices[max_slot] = j
										_hit_t[max_slot] = best_t
										worst_t = -1.0
										for wt_i: int in range(cap_hits):
											if _hit_t[wt_i] > worst_t:
												worst_t = _hit_t[wt_i]
				j = _next[j]

	var hit_n: int = _hit_indices.size()
	if hit_n == 0:
		return
	# Small insertion sort (typically 1..4 hits) guarantees deterministic front-to-back hit order
	for i: int in range(1, hit_n):
		var kt: float = _hit_t[i]
		var ki: int = _hit_indices[i]
		var k: int = i - 1
		while k >= 0 and _hit_t[k] > kt:
			_hit_t[k + 1] = _hit_t[k]
			_hit_indices[k + 1] = _hit_indices[k]
			k -= 1
		_hit_t[k + 1] = kt
		_hit_indices[k + 1] = ki

	out.resize(hit_n)
	for i: int in range(hit_n):
		out[i] = _enemies[_hit_indices[i]]
