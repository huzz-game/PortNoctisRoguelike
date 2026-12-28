class_name RunCombatOps
extends RefCounted
## Projectile stepping, hit resolution, marrow procs, melee impact & enemy death settlement for
## RunDirector.


static func _step_active_projectiles(run: RunDirector, delta: float) -> void:
	if run._active_projectiles.is_empty():
		return
	var active_stage: StageFieldBase = null if run._in_pocket_trial else run._stage
	var player_hb: HurtboxComponent = run._player_hurtbox_cached
	if (player_hb == null or not is_instance_valid(player_hb)) and run._player != null:
		player_hb = run._player.get_node_or_null("Hurtbox") as HurtboxComponent
		run._player_hurtbox_cached = player_hb
	var p_torso: Vector2 = (
		run._player.get_body_center_global()
		if run._player != null
		else Vector2.ZERO
	)
	var p_hit_r: float = 14.0
	var spin_orb_tick: bool = (run._run_physics_step & 3) == 0

	# Iterate snapshot-safe backward index since hits/walls may release projectiles
	var count: int = run._active_projectiles.size()
	var i: int = count - 1
	while i >= 0:
		if i >= run._active_projectiles.size():
			i = run._active_projectiles.size() - 1
			continue
		var proj: CombatProjectile = run._active_projectiles[i]
		i -= 1
		if proj == null or not is_instance_valid(proj) or not proj.visible:
			continue
		var start_p: Vector2 = proj.global_position
		var proj_r: float = proj.get_hit_radius()

		if (
			proj.is_enemy
			and not run._in_pocket_trial
			and proj.motion_type == CombatProjectile.MotionType.STRAIGHT
		):
			if proj.try_step_fast_open_orb(delta, active_stage, spin_orb_tick):
				if proj.visible and player_hb != null:
					var cur_fast: Vector2 = proj.global_position
					var hit_r_fast: float = p_hit_r + proj_r
					if (
						absf(cur_fast.x - p_torso.x) <= hit_r_fast + 36.0
						and absf(cur_fast.y - p_torso.y) <= hit_r_fast + 36.0
					):
						var cp_fast: Vector2 = Geometry2D.get_closest_point_to_segment(p_torso, start_p, cur_fast)
						if cp_fast.distance_squared_to(p_torso) <= hit_r_fast * hit_r_fast:
							proj.resolve_hurtbox_overlap(player_hb)
				continue

		var step_dt: float = delta * run._enemy_proj_tempo_mult if proj.is_enemy else delta
		# In Mirror Vault, check destructible Ice Pillar CoverHurtboxes before boundary wall sweep
		if run._in_pocket_trial and proj.is_enemy and run._pocket_trial_host != null:
			var pred_next: Vector2 = start_p + proj.velocity * step_dt
			var pil_hb: HurtboxComponent = run._pocket_trial_host.check_orb_pillar_hurtbox(
				start_p, pred_next, proj_r
			)
			if pil_hb != null:
				proj.resolve_hurtbox_overlap(pil_hb)
				if not is_instance_valid(proj) or not proj.visible:
					continue

		var prev_pos: Vector2 = proj.step_motion_and_walls(step_dt, active_stage)
		if prev_pos.x < -500000.0 or not is_instance_valid(proj) or not proj.visible:
			continue
		var cur_pos: Vector2 = proj.global_position

		if proj.is_enemy:
			if (
				proj.cuttable
				and run._player != null
				and run._player.is_dashing()
				and run._weapon_mgr != null
				and run._weapon_mgr.has_mechanic_flag(&"dash_cuts_orbs")
			):
				var dash_closest: Vector2 = Geometry2D.get_closest_point_to_segment(p_torso, prev_pos, cur_pos)
				if dash_closest.distance_squared_to(p_torso) <= pow(36.0 + proj_r, 2.0):
					var out_d: Vector2 = (cur_pos - p_torso).normalized()
					run._on_echo_bell_orb_cut(
						proj, cur_pos, out_d if out_d.length_squared() > 0.01 else Vector2.RIGHT
					)
					continue
			if player_hb != null:
				var hit_r_sum: float = p_hit_r + proj_r
				if (
					absf(cur_pos.x - p_torso.x) <= hit_r_sum + 36.0
					and absf(cur_pos.y - p_torso.y) <= hit_r_sum + 36.0
				):
					var closest_p: Vector2 = Geometry2D.get_closest_point_to_segment(p_torso, prev_pos, cur_pos)
					if closest_p.distance_squared_to(p_torso) <= hit_r_sum * hit_r_sum:
						proj.resolve_hurtbox_overlap(player_hb)
		else:
			if run._in_pocket_trial and run._pocket_trial_host != null:
				run._pocket_trial_host.check_player_proj_vault_hit(prev_pos, cur_pos, proj_r)
			if proj.cuts_enemy_light_orbs:
				var cut_r_sq: float = pow(proj_r + 14.0, 2.0)
				for ep: CombatProjectile in run._active_projectiles.duplicate():
					if ep != null and is_instance_valid(ep) and ep.visible and ep.is_enemy and ep.cuttable:
						var cp_orb: Vector2 = Geometry2D.get_closest_point_to_segment(
							ep.global_position, prev_pos, cur_pos
						)
						if cp_orb.distance_squared_to(ep.global_position) <= cut_r_sq:
							run._on_echo_bell_orb_cut(ep, ep.global_position, proj.velocity.normalized())
			var max_seg_hits: int = 8 if proj.infinite_pierce else mini(
				8, proj.pierce_remaining + 1 + proj.get_hit_once_count()
			)
			run._spatial_grid.query_segment_hurtboxes(
				prev_pos, cur_pos, proj_r, run._proj_hit_scratch, max_seg_hits
			)
			for hit_idx: int in range(run._proj_hit_scratch.size()):
				if not is_instance_valid(proj) or not proj.visible:
					break
				var enemy: EnemyBase = run._proj_hit_scratch[hit_idx]
				if enemy != null and is_instance_valid(enemy) and enemy.visible and proj.can_hit_enemy(enemy):
					proj.resolve_hurtbox_overlap(enemy.get_hurtbox())


