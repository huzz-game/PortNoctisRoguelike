class_name EnemyCombatOps
extends RefCounted
## Combat hit resolution, status application, cast dispatch & hit-FX helpers for EnemyBase.


static func apply_thunder_pull(
	e: EnemyBase,
	center: Vector2,
	pull_speed_normal: float,
	pull_speed_elite: float,
	min_stop_radius: float
) -> bool:
	if e.enemy_data == null or e._health.is_dead or not e.visible or e.is_amber_frozen():
		return false
	if e.is_behavior_unstoppable():
		return false
	var tier: int = e.enemy_data.tier
	if tier == EnemyData.Tier.BOSS or tier == EnemyData.Tier.MINI_BOSS:
		e.status_table.put_slot(
			&"slow",
			&"thunder_slow",
			&"thunder_pull_boss",
			SkillBalance.THUNDER_AWAKENED_PULL_BOSS_SLOW_PCT,
			SkillBalance.THUNDER_AWAKENED_PULL_BOSS_SLOW_SEC
		)
		e.trigger_surface_fx(EnemyBase.SurfaceFxMode.ELECTRIC, 0.24)
		e._refresh_status_modulate()
		return false
	var to_center: Vector2 = center - e.global_position
	var edist: float = Vector2(to_center.x, to_center.y / 0.62).length()
	e.trigger_surface_fx(EnemyBase.SurfaceFxMode.ELECTRIC, 0.20)
	e.status_table.put_slot(&"slow", &"thunder_slow", &"thunder_pull", 0.35, 0.18)
	e._refresh_status_modulate()
	if edist <= min_stop_radius or to_center.length_squared() <= 1.0:
		e._external_pull_vel = Vector2.ZERO
		e._external_pull_timer = 0.0
		return false
	var max_pull: float = (
		pull_speed_elite if tier == EnemyData.Tier.ELITE else pull_speed_normal
	)
	var taper: float = clampf((edist - min_stop_radius) / 28.0, 0.25, 1.0)
	e._external_pull_vel = to_center.normalized() * (max_pull * taper)
	e._external_pull_timer = 0.12
	return true


static func apply_marrow_status(
	e: EnemyBase,
	marrow: MarrowData,
	attacker_atk: float,
	source_weapon_id: StringName
) -> Dictionary:
	if marrow == null or e.enemy_data == null or e._health.is_dead:
		return {"applied": false, "label": ""}
	var req_status_id: StringName = marrow.get_effective_status_id()
	if req_status_id == &"":
		return {"applied": false, "label": ""}
	var res: Dictionary = e.status_table.apply_registered_status(
		req_status_id,
		e.enemy_data.tier,
		e.is_behavior_unstoppable(),
		marrow.marrow_id,
		attacker_atk,
		source_weapon_id,
		marrow.duration_sec,
		marrow.magnitude
	)
	if not bool(res.get("applied", false)):
		return {
			"applied": false,
			"label": "",
			"requested_status_id": req_status_id,
			"effective_status_id": res.get("effective_status_id", &""),
		}
	var eff_id: StringName = res.get("effective_status_id", req_status_id) as StringName
	var sdef: Dictionary = StatusRegistry.get_status_def(eff_id)
	var sflags: int = int(sdef.get("flags", 0))
	if bool(sdef.get("show_vuln_mark", false)) or eff_id == &"marrow_vuln":
		if e._bell_vuln_mark != null:
			e._bell_vuln_mark.visible = true
			e._bell_vuln_mark.position = Vector2(0.0, e._bell_vuln_base_y)
	if (sflags & StatusRegistry.FLAG_UNTARGETABLE_PASSTHROUGH) != 0 or eff_id == &"marrow_freeze":
		e._knockback_vel = Vector2.ZERO
		e.velocity = Vector2.ZERO
		e._trigger_local_flash(Vector2(0.5, 0.5), Vector3(0.58, 0.96, 1.0), 0.16)
	elif (
		(sflags & (StatusRegistry.FLAG_IMMOBILIZE | StatusRegistry.FLAG_INTERRUPTS_CAST)) != 0
		or eff_id == &"marrow_stun"
	):
		e._cast_timer = maxf(e._cast_timer, 1.15)
		e._knockback_vel = Vector2.ZERO
		e.velocity = Vector2.ZERO
		e.hide_telegraph()
		if e._behavior != null:
			e._behavior.on_stun_applied()
		e._trigger_local_flash(Vector2(0.5, 0.5), Vector3(0.72, 0.98, 1.0), 0.18)
	var arc_mult: float = (
		marrow.bonus_arc_atk_mult
		if marrow.bonus_arc_atk_mult > 0.0
		else (marrow.magnitude if eff_id == &"marrow_stun" else 0.0)
	)
	e._refresh_status_modulate()
	if arc_mult > 0.0:
		var arc_dmg: float = maxf(2.0, attacker_atk * arc_mult)
		return {
			"applied": true,
			"newly_applied": bool(res.get("newly_applied", true)),
			"label": str(res.get("label", "星殛!")),
			"bonus_arc_damage": arc_dmg,
			"requested_status_id": req_status_id,
			"effective_status_id": eff_id,
		}
	return {
		"applied": true,
		"newly_applied": bool(res.get("newly_applied", false)),
		"label": str(res.get("label", "")),
		"requested_status_id": req_status_id,
		"effective_status_id": eff_id,
	}


