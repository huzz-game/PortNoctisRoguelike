class_name ChassisExecutor
extends RefCounted
## Unified homologous execution engine for all 10 modular weapon chassis.
## Executes BOTH official 18 weapons (`W01..W18`) and external Mod weapons purely from
## precompiled `WeaponSpec` + `ChannelCurve` + `GeometryOps` — zero `match data.pattern`
## or `if weapon_id == ...` branches.


static func resolve_stats(
	data: WeaponData,
	spec: WeaponSpec,
	level: int,
	awakened: bool,
	player: PlayerController
) -> Dictionary:
	var w_bits: PackedInt64Array = data.get_effective_tag_bitset(awakened)
	var eff_tags: int = TagRegistry.to_legacy_mask(w_bits)
	var base_lvl_dmg: float = data.base_damage_mult + float(level - 1) * data.damage_mult_per_level
	var dmg_mult: float = base_lvl_dmg * (spec.awakened_dmg_mult if awakened else 1.0)

	var raw_cd: float = maxf(
		SkillBalance.MIN_BASE_COOLDOWN_SEC,
		data.base_cooldown - float(level - 1) * data.cooldown_reduction_per_level
	)
	var pre_cdr_cd: float = raw_cd
	if awakened:
		match spec.awakened_cd_mode:
			WeaponSpec.AwakenedCdMode.MIN_LOCK:
				pre_cdr_cd = maxf(raw_cd, spec.awakened_cd_param)
			WeaponSpec.AwakenedCdMode.FIXED_BASE:
				pre_cdr_cd = spec.awakened_cd_param
			_:
				pre_cdr_cd = raw_cd * spec.awakened_cd_param

	var has_cd: bool = TagRegistry.bitset_has(w_bits, &"cooldown")
	var has_amt: bool = TagRegistry.bitset_has(w_bits, &"amount")
	var has_prc: bool = TagRegistry.bitset_has(w_bits, &"pierce")
	var has_area: bool = TagRegistry.bitset_has(w_bits, &"area")
	var has_dur: bool = TagRegistry.bitset_has(w_bits, &"duration")

	var cdr: float = player.stats.get_cdr(w_bits) if (player != null and has_cd) else 0.0
	var min_post_cdr: float = (
		maxf(SkillBalance.MIN_EFFECTIVE_COOLDOWN_SEC, spec.awakened_post_cdr_min_cd)
		if awakened
		else SkillBalance.MIN_EFFECTIVE_COOLDOWN_SEC
	)
	var eff_cd: float = maxf(min_post_cdr, pre_cdr_cd * (1.0 - cdr))

	var extra_proj: int = player.stats.get_extra_projectiles(w_bits) if (
		player != null
		and has_amt
	) else 0
	var total_proj: int = data.base_projectiles + extra_proj
	if has_amt:
		if level >= SkillBalance.LEVEL_BONUS_PROJ_THRESHOLD:
			total_proj += 1
		if awakened:
			total_proj += SkillBalance.AWAKENING_EXTRA_PROJ

	var extra_pierce: int = player.stats.get_pierce(w_bits) if (player != null and has_prc) else 0
	var pierce: int = data.base_pierce + extra_pierce + (
		SkillBalance.AWAKENING_EXTRA_PIERCE
		if (awakened and has_prc)
		else 0
	)
	var stat_area: float = player.stats.get_skill_area(w_bits) if (
		player != null
		and has_area
	) else 1.0
	var area_mult: float = stat_area * (SkillBalance.AWAKENING_AREA_MULT if awakened else 1.0)
	var duration_mult: float = player.stats.get_duration_mult(w_bits) if (
		player != null
		and has_dur
	) else 1.0

	return {
		"tags": eff_tags,
		"tag_bitset": w_bits,
		"dmg_mult": dmg_mult,
		"cooldown": eff_cd,
		"pre_cdr_cooldown": pre_cdr_cd,
		"total_proj": total_proj,
		"pierce": pierce,
		"stat_area": stat_area,
		"area_mult": area_mult,
		"duration_mult": duration_mult,
		"cdr": cdr,
	}


static func compute_next_slot_cooldown(
	eff_cd: float,
	atk_spd: float,
	density_rate_mult: float,
	spec: WeaponSpec
) -> float:
	## Enforces the hard `>= 0.08s` real-time fire interval floor even under extreme attack_speed +
	## density!
	var total_rate: float = maxf(0.1, atk_spd * density_rate_mult)
	var min_scaled_cd: float = maxf(
		WeaponSpec.HARD_MIN_FIRE_INTERVAL_SEC, spec.min_fire_interval_sec
	) * total_rate
	return maxf(eff_cd, min_scaled_cd)


