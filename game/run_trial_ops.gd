class_name RunTrialOps
extends RefCounted
## Pocket trial warp, world event completion & boss execution ritual helpers for RunDirector.


static func _trigger_boss_execution_ritual(
	run: RunDirector, boss_pos: Vector2, boss_data: EnemyData = null
) -> void:
	run._boss_defeated = true
	run._last_boss_victory_id = boss_data.enemy_id if boss_data != null else &"haishi_boss"
	run._last_boss_victory_name = boss_data.display_name if boss_data != null else "深潮拟态·海市"
	var cleared_region: StringName = StringName(run._get_active_region_key())
	var cleared_diff: StringName = StringName(str(GameState.run.get("difficulty_id", "glimmer")))
	if run._last_boss_victory_id == &"haishi_boss":
		GameState.record_region_victory(cleared_region, cleared_diff, false)
		GameState.record_haishi_victory()
	elif run._last_boss_victory_id == &"noctos_leviathan":
		GameState.record_region_victory(cleared_region, cleared_diff, false)
	else:
		GameState.record_region_victory(cleared_region, cleared_diff, true)
	var post_boss_bgm: String = "midnight" if run._beyond_midnight else "battle"
	AudioManager.play_bgm_named(post_boss_bgm, -4.2 if run._beyond_midnight else -5.0)
	AudioManager.play_sfx_named("overload", "SFX_Priority", 0.0, 1.5)
	run._vfx_pool.emit_warm_burst(boss_pos)
	run._add_trauma(0.85)
	Engine.time_scale = 0.22
	run._hitstop_timer = 0.45

	# Shatter all active enemy projectiles cleanly
	for proj: CombatProjectile in run._active_projectiles.duplicate():
		if is_instance_valid(proj) and proj.visible and proj.is_enemy:
			run._release_projectile(proj)

	# Star-core reward fountain (auto-magnetized toward player so triumph choice misses nothing)
	for i: int in range(DraftEconomyBalance.BOSS_CORE_FOUNTAIN_COUNT):
		var ang: float = float(i) * TAU / float(DraftEconomyBalance.BOSS_CORE_FOUNTAIN_COUNT)
		var offset: Vector2 = Vector2.RIGHT.rotated(ang) * run._vfx_rng.randf_range(24.0, 76.0)
		var c_val: int = run._scale_midnight_cores(DraftEconomyBalance.BOSS_CORE_FOUNTAIN_VALUE_EACH)
		run._spawn_pickup(boss_pos + offset, PickupItem.Kind.STAR_CORE, c_val)
	if run._player != null:
		for item: PickupItem in run._active_pickups:
			if is_instance_valid(item) and item.visible:
				item.start_magnet(run._player)

	if run._last_boss_victory_id != &"noctos_leviathan":
		var timer: SceneTreeTimer = run.get_tree().create_timer(2.5, true, false, true)
		timer.timeout.connect(run._on_boss_victory_ritual_done)