static func apply_marrow_stun(e: EnemyBase, dur_sec: float, icd_sec: float) -> bool:
	if e.enemy_data == null or e._health.is_dead:
		return false
	if (
		e.status_table.has_active_channel(&"stun")
		or e.status_table.has_active_channel(&"freeze")
		or e.status_table.get_reapply_icd(&"marrow_stun") > 0.0
	):
		return false
	var s_dur: float = dur_sec
	var s_icd: float = icd_sec
	var is_boss_tier: bool = (
		e.enemy_data.tier == EnemyData.Tier.BOSS
		or e.enemy_data.tier == EnemyData.Tier.MINI_BOSS
	)
	if is_boss_tier:
		s_dur = minf(s_dur, SkillBalance.MARROW_STUN_BOSS_DUR_SEC)
		s_icd = maxf(s_icd, SkillBalance.MARROW_STUN_BOSS_ICD_SEC)
	var stun_flags: int = (
		StatusRegistry.FLAG_BREAKS_FRONT_GUARD | StatusRegistry.FLAG_IMMOBILIZE
	)
	e.status_table.put_slot(
		&"stun", &"marrow_stun", &"direct_stun", 1.0, s_dur, &"", 1, -1.0, 0.0, stun_flags
	)
	e.status_table.set_reapply_icd(&"marrow_stun", s_dur + s_icd)
	e._cast_timer = maxf(e._cast_timer, 1.15)
	e._knockback_vel = Vector2.ZERO
	e.velocity = Vector2.ZERO
	e.hide_telegraph()
	if e._behavior != null:
		e._behavior.on_stun_applied()
	e._trigger_local_flash(Vector2(0.5, 0.5), Vector3(0.72, 0.98, 1.0), 0.18)
	e._refresh_status_modulate()
	e.emit_guard_broken()
	return true


