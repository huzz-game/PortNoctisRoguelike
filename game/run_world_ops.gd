class_name RunWorldOps
extends RefCounted
## Event pointers, dynamic lights, outer-perimeter spawn geometry & shrine hooks for RunDirector.


static func _update_event_pointer(run: RunDirector) -> void:
	if run._world_viewport == null or run._player == null:
		return
	var xform: Transform2D = run._world_viewport.get_canvas_transform()
	var vp_size: Vector2 = Vector2(run._world_viewport.size)
	if vp_size.x < 320.0 or vp_size.y < 240.0:
		vp_size = Vector2(1280.0, 720.0)
	var vis_vp := Rect2(Vector2(8.0, 8.0), vp_size - Vector2(16.0, 16.0))
	var dock_rect := Rect2(
		Vector2(vp_size.x * 0.5 - 220.0, vp_size.y - 84.0), Vector2(440.0, 84.0)
	)
	var player_pos: Vector2 = run._player.global_position
	var player_sp: Vector2 = xform * run._player.get_body_center_global()
	run._ptr_targets_scratch.clear()
	run._ptr_elites_scratch.clear()

	# Single pass over _active_enemies: Boss/Mini-Boss directly into targets, Elite/Rat buffered into
	# _ptr_elites_scratch
	# so strict native priority (Boss -> Beacon/Altar/Rift -> Elite/Rat(cap 6) -> Sunken Chest) is 100%
	# preserved!
	for enemy: EnemyBase in run._active_enemies:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.enemy_data == null:
			continue
		var tier: int = enemy.enemy_data.tier
		if tier == EnemyData.Tier.BOSS or tier == EnemyData.Tier.MINI_BOSS:
			var torso_world: Vector2 = enemy.get_torso_global_position()
			var body_half := Vector2(
				maxf(enemy.enemy_data.hurtbox_radius, 18.0),
				maxf(enemy.enemy_data.hurtbox_height * 0.5, 20.0)
			)
			if not _is_world_aabb_visible_in_viewport(run, xform, vis_vp, torso_world, body_half):
				run._ptr_targets_scratch.append({
					"kind": &"boss" if tier == EnemyData.Tier.BOSS else &"miniboss",
					"screen_pos": xform * torso_world,
					"origin_screen_pos": player_sp,
					"viewport_size": vp_size,
					"dist_px": player_pos.distance_to(enemy.global_position),
				})
		elif tier == EnemyData.Tier.ELITE:
			if run._ptr_elites_scratch.size() < 6:
				var elite_torso: Vector2 = enemy.get_torso_global_position()
				var elite_half := Vector2(
					maxf(enemy.enemy_data.hurtbox_radius, 16.0),
					maxf(enemy.enemy_data.hurtbox_height * 0.5, 18.0)
				)
				if not _is_world_aabb_visible_in_viewport(run, xform, vis_vp, elite_torso, elite_half):
					run._ptr_elites_scratch.append({
						"kind": &"elite",
						"screen_pos": xform * elite_torso,
						"origin_screen_pos": player_sp,
						"viewport_size": vp_size,
						"dist_px": player_pos.distance_to(enemy.global_position),
					})
		elif tier == EnemyData.Tier.TREASURE:
			if run._ptr_elites_scratch.size() < 6:
				var rat_torso: Vector2 = enemy.get_torso_global_position()
				var rat_half := Vector2(
					maxf(enemy.enemy_data.hurtbox_radius, 14.0),
					maxf(enemy.enemy_data.hurtbox_height * 0.5, 16.0)
				)
				if not _is_world_aabb_visible_in_viewport(run, 
					xform, vis_vp, rat_torso, rat_half, true, dock_rect
				):
					run._ptr_elites_scratch.append({
						"kind": &"chest",
						"screen_pos": xform * rat_torso,
						"origin_screen_pos": player_sp,
						"viewport_size": vp_size,
						"dist_px": player_pos.distance_to(enemy.global_position),
					})

	# 2. High priority: Recall Beacon, Primal Altar & Echo Rift
	for evt: WorldEventNode in run._world_events:
		if not is_instance_valid(evt) or evt.completed:
			continue
		if (
			evt.kind == WorldEventNode.Kind.RECALL_BEACON
			or evt.kind == WorldEventNode.Kind.PRIMAL_ALTAR
			or evt.kind == WorldEventNode.Kind.ACE_SHRINE
		):
			var is_beacon: bool = (evt.kind == WorldEventNode.Kind.RECALL_BEACON)
			var evt_center: Vector2 = evt.global_position + Vector2(0.0, -52.0 if is_beacon else -24.0)
			var evt_half: Vector2 = Vector2(44.0, 56.0) if is_beacon else Vector2(28.0, 28.0)
			if not _is_world_aabb_visible_in_viewport(run, xform, vis_vp, evt_center, evt_half):
				run._ptr_targets_scratch.append({
					"kind": &"beacon" if is_beacon else &"altar",
					"screen_pos": xform * evt_center,
					"origin_screen_pos": player_sp,
					"viewport_size": vp_size,
					"dist_px": player_pos.distance_to(evt.global_position),
				})
		elif evt.kind == WorldEventNode.Kind.ECHO_RIFT:
			var rift_center: Vector2 = evt.global_position + Vector2(0.0, -34.0)
			var rift_half := Vector2(36.0, 38.0)
			if not _is_world_aabb_visible_in_viewport(run, 
				xform, vis_vp, rift_center, rift_half, true, dock_rect
			):
				run._ptr_targets_scratch.append({
					"kind": &"rift",
					"screen_pos": xform * rift_center,
					"origin_screen_pos": player_sp,
					"viewport_size": vp_size,
					"dist_px": player_pos.distance_to(evt.global_position),
				})

	# 3. Append buffered Elites & Treasure Rats up to the 6-pointer cap
	for elite_entry: Dictionary in run._ptr_elites_scratch:
		if run._ptr_targets_scratch.size() >= 6:
			break
		run._ptr_targets_scratch.append(elite_entry)

	# 4. Sunken Chests
	for evt: WorldEventNode in run._world_events:
		if run._ptr_targets_scratch.size() >= 6:
			break
		if not is_instance_valid(evt) or evt.completed:
			continue
		if evt.kind == WorldEventNode.Kind.SUNKEN_CHEST:
			var chest_center: Vector2 = evt.global_position + Vector2(0.0, -24.0)
			var chest_half := Vector2(20.0, 22.0)
			if not _is_world_aabb_visible_in_viewport(run, 
				xform, vis_vp, chest_center, chest_half, true, dock_rect
			):
				run._ptr_targets_scratch.append({
					"kind": &"chest",
					"screen_pos": xform * chest_center,
					"origin_screen_pos": player_sp,
					"viewport_size": vp_size,
					"dist_px": player_pos.distance_to(evt.global_position),
				})

	# 5. Overhaul V2.1: 2 dedicated Mechanism & TideVault offscreen compass slots (suppressed during active Boss)
	var boss_active: bool = (
		run._active_boss != null
		and is_instance_valid(run._active_boss)
		and run._active_boss.visible
	)
	if not boss_active:
		for enemy_chk: EnemyBase in run._active_enemies:
			if (
				is_instance_valid(enemy_chk)
				and enemy_chk.visible
				and enemy_chk.enemy_data != null
				and enemy_chk.enemy_data.tier == EnemyData.Tier.BOSS
			):
				boss_active = true
				break
	if run._stage != null and not boss_active:
		var best_mech: WorldMechanism = null
		var best_mech_d2: float = 1e15
		for mech: WorldMechanism in run._stage.get_world_mechanisms():
			if not is_instance_valid(mech):
				continue
			if GameState.get_mechanism_state(mech.mechanism_id) == WorldMechanismData.STATE_PURIFIED:
				continue
			var m_center: Vector2 = mech.global_position + Vector2(0.0, -32.0)
			if _is_world_aabb_visible_in_viewport(run, xform, vis_vp, m_center, Vector2(36.0, 40.0)):
				continue
			var d2: float = player_pos.distance_squared_to(mech.global_position)
			if d2 < best_mech_d2:
				best_mech_d2 = d2
				best_mech = mech
		if best_mech != null:
			var m_st: StringName = GameState.get_mechanism_state(best_mech.mechanism_id)
			var m_kind: StringName = &"mechanism_resealed" if m_st == WorldMechanismData.STATE_RESEALED else &"altar"
			run._ptr_targets_scratch.append({
				"kind": m_kind,
				"screen_pos": xform * (best_mech.global_position + Vector2(0.0, -32.0)),
				"origin_screen_pos": player_sp,
				"viewport_size": vp_size,
				"dist_px": sqrt(best_mech_d2),
			})
		var best_vault: TideVaultPortal = null
		var best_vault_d2: float = 1e15
		for vp: TideVaultPortal in run._stage.get_tide_vault_portals():
			if not is_instance_valid(vp) or not vp.is_available():
				continue
			var v_center: Vector2 = vp.global_position + Vector2(0.0, -24.0)
			if _is_world_aabb_visible_in_viewport(run, xform, vis_vp, v_center, Vector2(32.0, 32.0)):
				continue
			var vd2: float = player_pos.distance_squared_to(vp.global_position)
			if vd2 < best_vault_d2:
				best_vault_d2 = vd2
				best_vault = vp
		if best_vault != null:
			run._ptr_targets_scratch.append({
				"kind": &"rift",
				"screen_pos": xform * (best_vault.global_position + Vector2(0.0, -24.0)),
				"origin_screen_pos": player_sp,
				"viewport_size": vp_size,
				"dist_px": sqrt(best_vault_d2),
			})

	run._hud.update_offscreen_pointers(run._ptr_targets_scratch)