static func _on_friendly_projectile_requested(run: RunDirector, spec: Dictionary) -> void:
	# Reserve >= 160 slots in ProjectilePool (520 total) exclusively for enemy orbs so bosses never go
	# invisible!
	if run._active_projectiles.size() >= 340:
		var friendly_cnt: int = 0
		for p: CombatProjectile in run._active_projectiles:
			if p != null and is_instance_valid(p) and not p.is_enemy:
				friendly_cnt += 1
		if friendly_cnt >= 340:
			return
	var inst: Node = run._proj_pool.acquire()
	if inst == null or not (inst is CombatProjectile):
		return
	var proj: CombatProjectile = inst as CombatProjectile
	proj.proj_serial_id = run._next_proj_serial_id
	run._next_proj_serial_id += 1
	proj.enable_batch_mode(run._spatial_grid, null if run._in_pocket_trial else run._stage)
	if not proj.despawned.is_connected(run._on_projectile_despawned):
		proj.despawned.connect(run._on_projectile_despawned)
		proj.hit_hurtbox.connect(run._on_projectile_hit_hurtbox)
		proj.hit_world_wall.connect(run._on_projectile_hit_world_wall)
		proj.ricochet_finale.connect(run._on_projectile_ricochet_finale)
		proj.sword_judgement_hit.connect(run._on_projectile_sword_judgement)

	proj.custom_visual_texture = spec.get("custom_texture") as Texture2D
	proj.custom_visual_spec = spec.get("visual_spec") as VisualSpec
	proj.visual_profile = spec.get("view_binding", &"") as StringName
	proj.setup_friendly(
		spec.get("origin", run._player.get_weapon_anchor_global()) as Vector2,
		spec.get("dir", Vector2.RIGHT) as Vector2,
		float(spec.get("speed", 420.0)),
		float(spec.get("damage", 18.0)),
		bool(spec.get("is_crit", false)),
		float(spec.get("knockback", 80.0)),
		int(spec.get("pierce", 0)),
		bool(spec.get("infinite_pierce", false)),
		int(spec.get("motion_type", CombatProjectile.MotionType.STRAIGHT)),
		spec.get("weapon_id", &"") as StringName,
		float(spec.get("lifetime", 1.8)),
		float(spec.get("scale", 1.0)),
		spec.get("return_owner") as Node2D,
		spec.get("tint", Color(1.0, 0.94, 0.72, 0.92)) as Color
	)
	proj.cuts_enemy_light_orbs = bool(spec.get("cuts_enemy_light_orbs", false))
	proj.is_awakened_shot = bool(spec.get("awakened", false))
	proj.is_finale_sword = bool(spec.get("is_finale_sword", false))
	if spec.has("speed_decay_profile"):
		proj.speed_decay_profile = bool(spec.get("speed_decay_profile", false))
	proj.trigger_depth = int(spec.get("trigger_depth", 0))
	proj.on_hit_status_id = spec.get("apply_status_id", &"") as StringName
	proj.on_hit_status_duration = float(spec.get("apply_status_duration", 0.0))
	proj.on_hit_status_magnitude = float(spec.get("apply_status_magnitude", 0.0))
	proj.secondary_burst_mult = float(spec.get("secondary_burst_mult", 0.0))
	proj.secondary_burst_radius = float(spec.get("secondary_burst_radius", 64.0))
	if proj.is_finale_sword:
		proj.can_crit_split = false
	if spec.has("can_crit_split"):
		proj.can_crit_split = bool(spec.get("can_crit_split", false))
	if (
		run._weapon_mgr != null
		and run._player != null
		and run._player.overload_timer > 0.0
		and run._weapon_mgr.has_mechanic_flag(&"overload_homing_bolts")
		and proj.motion_type == CombatProjectile.MotionType.STRAIGHT
	):
		proj.bonus_homing = true
	proj.area_mult_ref = float(spec.get("area_mult", 1.0))
	var target_node: Node2D = spec.get("target") as Node2D
	if target_node != null:
		proj.set_homing_target(target_node)
	if spec.has("curve_sign"):
		proj.set_curve_direction(float(spec.get("curve_sign", 1.0)))
	run._active_projectiles.append(proj)