static func refresh_status_modulate(e: EnemyBase) -> void:
	if e._sprite == null:
		return
	var st: StatusTable = e.status_table
	if st.has_active_channel(&"freeze"):
		e._horde_status_code = 5
		if not e._uses_horde_shader:
			e._sprite.modulate = Color(0.54, 0.96, 1.24, 1.0)
	elif st.has_active_channel(&"stun") or st.has_active_channel(&"paralysis"):
		e._horde_status_code = 4
		if not e._uses_horde_shader:
			e._sprite.modulate = Color(0.84, 1.08, 1.24, 1.0)
	elif st.get_status_max_remaining(&"marrow_burn") > 0.0:
		e._horde_status_code = 3
		if not e._uses_horde_shader:
			e._sprite.modulate = Color(1.16, 0.82, 0.62, 1.0)
	elif (
		st.has_active_status(&"marrow_slow")
		or st.has_active_status(&"boss_chill")
		or st.has_active_status(&"boss_shock_slow")
	):
		e._horde_status_code = 2
		if not e._uses_horde_shader:
			e._sprite.modulate = Color(0.80, 0.88, 1.08, 1.0)
	else:
		e._horde_status_code = 1 if e.is_enraged else 0
		if not e._uses_horde_shader:
			e._sprite.modulate = (
				Color(1.0, 0.78, 0.82, 1.0) if e.is_enraged else Color(1.0, 1.0, 1.0, 1.0)
			)
	if e._uses_horde_shader:
		var cur_f: float = (
			clampf(e._flash_timer / maxf(e._flash_duration, 0.01), 0.0, 1.0)
			if e._flash_timer > 0.0
			else 0.0
		)
		e._sync_horde_packed_color(
			cur_f, e.get_surface_fx_strength(), int(e.get_surface_fx_mode())
		)


