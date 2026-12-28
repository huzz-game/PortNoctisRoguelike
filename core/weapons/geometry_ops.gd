class_name GeometryOps
extends RefCounted
## Orthogonal, pure-data-configured geometric & spatial targeting operators.
## Extracted from official Port Noctis weapons so both official and Mod weapons
## share 100% identical targeting, dispersion, bounce, anchor-pull, and circuit math.


static func has_clear_los_to_enemy(
	origin: Vector2,
	enemy: EnemyBase,
	stage_ref: StageFieldBase,
	world_owner: Node2D
) -> bool:
	if enemy == null or not is_instance_valid(enemy):
		return false
	var torso: Vector2 = enemy.get_torso_global_position()
	if stage_ref != null and is_instance_valid(stage_ref):
		if stage_ref.camera_bounds.has_point(origin) and stage_ref.camera_bounds.has_point(torso):
			return stage_ref.has_high_wall_line_of_sight(origin, torso)
	if world_owner == null or not world_owner.is_inside_tree() or world_owner.get_world_2d() == null:
		return true
	var space: PhysicsDirectSpaceState2D = world_owner.get_world_2d().direct_space_state
	var rq: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		origin, torso, StageBalance.LAYER_WORLD
	)
	rq.collide_with_bodies = true
	rq.collide_with_areas = false
	return space.intersect_ray(rq).is_empty()


static func find_nearest_enemy(
	p_pos: Vector2,
	ray_from: Vector2,
	max_dist: float,
	prefer_los: bool,
	pool: Array[EnemyBase],
	stage_ref: StageFieldBase,
	world_owner: Node2D
) -> EnemyBase:
	var max_d2: float = max_dist * max_dist
	var top0: EnemyBase = null
	var top0_d2: float = max_d2
	var top1: EnemyBase = null
	var top1_d2: float = max_d2
	var top2: EnemyBase = null
	var top2_d2: float = max_d2
	for enemy: EnemyBase in pool:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var d2: float = p_pos.distance_squared_to(enemy.global_position)
		if d2 < top0_d2:
			top2 = top1
			top2_d2 = top1_d2
			top1 = top0
			top1_d2 = top0_d2
			top0 = enemy
			top0_d2 = d2
		elif d2 < top1_d2:
			top2 = top1
			top2_d2 = top1_d2
			top1 = enemy
			top1_d2 = d2
		elif d2 < top2_d2:
			top2 = enemy
			top2_d2 = d2
	if top0 == null or not prefer_los:
		return top0
	if has_clear_los_to_enemy(ray_from, top0, stage_ref, world_owner):
		return top0
	if top1 != null and has_clear_los_to_enemy(ray_from, top1, stage_ref, world_owner):
		return top1
	if top2 != null and has_clear_los_to_enemy(ray_from, top2, stage_ref, world_owner):
		return top2
	return top0


static func find_nearby_enemies(
	p_pos: Vector2,
	ray_from: Vector2,
	max_dist: float,
	max_count: int,
	prefer_los: bool,
	pool: Array[EnemyBase],
	stage_ref: StageFieldBase,
	world_owner: Node2D
) -> Array[EnemyBase]:
	var out: Array[EnemyBase] = []
	if max_count <= 0:
		return out
	var max_d2: float = max_dist * max_dist
	var scan_k: int = mini(pool.size(), maxi(max_count + 4, max_count * 2))
	var best_enemies: Array[EnemyBase] = []
	var best_d2s: PackedFloat32Array = PackedFloat32Array()
	for enemy: EnemyBase in pool:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var d2: float = p_pos.distance_squared_to(enemy.get_torso_global_position())
		if d2 > max_d2:
			continue
		var cur_n: int = best_enemies.size()
		if cur_n < scan_k:
			best_enemies.append(enemy)
			best_d2s.append(d2)
			var ins: int = cur_n
			while ins > 0 and best_d2s[ins - 1] > d2:
				best_d2s[ins] = best_d2s[ins - 1]
				best_enemies[ins] = best_enemies[ins - 1]
				ins -= 1
			best_d2s[ins] = d2
			best_enemies[ins] = enemy
		elif d2 < best_d2s[scan_k - 1]:
			var ins2: int = scan_k - 1
			while ins2 > 0 and best_d2s[ins2 - 1] > d2:
				best_d2s[ins2] = best_d2s[ins2 - 1]
				best_enemies[ins2] = best_enemies[ins2 - 1]
				ins2 -= 1
			best_d2s[ins2] = d2
			best_enemies[ins2] = enemy
	if not prefer_los:
		for i: int in range(mini(max_count, best_enemies.size())):
			out.append(best_enemies[i])
		return out
	var blocked_fallback: Array[EnemyBase] = []
	for cand: EnemyBase in best_enemies:
		if has_clear_los_to_enemy(ray_from, cand, stage_ref, world_owner):
			out.append(cand)
			if out.size() >= max_count:
				return out
		else:
			blocked_fallback.append(cand)
	for fb: EnemyBase in blocked_fallback:
		if out.size() >= max_count:
			break
		out.append(fb)
	return out