static func _on_projectile_hit_hurtbox(
	run: RunDirector, proj: CombatProjectile, target_hurtbox: HurtboxComponent
) -> void:
	var owner_node: Node = target_hurtbox.owner
	if proj.is_enemy:
		if owner_node == run._player or owner_node == run._pocket_trial_host:
			target_hurtbox.receive_hit(proj.damage, proj.velocity.normalized() * proj.knockback, proj)
	else:
		if owner_node is EnemyBase:
			var hit_enemy: EnemyBase = owner_node as EnemyBase
			var is_piercing_shot: bool = proj.pierce_remaining > 0 or proj.infinite_pierce
			var hit_res: Dictionary = hit_enemy.receive_combat_hit(
				proj.damage,
				proj.is_crit,
				proj.velocity.normalized() * proj.knockback,
				proj.global_position,
				proj.weapon_id,
				false,
				false,
				EnemyBase.SurfaceFxMode.NONE,
				is_piercing_shot,
				false,
				proj.trigger_depth
			)
			if bool(hit_res.get("landed", false)):
				if proj.on_hit_status_id != &"" and is_instance_valid(hit_enemy):
					var atk_s: float = run._player.stats.get_attack() if run._player != null else 18.0
					StatusTable.try_apply_named_status(
						hit_enemy,
						proj.on_hit_status_id,
						proj.on_hit_status_duration,
						proj.on_hit_status_magnitude,
						proj.weapon_id,
						atk_s
					)
				if proj.secondary_burst_mult > 0.0 and proj.trigger_depth == 0:
					var b_dmg: float = maxf(1.0, round(proj.damage * proj.secondary_burst_mult))
					run._spatial_grid.query_ellipse_ground(
						proj.global_position, proj.secondary_burst_radius, 0.62, 8.0, run._grid_query_scratch, false
					)
					for sec_e: EnemyBase in run._grid_query_scratch:
						if is_instance_valid(sec_e) and sec_e.visible and sec_e != hit_enemy:
							var sec_ctx := HitContext.new()
							sec_ctx.attacker_player = run._player
							sec_ctx.target_enemy = sec_e
							sec_ctx.weapon_id = proj.weapon_id
							sec_ctx.phase_id = &"secondary_burst"
							sec_ctx.raw_damage = b_dmg
							sec_ctx.is_crit = false
							sec_ctx.suppress_crit_events = true
							sec_ctx.bypass_front_block = true
							sec_ctx.hit_source_pos = proj.global_position
							sec_ctx.trigger_depth = proj.trigger_depth + 1
							CombatResolver.resolve_hit(sec_ctx)
				if proj.is_crit and run._weapon_mgr != null:
					run._weapon_mgr.dispatch_combat_event(
						CompiledActionGraph.EventType.ON_CRIT,
						{
							"player": run._player,
							"projectile": proj,
							"enemy": hit_enemy,
							"world_pos": proj.global_position,
							"weapon_id": proj.weapon_id,
							"trigger_depth": proj.trigger_depth,
						}
					)