static func _on_world_event_completed(run: RunDirector, evt: WorldEventNode, kind: int) -> void:
	if run._telemetry != null and evt != null:
		run._telemetry.record_world_event_completed(evt.get_instance_id(), run._get_total_elapsed_sec())
	var active_reg: RegionData = ContentRegistry.get_region(StringName(run._get_active_region_key()))
	if active_reg != null and not active_reg.shrine_hooks.is_empty():
		var kind_key: String = run._world_event_kind_name(kind)
		for hook_v: Variant in active_reg.shrine_hooks:
			if hook_v is Dictionary:
				var hook_d: Dictionary = hook_v as Dictionary
				var sk: String = str(hook_d.get("shrine_kind", ""))
				if sk == kind_key or sk == "any":
					var bonus_c: int = run._scale_midnight_cores(maxi(0, int(hook_d.get("bonus_cores", 0))))
					if bonus_c > 0:
						GameState.run["collected_star_cores"] = int(
							GameState.run.get("collected_star_cores", 0)
						) + bonus_c
						run._total_cores_earned_run += bonus_c
						if run._weapon_mgr != null:
							run._weapon_mgr.sync_a08_cores(run._total_cores_earned_run, run._beyond_midnight)
						if run._player != null:
							run._spawn_floating_text(
								run._player.get_body_center_global() + RunDirector.PLAYER_OVERHEAD_TEXT_OFFSET,
								"+%d ◆" % bonus_c,
								Color(1.0, 0.88, 0.42, 1.0),
								0.95
							)
	match kind:
		WorldEventNode.Kind.LAMP_POST:
			GameState.run["lamps_lit"] = int(GameState.run.get("lamps_lit", 0)) + 1
			AudioManager.play_sfx_named("lamp_lit", "SFX_Priority", 0.0, 0.0)
			run._vfx_pool.emit_warm_burst(evt.global_position + Vector2(0.0, -54.0))
			if run._world_map_overlay != null:
				var bounds: Rect2 = (
					run._stage.get_map_bounds() if run._stage != null else Rect2(0, 0, 2880, 2112)
				)
				var saved_fog: String = GameState.get_map_fog_b64("east_sea")
				if not saved_fog.is_empty():
					run._world_map_overlay.import_fog_base64(saved_fog)
				var lamp_uv: Vector2 = run._world_map_overlay.compute_world_to_map_uv(
					evt.global_position, bounds
				)
				run._world_map_overlay.reveal_fog_circle(lamp_uv, 0.14)
				GameState.set_map_fog_b64(run._world_map_overlay.export_fog_base64(), "east_sea")
			run._hud.show_alert(
				&"gold",
				"旧港星火台重燃！暖灯安全岛展开（午夜前可长按 E 安全归港）",
				3.4
			)
		WorldEventNode.Kind.SUNKEN_CHEST:
			# Burst VFX & level-up draft are orchestrated cleanly via reliquary_burst_peak /
			# reliquary_draft_ready
			pass
		WorldEventNode.Kind.PRIMAL_ALTAR:
			AudioManager.play_sfx_named("overload", "SFX_Priority", 0.0, 1.0)
			var rk: StringName = StringName(run._get_active_region_key())
			var ember_id: StringName = &"ember_shallows"
			var ember_label: String = "原初火种·浅滩之芒"
			if rk == &"wreckmist_bay":
				ember_id = &"ember_bay"
				ember_label = "原初火种·雾湾之钟"
			elif rk == &"sol_crater":
				ember_id = &"ember_crater"
				ember_label = "原初火种·坠坑之针"
			var keys: Array = (GameState.run.get("collected_keys", []) as Array).duplicate()
			if not keys.has(String(ember_id)):
				keys.append(String(ember_id))
			if rk == &"sol_crater" and not keys.has("relic_broken_2345_hand"):
				keys.append("relic_broken_2345_hand")
			GameState.run["collected_keys"] = keys
			var loot_msg: String = (
				"夺得「%s」与旧物「折断的 23:45 指针」——撑满 3 分钟从零号信标带回" % ember_label
				if rk == &"sol_crater"
				else "夺得「%s」——撑满 3 分钟从零号信标带回" % ember_label
			)
			run._hud.show_alert(&"gold", loot_msg, 4.5)
		WorldEventNode.Kind.ACE_SHRINE:
			AudioManager.play_sfx_named("levelup", "SFX_Priority", 0.0, 0.4)
			if run._vfx_pool != null:
				run._vfx_pool.emit_star_reliquary_burst(evt.global_position + Vector2(0.0, -24.0), 1.0)
			run._pending_draft_queue.append(&"ace_shrine")
			if (
				not run.get_tree().paused
				and not run._level_up_overlay.visible
				and not run._level_up_delay_active
			):
				run._open_next_level_up_draft()
		WorldEventNode.Kind.RECALL_BEACON:
			if run._is_extracting or run._run_finished:
				return
			run._is_extracting = true
			if evt == run._active_beacon:
				run._active_beacon = null
			var prev_done: int = int(GameState.run.get("completed_midnight_cycles", 0))
			GameState.run["completed_midnight_cycles"] = maxi(prev_done, run._midnight_cycle)
			if run._weapon_mgr != null:
				run._weapon_mgr.transition_locked = true
			if run._vfx_pool != null and run._player != null:
				run._vfx_pool.emit_warm_burst(run._player.get_body_center_global())
			AudioManager.play_sfx_named("north_gate_depart", "SFX_Priority", 0.0, -3.5)
			AudioManager.fade_out_bgm(1.25)
			if run._player != null:
				run._player.play_recall_extract_ascend(run._on_recall_extraction_finished)
			else:
				run._on_recall_extraction_finished()