static func _is_world_aabb_visible_in_viewport(
	_run: RunDirector,
	xform: Transform2D,
	vis_vp: Rect2,
	world_center: Vector2,
	world_half: Vector2,
	occluded_by_dock: bool = false,
	dock_rect: Rect2 = Rect2()
) -> bool:
	var p0: Vector2 = xform * (world_center - world_half)
	var p1: Vector2 = xform * (world_center + world_half)
	var min_pt := Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y))
	var max_pt := Vector2(maxf(p0.x, p1.x), maxf(p0.y, p1.y))
	var screen_box := Rect2(min_pt, max_pt - min_pt)
	if not vis_vp.intersects(screen_box):
		return false
	if occluded_by_dock and dock_rect.encloses(screen_box):
		return false
	return true


static func _update_dynamic_lights(run: RunDirector) -> void:
	var shader_mat: ShaderMaterial = run._light_rect.material as ShaderMaterial
	if shader_mat == null or run._world_viewport == null:
		return

	var canvas_xform: Transform2D = run._world_viewport.get_canvas_transform()
	run._light_positions_buf.clear()
	run._light_radii_buf.clear()
	run._light_strengths_buf.clear()

	var zoom_scale: float = maxf(canvas_xform.get_scale().x, 0.25)
	var vp_rect: Rect2 = Rect2(
		Vector2(-220.0, -220.0), Vector2(run._world_viewport.size) + Vector2(440.0, 440.0)
	)

	if run._player != null:
		run._light_positions_buf.append(canvas_xform * run._player.get_body_center_global())
		run._light_radii_buf.append(run._player.get_light_radius() * zoom_scale)
		run._light_strengths_buf.append(1.0)

	for evt: WorldEventNode in run._world_events:
		if run._light_positions_buf.size() >= RunDirector.MAX_SHADER_LIGHTS:
			break
		if is_instance_valid(evt) and evt.provides_light:
			var entry: Dictionary = evt.get_light_entry()
			if not entry.is_empty():
				var sp_evt: Vector2 = canvas_xform * (entry["position"] as Vector2)
				if vp_rect.has_point(sp_evt):
					run._light_positions_buf.append(sp_evt)
					run._light_radii_buf.append(float(entry["radius"]) * zoom_scale)
					run._light_strengths_buf.append(float(entry["strength"]))

	# Prioritize stage tactical shrines (especially M-03 340px sanctuary light island) & nearby lamps
	# before transient weapon FX!
	if run._stage != null and not run._in_pocket_trial:
		for entry: Dictionary in run._stage.get_dynamic_lights():
			if run._light_positions_buf.size() >= RunDirector.MAX_SHADER_LIGHTS:
				break
			var sp_stg: Vector2 = canvas_xform * (entry.get("position", Vector2.ZERO) as Vector2)
			if vp_rect.has_point(sp_stg):
				run._light_positions_buf.append(sp_stg)
				run._light_radii_buf.append(float(entry.get("radius", 200.0)) * zoom_scale)
				run._light_strengths_buf.append(float(entry.get("strength", 0.9)))

	if run._meteor_rain_field != null:
		for entry: Dictionary in run._meteor_rain_field.get_dynamic_lights():
			if run._light_positions_buf.size() >= RunDirector.MAX_SHADER_LIGHTS:
				break
			var sp_met: Vector2 = canvas_xform * (entry.get("position", Vector2.ZERO) as Vector2)
			if vp_rect.has_point(sp_met):
				run._light_positions_buf.append(sp_met)
				run._light_radii_buf.append(float(entry.get("radius", 120.0)) * zoom_scale)
				run._light_strengths_buf.append(float(entry.get("strength", 0.9)))

	if run._soul_butterfly_field != null:
		for entry: Dictionary in run._soul_butterfly_field.get_dynamic_lights():
			if run._light_positions_buf.size() >= RunDirector.MAX_SHADER_LIGHTS:
				break
			var sp_bf: Vector2 = canvas_xform * (entry.get("position", Vector2.ZERO) as Vector2)
			if vp_rect.has_point(sp_bf):
				run._light_positions_buf.append(sp_bf)
				run._light_radii_buf.append(float(entry.get("radius", 80.0)) * zoom_scale)
				run._light_strengths_buf.append(float(entry.get("strength", 0.6)))

	if run._thunder_spire_field != null:
		for entry: Dictionary in run._thunder_spire_field.get_dynamic_lights():
			if run._light_positions_buf.size() >= RunDirector.MAX_SHADER_LIGHTS:
				break
			var sp_th: Vector2 = canvas_xform * (entry.get("position", Vector2.ZERO) as Vector2)
			if vp_rect.has_point(sp_th):
				run._light_positions_buf.append(sp_th)
				run._light_radii_buf.append(float(entry.get("radius", 110.0)) * zoom_scale)
				run._light_strengths_buf.append(float(entry.get("strength", 0.85)))

	if run._oil_flask_field != null:
		for entry: Dictionary in run._oil_flask_field.get_dynamic_lights():
			if run._light_positions_buf.size() >= RunDirector.MAX_SHADER_LIGHTS:
				break
			var sp_oil: Vector2 = canvas_xform * (entry.get("position", Vector2.ZERO) as Vector2)
			if vp_rect.has_point(sp_oil):
				run._light_positions_buf.append(sp_oil)
				run._light_radii_buf.append(float(entry.get("radius", 96.0)) * zoom_scale)
				run._light_strengths_buf.append(float(entry.get("strength", 0.50)))

	if run._star_wedge_field != null:
		for entry: Dictionary in run._star_wedge_field.get_dynamic_lights():
			if run._light_positions_buf.size() >= RunDirector.MAX_SHADER_LIGHTS:
				break
			var sp_wdg: Vector2 = canvas_xform * (entry.get("position", Vector2.ZERO) as Vector2)
			if vp_rect.has_point(sp_wdg):
				run._light_positions_buf.append(sp_wdg)
				run._light_radii_buf.append(float(entry.get("radius", 96.0)) * zoom_scale)
				run._light_strengths_buf.append(float(entry.get("strength", 0.65)))

	if run._in_pocket_trial and run._pocket_trial_host != null:
		for entry: Dictionary in run._pocket_trial_host.get_dynamic_lights():
			if run._light_positions_buf.size() >= RunDirector.MAX_SHADER_LIGHTS:
				break
			var sp_trl: Vector2 = canvas_xform * (entry.get("position", Vector2.ZERO) as Vector2)
			if vp_rect.has_point(sp_trl):
				run._light_positions_buf.append(sp_trl)
				run._light_radii_buf.append(float(entry.get("radius", 160.0)) * zoom_scale)
				run._light_strengths_buf.append(float(entry.get("strength", 0.85)))

	var active_count: int = run._light_positions_buf.size()
	while run._light_positions_buf.size() < RunDirector.MAX_SHADER_LIGHTS:
		run._light_positions_buf.append(Vector2(-9999.0, -9999.0))
		run._light_radii_buf.append(1.0)
		run._light_strengths_buf.append(0.0)

	shader_mat.set_shader_parameter(
		RunDirector.SHADER_PARAM_VIEWPORT_SIZE, Vector2(run._world_viewport.size)
	)
	shader_mat.set_shader_parameter(RunDirector.SHADER_PARAM_LIGHT_COUNT, active_count)
	shader_mat.set_shader_parameter(RunDirector.SHADER_PARAM_LIGHT_POSITIONS, run._light_positions_buf)
	shader_mat.set_shader_parameter(RunDirector.SHADER_PARAM_LIGHT_RADII, run._light_radii_buf)
	shader_mat.set_shader_parameter(RunDirector.SHADER_PARAM_LIGHT_STRENGTHS, run._light_strengths_buf)