static func _on_enemy_damage_taken(
	run: RunDirector, enemy: EnemyBase, amount: float, is_crit: bool, world_pos: Vector2,
	weapon_id: StringName
) -> void:
	run._weapon_mgr.record_damage(weapon_id, amount)
	if run._telemetry != null and enemy != null and enemy.enemy_data != null:
		run._telemetry.record_enemy_damaged(
			enemy.get_instance_id(), enemy.enemy_data.tier, amount, run._get_total_elapsed_sec()
		)
	var is_dot_tick: bool = enemy != null and enemy.was_last_hit_dot_tick()
	if not is_dot_tick:
		if enemy == null or enemy.is_in_anim_view():
			var cur_pf: int = Engine.get_physics_frames()
			if cur_pf != run._hit_vfx_phys_frame:
				run._hit_vfx_phys_frame = cur_pf
				run._hit_vfx_count_in_frame = 0
			var vfx_cap: int = 8 if is_crit else 5
			if run._hit_vfx_count_in_frame < vfx_cap:
				run._hit_vfx_count_in_frame += 1
				var hit_dir: Vector2 = enemy.get_last_hit_dir() if enemy != null else Vector2.RIGHT
				run._vfx_pool.emit_hit_impact(world_pos, hit_dir, is_crit)
		var now_hit_sec: float = run._get_total_elapsed_sec()
		if now_hit_sec - run._last_hit_flesh_sfx_sec >= 0.028:
			run._last_hit_flesh_sfx_sec = now_hit_sec
			AudioManager.play_sfx_named("hit_flesh", "SFX_Impact", 0.08, -6.0)
	var col: Color = Color(1.0, 0.88, 0.34, 1.0) if is_crit else Color(1.0, 0.96, 0.88, 1.0)
	var text_scale: float = 1.22 if is_crit else (0.90 if is_dot_tick else 0.96)
	run._spawn_enemy_damage_text(enemy, amount, is_crit, world_pos, col, text_scale)
	if (
		not is_dot_tick
		and enemy != null
		and is_instance_valid(enemy)
		and run._player != null
		and run._weapon_mgr != null
	):
		run._weapon_mgr.dispatch_combat_event(
			CompiledActionGraph.EventType.ON_HIT,
			{
				"player": run._player,
				"enemy": enemy,
				"world_pos": world_pos,
				"weapon_id": weapon_id,
				"trigger_depth": enemy.get_last_hit_trigger_depth(),
			}
		)
	_try_proc_weapon_marrow_on_enemy(run, enemy, world_pos, weapon_id)