static func resolve_combat_hit_context(
	e: EnemyBase,
	ctx: HitContext,
	res: HitResult
) -> HitResult:
	if e.enemy_data == null or e._health.is_dead:
		return res
	e._last_hit_trigger_depth = ctx.trigger_depth

	var hit_source_pos: Vector2 = ctx.hit_source_pos
	var hit_uv := Vector2(0.5, 0.46)
	if ctx.is_dot_tick and ctx.bypass_front_block and ctx.knockback == Vector2.ZERO:
		e._last_hit_contact_pos = e.get_torso_global_position()
	else:
		hit_uv = e._update_hit_contact_and_uv(hit_source_pos)
	res.contact_pos = e._last_hit_contact_pos

	if e._phase_lock_timer > 0.0:
		e._trigger_local_flash(hit_uv, Vector3(0.76, 0.96, 1.0), 0.13)
		e._trigger_hit_jitter(e._last_hit_dir, 0.08)
		e.blocked_hit.emit(e, e._last_hit_contact_pos)
		res.blocked = true
		res.can_trigger_on_hit_blocked = true
		return res

	if e.is_amber_frozen():
		e._trigger_local_flash(hit_uv, Vector3(0.58, 0.96, 1.0), 0.11)
		e.frozen_hit_deflected.emit(e, e._last_hit_contact_pos)
		res.frozen_deflected = true
		return res

	if e._behavior != null and not ctx.is_dot_tick:
		var proj_ov: Dictionary = e._behavior.on_projectile_hit(hit_source_pos, ctx.is_piercing)
		if bool(proj_ov.get("blocked", false)):
			e._trigger_local_flash(hit_uv, Vector3(0.76, 0.96, 1.0), 0.13)
			e._trigger_hit_jitter(e._last_hit_dir, 0.08)
			e.blocked_hit.emit(e, e._last_hit_contact_pos)
			res.blocked = true
			res.can_trigger_on_hit_blocked = true
			return res

	if ctx.break_guard and e.enemy_data.trait_front_block:
		e._guard_broken_timer = maxf(e._guard_broken_timer, 2.2)
		e.emit_guard_broken()

	var front_dmg_mult: float = 1.0
	var block_active: bool = e._behavior == null or e._behavior.is_front_block_active()
	var guard_intact: bool = (
		not e.status_table.has_any_flag(StatusRegistry.FLAG_BREAKS_FRONT_GUARD)
		and e._guard_broken_timer <= 0.0
	)
	if (
		not ctx.bypass_front_block
		and not ctx.break_guard
		and e.enemy_data.trait_front_block
		and block_active
		and guard_intact
	):
		var to_attacker: Vector2 = (hit_source_pos - e.global_position).normalized()
		var forward := Vector2(e.facing_sign, 0.0)
		if to_attacker.dot(forward) > MonsterBalance.FRONT_BLOCK_DOT_THRESHOLD:
			e._trigger_local_flash(hit_uv, Vector3(0.76, 0.96, 1.0), 0.14)
			e._trigger_hit_jitter(e._last_hit_dir, 0.09)
			if e._behavior != null:
				e._behavior.on_front_blocked(hit_source_pos)
			e.blocked_hit.emit(e, e._last_hit_contact_pos)
			if e.enemy_data.front_block_damage_mult <= 0.001:
				res.blocked = true
				res.can_trigger_on_hit_blocked = true
				return res
			front_dmg_mult = clampf(e.enemy_data.front_block_damage_mult, 0.05, 0.95)

	var surface_fx: EnemyBase.SurfaceFxMode = int(ctx.surface_fx) as EnemyBase.SurfaceFxMode
	e._last_hit_weapon_id = ctx.weapon_id
	e._last_hit_was_crit = ctx.is_crit
	e._last_hit_is_dot_tick = ctx.is_dot_tick
	e._last_hit_surface_fx = surface_fx

	var total_vuln_pct: float = e.get_total_vuln_pct()
	var beh_mult: float = (
		e._behavior.get_damage_taken_mult(ctx.is_piercing) if e._behavior != null else 1.0
	)
	if beh_mult <= 0.001:
		e._trigger_local_flash(hit_uv, Vector3(0.76, 0.96, 1.0), 0.13)
		e.blocked_hit.emit(e, e._last_hit_contact_pos)
		res.blocked = true
		res.can_trigger_on_hit_blocked = true
		return res
	var effective_damage: float = maxf(
		1.0, ctx.raw_damage * front_dmg_mult * beh_mult * (1.0 + total_vuln_pct)
	)

	var prev_boss_phase: int = e.boss_phase
	if ctx.phase_id == &"status_dot":
		var clamped_dot: float = e._apply_boss_phase_clamp(effective_damage)
		if e._behavior != null and e._health.current_hp - clamped_dot <= 0.0:
			if e._behavior.intercept_lethal_damage():
				clamped_dot = maxf(
					0.0, e._health.current_hp - maxf(1.0, e._health.max_hp * 0.25)
				)
		e._health.apply_damage_fast(clamped_dot)
		e._notify_hp_damage_for_trail()
		if e.enemy_data.tier >= EnemyData.Tier.ELITE:
			e._show_hp_bar_on_damage()
		if e._hp_bar_bg.visible:
			e._update_hp_bar()
		if e._behavior != null:
			e._behavior.on_damage_taken(
				clamped_dot, false, e.get_torso_global_position(), ctx.weapon_id
			)
		e.marrow_burn_ticked.emit(e, clamped_dot, e.get_torso_global_position(), ctx.weapon_id)
		res.landed = true
		res.dealt_damage = clamped_dot
		res.killed = e._health.is_dead
		res.phase_transitioned_to = e.boss_phase if e.boss_phase != prev_boss_phase else 0
		res.can_trigger_on_dot_tick = true
		return res

	e._horde_hit_side = 0 if hit_uv.x < 0.40 else (2 if hit_uv.x > 0.60 else 1)
	e._horde_hit_band = 1 if hit_uv.y < 0.36 else (2 if hit_uv.y > 0.62 else 0)
	if not e._uses_horde_shader:
		e._sprite.set_instance_shader_parameter(&"hit_uv", hit_uv)
	var ok: bool = false
	var hp_before: float = e._health.current_hp
	var can_land_direct: bool = (
		e._hurtbox.invulnerable_duration <= 0.0 and not e._hurtbox.is_invulnerable()
	)
	if can_land_direct and surface_fx != EnemyBase.SurfaceFxMode.NONE:
		e._surface_fx_mode = surface_fx
		e._surface_fx_duration = 0.24 if ctx.is_dot_tick else 0.30
		e._surface_fx_timer = maxf(e._surface_fx_timer, e._surface_fx_duration)
	if can_land_direct:
		e._on_hurtbox_hit_received(effective_damage, ctx.knockback, null)
		ok = true
	else:
		ok = e._hurtbox.receive_hit(effective_damage, ctx.knockback, null)
		if ok and surface_fx != EnemyBase.SurfaceFxMode.NONE:
			e.trigger_surface_fx(surface_fx, 0.24 if ctx.is_dot_tick else 0.30)
	if ok:
		if not e._uses_horde_shader and can_land_direct and surface_fx != EnemyBase.SurfaceFxMode.NONE:
			e.trigger_surface_fx(surface_fx, 0.24 if ctx.is_dot_tick else 0.30)
		var actual_dealt: float = maxf(0.0, hp_before - e._health.current_hp)
		if actual_dealt <= 0.0:
			actual_dealt = effective_damage
		if e._behavior != null:
			e._behavior.on_damage_taken(
				actual_dealt, ctx.is_crit, hit_source_pos, ctx.weapon_id
			)
		res.landed = true
		res.dealt_damage = actual_dealt
		res.killed = e._health.is_dead
		res.phase_transitioned_to = e.boss_phase if e.boss_phase != prev_boss_phase else 0
		res.can_trigger_on_hit = not ctx.is_dot_tick
		res.can_trigger_on_crit = (
			(not ctx.is_dot_tick) and ctx.is_crit and (not ctx.suppress_crit_events)
		)
		res.can_trigger_on_dot_tick = ctx.is_dot_tick
	return res