static func _get_camera_world_rect(run: RunDirector) -> Rect2:
	var bounds: Rect2 = (
		run._stage.get_map_bounds()
		if run._stage != null
		else Rect2(0.0, 0.0, StageBalance.CAMERA_BOUNDS_W, StageBalance.CAMERA_BOUNDS_H)
	)
	var hw: float = TimelineBalance.SPAWN_VIEWPORT_HALF_W
	var hh: float = TimelineBalance.SPAWN_VIEWPORT_HALF_H
	var center: Vector2 = run._player.global_position if run._player != null else bounds.get_center()
	var cx: float = clampf(
		center.x, bounds.position.x + hw, maxf(bounds.position.x + hw, bounds.end.x - hw)
	)
	var cy: float = clampf(
		center.y, bounds.position.y + hh, maxf(bounds.position.y + hh, bounds.end.y - hh)
	)
	return Rect2(Vector2(cx - hw, cy - hh), Vector2(hw * 2.0, hh * 2.0))


static func _pick_outer_perimeter_spawn_pos(
	run: RunDirector,
	min_margin: float = TimelineBalance.SPAWN_OUTER_MARGIN_MIN_PX,
	max_margin: float = TimelineBalance.SPAWN_OUTER_MARGIN_MAX_PX,
	monster_foot_radius: float = 14.0
) -> Vector2:
	if run._stage != null and not run._in_pocket_trial and run._player != null:
		return run._stage.pick_valid_spawn_position(
			run._player.global_position,
			_get_camera_world_rect(run),
			run._spawn_rng,
			monster_foot_radius,
			min_margin,
			max_margin
		)
	var bounds: Rect2 = (
		run._stage.get_map_bounds()
		if run._stage != null
		else Rect2(0.0, 0.0, StageBalance.CAMERA_BOUNDS_W, StageBalance.CAMERA_BOUNDS_H)
	)
	var safe: Rect2 = bounds.grow(-52.0)
	var view_rect: Rect2 = _get_camera_world_rect(run)
	var valid_sides: Array[int] = []
	if view_rect.position.x - safe.position.x >= 44.0:
		valid_sides.append(0) # Left
	if safe.end.x - view_rect.end.x >= 44.0:
		valid_sides.append(1) # Right
	if view_rect.position.y - safe.position.y >= 44.0:
		valid_sides.append(2) # Top
	if safe.end.y - view_rect.end.y >= 44.0:
		valid_sides.append(3) # Bottom

	if valid_sides.is_empty():
		return _clamp_outside_view_in_stage(run, safe.get_center(), view_rect, 28.0)

	var side_idx: int = (
		run._next_spawn_sector
		+ run._spawn_rng.randi_range(0, 1)
	) % valid_sides.size()
	run._next_spawn_sector = (run._next_spawn_sector + 1) % 4
	var side: int = valid_sides[side_idx]
	var margin: float = run._spawn_rng.randf_range(min_margin, maxf(min_margin + 8.0, max_margin))
	var span_min_x: float = maxf(safe.position.x, view_rect.position.x - margin)
	var span_max_x: float = minf(safe.end.x, view_rect.end.x + margin)
	var span_min_y: float = maxf(safe.position.y, view_rect.position.y - margin)
	var span_max_y: float = minf(safe.end.y, view_rect.end.y + margin)

	var candidate: Vector2 = safe.get_center()
	match side:
		0:
			var x_hi: float = minf(view_rect.position.x - 36.0, view_rect.position.x - min_margin * 0.5)
			var x_lo: float = maxf(safe.position.x, view_rect.position.x - margin)
			candidate = Vector2(
				run._spawn_rng.randf_range(minf(x_lo, x_hi), maxf(x_lo, x_hi)),
				run._spawn_rng.randf_range(span_min_y, span_max_y)
			)
		1:
			var x_lo_r: float = maxf(view_rect.end.x + 36.0, view_rect.end.x + min_margin * 0.5)
			var x_hi_r: float = minf(safe.end.x, view_rect.end.x + margin)
			candidate = Vector2(
				run._spawn_rng.randf_range(minf(x_lo_r, x_hi_r), maxf(x_lo_r, x_hi_r)),
				run._spawn_rng.randf_range(span_min_y, span_max_y)
			)
		2:
			var y_hi: float = minf(view_rect.position.y - 36.0, view_rect.position.y - min_margin * 0.5)
			var y_lo: float = maxf(safe.position.y, view_rect.position.y - margin)
			candidate = Vector2(
				run._spawn_rng.randf_range(span_min_x, span_max_x),
				run._spawn_rng.randf_range(minf(y_lo, y_hi), maxf(y_lo, y_hi))
			)
		_:
			var y_lo_b: float = maxf(view_rect.end.y + 36.0, view_rect.end.y + min_margin * 0.5)
			var y_hi_b: float = minf(safe.end.y, view_rect.end.y + margin)
			candidate = Vector2(
				run._spawn_rng.randf_range(span_min_x, span_max_x),
				run._spawn_rng.randf_range(minf(y_lo_b, y_hi_b), maxf(y_lo_b, y_hi_b))
			)
	return _clamp_outside_view_in_stage(run, candidate, view_rect, 28.0)