static func enter_sunken_vault_immediate(
	run: RunDirector, vault_id: StringName, marrow: MarrowData
) -> void:
	if run._pocket_trial_host == null or run._player == null:
		return
	var chosen: MarrowData = marrow if marrow != null else RunDirector.MARROW_THUNDER_ARC
	run._saved_world_pos = run._player.global_position
	run._saved_firing_disabled = run._weapon_mgr.firing_disabled
	run._in_pocket_trial = true

	for proj: CombatProjectile in run._active_projectiles.duplicate():
		if is_instance_valid(proj):
			run._release_projectile(proj)
	run._events_layer.visible = false
	run._events_layer.process_mode = Node.PROCESS_MODE_DISABLED
	for enemy: EnemyBase in run._active_enemies:
		if is_instance_valid(enemy):
			enemy.visible = false
			enemy.process_mode = Node.PROCESS_MODE_DISABLED
	for pk: PickupItem in run._active_pickups:
		if is_instance_valid(pk):
			pk.visible = false
			pk.process_mode = Node.PROCESS_MODE_DISABLED

	run._hud.update_boss_bar(false)
	run._hud.update_offscreen_pointers([])
	var diff_id: StringName = StringName(str(GameState.run.get("difficulty_id", "tide")))
	var calm_dew: bool = run._calm_dew_armed
	run._calm_dew_armed = false
	run._pocket_trial_host.start_sunken_vault(
		vault_id, chosen, run._player, run._spawn_rng, diff_id, calm_dew
	)
	run._player.clear_trial_states()
	var cam_rect: Rect2 = run._pocket_trial_host.get_camera_limits_rect()
	run._player.set_camera_limits(
		int(cam_rect.position.x),
		int(cam_rect.position.y),
		int(cam_rect.end.x),
		int(cam_rect.end.y)
	)
	run._player.teleport_to(run._pocket_trial_host.get_player_spawn_global(), true)
	run._set_ambient_color(run._pocket_trial_host.get_ambient_color())
	# A+B Vault Rule: NEVER disable player weapons; enable 3-pip poise (zero real HP lost)
	run._weapon_mgr.set_firing_disabled(false)
	run._player.trial_poise_mode = true
	run._player.grant_brief_invulnerability(0.85)
	run._hud.update_trial_banner(run._pocket_trial_host.get_hud_status())
	run._update_dynamic_lights()


static func exit_sunken_vault_immediate(
	run: RunDirector,
	won: bool,
	marrow: MarrowData,
	purity: int,
	resolution: StringName,
	bonus_reliquary: bool,
	archive_id: StringName,
	summary_text: String
) -> void:
	exit_pocket_trial_immediate(run, won, marrow, summary_text)
	if not won:
		return
	if archive_id != &"":
		GameState.unlock_easter_egg(archive_id)
	if bonus_reliquary and run._player != null:
		var rel_pos: Vector2 = run._clamp_to_stage(
			run._player.global_position + Vector2(96.0, -32.0)
		)
		run._spawn_world_event(WorldEventNode.Kind.SUNKEN_CHEST, rel_pos)
	if run._hud != null and purity >= 2 and resolution == &"honor_obsession":
		run._hud.show_alert(
			&"gold",
			"★ 无瑕纯度 II + 额外星核锁匣 + 荣誉墙考据档案已解锁！",
			4.6
		)


static func enter_pocket_trial_immediate(run: RunDirector, marrow: MarrowData) -> void:
	if run._pocket_trial_host == null or run._player == null:
		return
	var chosen: MarrowData = marrow if marrow != null else RunDirector.MARROW_THUNDER_ARC
	run._saved_world_pos = run._player.global_position
	run._saved_firing_disabled = run._weapon_mgr.firing_disabled
	run._in_pocket_trial = true

	for proj: CombatProjectile in run._active_projectiles.duplicate():
		if is_instance_valid(proj):
			run._release_projectile(proj)

	run._events_layer.visible = false
	run._events_layer.process_mode = Node.PROCESS_MODE_DISABLED
	for enemy: EnemyBase in run._active_enemies:
		if is_instance_valid(enemy):
			enemy.visible = false
			enemy.process_mode = Node.PROCESS_MODE_DISABLED
	for pk: PickupItem in run._active_pickups:
		if is_instance_valid(pk):
			pk.visible = false
			pk.process_mode = Node.PROCESS_MODE_DISABLED

	run._hud.update_boss_bar(false)
	run._hud.update_offscreen_pointers([])
	run._pocket_trial_host.start_trial(chosen, run._player, run._spawn_rng)
	run._player.clear_trial_states()
	var cam_rect: Rect2 = run._pocket_trial_host.get_camera_limits_rect()
	run._player.set_camera_limits(
		int(cam_rect.position.x),
		int(cam_rect.position.y),
		int(cam_rect.end.x),
		int(cam_rect.end.y)
	)
	run._player.teleport_to(run._pocket_trial_host.get_player_spawn_global(), true)
	run._set_ambient_color(run._pocket_trial_host.get_ambient_color())
	if run._pocket_trial_host.is_non_combat_trial():
		run._weapon_mgr.set_firing_disabled(true)
		run._player.trial_poise_mode = true
	else:
		run._weapon_mgr.set_firing_disabled(false)
		run._player.trial_poise_mode = false
	run._player.grant_brief_invulnerability(0.85)
	run._hud.update_trial_banner(run._pocket_trial_host.get_hud_status())
	run._update_dynamic_lights()