static func apply_shrine_bell_shock(e: EnemyBase, shrine_origin: Vector2) -> void:
	if e.enemy_data == null or e._health.is_dead:
		return
	var away: Vector2 = e.global_position - shrine_origin
	var away_dir: Vector2 = away.normalized() if away.length_squared() > 0.5 else Vector2.RIGHT
	var is_boss_tier: bool = (
		e.enemy_data.tier == EnemyData.Tier.BOSS
		or e.enemy_data.tier == EnemyData.Tier.MINI_BOSS
	)
	if is_boss_tier:
		e.status_table.put_slot(
			&"slow",
			&"marrow_slow",
			&"shrine_bell",
			StageBalance.M01_BELL_BOSS_SLOW_PCT,
			StageBalance.M01_BELL_BOSS_SLOW_SEC
		)
		e._refresh_status_modulate()
		return
	var kb_px: float = (
		StageBalance.M01_BELL_KB_ELITE_PX
		if e.enemy_data.tier == EnemyData.Tier.ELITE
		else StageBalance.M01_BELL_KB_NORMAL_PX
	)
	var stun_sec: float = (
		StageBalance.M01_BELL_STUN_ELITE_SEC
		if e.enemy_data.tier == EnemyData.Tier.ELITE
		else StageBalance.M01_BELL_STUN_NORMAL_SEC
	)
	e._knockback_vel = away_dir * (kb_px * 3.4)
	e.status_table.put_slot(
		&"stun",
		&"marrow_stun",
		&"shrine_bell",
		1.0,
		stun_sec,
		&"",
		1,
		-1.0,
		0.0,
		StatusRegistry.FLAG_BREAKS_FRONT_GUARD | StatusRegistry.FLAG_IMMOBILIZE
	)
	e._cast_timer = maxf(e._cast_timer, stun_sec + 0.35)
	e.hide_telegraph()
	if e._behavior != null:
		e._behavior.on_stun_applied()
	e._trigger_local_flash(Vector2(0.5, 0.5), Vector3(0.76, 0.98, 1.0), 0.18)
	e._refresh_status_modulate()