static func _clamp_outside_view_in_stage(
	run: RunDirector, pos: Vector2, view_rect: Rect2, pad_out: float = 28.0
) -> Vector2:
	var bounds: Rect2 = (
		run._stage.get_walkable_bounds()
		if run._stage != null
		else Rect2(0.0, 0.0, StageBalance.CAMERA_BOUNDS_W, StageBalance.CAMERA_BOUNDS_H)
	)
	var safe: Rect2 = bounds.grow(-48.0)
	var p: Vector2 = Vector2(
		clampf(pos.x, safe.position.x, safe.end.x),
		clampf(pos.y, safe.position.y, safe.end.y)
	)
	var excl: Rect2 = view_rect.grow(pad_out)
	if not excl.has_point(p):
		return p
	var best_pos: Vector2 = p
	var best_dist: float = 1e9
	if excl.position.x >= safe.position.x:
		var cand_l: Vector2 = Vector2(excl.position.x - 2.0, p.y)
		var dl: float = p.distance_to(cand_l)
		if dl < best_dist:
			best_dist = dl
			best_pos = cand_l
	if excl.end.x <= safe.end.x:
		var cand_r: Vector2 = Vector2(excl.end.x + 2.0, p.y)
		var dr: float = p.distance_to(cand_r)
		if dr < best_dist:
			best_dist = dr
			best_pos = cand_r
	if excl.position.y >= safe.position.y:
		var cand_t: Vector2 = Vector2(p.x, excl.position.y - 2.0)
		var dt: float = p.distance_to(cand_t)
		if dt < best_dist:
			best_dist = dt
			best_pos = cand_t
	if excl.end.y <= safe.end.y:
		var cand_b: Vector2 = Vector2(p.x, excl.end.y + 2.0)
		var db: float = p.distance_to(cand_b)
		if db < best_dist:
			best_dist = db
			best_pos = cand_b
	return Vector2(
		clampf(best_pos.x, safe.position.x, safe.end.x),
		clampf(best_pos.y, safe.position.y, safe.end.y)
	)