static func find_highest_threat_enemy(origin: Vector2, candidates: Array[EnemyBase]) -> EnemyBase:
	var best: EnemyBase = null
	var best_score: float = -1.0
	for enemy: EnemyBase in candidates:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var hc: HealthComponent = enemy.get_node_or_null("Health") as HealthComponent
		if hc == null or hc.is_dead:
			continue
		var tier_w: float = 1.0
		if enemy.enemy_data != null:
			match enemy.enemy_data.tier:
				EnemyData.Tier.BOSS:
					tier_w = 5.0
				EnemyData.Tier.MINI_BOSS:
					tier_w = 4.0
				EnemyData.Tier.ELITE:
					tier_w = 2.6
				_:
					tier_w = 1.0
		var dist: float = maxf(24.0, origin.distance_to(enemy.get_torso_global_position()))
		var score: float = (hc.current_hp * tier_w) / (1.0 + dist * 0.003)
		if score > best_score:
			best_score = score
			best = enemy
	return best


static func wounded_anti_cluster_seek(
	origin: Vector2,
	candidates: Array[EnemyBase],
	already_targeted_ids: Dictionary
) -> EnemyBase:
	var best: EnemyBase = null
	var best_score: float = -1.0e9
	for enemy: EnemyBase in candidates:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var hc: HealthComponent = enemy.get_node_or_null("Health") as HealthComponent
		if hc == null or hc.is_dead or hc.max_hp <= 0.0:
			continue
		var missing_ratio: float = clampf(1.0 - (hc.current_hp / hc.max_hp), 0.0, 1.0)
		var dist: float = origin.distance_to(enemy.get_torso_global_position())
		var eid_key: int = enemy.spawn_serial_id if enemy.spawn_serial_id > 0 else enemy.get_instance_id()
		var cluster_pen: float = 0.45 if already_targeted_ids.has(eid_key) else 1.0
		var score: float = ((1.0 + missing_ratio * 0.85) / (1.0 + dist * 0.004)) * cluster_pen
		if score > best_score:
			best_score = score
			best = enemy
	return best


static func alternating_spread_angle(
	index_in_volley: int, volley_count: int, parity_counter: int, multi_step_rad: float = 0.36,
	single_alt_rad: float = 0.18
) -> float:
	if volley_count > 1:
		return (float(index_in_volley) - float(volley_count - 1) * 0.5) * multi_step_rad
	return single_alt_rad if (parity_counter % 2 == 0) else -single_alt_rad


static func wall_anchor_pull_vector(
	enemy_pos: Vector2, anchor_pos: Vector2, pull_speed: float
) -> Vector2:
	## Strictly pulls along-line enemies AWAY from player toward the far anchor point.
	var to_anchor: Vector2 = anchor_pos - enemy_pos
	var d: float = to_anchor.length()
	if d <= 8.0:
		return Vector2.ZERO
	return (to_anchor / d) * minf(pull_speed, d * 3.0)