static func perform_cast(
	e: EnemyBase,
	dir_to_player: Vector2,
	has_high_los: bool = true
) -> void:
	var cd_scale: float = (
		MonsterBalance.MIDNIGHT_ENRAGED_CAST_CD_MULT if e.is_enraged else 1.0
	)
	if e.enemy_data.tier == EnemyData.Tier.BOSS:
		perform_boss_cast(e, dir_to_player, cd_scale)
		return
	var origin: Vector2 = e._cast_anchor.global_position
	var eff_cast_dmg: float = e.enemy_data.contact_damage * e.dmg_scale
	if e.enemy_data.trait_thorny_sigil and e.target_player != null:
		e.cast_sigil_requested.emit(
			e.target_player.global_position,
			MonsterBalance.SIGIL_RADIUS_PX,
			eff_cast_dmg * MonsterBalance.SIGIL_DMG_MULT
		)
	if e.enemy_data.trait_ranged_caster:
		if (
			not has_high_los
			and e._no_los_timer >= StageBalance.RANGED_NO_LOS_REPOSITION_SEC
			and e.enemy_data.tier != EnemyData.Tier.MINI_BOSS
		):
			e._cast_timer = 0.35
			return
		e._cast_timer = e.enemy_data.cast_interval * cd_scale
		var count: int = (
			MonsterBalance.ELITE_ORB_COUNT if e.enemy_data.tier >= EnemyData.Tier.ELITE else 1
		)
		var spread: float = MonsterBalance.ELITE_ORB_SPREAD_RAD
		for i: int in range(count):
			var offset_ang: float = (float(i) - float(count - 1) * 0.5) * spread
			var shot_dir: Vector2 = dir_to_player.rotated(offset_ang)
			e.cast_orb_requested.emit(
				origin, shot_dir, MonsterBalance.ELITE_ORB_SPEED, eff_cast_dmg,
				e.enemy_data.orb_cuttable
			)
	else:
		e._cast_timer = e.enemy_data.cast_interval * cd_scale


static func perform_boss_cast(
	e: EnemyBase,
	dir_to_player: Vector2,
	cd_scale: float
) -> void:
	var origin: Vector2 = e._cast_anchor.global_position
	var eff_boss_dmg: float = e.enemy_data.contact_damage * e.dmg_scale
	if e.boss_phase == 1:
		e._cast_timer = MonsterBalance.BOSS_P1_CAST_CD_SEC * cd_scale
		var n1: int = MonsterBalance.BOSS_P1_ORB_COUNT
		for i: int in range(n1):
			var ang: float = (float(i) - float(n1 - 1) * 0.5) * 0.24
			e.cast_orb_requested.emit(
				origin, dir_to_player.rotated(ang), MonsterBalance.BOSS_P1_ORB_SPEED,
				eff_boss_dmg, i % 2 == 0
			)
	elif e.boss_phase == 2:
		e._cast_timer = MonsterBalance.BOSS_P2_CAST_CD_SEC * cd_scale
		if e.target_player != null:
			var ns2: int = MonsterBalance.BOSS_P2_SIGIL_COUNT
			for k: int in range(ns2):
				var offset: Vector2 = Vector2.RIGHT.rotated(float(k) * TAU / float(ns2)) * 95.0
				e.cast_sigil_requested.emit(
					e.target_player.global_position + offset,
					MonsterBalance.BOSS_P2_SIGIL_RADIUS_PX,
					eff_boss_dmg * MonsterBalance.BOSS_P2_SIGIL_DMG_MULT
				)
		var n2: int = MonsterBalance.BOSS_P2_ORB_COUNT
		for i: int in range(n2):
			var ang: float = (float(i) - float(n2 - 1) * 0.5) * 0.30
			e.cast_orb_requested.emit(
				origin, dir_to_player.rotated(ang), MonsterBalance.BOSS_P2_ORB_SPEED,
				eff_boss_dmg, false
			)
	else:
		e._cast_timer = MonsterBalance.BOSS_P3_CAST_CD_SEC * cd_scale
		var n3: int = MonsterBalance.BOSS_P3_ORB_COUNT
		for i: int in range(n3):
			var ang: float = float(i) * TAU / float(n3) + e._sim_elapsed_sec * 2.0
			e.cast_orb_requested.emit(
				origin, Vector2.RIGHT.rotated(ang), MonsterBalance.BOSS_P3_ORB_SPEED,
				eff_boss_dmg * MonsterBalance.BOSS_P3_ORB_DMG_MULT, i % 2 == 0
			)
		if e.target_player != null:
			e.cast_sigil_requested.emit(
				e.target_player.global_position,
				MonsterBalance.BOSS_P3_SIGIL_RADIUS_PX,
				eff_boss_dmg * MonsterBalance.BOSS_P3_SIGIL_DMG_MULT
			)