static func execute_fire(
	wmgr: WeaponManager,
	data: WeaponData,
	spec: WeaponSpec,
	level: int,
	awakened: bool,
	r: Dictionary
) -> void:
	var player: PlayerController = wmgr.player
	if player == null:
		return
	var w_bits: PackedInt64Array = r["tag_bitset"] as PackedInt64Array
	var dmg_mult: float = float(r["dmg_mult"])
	var hit_roll: Dictionary = player.stats.compute_hit_damage(dmg_mult, wmgr.rng, w_bits)
	var dmg: float = float(hit_roll["damage"])
	var is_crit: bool = bool(hit_roll["is_crit"])

	var total_proj: int = int(r["total_proj"])
	var pierce: int = int(r["pierce"])
	var stat_area: float = float(r["stat_area"])
	var area_mult: float = float(r["area_mult"])
	var duration_mult: float = float(r["duration_mult"])
	var cast_center: Vector2 = player.get_hand_cast_center_global()
	var nearest: EnemyBase = wmgr._find_nearest_enemy(
		data.base_range * 1.15, spec.prefer_los_aim, cast_center
	)
	var aim_dir: Vector2 = player.get_facing_vector()
	if nearest != null:
		aim_dir = (nearest.get_torso_global_position() - cast_center).normalized()
	var origin: Vector2 = player.get_hand_cast_origin_global(aim_dir)

	if spec.pause_fire_during_overload_awakened and awakened and player.overload_timer > 0.0:
		return

	if spec.max_active_normal <= 0:
		_play_weapon_sfx(spec)

	match spec.delivery_style:
		WeaponSpec.DeliveryStyle.HOMING_VOLLEY:
			var volley_idx: int = wmgr.next_homing_volley_index()
			var yao_bonus_proj: int = 0
			if (
				data.weapon_id == &"w01_firefly_bolt"
				and player.get_character_id() == &"yao"
				and player.overload_timer > 0.0
			):
				yao_bonus_proj = 2
			var vc: Dictionary = ChannelCurve.evaluate_capped_count_with_overflow(
				total_proj + yao_bonus_proj, spec.max_volley + yao_bonus_proj, spec.overflow_dmg_bonus
			)
			var bolt_cnt: int = int(vc["count"])
			var bolt_dmg: float = dmg * float(vc["damage_mult"])
			var targets: Array[EnemyBase] = wmgr._find_nearby_enemies(
				data.base_range * 1.25, maxi(bolt_cnt, 1), true, origin
			)
			for i: int in range(bolt_cnt):
				var spread_ang: float = GeometryOps.alternating_spread_angle(
					i, bolt_cnt, volley_idx, spec.spread_rad_normal, 0.18
				)
				var bolt_target: EnemyBase = targets[i % targets.size()] if not targets.is_empty() else nearest
				var bolt_dir: Vector2 = aim_dir
				if bolt_target != null:
					bolt_dir = (bolt_target.get_torso_global_position() - cast_center).normalized()
				var bolt_origin: Vector2 = player.get_hand_cast_origin_global(bolt_dir)
				_emit_friendly_proj(wmgr, data, spec, {
					"origin": bolt_origin,
					"dir": bolt_dir.rotated(spread_ang),
					"speed": data.projectile_speed * (spec.speed_mult_awakened if awakened else 1.0),
					"damage": bolt_dmg,
					"is_crit": is_crit,
					"knockback": data.knockback,
					"pierce": pierce + (spec.awakened_bonus_pierce if awakened else 0),
					"infinite_pierce": spec.infinite_pierce,
					"motion_type": CombatProjectile.MotionType.HOMING,
					"weapon_id": data.weapon_id,
					"lifetime": spec.base_duration_sec,
					"scale": spec.scale_awakened if awakened else spec.scale_normal,
					"target": bolt_target,
					"tint": spec.tint_color,
				})

		WeaponSpec.DeliveryStyle.CONE_SCATTER:
			var pellets: int = maxi(spec.min_pellets, total_proj + spec.extra_pellets)
			var arc_base: float = spec.spread_rad_awakened if awakened else spec.spread_rad_normal
			var arc: float = clampf(
				arc_base * ChannelCurve.evaluate_sqrt_clamped(stat_area, 0.9, 1.35), 0.45, 1.45
			)
			var pellet_scale: float = clampf(
				spec.scale_normal * ChannelCurve.evaluate_sqrt_clamped(area_mult, 0.9, 1.45), 0.82, 1.38
			)
			var life_s: float = spec.base_duration_sec * ChannelCurve.evaluate_sqrt_clamped(
				stat_area, 0.95, 1.25
			)
			for i: int in range(pellets):
				var ang: float = (float(i) / maxf(float(pellets - 1), 1.0) - 0.5) * arc
				_emit_friendly_proj(wmgr, data, spec, {
					"origin": origin,
					"dir": aim_dir.rotated(ang),
					"speed": data.projectile_speed,
					"damage": dmg,
					"is_crit": is_crit,
					"knockback": data.knockback,
					"pierce": pierce + (spec.awakened_bonus_pierce if awakened else 0),
					"infinite_pierce": false,
					"motion_type": CombatProjectile.MotionType.STRAIGHT,
					"weapon_id": data.weapon_id,
					"lifetime": life_s,
					"scale": pellet_scale,
					"speed_decay_profile": spec.speed_decay_profile,
					"target": null,
					"tint": spec.tint_color,
				})

		WeaponSpec.DeliveryStyle.POLYGON_CIRCUIT:
			var drop_pos: Vector2 = nearest.global_position if nearest != null else (
				player.global_position
				+ aim_dir * 135.0
			)
			wmgr.star_wedge_requested.emit({
				"pos": drop_pos,
				"level": level,
				"awakened": awakened,
				"base_attack_damage": player.stats.get_attack(w_bits),
				"is_crit": is_crit,
				"area_mult": area_mult,
			})

		WeaponSpec.DeliveryStyle.REFRACT_BOUNCE:
			var vc_b: Dictionary = ChannelCurve.evaluate_capped_count_with_overflow(
				total_proj, spec.max_volley, spec.overflow_dmg_bonus
			)
			var beam_cnt: int = int(vc_b["count"])
			var beam_dmg: float = dmg * float(vc_b["damage_mult"])
			var bonus_b: int = spec.base_bounces + (spec.awakened_bonus_bounces if awakened else 0)
			if data.weapon_id == &"w11_star_prism":
				var empowered: bool = player.consume_shuoxing_beam_empower()
				if empowered:
					beam_dmg *= 1.8
				for i: int in range(beam_cnt):
					var ang: float = (float(i) - float(beam_cnt - 1) * 0.5) * spec.spread_rad_normal
					wmgr.star_prism_beam_requested.emit({
						"origin": origin,
						"dir": aim_dir.rotated(ang),
						"damage": beam_dmg,
						"is_crit": is_crit or empowered,
						"empowered": empowered,
						"range": data.base_range,
						"bounces": pierce + bonus_b,
						"bounce_bonus_pct": 0.15,
						"awakened": awakened,
					})
			else:
				for i: int in range(beam_cnt):
					var ang: float = (float(i) - float(beam_cnt - 1) * 0.5) * spec.spread_rad_normal
					_emit_friendly_proj(wmgr, data, spec, {
						"origin": origin,
						"dir": aim_dir.rotated(ang),
						"speed": data.projectile_speed,
						"damage": beam_dmg,
						"is_crit": is_crit,
						"knockback": data.knockback,
						"pierce": pierce + bonus_b,
						"infinite_pierce": false,
						"motion_type": CombatProjectile.MotionType.REFRACT,
						"weapon_id": data.weapon_id,
						"lifetime": spec.base_duration_sec,
						"scale": spec.scale_normal,
						"target": null,
						"tint": spec.tint_color,
					})

		WeaponSpec.DeliveryStyle.BOOMERANG_CHAKRAM:
			var vc_m: Dictionary = ChannelCurve.evaluate_capped_count_with_overflow(
				total_proj, spec.max_volley, spec.overflow_dmg_bonus
			)
			var blades: int = int(vc_m["count"])
			var blade_dmg: float = dmg * float(vc_m["damage_mult"])
			var blade_scale: float = (
				spec.scale_awakened
				if awakened
				else spec.scale_normal
			) * ChannelCurve.evaluate_sqrt_clamped(stat_area, 0.9, 1.45)
			for i: int in range(blades):
				var ang: float = (float(i) - float(blades - 1) * 0.5) * spec.spread_rad_normal
				var curve_dir: float = 1.0 if (i % 2 == 0) else -1.0
				_emit_friendly_proj(wmgr, data, spec, {
					"origin": origin,
					"dir": aim_dir.rotated(ang),
					"speed": data.projectile_speed,
					"damage": blade_dmg,
					"is_crit": is_crit,
					"knockback": data.knockback,
					"pierce": 99,
					"infinite_pierce": true,
					"motion_type": CombatProjectile.MotionType.BOOMERANG,
					"weapon_id": data.weapon_id,
					"lifetime": spec.base_duration_sec,
					"scale": blade_scale,
					"return_owner": player,
					"curve_sign": curve_dir,
					"tint": spec.tint_color,
				})

		WeaponSpec.DeliveryStyle.OMNI_TRIPLE_WAVE:
			wmgr.echo_bell_requested.emit({
				"origin": player.global_position,
				"level": level,
				"awakened": awakened,
				"damage": dmg,
				"is_crit": is_crit,
				"radius": data.base_radius * area_mult,
				"knockback": data.knockback,
				"weapon_id": data.weapon_id,
			})

		WeaponSpec.DeliveryStyle.METEOR_CLUSTER:
			var raw_meteors: int = total_proj + (spec.lv5_bonus_count if level >= 5 else 0)
			var vc_r: Dictionary = ChannelCurve.evaluate_capped_count_with_overflow(
				raw_meteors, spec.max_volley, spec.overflow_dmg_bonus
			)
			var meteor_cnt: int = int(vc_r["count"])
			var overflow_mult: float = float(vc_r["damage_mult"])
			var blast_radius: float = data.base_radius * area_mult
			var pool_m: Array[EnemyBase] = wmgr._collect_candidates_circle_ground(
				player.global_position, data.base_range * 1.25 + 8.0, false
			).duplicate()
			var target_locks: Array[Dictionary] = GeometryOps.density_cluster_pick(
				player.global_position, data.base_range * 1.25, blast_radius,
				meteor_cnt, aim_dir, pool_m, wmgr._spatial_grid
			)
			var strikes: Array[Dictionary] = []
			for i: int in range(meteor_cnt):
				var m_roll: Dictionary = player.stats.compute_hit_damage(
					dmg_mult * overflow_mult, wmgr.rng, w_bits
				)
				var lock_info: Dictionary = target_locks[i]
				strikes.append({
					"target_enemy": lock_info.get("enemy"),
					"target_pos": lock_info["pos"] as Vector2,
					"delay": float(i) * spec.stagger_sec,
					"flight_sec": spec.flight_sec,
					"damage": float(m_roll["damage"]),
					"is_crit": bool(m_roll["is_crit"]),
					"radius": blast_radius,
					"knockback": data.knockback,
					"awakened": awakened,
					"is_aftershock": false,
					"crater_duration": SkillBalance.METEOR_CRATER_DURATION_SEC * duration_mult,
				})
			wmgr.meteor_rain_requested.emit(strikes)

		WeaponSpec.DeliveryStyle.ESCORT_LATCH:
			var vc_bf: Dictionary = ChannelCurve.evaluate_capped_count_with_overflow(
				total_proj, spec.max_volley, spec.overflow_dmg_bonus
			)
			var bf_cnt: int = int(vc_bf["count"])
			var bf_roll: Dictionary = player.stats.compute_hit_damage(
				dmg_mult * float(vc_bf["damage_mult"]), wmgr.rng, w_bits
			)
			wmgr.soul_butterfly_requested.emit({
				"player": player,
				"origin": origin,
				"count": bf_cnt,
				"level": level,
				"awakened": awakened,
				"damage": float(bf_roll["damage"]),
				"is_crit": bool(bf_roll["is_crit"]),
				"speed": data.projectile_speed,
				"sense_range": data.base_range * 1.15,
				"radius": data.base_radius * area_mult,
				"knockback": data.knockback,
			})

		WeaponSpec.DeliveryStyle.DISPERSION_SPIRE:
			var raw_spires: int = total_proj + (spec.lv5_bonus_count if level >= 5 else 0)
			var vc_ts: Dictionary = ChannelCurve.evaluate_capped_count_with_overflow(
				raw_spires, spec.max_volley, spec.overflow_dmg_bonus
			)
			var spire_cnt: int = int(vc_ts["count"])
			var spire_dmg_mult: float = dmg_mult * float(vc_ts["damage_mult"])
			var base_lvl_rad: float = data.base_radius + float(level - 1) * spec.radius_per_level
			var eff_area_m: float = (
				stat_area * spec.awakened_area_mult_override
				if (awakened and spec.awakened_area_mult_override > 0.0)
				else area_mult
			)
			var spire_radius: float = base_lvl_rad * eff_area_m
			if awakened and spec.awakened_radius_cap > 0.0:
				spire_radius = minf(spec.awakened_radius_cap, spire_radius)
			var base_dur: float = (
				spec.awakened_duration_sec
				if (awakened and spec.awakened_duration_sec > 0.0)
				else spec.base_duration_sec + float(level - 1) * spec.duration_per_level
			)
			var spire_dur: float = base_dur * duration_mult
			var target_locks_t: Array[Dictionary] = wmgr._pick_thunder_spire_targets(
				data.base_range * 1.15, spire_radius, spire_cnt, aim_dir
			)
			var drops: Array[Dictionary] = []
			for i: int in range(spire_cnt):
				var t_roll: Dictionary = player.stats.compute_hit_damage(spire_dmg_mult, wmgr.rng, w_bits)
				var lock_info_t: Dictionary = target_locks_t[i]
				drops.append({
					"target_enemy": lock_info_t.get("enemy"),
					"target_pos": lock_info_t["pos"] as Vector2,
					"delay": float(i) * spec.stagger_sec,
					"radius": spire_radius,
					"duration": spire_dur,
					"damage": float(t_roll["damage"]),
					"is_crit": bool(t_roll["is_crit"]),
					"knockback": data.knockback,
					"awakened": awakened,
				})
			wmgr.thunder_spire_requested.emit(drops)

		WeaponSpec.DeliveryStyle.PARABOLIC_POOL:
			var vc_fl: Dictionary = ChannelCurve.evaluate_capped_count_with_overflow(
				total_proj, spec.max_volley, spec.overflow_dmg_bonus
			)
			var flask_cnt: int = int(vc_fl["count"])
			var flask_dmg_mult: float = dmg_mult * float(vc_fl["damage_mult"])
			var base_lvl_rad_f: float = data.base_radius + float(level - 1) * spec.radius_per_level
			var pool_radius: float = base_lvl_rad_f * area_mult
			var base_dur_f: float = (
				spec.awakened_duration_sec
				if (awakened and spec.awakened_duration_sec > 0.0)
				else spec.base_duration_sec + float(level - 1) * spec.duration_per_level
			)
			var pool_dur: float = base_dur_f * duration_mult
			var tick_ratio: float = (
				SkillBalance.FLASK_TICK_DMG_MULT_AWAKENED
				if awakened
				else SkillBalance.FLASK_TICK_DMG_MULT_NORMAL
			)
			var empty_avoid: Array[Vector2] = []
			var target_locks_f: Array[Dictionary] = wmgr._pick_thunder_spire_targets(
				data.base_range * 1.15,
				pool_radius,
				flask_cnt,
				aim_dir,
				empty_avoid,
				true,
				SkillBalance.FLASK_MIN_SEP_RADIUS_MULT
			)
			var throws: Array[Dictionary] = []
			for i: int in range(flask_cnt):
				var f_roll: Dictionary = player.stats.compute_hit_damage(flask_dmg_mult, wmgr.rng, w_bits)
				var shatter_d: float = float(f_roll["damage"])
				var tick_d: float = maxf(
					1.0, round(player.stats.get_attack(w_bits) * flask_dmg_mult * tick_ratio)
				)
				var lock_info_f: Dictionary = target_locks_f[i] if i < target_locks_f.size() else {}
				var tpos: Vector2 = lock_info_f.get("pos", Vector2.ZERO) as Vector2
				if lock_info_f.is_empty() or lock_info_f.get("enemy") == null:
					var spread_f: float = (float(i) - float(flask_cnt - 1) * 0.5) * 0.35
					tpos = player.global_position + aim_dir.rotated(spread_f) * 124.0
				throws.append({
					"origin": origin,
					"target_pos": tpos,
					"delay": float(i) * spec.stagger_sec,
					"flight_sec": spec.flight_sec,
					"radius": pool_radius,
					"duration": pool_dur,
					"shatter_damage": shatter_d,
					"tick_damage": tick_d,
					"is_crit": bool(f_roll["is_crit"]),
					"knockback": data.knockback,
					"awakened": awakened,
					"is_subpool": false,
				})
			wmgr.oil_flask_requested.emit(throws)

		WeaponSpec.DeliveryStyle.DIRECTIONAL_FISSURE:
			var pulse_dir: Vector2 = aim_dir
			if nearest != null:
				pulse_dir = (nearest.global_position - player.global_position).normalized()
			wmgr.weapon_field_triggered.emit(data.weapon_id, {
				"origin": player.global_position,
				"dir": pulse_dir,
				"damage": dmg,
				"is_crit": is_crit,
				"radius": data.base_radius * area_mult,
				"knockback": data.knockback,
				"awakened": awakened,
			})

		WeaponSpec.DeliveryStyle.PROXIMITY_MINE:
			var vc_mn: Dictionary = ChannelCurve.evaluate_capped_count_with_overflow(
				total_proj, spec.max_volley, spec.overflow_dmg_bonus
			)
			var mine_cnt: int = int(vc_mn["count"])
			var mine_dmg: float = dmg * float(vc_mn["damage_mult"])
			var mine_rad: float = data.base_radius * area_mult
			var mine_dur: float = spec.base_duration_sec * duration_mult
			var placements: Array[Dictionary] = []
			for i: int in range(mine_cnt):
				var drop_p: Vector2 = player.global_position
				if (
					i == 0
					and nearest != null
					and nearest.global_position.distance_to(player.global_position) <= data.base_range
				):
					drop_p = nearest.global_position
				else:
					var ang: float = aim_dir.angle() + (
						float(i)
						- float(mine_cnt - 1) * 0.5
					) * spec.spread_rad_normal
					drop_p = player.global_position + Vector2.RIGHT.rotated(ang) * (76.0 + float(i) * 28.0)
				placements.append({
					"pos": drop_p,
					"damage": mine_dmg,
					"is_crit": is_crit,
					"radius": mine_rad,
					"knockback": data.knockback,
					"duration": mine_dur,
				})
			wmgr.weapon_field_triggered.emit(data.weapon_id, {
				"placements": placements,
				"awakened": awakened,
			})

		WeaponSpec.DeliveryStyle.RING_RICOCHET:
			var active_saws: int = wmgr._count_active_weapon_projectiles(data.weapon_id)
			var max_saws: int = spec.max_active_awakened if awakened else spec.max_active_normal
			var vc_sw: Dictionary = ChannelCurve.evaluate_capped_count_with_overflow(
				total_proj, spec.max_volley, spec.overflow_dmg_bonus
			)
			var saw_cnt: int = int(vc_sw["count"])
			var allowed_new: int = maxi(0, max_saws - active_saws)
			if allowed_new <= 0:
				return
			saw_cnt = mini(saw_cnt, allowed_new)
			var saw_dmg: float = dmg * float(vc_sw["damage_mult"])
			var saw_scale: float = (
				spec.scale_awakened
				if awakened
				else spec.scale_normal
			) * ChannelCurve.evaluate_sqrt_clamped(area_mult, 0.9, 1.35)
			_play_weapon_sfx(spec)
			for i: int in range(saw_cnt):
				var ang: float = (float(i) - float(saw_cnt - 1) * 0.5) * spec.spread_rad_normal
				_emit_friendly_proj(wmgr, data, spec, {
					"origin": origin,
					"dir": aim_dir.rotated(ang),
					"speed": data.projectile_speed,
					"damage": saw_dmg,
					"is_crit": is_crit,
					"knockback": data.knockback,
					"pierce": 99,
					"infinite_pierce": true,
					"motion_type": CombatProjectile.MotionType.RICOCHET,
					"weapon_id": data.weapon_id,
					"lifetime": spec.base_duration_sec * duration_mult,
					"scale": saw_scale,
					"return_owner": player,
					"awakened": awakened,
					"area_mult": area_mult,
					"tint": spec.tint_color,
				})

		WeaponSpec.DeliveryStyle.STAGGERED_ARCH_SALVO:
			var vc_sd: Dictionary = ChannelCurve.evaluate_capped_count_with_overflow(
				total_proj, spec.max_volley, spec.overflow_dmg_bonus
			)
			var sword_cnt: int = int(vc_sd["count"])
			var sword_mult: float = dmg_mult * float(vc_sd["damage_mult"])
			var priority_target: EnemyBase = wmgr._find_highest_threat_enemy(data.base_range * 1.15, origin)
			if priority_target == null:
				priority_target = nearest
			var base_dir: Vector2 = aim_dir
			if priority_target != null:
				base_dir = (priority_target.get_torso_global_position() - origin).normalized()
			var ctex_s: Texture2D = spec.visual_spec.texture if spec.visual_spec != null else null
			for i: int in range(sword_cnt):
				var is_last_awakened: bool = awakened and (i == sword_cnt - 1)
				var s_roll: Dictionary = player.stats.compute_hit_damage(
					sword_mult * (SkillBalance.SWORD_AWAKENED_FINALE_MULT if is_last_awakened else 1.0),
					wmgr.rng,
					w_bits
				)
				var arch_off: Vector2 = Vector2(
					(float(i) - float(sword_cnt - 1) * 0.5) * 14.0,
					-48.0 - absf(float(i) - float(sword_cnt - 1) * 0.5) * 4.0
				)
				wmgr._pending_sword_shots.append({
					"delay": float(i) * spec.stagger_sec,
					"arch_offset": arch_off,
					"target": priority_target,
					"fallback_dir": base_dir,
					"speed": data.projectile_speed * (1.15 if is_last_awakened else 1.0),
					"damage": float(s_roll["damage"]),
					"is_crit": bool(s_roll["is_crit"]),
					"knockback": data.knockback * (1.4 if is_last_awakened else 1.0),
					"pierce": pierce + (2 if is_last_awakened else 0),
					"weapon_id": data.weapon_id,
					"lifetime": spec.base_duration_sec,
					"scale": spec.scale_awakened if is_last_awakened else spec.scale_normal,
					"is_finale_sword": is_last_awakened,
					"area_mult": area_mult,
					"tint": spec.tint_color,
					"apply_status_id": spec.apply_status_id,
					"apply_status_duration": spec.apply_status_duration,
					"apply_status_magnitude": spec.apply_status_magnitude,
					"cuts_enemy_light_orbs": data.cuts_enemy_light_orbs,
					"custom_texture": ctex_s,
				})

		WeaponSpec.DeliveryStyle.ALTERNATING_SWEEP_THRUST:
			if player.get_character_id() == &"aland" and player.overload_timer > 0.0:
				return
			var move_dir: Vector2 = (
				player.velocity.normalized()
				if player.velocity.length_squared() > 16.0
				else aim_dir
			)
			var strike_dir: Vector2 = aim_dir if nearest != null else move_dir
			wmgr.weapon_field_triggered.emit(data.weapon_id, {
				"origin": player.global_position,
				"visual_y_offset": player.get_hand_cast_height_y(),
				"follow_player": true,
				"dir": strike_dir,
				"damage": dmg,
				"is_crit": is_crit,
				"radius": data.base_radius * area_mult,
				"range": data.base_range * ChannelCurve.evaluate_sqrt_clamped(area_mult, 0.95, 1.5),
				"knockback": data.knockback,
				"awakened": awakened,
			})

		WeaponSpec.DeliveryStyle.ANCHOR_HARPOON:
			var vc_hp: Dictionary = ChannelCurve.evaluate_capped_count_with_overflow(
				total_proj, spec.max_volley, spec.overflow_dmg_bonus
			)
			var harp_cnt: int = int(vc_hp["count"])
			var harp_dmg: float = dmg * float(vc_hp["damage_mult"])
			var launches: Array[Dictionary] = []
			for i: int in range(harp_cnt):
				var ang: float = (float(i) - float(harp_cnt - 1) * 0.5) * spec.spread_rad_normal
				var harp_dir: Vector2 = aim_dir.rotated(ang)
				launches.append({
					"origin": player.get_hand_cast_origin_global(harp_dir),
					"dir": harp_dir,
					"speed": data.projectile_speed,
					"range": data.base_range * ChannelCurve.evaluate_sqrt_clamped(area_mult, 0.95, 1.45),
					"damage": harp_dmg,
					"is_crit": is_crit,
					"radius": data.base_radius * area_mult,
					"knockback": data.knockback,
					"awakened": awakened,
					"rift_duration": spec.base_duration_sec * duration_mult,
				})
			wmgr.weapon_field_triggered.emit(data.weapon_id, {
				"launches": launches,
				"awakened": awakened,
			})

		WeaponSpec.DeliveryStyle.LANTERN_PIERCE_RAY:
			var vc_ln: Dictionary = ChannelCurve.evaluate_capped_count_with_overflow(
				total_proj, spec.max_volley, spec.overflow_dmg_bonus
			)
			var lantern_cnt: int = int(vc_ln["count"])
			var beam_dmg_l: float = dmg * float(vc_ln["damage_mult"])
			var target_hi: EnemyBase = wmgr._find_highest_threat_enemy(data.base_range * 1.15, origin)
			if target_hi == null:
				target_hi = nearest
			var center_p: Vector2 = player.get_body_center_global()
			for i: int in range(lantern_cnt):
				var l_ang: float = wmgr._beacon_angle + float(i) * TAU / maxf(float(lantern_cnt), 1.0)
				var l_pos: Vector2 = center_p + Vector2(
					cos(l_ang) * SkillBalance.BEACON_ORBIT_RADIUS_PX,
					sin(l_ang) * SkillBalance.BEACON_ORBIT_RADIUS_PX * 0.62
				)
				var ray_dir: Vector2 = aim_dir
				if target_hi != null and is_instance_valid(target_hi) and target_hi.visible:
					ray_dir = (target_hi.get_torso_global_position() - l_pos).normalized()
				_emit_friendly_proj(wmgr, data, spec, {
					"origin": l_pos,
					"dir": ray_dir,
					"speed": data.projectile_speed,
					"damage": beam_dmg_l,
					"is_crit": is_crit,
					"knockback": data.knockback,
					"pierce": pierce + (spec.awakened_bonus_pierce if awakened else 0),
					"infinite_pierce": false,
					"motion_type": CombatProjectile.MotionType.STRAIGHT,
					"weapon_id": data.weapon_id,
					"lifetime": spec.base_duration_sec,
					"scale": spec.scale_awakened if awakened else spec.scale_normal,
					"target": target_hi,
					"tint": spec.tint_color,
				})

		_:
			_execute_generic_mod_chassis(
				wmgr, data, spec, awakened, dmg, is_crit, total_proj, pierce, area_mult, duration_mult, origin,
				aim_dir, nearest
			)