static func polygon_link_order(points: PackedVector2Array) -> PackedInt32Array:
	## Sorts deployable nodes by polar angle around their centroid to form a clean closed circuit
	## polygon.
	var n: int = points.size()
	var order := PackedInt32Array()
	order.resize(n)
	for i: int in range(n):
		order[i] = i
	if n <= 2:
		return order
	var centroid := Vector2.ZERO
	for p: Vector2 in points:
		centroid += p
	centroid /= float(n)
	var angles := PackedFloat32Array()
	angles.resize(n)
	for i: int in range(n):
		angles[i] = (points[i] - centroid).angle()
	for i: int in range(n - 1):
		var min_i: int = i
		for j: int in range(i + 1, n):
			if angles[order[j]] < angles[order[min_i]]:
				min_i = j
		if min_i != i:
			var tmp: int = order[i]
			order[i] = order[min_i]
			order[min_i] = tmp
	return order


static func density_cluster_pick(
	p_pos: Vector2,
	max_dist: float,
	blast_radius: float,
	count: int,
	fallback_dir: Vector2,
	pool: Array[EnemyBase],
	spatial_grid: SpatialGrid
) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for enemy: EnemyBase in pool:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var ground_pos: Vector2 = enemy.global_position + Vector2(0.0, 2.0)
		if p_pos.distance_to(ground_pos) > max_dist:
			continue
		var tier_w: float = 1.0
		if enemy.enemy_data != null:
			if enemy.enemy_data.tier == EnemyData.Tier.BOSS:
				tier_w = 3.2
			elif enemy.enemy_data.tier == EnemyData.Tier.MINI_BOSS:
				tier_w = 2.6
			elif enemy.enemy_data.tier == EnemyData.Tier.ELITE:
				tier_w = 2.0
		candidates.append({
			"enemy": enemy,
			"pos": ground_pos,
			"weight": tier_w,
			"score": tier_w,
		})

	var splash_rad: float = blast_radius * 1.15
	var splash_rad_sq: float = splash_rad * splash_rad
	if spatial_grid != null:
		var stride: int = maxi(1, int(floor(float(candidates.size()) / 48.0)))
		for i: int in range(candidates.size()):
			var base_w: float = float(candidates[i]["weight"])
			if stride > 1 and base_w <= 1.05 and (i % stride) != 0:
				continue
			var pi: Vector2 = candidates[i]["pos"] as Vector2
			var neigh_w: float = spatial_grid.count_weighted_neighbors_sq(pi, splash_rad, pi)
			candidates[i]["score"] = base_w + 0.85 * neigh_w
	else:
		for i: int in range(candidates.size()):
			var pi: Vector2 = candidates[i]["pos"] as Vector2
			var density: float = float(candidates[i]["weight"])
			for j: int in range(candidates.size()):
				if i == j:
					continue
				var pj: Vector2 = candidates[j]["pos"] as Vector2
				if pi.distance_squared_to(pj) <= splash_rad_sq:
					density += 0.85 * float(candidates[j]["weight"])
			candidates[i]["score"] = density

	var top_sel: int = mini(candidates.size(), maxi(count * 3, 8))
	for sel_i: int in range(top_sel):
		var best_i: int = sel_i
		var best_sc: float = float(candidates[sel_i]["score"])
		for j: int in range(sel_i + 1, candidates.size()):
			var sc_j: float = float(candidates[j]["score"])
			if sc_j > best_sc:
				best_sc = sc_j
				best_i = j
		if best_i != sel_i:
			var tmp_c: Dictionary = candidates[sel_i]
			candidates[sel_i] = candidates[best_i]
			candidates[best_i] = tmp_c

	var results: Array[Dictionary] = []
	var used_indices: Dictionary = {}
	var sep_sq: float = pow(blast_radius * 0.62, 2.0)

	for m_i: int in range(count):
		if candidates.is_empty():
			var fan_ang: float = (float(m_i) - float(count - 1) * 0.5) * 0.52
			var ring_d: float = 135.0 + float(m_i % 2) * 38.0
			var dir_v: Vector2 = fallback_dir.rotated(fan_ang)
			results.append({
				"enemy": null,
				"pos": p_pos + Vector2(dir_v.x * ring_d, dir_v.y * ring_d * 0.68),
			})
			continue
		var chosen_idx: int = -1
		for c_i: int in range(candidates.size()):
			if used_indices.has(c_i):
				continue
			var c_pos: Vector2 = candidates[c_i]["pos"] as Vector2
			var too_close: bool = false
			for prev_entry: Dictionary in results:
				if c_pos.distance_squared_to(prev_entry["pos"] as Vector2) < sep_sq:
					too_close = true
					break
			if not too_close:
				chosen_idx = c_i
				break
		if chosen_idx == -1:
			for c_i: int in range(candidates.size()):
				if not used_indices.has(c_i):
					chosen_idx = c_i
					break
		if chosen_idx != -1:
			used_indices[chosen_idx] = true
			results.append({
				"enemy": candidates[chosen_idx]["enemy"],
				"pos": candidates[chosen_idx]["pos"] as Vector2,
			})
		else:
			var pick_c: Dictionary = candidates[m_i % candidates.size()]
			results.append({
				"enemy": pick_c["enemy"],
				"pos": pick_c["pos"] as Vector2,
			})
	return results