static func _try_proc_weapon_marrow_on_enemy(
	run: RunDirector, enemy: EnemyBase, world_pos: Vector2, weapon_id: StringName
) -> void:
	if enemy == null or not is_instance_valid(enemy) or weapon_id == &"":
		return
	var marrow: MarrowData = run._weapon_mgr.get_slot_marrow(weapon_id)
	if marrow == null:
		return
	var proc_p: float = clampf(
		marrow.base_proc_chance * SkillBalance.get_marrow_proc_coeff(weapon_id),
		0.04,
		0.95
	)
	if run._marrow_rng.randf() > proc_p:
		return
	var atk_val: float = run._player.stats.get_attack() if run._player != null else 18.0
	var s_res: Dictionary = enemy.apply_marrow_status(marrow, atk_val, weapon_id)
	if not bool(s_res.get("applied", false)):
		return
	var arc_dmg: float = float(s_res.get("bonus_arc_damage", 0.0))
	if arc_dmg > 0.0 and not enemy.is_phase_locked():
		run._vfx_pool.emit_sonic_cut_spark(world_pos, Vector2.UP)
		AudioManager.play_sfx_named("sonic_orb_shatter", "SFX_Impact", 0.06, -5.0)
		var arc_ctx := HitContext.new()
		arc_ctx.attacker_player = run._player
		arc_ctx.target_enemy = enemy
		arc_ctx.weapon_id = weapon_id
		arc_ctx.phase_id = &"status_dot"
		arc_ctx.raw_damage = arc_dmg
		arc_ctx.is_crit = false
		arc_ctx.suppress_crit_events = true
		arc_ctx.bypass_front_block = true
		arc_ctx.is_dot_tick = true
		arc_ctx.surface_fx = int(EnemyBase.SurfaceFxMode.ELECTRIC)
		arc_ctx.hit_source_pos = world_pos
		arc_ctx.trigger_depth = 1
		CombatResolver.resolve_hit(arc_ctx)
	if bool(s_res.get("newly_applied", false)):
		var lbl: String = str(s_res.get("label", ""))
		if not lbl.is_empty():
			run._spawn_floating_text(
				world_pos + Vector2(0.0, -30.0),
				lbl,
				marrow.accent_color,
				1.04
			)


static func _on_enemy_melee_impact(
	run: RunDirector, enemy: EnemyBase, kind: StringName, world_pos: Vector2, impact_dir: Vector2
) -> void:
	var dir_n: Vector2 = (
		impact_dir.normalized()
		if impact_dir.length_squared() > 0.01
		else Vector2.RIGHT
	)
	var dir_ang: float = dir_n.angle()
	if kind == &"shield_charge_launch":
		AudioManager.play_sfx_named("rust_guard_rush", "SFX_Impact", 0.04, -2.0, 1.00)
		run._vfx_pool.emit_custom_vfx(
			RunDirector.VFX_RUST_GUARD_FRAMES,
			&"charge_breaker",
			world_pos + dir_n * 54.0 + Vector2(0.0, -34.0),
			dir_ang,
			Vector2(1.25, 1.25),
			12,
			Vector2(22.0, 0.0)
		)
	elif kind == &"shield_charge_hit":
		AudioManager.play_sfx_named("rust_guard_slam", "SFX_Impact", 0.05, -2.0, 1.08)
		run._vfx_pool.emit_custom_vfx(
			RunDirector.VFX_RUST_GUARD_FRAMES,
			&"charge_breaker",
			world_pos + dir_n * 22.0 + Vector2(0.0, -30.0),
			dir_ang,
			Vector2(1.08, 1.08),
			12,
			Vector2(20.0, 0.0)
		)
		run._vfx_pool.emit_block_impact(world_pos + Vector2(0.0, -24.0), impact_dir)
		run._add_trauma(0.28)
	elif kind == &"shield_shove":
		AudioManager.play_sfx_named("rust_guard_slam", "SFX_Impact", 0.04, -0.5, 0.88)
		AudioManager.play_sfx_named("rust_guard_rush", "SFX_Impact", 0.04, -4.5, 0.92)
		var ground_origin: Vector2 = enemy.global_position if enemy != null else world_pos
		run._vfx_pool.emit_custom_vfx(
			RunDirector.VFX_RUST_GUARD_FRAMES,
			&"charge_breaker",
			ground_origin + dir_n * 52.0 + Vector2(0.0, -34.0),
			dir_ang,
			Vector2(1.45, 1.45),
			12,
			Vector2(24.0, 0.0)
		)
		run._vfx_pool.emit_custom_vfx(
			RunDirector.VFX_RUST_GUARD_FRAMES,
			&"shield_slam",
			ground_origin + dir_n * 42.0,
			0.0,
			Vector2(1.55, 1.55),
			-1,
			Vector2.ZERO
		)
		run._vfx_pool.emit_crimson_burst(world_pos + Vector2(0.0, -18.0))
		run._add_trauma(0.38)
	elif kind == &"shield_slam" or kind == &"shield_slam_empowered":
		var empowered: bool = kind == &"shield_slam_empowered"
		AudioManager.play_sfx_named(
			"rust_guard_slam",
			"SFX_Impact",
			0.05,
			-0.8 if empowered else -1.6,
			0.92 if empowered else 0.98
		)
		var ground_origin: Vector2 = enemy.global_position if enemy != null else world_pos
		var slam_scale: float = 1.66 if empowered else 1.42
		run._vfx_pool.emit_custom_vfx(
			RunDirector.VFX_RUST_GUARD_FRAMES,
			&"shield_slam",
			ground_origin + dir_n * 22.0,
			0.0,
			Vector2(slam_scale, slam_scale),
			-1,
			Vector2.ZERO
		)
		run._vfx_pool.emit_crimson_burst(world_pos + Vector2(0.0, -14.0))
		run._add_trauma(0.32 if empowered else 0.24)