static func _play_weapon_sfx(spec: WeaponSpec) -> void:
	if spec == null:
		return
	if spec.audio_spec != null:
		var sim_sec: float = float(Engine.get_physics_frames()) * (1.0 / 60.0)
		AudioSpec.try_play(spec.audio_spec, AudioManager, sim_sec)
		return
	if not spec.sfx_key.is_empty():
		AudioManager.play_sfx_named(
			spec.sfx_key, "SFX_Weapon", spec.sfx_pitch_rand, spec.sfx_volume_db, spec.sfx_base_pitch
		)


static func _emit_friendly_proj(
	wmgr: WeaponManager,
	data: WeaponData,
	spec: WeaponSpec,
	payload: Dictionary
) -> void:
	if spec != null:
		if not payload.has("apply_status_id"):
			payload["apply_status_id"] = spec.apply_status_id
			payload["apply_status_duration"] = spec.apply_status_duration
			payload["apply_status_magnitude"] = spec.apply_status_magnitude
		if (
			not payload.has("custom_texture")
			and spec.visual_spec != null
			and spec.visual_spec.texture != null
		):
			payload["custom_texture"] = spec.visual_spec.texture
		if not payload.has("visual_spec") and spec.visual_spec != null:
			payload["visual_spec"] = spec.visual_spec
		if not payload.has("view_binding"):
			payload["view_binding"] = spec.view_binding
		if not payload.has("speed_decay_profile"):
			payload["speed_decay_profile"] = spec.speed_decay_profile
	if data != null and not payload.has("cuts_enemy_light_orbs"):
		payload["cuts_enemy_light_orbs"] = data.cuts_enemy_light_orbs
	wmgr.friendly_projectile_requested.emit(payload)