static func elliptical_dist(a: Vector2, b: Vector2) -> float:
	var rel: Vector2 = a - b
	return Vector2(rel.x, rel.y / EnemyBase.GROUND_PERSPECTIVE_Y).length()


static func min_elliptical_sep_to(pos: Vector2, placed: Array[Vector2]) -> float:
	if placed.is_empty():
		return INF
	var min_d: float = INF
	for p: Vector2 in placed:
		min_d = minf(min_d, elliptical_dist(pos, p))
	return min_d


static func _pick_weighted_top_k(
	scored: Array[Dictionary], top_k: int, rng: RandomNumberGenerator
) -> Dictionary:
	var n: int = scored.size()
	if n == 1:
		return scored[0]
	var k_lim: int = mini(maxi(1, top_k), n)
	for sel: int in range(k_lim):
		var best_idx: int = sel
		var best_w: float = float(scored[sel]["weight"])
		for j: int in range(sel + 1, n):
			var wj: float = float(scored[j]["weight"])
			if wj > best_w:
				best_w = wj
				best_idx = j
		if best_idx != sel:
			var tmp: Dictionary = scored[sel]
			scored[sel] = scored[best_idx]
			scored[best_idx] = tmp
	var top_w: float = maxf(float(scored[0]["weight"]), 0.0001)
	var pool: Array[Dictionary] = []
	var total_w: float = 0.0
	for i: int in range(k_lim):
		var w: float = float(scored[i]["weight"])
		if i > 0 and w < top_w * 0.32:
			break
		var sharpened: float = pow(maxf(w, 0.001), 1.45)
		pool.append({"item": scored[i], "w": sharpened})
		total_w += sharpened
	if pool.size() == 1 or total_w <= 0.0:
		return scored[0]
	var roll: float = rng.randf() * total_w
	var accum: float = 0.0
	for entry: Dictionary in pool:
		accum += float(entry["w"])
		if roll <= accum:
			return entry["item"] as Dictionary
	return pool[pool.size() - 1]["item"] as Dictionary


static func _find_densest_out_of_range_cluster(
	p_pos: Vector2,
	max_dist: float,
	cluster_radius: float,
	outer_pool: Array[EnemyBase],
	spatial_grid: SpatialGrid
) -> Dictionary:
	var out_enemies: Array[Dictionary] = []
	var scan_cap: float = max_dist * 3.2
	for enemy: EnemyBase in outer_pool:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var gpos: Vector2 = enemy.global_position + Vector2(0.0, 2.0)
		var d: float = p_pos.distance_to(gpos)
		if d <= max_dist or d > scan_cap:
			continue
		var tier_w: float = 1.0
		if enemy.enemy_data != null:
			if enemy.enemy_data.tier == EnemyData.Tier.BOSS:
				tier_w = 2.5
			elif enemy.enemy_data.tier == EnemyData.Tier.MINI_BOSS:
				tier_w = 2.0
			elif enemy.enemy_data.tier == EnemyData.Tier.ELITE:
				tier_w = 1.5
		out_enemies.append({"pos": gpos, "w": tier_w})
	if out_enemies.is_empty():
		return {}
	var c_rad: float = maxf(cluster_radius, 120.0)
	var rad_sq: float = c_rad * c_rad
	var best_score: float = -1.0
	var best_pos: Vector2 = Vector2.ZERO
	if spatial_grid != null:
		var out_stride: int = maxi(1, int(floor(float(out_enemies.size()) / 40.0)))
		for i: int in range(0, out_enemies.size(), out_stride):
			var pi: Vector2 = out_enemies[i]["pos"] as Vector2
			var sum_w: float = float(
				out_enemies[i]["w"]
			) + spatial_grid.count_weighted_neighbors_sq(pi, c_rad, pi)
			var dist_bias: float = 1.0 / (1.0 + p_pos.distance_to(pi) / maxf(max_dist * 4.0, 1.0))
			var score: float = sum_w * dist_bias
			if score > best_score:
				best_score = score
				best_pos = pi
		return {"pos": best_pos, "density": best_score}
	for i: int in range(out_enemies.size()):
		var pi: Vector2 = out_enemies[i]["pos"] as Vector2
		var sum_w: float = 0.0
		var weighted_pos: Vector2 = Vector2.ZERO
		for j: int in range(out_enemies.size()):
			var pj: Vector2 = out_enemies[j]["pos"] as Vector2
			if pi.distance_squared_to(pj) <= rad_sq:
				var wj: float = float(out_enemies[j]["w"])
				sum_w += wj
				weighted_pos += pj * wj
		var dist_bias: float = 1.0 / (1.0 + p_pos.distance_to(pi) / maxf(max_dist * 4.0, 1.0))
		var score: float = sum_w * dist_bias
		if score > best_score:
			best_score = score
			best_pos = weighted_pos / maxf(sum_w, 0.001)
	return {"pos": best_pos, "density": best_score}