static func _pick_ring_spawn_pos(run: RunDirector, min_r: float, max_r: float) -> Vector2:
	var ang: float = run._spawn_rng.randf_range(0.0, TAU)
	var dist: float = run._spawn_rng.randf_range(min_r, max_r)
	var candidate: Vector2 = run._player.global_position + Vector2(cos(ang), sin(ang)) * dist
	return _clamp_to_stage(run, candidate)


static func _clamp_to_stage(run: RunDirector, pos: Vector2) -> Vector2:
	if run._in_pocket_trial and run._pocket_trial_host != null:
		var t_bounds: Rect2 = run._pocket_trial_host.get_active_arena_bounds()
		return Vector2(
			clampf(pos.x, t_bounds.position.x + 16.0, t_bounds.end.x - 16.0),
			clampf(pos.y, t_bounds.position.y + 16.0, t_bounds.end.y - 16.0)
		)
	if run._stage != null:
		return run._stage.find_clear_point(pos, 22.0, false)
	var bounds := Rect2(0.0, 0.0, StageBalance.CAMERA_BOUNDS_W, StageBalance.CAMERA_BOUNDS_H)
	return Vector2(
		clampf(pos.x, bounds.position.x + 72.0, bounds.end.x - 72.0),
		clampf(pos.y, bounds.position.y + 72.0, bounds.end.y - 72.0)
	)


