class_name RunBranchOps
extends RefCounted
## Live Branch Region Environmental Mechanics (kept clean for future 1.0+ planned branch routes).
## All 10 hollow MiniVaultHost rooms & _mv_* touch stubs were removed in Overhaul V2.1.

var _tick_accum: float = 0.0
var _boss_counter_cd: float = 0.0
var _last_salt_ebb: int = -1
var _proj_mirror_states: Dictionary = {}


func init_for_run(_region_id: String, _run_seed: int) -> void:
	_tick_accum = 0.0
	_boss_counter_cd = 0.0
	_last_salt_ebb = -1
	_proj_mirror_states.clear()


func step_branch_combat(
	delta: float,
	stage: BranchRegionBase,
	player: PlayerController,
	enemies: Array[EnemyBase],
	projectiles: Array[CombatProjectile],
	now_sec: float,
) -> Dictionary:
	if stage == null or player == null:
		return {}
	var ev: Dictionary = stage.step_branch_mechanics(delta)
	_tick_accum += delta
	_boss_counter_cd = maxf(0.0, _boss_counter_cd - delta)
	var mech: StringName = stage.branch_mechanic_id
	var player_pos: Vector2 = player.global_position
	var do_periodic: bool = _tick_accum >= 0.50
	if do_periodic:
		_tick_accum = 0.0

	match mech:
		&"r1b_salt_tide":
			var is_ebb: bool = bool(ev.get("is_ebb_salt_crystal", true))
			var ebb_i: int = 1 if is_ebb else 0
			if ebb_i != _last_salt_ebb:
				_last_salt_ebb = ebb_i
				player.stats.remove_modifiers_by_source(&"branch_salt_tide")
				var spd_delta: float = 0.25 if is_ebb else -0.15
				player.stats.add_scoped_modifier(
					&"branch_salt_tide", &"move_speed", StatRegistry.StageOp.ADD_PCT, spd_delta
				)
			if is_ebb and do_periodic:
				var vein_pts: Array[Vector2] = [
					Vector2(920.0, 760.0), Vector2(1440.0, 1280.0), Vector2(1960.0, 820.0)
				]
				for vi: int in range(vein_pts.size()):
					if player_pos.distance_to(vein_pts[vi]) <= 72.0:
						var br: Dictionary = stage.break_salt_vein(vi)
						if bool(br.get("ok", false)):
							GameState.add_star_cores(int(br.get("star_cores", 6)))
							GameState.add_material(br.get("material_id", &"m_r1_01_phosphor") as StringName, 1)
							AudioManager.play_sfx_named("salvage_perfect", "SFX_UI", 0.04, -3.0)
		&"r1c_beacon_beam":
			if bool(ev.get("beacon_active", false)):
				if stage.is_point_in_beacon_beam(player_pos) and player.has_method("add_charge"):
					player.call("add_charge", 3.0 * delta)
				if do_periodic:
					for e: EnemyBase in enemies:
						if e == null or not is_instance_valid(e) or e.is_dead_fast():
							continue
						if stage.is_point_in_beacon_beam(e.get_ground_global_position()):
							e.apply_bell_resonance(4.0, 0.25)
							# #56 Broken-Beacon Warden counterplay: beam shatters P2/P3 shield + 3s stun
							if e.enemy_data != null and e.enemy_data.enemy_id == &"broken_beacon_warden" and _boss_counter_cd <= 0.0:
								_boss_counter_cd = 6.0
								e.apply_bell_resonance(3.0, 0.35)
								e.receive_combat_hit(player.stats.get_attack() * 3.0, true, Vector2.ZERO, player_pos, &"branch_beacon_break", true)
			if bool(ev.get("gust_active", false)):
				var push_x: float = 75.0 * delta
				var wb: Rect2 = stage.walkable_bounds
				player.global_position.x = clampf(player.global_position.x + push_x, wb.position.x + 48.0, wb.end.x - 48.0)
		&"r2b_oil_river":
			# Friendly projectiles near oil cells ignite the flowing oil river
			if do_periodic:
				for p: CombatProjectile in projectiles:
					if p == null or not is_instance_valid(p) or not p.visible or p.is_enemy:
						continue
					var px: float = p.global_position.x
					var py: float = p.global_position.y
					var river_idx: int = -1
					if absf(py - 760.0) <= 56.0:
						river_idx = 0
					elif absf(py - 1320.0) <= 56.0:
						river_idx = 1
					if river_idx >= 0:
						var col: int = clampi(int(round((px - 520.0) / 160.0)), 0, 11)
						stage.ignite_oil_cell(river_idx * 12 + col)
						break
				if int(ev.get("burning_cells", 0)) > 0:
					var burn_dmg: float = player.stats.get_attack() * 0.425
					for e: EnemyBase in enemies:
						if e == null or not is_instance_valid(e) or e.is_dead_fast():
							continue
						var ey: float = e.get_ground_global_position().y
						if absf(ey - 760.0) <= 52.0 or absf(ey - 1320.0) <= 52.0:
							e.receive_combat_hit(burn_dmg, false, Vector2.ZERO, e.global_position, &"branch_oil_burn", true)
							# #57 Whalebone Abyssal counterplay: burning oil deals 4% max HP self-damage
							if e.enemy_data != null and e.enemy_data.enemy_id == &"whalebone_abyssal" and _boss_counter_cd <= 0.0:
								_boss_counter_cd = 5.0
								e.receive_combat_hit(e.enemy_data.max_hp * 0.04, true, Vector2.ZERO, e.global_position, &"branch_oil_counter", true)
		&"r2c_mute_bell":
			if bool(ev.get("bell_wave_triggered", false)):
				var wb2: Rect2 = stage.walkable_bounds
				var push_v: Vector2 = Vector2(-BranchRegionBase.BELL_WAVE_PUSH_PX, 0.0)
				player.global_position = (player.global_position + push_v).clamp(wb2.position + Vector2(48, 48), wb2.end - Vector2(48, 48))
				for e: EnemyBase in enemies:
					if e != null and is_instance_valid(e) and not e.is_dead_fast():
						e.global_position = (e.global_position + push_v).clamp(wb2.position + Vector2(48, 48), wb2.end - Vector2(48, 48))
			if do_periodic:
				var p_pts: Array[Vector2] = [
					Vector2(920.0, 720.0), Vector2(1960.0, 720.0),
					Vector2(920.0, 1360.0), Vector2(1960.0, 1360.0),
				]
				for p: CombatProjectile in projectiles:
					if p == null or not is_instance_valid(p) or not p.visible or p.is_enemy:
						continue
					for pi: int in range(p_pts.size()):
						if p.global_position.distance_to(p_pts[pi]) <= 56.0:
							var trig: Dictionary = stage.hit_resonance_pillar(pi)
							if bool(trig.get("triggered", false)):
								var rad: float = float(trig.get("clear_radius", 260.0))
								for ep: CombatProjectile in projectiles:
									if ep != null and is_instance_valid(ep) and ep.visible and ep.is_enemy:
										if ep.global_position.distance_to(p_pts[pi]) <= rad:
											ep.force_despawn()
								for e: EnemyBase in enemies:
									if e != null and is_instance_valid(e) and not e.is_dead_fast():
										if e.get_ground_global_position().distance_to(p_pts[pi]) <= rad:
											# #58 Silent Archbell counterplay: resonance shatters ward (+35% vuln)
											var vuln: float = 0.35 if (e.enemy_data != null and e.enemy_data.enemy_id == &"silent_archbell") else 0.20
											e.apply_bell_resonance(5.0, vuln)
							break
		&"r3b_mirror_gallery":
			var mirrors: Array[StaticBody2D] = stage.get_mirror_walls()
			for p: CombatProjectile in projectiles:
				if p == null or not is_instance_valid(p) or not p.visible:
					continue
				var pid: int = p.get_instance_id()
				for mi: int in range(mirrors.size()):
					var mpos: Vector2 = mirrors[mi].global_position
					if absf(p.global_position.x - mpos.x) <= 68.0 and absf(p.global_position.y - mpos.y) <= 22.0:
						var pstate: Dictionary = _proj_mirror_states.get(pid, {
							"velocity": p.velocity,
							"is_friendly": not p.is_enemy,
							"damage_mult": 1.0,
						}) as Dictionary
						pstate["velocity"] = p.velocity
						var ref: Dictionary = BranchRegionBase.try_reflect_projectile(pstate, mi, Vector2.UP, now_sec)
						if bool(ref.get("reflected", false)):
							p.velocity = ref["velocity"] as Vector2
							p.rotation = p.velocity.angle()
							if not p.is_enemy:
								p.damage *= 1.20
							_proj_mirror_states[pid] = pstate
						break
		&"r3c_siphon_drills":
			if bool(ev.get("overload_active", false)) and do_periodic:
				var d_pts: Array[Vector2] = [
					Vector2(920.0, 740.0), Vector2(1960.0, 740.0), Vector2(1440.0, 1380.0)
				]
				var active_d: int = clampi(int(ev.get("active_drill_idx", 0)), 0, 2)
				var dpos: Vector2 = d_pts[active_d]
				for p: CombatProjectile in projectiles:
					if p == null or not is_instance_valid(p) or not p.visible or p.is_enemy:
						continue
					if p.global_position.distance_to(dpos) <= 64.0:
						var dres: Dictionary = stage.break_siphon_drill_valve(active_d)
						if bool(dres.get("ok", false)):
							var sc: int = int(dres.get("star_cores", 0))
							if sc > 0:
								GameState.add_star_cores(sc)
							var mat_id: StringName = dres.get("material_id", &"") as StringName
							if mat_id != &"":
								GameState.add_material(mat_id, 1)
							var srad: float = float(dres.get("stun_radius", 280.0))
							for e: EnemyBase in enemies:
								if e != null and is_instance_valid(e) and not e.is_dead_fast():
									if e.get_ground_global_position().distance_to(dpos) <= srad or (e.enemy_data != null and e.enemy_data.enemy_id == &"senate_siphon_colossus"):
										e.apply_bell_resonance(2.5, 0.30)
						break
	return ev