static func ellipse_repulsion_pick(
	p_pos: Vector2,
	max_dist: float,
	zone_radius: float,
	count: int,
	fallback_dir: Vector2,
	in_range_pool: Array[EnemyBase],
	outer_pool: Array[EnemyBase],
	live_avoid: Array[Vector2],
	prev_history: Array[Vector2],
	rng: RandomNumberGenerator,
	spatial_grid: SpatialGrid,
	sep_radius_mult_override: float = -1.0
) -> Dictionary:
	var sep_mult: float = (
		sep_radius_mult_override
		if sep_radius_mult_override > 0.0
		else SkillBalance.THUNDER_MIN_SEP_RADIUS_MULT
	)
	var min_sep: float = zone_radius * sep_mult
	var max_sep: float = (
		zone_radius * SkillBalance.THUNDER_MAX_SEP_RADIUS_MULT
		if sep_radius_mult_override <= 0.0
		else min_sep * 2.00
	)
	var active_sep: float = (
		zone_radius * SkillBalance.THUNDER_ACTIVE_ZONE_SEP_MULT
		if sep_radius_mult_override <= 0.0
		else min_sep
	)

	var candidates: Array[Dictionary] = []
	var cand_stride: int = maxi(1, int(floor(float(in_range_pool.size()) / 56.0)))
	for pool_idx: int in range(in_range_pool.size()):
		var enemy: EnemyBase = in_range_pool[pool_idx]
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		if (
			cand_stride > 1
			and enemy.enemy_data != null
			and enemy.enemy_data.tier == EnemyData.Tier.NORMAL
			and (pool_idx % cand_stride) != 0
		):
			continue
		var ground_pos: Vector2 = enemy.global_position + Vector2(0.0, 2.0)
		var d_world: float = p_pos.distance_to(ground_pos)
		if d_world > max_dist:
			continue
		var norm_d: float = clampf(d_world / maxf(max_dist, 1.0), 0.0, 1.0)
		var prox_w: float = lerpf(1.0, 0.28, norm_d * norm_d)
		var tier_w: float = 1.0
		if enemy.enemy_data != null:
			if enemy.enemy_data.tier == EnemyData.Tier.BOSS:
				tier_w = 1.35
			elif enemy.enemy_data.tier == EnemyData.Tier.MINI_BOSS:
				tier_w = 1.25
			elif enemy.enemy_data.tier == EnemyData.Tier.ELITE:
				tier_w = 1.15
		var fresh_mult: float = 1.0
		if not prev_history.is_empty():
			var prev_d: float = min_elliptical_sep_to(ground_pos, prev_history)
			if prev_d < min_sep * 0.75:
				fresh_mult = lerpf(0.24, 0.72, clampf(prev_d / maxf(min_sep * 0.75, 1.0), 0.0, 1.0))
		var rel_p: Vector2 = ground_pos - p_pos
		var sector_ang: float = atan2(rel_p.y / EnemyBase.GROUND_PERSPECTIVE_Y, rel_p.x)
		candidates.append({
			"enemy": enemy,
			"pos": ground_pos,
			"dist": d_world,
			"prox_w": prox_w,
			"tier_w": tier_w,
			"fresh_mult": fresh_mult,
			"ang": sector_ang,
		})

	var out_cluster: Dictionary = _find_densest_out_of_range_cluster(
		p_pos, max_dist, maxf(zone_radius * 2.0, 200.0), outer_pool, spatial_grid
	)
	var has_out_cluster: bool = not out_cluster.is_empty()
	var out_cluster_pos: Vector2 = out_cluster.get("pos", Vector2.ZERO) as Vector2

	var results: Array[Dictionary] = []
	var placed: Array[Vector2] = []
	var placed_angs: Array[float] = []
	var used_indices: Dictionary = {}

	for _s_i: int in range(count):
		var all_occupied: Array[Vector2] = []
		for lp: Vector2 in live_avoid:
			all_occupied.append(lp)
		for pp: Vector2 in placed:
			all_occupied.append(pp)

		var strict_scored: Array[Dictionary] = []
		for c_i: int in range(candidates.size()):
			if used_indices.has(c_i):
				continue
			var cand: Dictionary = candidates[c_i]
			var c_pos: Vector2 = cand["pos"] as Vector2
			var sep_placed: float = min_elliptical_sep_to(c_pos, placed)
			if not placed.is_empty() and sep_placed < min_sep:
				continue
			var sep_live: float = min_elliptical_sep_to(c_pos, live_avoid)
			if not live_avoid.is_empty() and sep_live < active_sep:
				continue
			var sep_all: float = minf(sep_placed, sep_live)
			var disp_w: float = 1.0
			var ang_bonus: float = 1.0
			if not all_occupied.is_empty():
				if sep_all <= max_sep:
					var band_t: float = clampf((sep_all - min_sep) / maxf(max_sep - min_sep, 1.0), 0.0, 1.0)
					disp_w = lerpf(1.05, 1.65, sin(band_t * PI * 0.72 + 0.15))
				else:
					disp_w = maxf(0.75, 1.25 * (max_sep / maxf(sep_all, 1.0)))
				var c_ang: float = float(cand["ang"])
				var min_ang_diff: float = PI
				for pa: float in placed_angs:
					min_ang_diff = minf(min_ang_diff, absf(angle_difference(c_ang, pa)))
				ang_bonus = lerpf(0.80, 1.65, clampf(min_ang_diff / 1.35, 0.0, 1.0))
			var total_w: float = (
				disp_w
				* ang_bonus
				* float(cand["prox_w"])
				* float(cand["tier_w"])
				* float(cand["fresh_mult"])
				* rng.randf_range(0.86, 1.16)
			)
			strict_scored.append({
				"idx": c_i,
				"enemy": cand["enemy"],
				"pos": c_pos,
				"ang": float(cand["ang"]),
				"weight": total_w,
			})

		if not strict_scored.is_empty():
			var pick: Dictionary = _pick_weighted_top_k(strict_scored, 5, rng)
			used_indices[int(pick["idx"])] = true
			var chosen_pos: Vector2 = pick["pos"] as Vector2
			placed.append(chosen_pos)
			placed_angs.append(float(pick["ang"]))
			results.append({"enemy": pick["enemy"], "pos": chosen_pos})
			continue

		if has_out_cluster:
			var aim_dir_out: Vector2 = (out_cluster_pos - p_pos).normalized()
			if aim_dir_out.length_squared() < 0.01:
				aim_dir_out = fallback_dir.normalized()
			var base_out_ang: float = aim_dir_out.angle()
			var found_rim: bool = false
			var best_rim_pos: Vector2 = Vector2.ZERO
			var best_rim_dist: float = INF
			for sep_scale: float in [1.0, 0.85, 0.67]:
				var req_sep: float = min_sep * sep_scale
				for rad_ratio: float in [1.0, 0.92, 0.84]:
					var test_r: float = max_dist * rad_ratio
					for step_idx: int in range(36):
						var k_mag: int = int(floor(float(step_idx + 1) * 0.5))
						var k_sign: float = 1.0 if (step_idx % 2 == 1) else -1.0
						var offset_ang: float = 0.0 if step_idx == 0 else k_sign * float(k_mag) * (PI / 18.0)
						var cand_ang: float = base_out_ang + offset_ang
						var test_pos: Vector2 = p_pos + Vector2(cos(cand_ang) * test_r, sin(cand_ang) * test_r)
						var sep_all_c: float = min_elliptical_sep_to(test_pos, all_occupied)
						if not all_occupied.is_empty() and sep_all_c < req_sep:
							continue
						var d_to_cluster: float = test_pos.distance_to(out_cluster_pos)
						if d_to_cluster < best_rim_dist:
							best_rim_dist = d_to_cluster
							best_rim_pos = test_pos
							found_rim = true
					if found_rim:
						break
				if found_rim:
					break
			if found_rim:
				var rp_ang: float = atan2(
					(best_rim_pos.y - p_pos.y) / EnemyBase.GROUND_PERSPECTIVE_Y, best_rim_pos.x - p_pos.x
				)
				placed.append(best_rim_pos)
				placed_angs.append(rp_ang)
				results.append({"enemy": null, "pos": best_rim_pos})
				continue

		var outward_pool: Array[Dictionary] = []
		var ang_seed: float = rng.randf() * TAU
		for sep_scale: float in [1.0, 0.85, 0.67]:
			var req_sep: float = min_sep * sep_scale
			for rad_ratio: float in [1.0, 0.90, 0.80, 0.70]:
				var test_r: float = max_dist * rad_ratio
				for step_k: int in range(24):
					var test_ang: float = ang_seed + float(step_k) * (TAU / 24.0)
					var test_pos: Vector2 = p_pos + Vector2(cos(test_ang) * test_r, sin(test_ang) * test_r)
					var sep_all_c: float = min_elliptical_sep_to(test_pos, all_occupied)
					if not all_occupied.is_empty() and sep_all_c < req_sep:
						continue
					var out_score: float = (
						minf(sep_all_c, max_sep) / maxf(min_sep, 1.0)
						if not all_occupied.is_empty()
						else rad_ratio
					)
					var band_bonus: float = 1.25 if (all_occupied.is_empty() or sep_all_c <= max_sep) else 0.80
					outward_pool.append({
						"pos": test_pos,
						"ang": atan2((test_pos.y - p_pos.y) / EnemyBase.GROUND_PERSPECTIVE_Y, test_pos.x - p_pos.x),
						"weight": pow(
							maxf(out_score, 0.1), 1.8
						) * band_bonus * (0.75 + 0.25 * rad_ratio) * rng.randf_range(0.75, 1.30),
					})
			if not outward_pool.is_empty():
				break

		if not outward_pool.is_empty():
			var ring_pick: Dictionary = _pick_weighted_top_k(outward_pool, 6, rng)
			var rp: Vector2 = ring_pick["pos"] as Vector2
			placed.append(rp)
			placed_angs.append(float(ring_pick["ang"]))
			results.append({"enemy": null, "pos": rp})
		else:
			var best_fb_pos: Vector2 = p_pos + Vector2(cos(ang_seed) * max_dist, sin(ang_seed) * max_dist)
			var best_fb_sep: float = -1.0
			for step_k: int in range(24):
				var test_ang: float = ang_seed + float(step_k) * (TAU / 24.0)
				var test_pos: Vector2 = p_pos + Vector2(cos(test_ang) * max_dist, sin(test_ang) * max_dist)
				var s_d: float = min_elliptical_sep_to(test_pos, all_occupied)
				if s_d > best_fb_sep:
					best_fb_sep = s_d
					best_fb_pos = test_pos
			var fb_ang: float = atan2(
				(best_fb_pos.y - p_pos.y) / EnemyBase.GROUND_PERSPECTIVE_Y, best_fb_pos.x - p_pos.x
			)
			placed.append(best_fb_pos)
			placed_angs.append(fb_ang)
			results.append({"enemy": null, "pos": best_fb_pos})

	return {
		"results": results,
		"placed": placed,
	}