static func _on_shrine_activated(
	run: RunDirector, _shrine: FixedShrine, kind: int, world_pos: Vector2
) -> void:
	if run._vfx_pool != null:
		run._vfx_pool.emit_warm_burst(world_pos + Vector2(0.0, -28.0))
	run._add_trauma(0.20)
	match kind:
		FixedShrine.Kind.STAR_BELL:
			run._hud.show_alert(&"gold", "共鸣星钟敲响！震退周遭潮兽并荡清敌弹", 2.8)
		FixedShrine.Kind.OIL_BRAZIER:
			run._hud.show_alert(&"gold", "星油聚焰炉燃起！火环灼烧入圈潮兽", 2.8)
		FixedShrine.Kind.STEADFAST_MONOLITH:
			run._hud.show_alert(&"gold", "古港稳光石苏醒！光岛内加速护盾再生并灌注星能", 3.2)


static func _on_shrine_bell_pulsed(
	run: RunDirector, _shrine: FixedShrine, world_pos: Vector2
) -> void:
	var rad: float = StageBalance.M01_BELL_RADIUS_PX
	# 1. Shatter all cuttable light orbs AND intercept non-piercing normal enemy projectiles
	for proj: CombatProjectile in run._active_projectiles.duplicate():
		if not is_instance_valid(proj) or not proj.visible or not proj.is_enemy:
			continue
		if not proj.cuttable and proj.infinite_pierce:
			continue
		var rel: Vector2 = proj.global_position - world_pos
		var ellip_d: float = Vector2(rel.x, rel.y / EnemyBase.GROUND_PERSPECTIVE_Y).length()
		if ellip_d <= rad + 18.0:
			if run._vfx_pool != null:
				run._vfx_pool.emit_sonic_cut_spark(proj.global_position, rel.normalized())
			run._release_projectile(proj)

	# 2. Deal symbolic 1.2x player attack + apply tier-graded knockback & stun/slow
	var atk_dmg: float = (
		run._player.stats.get_attack() * StageBalance.M01_BELL_DMG_ATK_MULT
		if run._player != null
		else 24.0
	)
	run._spatial_grid.query_ellipse_ground(
		world_pos, rad, EnemyBase.GROUND_PERSPECTIVE_Y, 0.0, run._grid_query_scratch, true
	)
	for enemy: EnemyBase in run._grid_query_scratch.duplicate():
		if not is_instance_valid(enemy) or not enemy.visible:
			continue
		enemy.receive_combat_hit(atk_dmg, false, Vector2.ZERO, world_pos, &"shrine_star_bell", true)
		if is_instance_valid(enemy) and enemy.visible:
			enemy.apply_shrine_bell_shock(world_pos)