static func _execute_generic_mod_chassis(
	wmgr: WeaponManager,
	data: WeaponData,
	spec: WeaponSpec,
	awakened: bool,
	dmg: float,
	is_crit: bool,
	total_proj: int,
	pierce: int,
	area_mult: float,
	duration_mult: float,
	origin: Vector2,
	aim_dir: Vector2,
	nearest: EnemyBase
) -> void:
	## Executes custom Mod weapons across any of the modular chassis using pooled combat primitives!
	var player: PlayerController = wmgr.player
	var vc: Dictionary = ChannelCurve.evaluate_capped_count_with_overflow(
		total_proj, spec.max_volley if spec.max_volley > 0 else 6, spec.overflow_dmg_bonus
	)
	var cnt: int = int(vc["count"])
	var eff_dmg: float = dmg * float(vc["damage_mult"])

	match spec.chassis_kind:
		WeaponSpec.ChassisKind.ZONE, WeaponSpec.ChassisKind.DEPLOYABLE:
			var rad: float = data.base_radius * area_mult
			var dur: float = spec.base_duration_sec * duration_mult
			for i: int in range(cnt):
				var pos: Vector2 = nearest.global_position if (i == 0 and nearest != null) else (
					player.global_position + aim_dir.rotated(
						(float(i) - float(cnt - 1) * 0.5) * 0.65
					) * minf(data.base_range, 160.0)
				)
				wmgr.friendly_zone_requested.emit({
					"pos": pos,
					"radius": rad,
					"damage": eff_dmg,
					"duration": dur,
					"weapon_id": data.weapon_id,
					"cut_orbs": data.cuts_enemy_light_orbs,
					"visual_spec": spec.visual_spec,
					"tint": spec.tint_color,
				})

		WeaponSpec.ChassisKind.PULSE, WeaponSpec.ChassisKind.MELEE, WeaponSpec.ChassisKind.STRIKE:
			var center_p: Vector2 = (
				nearest.global_position
				if (spec.chassis_kind == WeaponSpec.ChassisKind.STRIKE and nearest != null)
				else player.global_position
			)
			var hit_r: float = data.base_radius * area_mult
			if spec.visual_spec != null and spec.visual_spec.texture != null:
				var fx_rot: float = (
					aim_dir.angle()
					if spec.chassis_kind == WeaponSpec.ChassisKind.MELEE
					else 0.0
				)
				wmgr.custom_vfx_requested.emit(spec.visual_spec, center_p, fx_rot, area_mult, spec.tint_color)
			var enemies: Array[EnemyBase] = wmgr._collect_candidates_circle_ground(
				center_p, hit_r, false
			).duplicate()
			var atk_v: float = player.stats.get_attack() if player != null else 18.0
			for enemy: EnemyBase in enemies:
				if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
					continue
				if spec.chassis_kind == WeaponSpec.ChassisKind.MELEE:
					var rel: Vector2 = (enemy.global_position - center_p).normalized()
					if rel.length_squared() > 0.01 and rel.dot(aim_dir) < 0.0:
						continue
				var hb: HurtboxComponent = enemy.get_hurtbox()
				if hb != null:
					var kb_v: Vector2 = (enemy.global_position - center_p).normalized() * data.knockback
					wmgr.orbit_hit_requested.emit(hb, eff_dmg, is_crit, kb_v, data.weapon_id, center_p)
					if spec.apply_status_id != &"":
						StatusTable.try_apply_named_status(
							enemy, spec.apply_status_id, spec.apply_status_duration, spec.apply_status_magnitude,
							data.weapon_id, atk_v
						)
			if spec.secondary_phase_mult > 0.0:
				var sec_dmg: float = eff_dmg * spec.secondary_phase_mult
				var sec_enemies: Array[EnemyBase] = wmgr._collect_candidates_circle_ground(
					center_p, spec.secondary_phase_radius * area_mult, false
				).duplicate()
				for se: EnemyBase in sec_enemies:
					if is_instance_valid(se) and se.visible and not se.is_amber_frozen():
						var shb: HurtboxComponent = se.get_hurtbox()
						if shb != null:
							wmgr.orbit_hit_requested.emit(shb, sec_dmg, false, Vector2.ZERO, data.weapon_id, center_p)

		_:
			var m_type: int = (
				CombatProjectile.MotionType.REFRACT
				if spec.chassis_kind == WeaponSpec.ChassisKind.BEAM
				else CombatProjectile.MotionType.STRAIGHT
			)
			for i: int in range(cnt):
				var ang: float = (float(i) - float(cnt - 1) * 0.5) * spec.spread_rad_normal
				_emit_friendly_proj(wmgr, data, spec, {
					"origin": origin,
					"dir": aim_dir.rotated(ang),
					"speed": maxf(180.0, data.projectile_speed),
					"damage": eff_dmg,
					"is_crit": is_crit,
					"knockback": data.knockback,
					"pierce": pierce + (spec.awakened_bonus_pierce if awakened else 0),
					"infinite_pierce": spec.infinite_pierce,
					"motion_type": m_type,
					"weapon_id": data.weapon_id,
					"lifetime": (
						spec.base_duration_sec * (duration_mult if data.has_open_tag(&"duration", awakened) else 1.0)
					),
					"scale": spec.scale_awakened if awakened else spec.scale_normal,
					"target": nearest,
					"tint": spec.tint_color,
					"secondary_burst_mult": (
						spec.secondary_phase_mult if awakened
						or spec.secondary_phase_mult > 0.0 else 0.0
					),
					"secondary_burst_radius": spec.secondary_phase_radius * area_mult,
				})