static func update_hit_contact_and_uv(e: EnemyBase, hit_source_pos: Vector2) -> Vector2:
	var torso: Vector2 = e.get_torso_global_position()
	var to_src: Vector2 = hit_source_pos - torso
	var len_sq: float = to_src.length_squared()
	if len_sq > 1.0:
		var len_d: float = sqrt(len_sq)
		var dir_to_src: Vector2 = to_src / len_d
		e._last_hit_dir = -dir_to_src
		var surf_r: float = e.enemy_data.hurtbox_radius * 0.82 if e.enemy_data != null else 16.0
		e._last_hit_contact_pos = torso + dir_to_src * minf(len_d, surf_r)
	else:
		e._last_hit_dir = Vector2(e.facing_sign, 0.0)
		e._last_hit_contact_pos = torso
	if e._uses_horde_shader and (
		e.enemy_data == null
		or (e.enemy_data.tier == EnemyData.Tier.NORMAL and e.enemy_data.enemy_id != &"training_dummy")
	):
		var dx_f: float = (
			(e._last_hit_contact_pos.x - e.global_position.x)
			* (-1.0 if e._sprite.flip_h else 1.0)
		)
		return Vector2(0.26 if dx_f < -5.0 else (0.74 if dx_f > 5.0 else 0.50), 0.46)
	var tex_size: Vector2 = (
		e._sprite.texture.get_size() if e._sprite.texture != null else Vector2(64.0, 64.0)
	)
	var local_off: Vector2 = e._last_hit_contact_pos - (e.global_position + e._sprite.position)
	var x_flip: float = -1.0 if e._sprite.flip_h else 1.0
	var u: float = clampf(0.5 + (local_off.x * x_flip) / maxf(tex_size.x, 1.0), 0.16, 0.84)
	var v: float = clampf(0.5 + local_off.y / maxf(tex_size.y, 1.0), 0.18, 0.82)
	return Vector2(u, v)


static func trigger_local_flash(
	e: EnemyBase,
	hit_uv: Vector2,
	color_rgb: Vector3,
	duration: float
) -> void:
	e._flash_duration = maxf(duration, 0.05)
	e._flash_timer = e._flash_duration
	if e._uses_horde_shader:
		e._horde_hit_side = 0 if hit_uv.x < 0.40 else (2 if hit_uv.x > 0.60 else 1)
		e._horde_hit_band = 1 if hit_uv.y < 0.36 else (2 if hit_uv.y > 0.62 else 0)
		e._horde_flash_crimson = false
		if color_rgb.x > 0.85 and color_rgb.y < 0.55 and color_rgb.z < 0.55:
			e._horde_flash_crimson = true
			e._horde_flash_kind = 0
		elif color_rgb.z < 0.65 and color_rgb.y > 0.88:
			e._horde_flash_kind = 1
		elif color_rgb.z > 0.95 and color_rgb.x < 0.85:
			e._horde_flash_kind = 2
		elif color_rgb.z < 0.60 and color_rgb.y >= 0.55:
			e._horde_flash_kind = 3
		else:
			e._horde_flash_kind = 0
		e._sync_horde_packed_color(
			1.0, e.get_surface_fx_strength(), int(e.get_surface_fx_mode())
		)
		return
	var radius: float = 0.42
	if e.enemy_data != null:
		if e.enemy_data.tier == EnemyData.Tier.BOSS or e.enemy_data.tier == EnemyData.Tier.MINI_BOSS:
			radius = 0.28
		elif e.enemy_data.tier == EnemyData.Tier.ELITE:
			radius = 0.34
	e._sprite.set_instance_shader_parameter(&"hit_uv", hit_uv)
	e._sprite.set_instance_shader_parameter(&"hit_radius", radius)
	e._sprite.set_instance_shader_parameter(&"hit_color", color_rgb)
	e._sprite.set_instance_shader_parameter(&"hit_flash", 1.0)