static func exit_pocket_trial_immediate(
	run: RunDirector, won: bool, marrow: MarrowData, summary_text: String
) -> void:
	if run._pocket_trial_host != null:
		run._pocket_trial_host.end_trial()
	run._in_pocket_trial = false
	run._hud.update_trial_banner({"active": false})

	for proj: CombatProjectile in run._active_projectiles.duplicate():
		if is_instance_valid(proj):
			run._release_projectile(proj)

	if run._player != null:
		run._player.clear_trial_states()
		if run._stage != null:
			var bounds: Rect2 = run._stage.get_map_bounds()
			run._player.set_camera_limits(
				int(bounds.position.x),
				int(bounds.position.y),
				int(bounds.end.x),
				int(bounds.end.y)
			)
			var reg_amb: RegionData = ContentRegistry.get_region(StringName(run._get_active_region_key()))
			if reg_amb != null:
				run._set_ambient_color(reg_amb.ambient_night_color)
			elif run._stage.region_data != null:
				run._set_ambient_color(run._stage.region_data.ambient_night_color)
		run._player.teleport_to(run._saved_world_pos, true)
		run._player.grant_brief_invulnerability(TimelineBalance.TRIAL_RETURN_INVULN_SEC)

	run._weapon_mgr.set_firing_disabled(run._saved_firing_disabled)
	run._events_layer.visible = true
	run._events_layer.process_mode = Node.PROCESS_MODE_INHERIT
	for pk: PickupItem in run._active_pickups:
		if is_instance_valid(pk):
			pk.visible = true
			if not pk.managed_by_batch:
				pk.process_mode = Node.PROCESS_MODE_INHERIT
	var push_r: float = TimelineBalance.TRIAL_RETURN_PUSH_RADIUS_PX
	for enemy: EnemyBase in run._active_enemies:
		if is_instance_valid(enemy):
			enemy.visible = true
			enemy.process_mode = Node.PROCESS_MODE_INHERIT
			var diff: Vector2 = enemy.global_position - run._saved_world_pos
			var dist: float = diff.length()
			if dist < push_r:
				var push_dir: Vector2 = diff / maxf(dist, 0.001) if dist > 1.0 else Vector2.RIGHT
				enemy.global_position = run._clamp_to_stage(run._saved_world_pos + push_dir * push_r)
	run._spatial_grid.rebuild(run._active_enemies)

	if won and marrow != null:
		run._weapon_mgr.add_unfused_marrow(marrow)
		AudioManager.play_sfx_named("levelup", "SFX_Priority", 0.0, 0.5)
		if run._player != null:
			run._vfx_pool.emit_star_reliquary_burst(run._player.get_body_center_global(), 1.0)
			run._player.play_empower_absorb_feedback(marrow.accent_color)
		run._hud.show_alert(&"gold", "%s（开启星核锁匣即可淬髓异变）" % summary_text, 4.4)
	else:
		AudioManager.play_sfx_named("pause_close", "SFX_Priority", 0.0, -1.0)
		run._hud.show_alert(&"danger", summary_text, 3.6)
	run._update_dynamic_lights()


static func _play_trial_warp_transition(run: RunDirector, midpoint_cb: Callable) -> void:
	if run._transition_fade == null:
		if midpoint_cb.is_valid():
			midpoint_cb.call()
		return
	run._trial_transitioning = true
	run._weapon_mgr.transition_locked = true
	if run._player != null:
		run._player.movement_locked = true
	run._transition_fade.visible = true
	run._transition_fade.modulate.a = 1.0
	var tmat: ShaderMaterial = run._transition_fade.material as ShaderMaterial
	if tmat != null:
		tmat.set_shader_parameter("mode", GameState.transition_screen_mode)
		tmat.set_shader_parameter("invert_dir", 0.0)
		tmat.set_shader_parameter("progress", 0.0)
		tmat.set_shader_parameter("center_uv", Vector2(0.5, 0.5))
	var tween: Tween = run.create_tween()
	tween.tween_method(
		run._set_entrance_transition_progress, 0.0, 1.0, 0.28
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		if tmat != null:
			tmat.set_shader_parameter("invert_dir", 1.0)
		if midpoint_cb.is_valid():
			midpoint_cb.call()
	)
	tween.tween_method(
		run._set_entrance_transition_progress, 1.0, 0.0, 0.30
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		run._hide_transition_fade()
		run._trial_transitioning = false
		run._weapon_mgr.transition_locked = false
		if run._player != null:
			run._player.movement_locked = false
	)