static func _on_enemy_died(
	run: RunDirector, enemy: EnemyBase, data: EnemyData, world_pos: Vector2
) -> void:
	var died_flip_h: bool = enemy.facing_sign < 0.0 if enemy != null else false
	var is_training_dummy: bool = data != null and data.enemy_id == &"training_dummy"
	if enemy != null:
		run._enemy_dmg_text_map.erase(enemy.get_instance_id())
		var ekey: int = enemy.spawn_serial_id if enemy.spawn_serial_id > 0 else enemy.get_instance_id()
		run._block_feedback_sec.erase(ekey)
		run._frozen_feedback_sec.erase(ekey)
	if (
		not is_training_dummy
		and run._weapon_mgr != null
		and run._player != null
		and enemy != null
		and is_instance_valid(enemy)
	):
		run._weapon_mgr.dispatch_combat_event(
			CompiledActionGraph.EventType.ON_KILL,
			{
				"player": run._player,
				"enemy": enemy,
				"world_pos": world_pos,
			}
		)
	if not is_training_dummy:
		run._active_enemies.erase(enemy)
		run._enemy_pool.release(enemy)
		if not Engine.is_in_physics_frame():
			run._spatial_grid.mark_dirty()

	if data == null:
		return

	if is_training_dummy:
		run._spawn_floating_text(
			world_pos + Vector2(0.0, -44.0),
			"击破!",
			Color(1.0, 0.90, 0.44, 1.0),
			1.08
		)

	if run._oil_flask_field != null:
		run._oil_flask_field.on_enemy_died_at(world_pos)

	var cur_dpf: int = Engine.get_physics_frames()
	if cur_dpf != run._death_vfx_phys_frame:
		run._death_vfx_phys_frame = cur_dpf
		run._death_poof_count_in_frame = 0
		run._phosphor_vfx_count_in_frame = 0
	if not data.death_frames.is_empty():
		if run._death_poof_count_in_frame < 6 or data.tier >= EnemyData.Tier.ELITE:
			run._death_poof_count_in_frame += 1
			run._vfx_pool.emit_enemy_death_sequence(
				data.death_frames,
				world_pos,
				data.sprite_offset_y,
				died_flip_h,
				data.death_fps
			)
	else:
		if run._death_poof_count_in_frame < 5 or data.tier >= EnemyData.Tier.ELITE:
			run._death_poof_count_in_frame += 1
			var poof_scale: float = 0.85
			if data.tier == EnemyData.Tier.ELITE:
				poof_scale = 1.25
			elif data.tier == EnemyData.Tier.MINI_BOSS or data.tier == EnemyData.Tier.BOSS:
				poof_scale = 1.65
			run._vfx_pool.emit_enemy_death_poof(world_pos + Vector2(0.0, -20.0), poof_scale)
	var was_summoned: bool = enemy != null and enemy.is_summoned_minion()
	GameState.run["kills"] = int(GameState.run.get("kills", 0)) + 1
	if run._telemetry != null:
		var death_t: float = run._get_total_elapsed_sec()
		run._telemetry.record_kill(death_t)
		run._telemetry.record_enemy_died_live(enemy.get_instance_id(), data.tier, death_t)
		if data.tier == EnemyData.Tier.ELITE:
			run._telemetry.record_elite_died(enemy.get_instance_id(), data.enemy_id, death_t)
	if not was_summoned:
		run._player.add_energy(
			DraftEconomyBalance.KILL_ENERGY_NORMAL
			if data.tier == EnemyData.Tier.NORMAL
			else DraftEconomyBalance.KILL_ENERGY_ELITE_OR_BOSS
		)
		if data.xp_drops > 0:
			run._spawn_pickup(world_pos, PickupItem.Kind.STARDUST, data.xp_drops)

		var core_drop_chance: float = (
			DraftEconomyBalance.CORE_DROP_CHANCE_NORMAL
			if data.tier == EnemyData.Tier.NORMAL
			else DraftEconomyBalance.CORE_DROP_CHANCE_HIGH_TIER
		)
		if (
			data.star_core_drops > 0
			and run._spawn_rng.randf() <= core_drop_chance * run._player.stats.get_shard_xp_mult()
		):
			run._spawn_pickup(
				world_pos + Vector2(12.0, -6.0),
				PickupItem.Kind.STAR_CORE,
				run._scale_midnight_cores(data.star_core_drops)
			)

	if data.tier == EnemyData.Tier.ELITE:
		GameState.run["elites_killed"] = int(GameState.run.get("elites_killed", 0)) + 1
		if run._weapon_mgr != null:
			run._weapon_mgr.on_elite_or_miniboss_killed()
		run._spawn_world_event(WorldEventNode.Kind.SUNKEN_CHEST, world_pos)
		run._vfx_pool.emit_warm_burst(world_pos + Vector2(0.0, -24.0))
		run._hud.show_alert(&"gold", "%s溃散！析出「星核锁匣」" % data.display_name, 3.0)
	elif data.tier == EnemyData.Tier.TREASURE:
		for i: int in range(DraftEconomyBalance.TREASURE_RAT_CORE_DROPS_COUNT):
			var ang: float = float(i) * TAU / float(DraftEconomyBalance.TREASURE_RAT_CORE_DROPS_COUNT)
			run._spawn_pickup(
				world_pos + Vector2(cos(ang), sin(ang)) * 24.0,
				PickupItem.Kind.STAR_CORE,
				run._scale_midnight_cores(DraftEconomyBalance.TREASURE_RAT_CORE_VALUE_EACH)
			)
		for i: int in range(DraftEconomyBalance.TREASURE_RAT_XP_DROPS_COUNT):
			var ang2: float = float(i) * TAU / float(DraftEconomyBalance.TREASURE_RAT_XP_DROPS_COUNT) + 0.4
			run._spawn_pickup(
				world_pos + Vector2(cos(ang2), sin(ang2)) * 34.0,
				PickupItem.Kind.STARDUST,
				DraftEconomyBalance.TREASURE_RAT_XP_VALUE_EACH
			)
		run._vfx_pool.emit_warm_burst(world_pos + Vector2(0.0, -18.0))
		run._hud.show_alert(&"gold", "截获窃星潮鼠！爆出满地星核与星屑", 2.8)
	elif data.tier == EnemyData.Tier.MINI_BOSS:
		if run._weapon_mgr != null:
			run._weapon_mgr.on_elite_or_miniboss_killed()
		run._spawn_world_event(WorldEventNode.Kind.SUNKEN_CHEST, world_pos)
		if (
			run._weapon_mgr != null
			and run._weapon_mgr.get_owned_ace_count() < DraftEconomyBalance.ACE_SOFT_CAP_PER_RUN
		):
			var shrine_pos: Vector2 = run._clamp_to_stage(
				world_pos + Vector2(DraftEconomyBalance.ACE_SHRINE_OFFSET_PX, 0.0)
			)
			run._spawn_world_event(WorldEventNode.Kind.ACE_SHRINE, shrine_pos)
			run._hud.show_alert(&"gold", "强敌溃散！析出「星核锁匣」与「亲授秘印坛」", 4.0)
		else:
			run._hud.show_alert(&"gold", "强敌溃散！析出「星核锁匣」", 3.5)
		run._vfx_pool.emit_warm_burst(world_pos + Vector2(0.0, -32.0))
		run._add_trauma(0.45)
	elif data.tier == EnemyData.Tier.BOSS and not run._boss_defeated:
		run._trigger_boss_execution_ritual(world_pos, data)