static func _on_shrine_brazier_ticked(
	run: RunDirector, _shrine: FixedShrine, world_pos: Vector2, _tick_idx: int
) -> void:
	var rad: float = StageBalance.M02_BRAZIER_RADIUS_PX
	var atk_term: float = (
		run._player.stats.get_attack() * StageBalance.M02_BRAZIER_ATK_MULT
		if run._player != null
		else 23.0
	)
	var bench_term: float = (
		run._get_current_normal_benchmark_hp() * StageBalance.M02_BRAZIER_NORMAL_HP_RATIO
	)
	var raw_tick_dmg: float = maxf(atk_term, bench_term)

	run._spatial_grid.query_ellipse_ground(
		world_pos, rad, EnemyBase.GROUND_PERSPECTIVE_Y, 0.0, run._grid_query_scratch, true
	)
	for enemy: EnemyBase in run._grid_query_scratch.duplicate():
		if not is_instance_valid(enemy) or not enemy.visible or enemy.enemy_data == null:
			continue
		enemy.apply_oil_slow(
			StageBalance.M02_BRAZIER_TICK_SEC + 0.18,
			StageBalance.M02_BRAZIER_SLOW_PCT,
			StageBalance.M02_BRAZIER_SLOW_PCT,
			StageBalance.M02_BRAZIER_SLOW_PCT
		)
		var dmg: float = raw_tick_dmg
		var tier: int = enemy.enemy_data.tier
		if tier == EnemyData.Tier.BOSS or tier == EnemyData.Tier.MINI_BOSS:
			dmg = minf(dmg, enemy.get_max_hp() * StageBalance.M02_BRAZIER_BOSS_MAXHP_CAP)
		elif tier == EnemyData.Tier.ELITE:
			dmg = minf(dmg, enemy.get_max_hp() * StageBalance.M02_BRAZIER_ELITE_MAXHP_CAP)
		enemy.receive_combat_hit(
			dmg,
			false,
			Vector2.ZERO,
			world_pos,
			&"shrine_oil_brazier",
			true,
			true,
			EnemyBase.SurfaceFxMode.BURN
		)


static func _on_shrine_monolith_ticked(
	run: RunDirector, _shrine: FixedShrine, world_pos: Vector2, delta: float
) -> void:
	if run._player == null or not is_instance_valid(run._player):
		return
	var rel: Vector2 = run._player.global_position - world_pos
	# Match 340px SY=0.62 3/4 ground sanctuary ellipse 1:1
	if Vector2(
		rel.x, rel.y / StageBalance.GROUND_ELLIPSE_SY
	).length() <= StageBalance.M03_MONOLITH_RADIUS_PX:
		run._player.apply_sanctuary_monolith_tick(delta)
