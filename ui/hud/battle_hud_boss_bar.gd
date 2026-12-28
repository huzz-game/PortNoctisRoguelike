class_name BattleHudBossBar
extends RefCounted
## Multi-tube Boss HP gauge, catch-up trail & tube-shatter FX helpers for BattleHud.


static func update_boss_bar(
	hud: BattleHud,
	active: bool,
	boss_name: String,
	current_hp: float,
	max_hp: float,
	enemy_data: EnemyData,
	boss_instance_id: int,
	phase_locked: bool,
	boss_phase: int
) -> void:
	var was_visible: bool = hud._boss_bar_box.visible
	if not active:
		if not was_visible:
			return
		hud._boss_bar_box.visible = false
		hud._boss_tracked_id = 0
		hud._boss_cached_enemy_id = &""
		if hud._boss_mod_badge != null:
			hud._boss_mod_badge.clear_badge()
		hud._boss_cached_hp = -1.0
		hud._boss_cached_max_hp = -1.0
		hud._boss_phase_locked = false
		hud._boss_phase_lock_flash = 0.0
		hud._boss_break_flash = 0.0
		clear_shatter_fx(hud)
		hud._boss_tube_label.modulate = Color.WHITE
		hud._boss_portrait.modulate = Color.WHITE
		if hud._hovered_key == &"boss_portrait":
			hud._hide_hover(&"boss_portrait")
		return

	hud._boss_bar_box.visible = true
	var is_miniboss: bool = (
		enemy_data != null and enemy_data.tier == EnemyData.Tier.MINI_BOSS
	)
	var target_tubes: int = (
		BattleHud.MINIBOSS_TUBE_COUNT if is_miniboss else BattleHud.BOSS_TUBE_COUNT
	)
	var safe_max: float = maxf(max_hp, 1.0)
	var safe_hp: float = clampf(current_hp, 0.0, safe_max)
	var eff_phase_locked: bool = phase_locked and not is_miniboss
	var eff_phase: int = clampi(boss_phase, 1, 3)
	var p_tex: Texture2D = BattleHud.BOSS_PORTRAIT_DEFAULT
	if enemy_data != null:
		if enemy_data.boss_portrait != null:
			p_tex = enemy_data.boss_portrait
		elif enemy_data.sprite_texture != null:
			p_tex = enemy_data.sprite_texture

	if (
		was_visible
		and boss_instance_id == hud._boss_tracked_id
		and is_miniboss == hud._boss_is_miniboss
		and boss_name == hud._boss_cached_name
		and is_equal_approx(safe_hp, hud._boss_cached_hp)
		and is_equal_approx(safe_max, hud._boss_cached_max_hp)
		and eff_phase_locked == hud._boss_phase_locked
		and eff_phase == hud._boss_cached_phase
		and hud._boss_portrait.texture == p_tex
	):
		return

	var state: Dictionary = BattleHud.compute_boss_tube_state(
		safe_hp, safe_max, target_tubes
	)
	var new_cont: float = float(state["continuous_tubes"])
	var new_tube: int = int(state["tube_index"])
	var fill_in_tube: float = float(state["tube_fill"])

	var switched_target: bool = (
		not was_visible
		or (boss_instance_id != 0 and boss_instance_id != hud._boss_tracked_id)
		or target_tubes != hud._boss_total_tubes
		or new_cont > hud._boss_continuous_tubes + 0.25
	)
	hud._boss_tracked_id = boss_instance_id
	hud._boss_is_miniboss = is_miniboss
	hud._boss_total_tubes = target_tubes
	hud._boss_cached_name = boss_name
	hud._boss_cached_hp = safe_hp
	hud._boss_cached_max_hp = safe_max
	hud._boss_cached_phase = eff_phase
	hud._boss_phase_locked = eff_phase_locked

	if switched_target:
		hud._boss_trail_continuous = new_cont
		hud._boss_trail_hold_timer = 0.0
		hud._boss_break_flash = 0.0
		clear_shatter_fx(hud)
		hud._boss_phase_lock_flash = 1.0 if hud._boss_phase_locked else 0.0
		hud._boss_tube_label.modulate = Color.WHITE
		if hud._hovered_key != &"boss_portrait":
			hud._boss_portrait.modulate = Color.WHITE
	else:
		var dmg_tubes: float = hud._boss_continuous_tubes - new_cont
		if dmg_tubes > 0.0005:
			var was_caught_up: bool = (
				hud._boss_trail_continuous <= hud._boss_continuous_tubes + 0.008
			)
			var raw_trail: float = minf(
				maxf(hud._boss_trail_continuous, hud._boss_continuous_tubes),
				new_cont + BattleHud.BOSS_MAX_TRAIL_LEAD_TUBES
			)
			if new_tube < hud._boss_current_tube and new_tube >= 1:
				if new_tube == 1 and fill_in_tube < 0.72:
					raw_trail = minf(raw_trail, maxf(fill_in_tube + 0.35, 0.86))
				else:
					var cap_in_tube: float = clampf(maxf(fill_in_tube + 0.28, 0.96), 0.28, 1.0)
					raw_trail = minf(raw_trail, float(new_tube - 1) + cap_in_tube)
				hud._boss_break_flash = 1.0
				spawn_shatter_fx(hud, hud._boss_current_tube, new_tube)
			hud._boss_trail_continuous = maxf(new_cont, raw_trail)
			if was_caught_up:
				hud._boss_trail_hold_timer = BattleHud.BOSS_TRAIL_HOLD_SEC
			elif dmg_tubes >= 0.15:
				hud._boss_trail_hold_timer = maxf(
					hud._boss_trail_hold_timer, BattleHud.BOSS_TRAIL_HEAVY_HOLD_SEC
				)

	hud._boss_continuous_tubes = new_cont
	hud._boss_current_tube = new_tube
	hud._boss_name_label.text = boss_name
	hud._boss_name_label.modulate = (
		Color(0.92, 0.84, 1.0, 1.0) if is_miniboss else Color(1.0, 1.0, 1.0, 1.0)
	)
	hud._boss_tube_label.text = "×%d" % new_tube
	if new_tube <= 1:
		hud._boss_tube_label.self_modulate = Color(1.0, 0.56, 0.60, 1.0)
	elif is_miniboss:
		hud._boss_tube_label.self_modulate = Color(0.88, 0.80, 1.0, 1.0)
	else:
		hud._boss_tube_label.self_modulate = Color.WHITE

	hud._boss_gauge_frame.texture = (
		BattleHud.MINIBOSS_GAUGE_FRAME if is_miniboss else BattleHud.BOSS_GAUGE_FRAME
	)
	hud._boss_portrait.texture = p_tex
	hud._boss_cached_enemy_id = enemy_data.enemy_id if enemy_data != null else &""
	if hud._boss_mod_badge != null:
		hud._boss_mod_badge.refresh_provenance(&"enemy", hud._boss_cached_enemy_id)

	sync_shader(hud, state)
	if hud._hovered_key == &"boss_portrait":
		hud._refresh_active_tooltip()


static func tick_fx(hud: BattleHud, delta: float) -> void:
	var dirty: bool = false
	var decay_dt: float = maxf(0.0, delta)
	if hud._boss_trail_hold_timer > 0.0:
		var hold_used: float = minf(hud._boss_trail_hold_timer, decay_dt)
		hud._boss_trail_hold_timer -= hold_used
		decay_dt -= hold_used
	if decay_dt > 0.0 and hud._boss_trail_continuous > hud._boss_continuous_tubes:
		var gap: float = hud._boss_trail_continuous - hud._boss_continuous_tubes
		var speed: float = BattleHud.BOSS_TRAIL_DECAY_TUBES_PER_SEC + gap * 1.45
		hud._boss_trail_continuous = maxf(
			hud._boss_continuous_tubes, hud._boss_trail_continuous - speed * decay_dt
		)
		dirty = true

	if hud._boss_break_flash > 0.0:
		hud._boss_break_flash = maxf(0.0, hud._boss_break_flash - delta * 5.2)
		if hud._boss_break_flash <= 0.0001:
			hud._boss_break_flash = 0.0
			hud._boss_tube_label.modulate = Color.WHITE
			if hud._hovered_key != &"boss_portrait":
				hud._boss_portrait.modulate = Color.WHITE
		else:
			hud._boss_tube_label.modulate = Color(
				1.0 + 0.42 * hud._boss_break_flash,
				1.0 + 0.34 * hud._boss_break_flash,
				1.0 + 0.16 * hud._boss_break_flash,
				1.0
			)
			if hud._hovered_key != &"boss_portrait":
				hud._boss_portrait.modulate = Color(
					1.0 + 0.28 * hud._boss_break_flash,
					1.0 + 0.14 * hud._boss_break_flash,
					1.0 + 0.14 * hud._boss_break_flash,
					1.0
				)
		dirty = true

	if hud._boss_num_slam_pop > 0.0:
		hud._boss_num_slam_pop = maxf(0.0, hud._boss_num_slam_pop - delta * 3.8)
		if hud._boss_num_slam_pop <= 0.0001:
			hud._boss_num_slam_pop = 0.0
			hud._boss_tube_label.position = BattleHud.BOSS_TUBE_LABEL_BASE_POS
			hud._boss_tube_label.scale = Vector2.ONE
		else:
			var pop_wave: float = sin(hud._boss_num_slam_pop * PI)
			hud._boss_tube_label.position = Vector2(
				BattleHud.BOSS_TUBE_LABEL_BASE_POS.x,
				BattleHud.BOSS_TUBE_LABEL_BASE_POS.y - roundf(pop_wave * 7.0)
			)
			var sc: float = 1.0 + 0.20 * pop_wave
			hud._boss_tube_label.scale = Vector2(sc, sc)

	for i: int in range(hud._boss_drop_ghosts_state.size()):
		var gs: Dictionary = hud._boss_drop_ghosts_state[i]
		if not bool(gs.get("active", false)):
			continue
		var g_lbl: Label = hud._boss_drop_ghost_nodes[i]
		var vy: float = float(gs["vy"]) + 480.0 * delta
		var x_off: float = float(gs["x_off"]) + float(gs["vx"]) * delta
		var y_off: float = float(gs["y_off"]) + vy * delta
		var rot: float = float(gs["rot"]) + float(gs["rot_vel"]) * delta
		var alpha: float = float(gs["alpha"]) - delta * 1.85
		gs["vy"] = vy
		gs["x_off"] = x_off
		gs["y_off"] = y_off
		gs["rot"] = rot
		gs["alpha"] = alpha
		if alpha <= 0.01:
			gs["active"] = false
			g_lbl.visible = false
		else:
			g_lbl.position = (
				BattleHud.BOSS_TUBE_LABEL_BASE_POS + Vector2(roundf(x_off), roundf(y_off))
			)
			g_lbl.rotation = rot
			g_lbl.modulate.a = clampf(alpha, 0.0, 1.0)

	for s: int in range(hud._boss_drop_sparks_state.size()):
		var sp: Dictionary = hud._boss_drop_sparks_state[s]
		if not bool(sp.get("active", false)):
			continue
		var s_rect: ColorRect = hud._boss_drop_spark_nodes[s]
		var life: float = float(sp["life"]) + delta
		var max_life: float = float(sp["max_life"])
		if life >= max_life:
			sp["active"] = false
			s_rect.visible = false
		else:
			var svy: float = float(sp["vy"]) + 220.0 * delta
			var sx: float = float(sp["x"]) + float(sp["vx"]) * delta
			var sy: float = float(sp["y"]) + svy * delta
			sp["life"] = life
			sp["vy"] = svy
			sp["x"] = sx
			sp["y"] = sy
			s_rect.position = Vector2(roundf(sx), roundf(sy))
			s_rect.modulate.a = clampf(1.0 - life / max_life, 0.0, 1.0)

	if hud._boss_phase_locked:
		var next_pl: float = minf(1.0, hud._boss_phase_lock_flash + delta * 6.0)
		if absf(next_pl - hud._boss_phase_lock_flash) > 0.001:
			hud._boss_phase_lock_flash = next_pl
			dirty = true
	elif hud._boss_phase_lock_flash > 0.0:
		hud._boss_phase_lock_flash = maxf(0.0, hud._boss_phase_lock_flash - delta * 4.0)
		dirty = true

	if dirty:
		sync_shader(hud)


static func sync_shader(hud: BattleHud, precomputed_state: Dictionary = {}) -> void:
	if hud._boss_hp_fill == null:
		return
	var mat: ShaderMaterial = hud._boss_hp_fill.material as ShaderMaterial
	if mat == null:
		return
	var state: Dictionary = (
		precomputed_state
		if not precomputed_state.is_empty()
		else BattleHud.compute_boss_tube_state(
			hud._boss_cached_hp, hud._boss_cached_max_hp, hud._boss_total_tubes
		)
	)
	var tube_idx: int = int(state["tube_index"])
	var fill_in_tube: float = float(state["tube_fill"])
	var trail_in_tube: float = 0.0
	if tube_idx >= 1:
		trail_in_tube = clampf(
			hud._boss_trail_continuous - float(tube_idx - 1), fill_in_tube, 1.0
		)
	mat.set_shader_parameter("tube_fill", fill_in_tube)
	mat.set_shader_parameter("trail_fill", trail_in_tube)
	mat.set_shader_parameter("total_fill", float(state["total_fill"]))
	mat.set_shader_parameter("cur_color_idx", int(state["cur_color_idx"]))
	mat.set_shader_parameter("next_color_idx", int(state["next_color_idx"]))
	mat.set_shader_parameter("show_phase_locks", not hud._boss_is_miniboss)
	mat.set_shader_parameter("phase_lock_flash", hud._boss_phase_lock_flash)
	mat.set_shader_parameter("break_flash", hud._boss_break_flash)


static func clear_shatter_fx(hud: BattleHud) -> void:
	hud._boss_num_slam_pop = 0.0
	hud._boss_drop_ghost_cursor = 0
	if hud._boss_tube_label != null:
		hud._boss_tube_label.position = BattleHud.BOSS_TUBE_LABEL_BASE_POS
		hud._boss_tube_label.scale = Vector2.ONE
	hud._boss_drop_ghosts_state.resize(hud._boss_drop_ghost_nodes.size())
	for i: int in range(hud._boss_drop_ghost_nodes.size()):
		hud._boss_drop_ghosts_state[i] = {"active": false}
		if hud._boss_drop_ghost_nodes[i] != null:
			hud._boss_drop_ghost_nodes[i].visible = false
			hud._boss_drop_ghost_nodes[i].rotation = 0.0
	hud._boss_drop_sparks_state.resize(hud._boss_drop_spark_nodes.size())
	for s: int in range(hud._boss_drop_spark_nodes.size()):
		hud._boss_drop_sparks_state[s] = {"active": false}
		if hud._boss_drop_spark_nodes[s] != null:
			hud._boss_drop_spark_nodes[s].visible = false


static func spawn_shatter_fx(hud: BattleHud, old_tube: int, new_tube: int) -> void:
	if hud._boss_drop_ghosts_state.size() != hud._boss_drop_ghost_nodes.size():
		clear_shatter_fx(hud)
	var pool_n: int = hud._boss_drop_ghost_nodes.size()
	if pool_n <= 0:
		return
	var dropped: int = clampi(old_tube - new_tube, 1, pool_n)
	for i: int in range(dropped):
		var slot_idx: int = (hud._boss_drop_ghost_cursor + i) % pool_n
		var g_lbl: Label = hud._boss_drop_ghost_nodes[slot_idx]
		if g_lbl == null:
			continue
		var broken_tube: int = old_tube - i
		var broken_col_idx: int = 0 if broken_tube <= 1 else ((broken_tube - 1) % 5)
		var hi_col: Color = BattleHud.BOSS_TUBE_HI_COLORS[broken_col_idx]
		var side_sign: float = -1.0 if ((slot_idx % 2) == 0) else 1.0
		var x_off: float = side_sign * 10.0 + hud._boss_fx_rng.randf_range(-4.0, 4.0)
		var y_off: float = 16.0 + float(i) * 12.0
		hud._boss_drop_ghosts_state[slot_idx] = {
			"active": true,
			"x_off": x_off,
			"y_off": y_off,
			"vx": side_sign * 36.0 + hud._boss_fx_rng.randf_range(-10.0, 10.0),
			"vy": 54.0 + float(i) * 28.0,
			"rot": side_sign * 0.08,
			"rot_vel": side_sign * 1.75,
			"alpha": 0.90,
		}
		g_lbl.text = "×%d" % broken_tube
		g_lbl.self_modulate = hi_col
		g_lbl.modulate = Color(1.0, 1.0, 1.0, 0.90)
		g_lbl.rotation = side_sign * 0.08
		g_lbl.position = (
			BattleHud.BOSS_TUBE_LABEL_BASE_POS + Vector2(roundf(x_off), roundf(y_off))
		)
		g_lbl.visible = true
	hud._boss_drop_ghost_cursor = (hud._boss_drop_ghost_cursor + dropped) % pool_n

	var spark_col_idx: int = 0 if old_tube <= 1 else ((old_tube - 1) % 5)
	var spark_hi_col: Color = BattleHud.BOSS_TUBE_HI_COLORS[spark_col_idx]
	var ivory_col := Color(1.0, 0.984, 0.902, 1.0)
	for s: int in range(hud._boss_drop_spark_nodes.size()):
		var s_rect: ColorRect = hud._boss_drop_spark_nodes[s]
		if s_rect == null:
			continue
		var ang: float = PI * 0.15 + hud._boss_fx_rng.randf() * PI * 0.70
		var spd: float = 46.0 + hud._boss_fx_rng.randf() * 82.0
		var sx: float = BattleHud.BOSS_SPARK_ORIGIN.x + hud._boss_fx_rng.randf_range(-16.0, 12.0)
		var sy: float = (
			BattleHud.BOSS_SPARK_ORIGIN.y + 8.0 + hud._boss_fx_rng.randf_range(-4.0, 6.0)
		)
		hud._boss_drop_sparks_state[s] = {
			"active": true,
			"x": sx,
			"y": sy,
			"vx": cos(ang) * spd,
			"vy": sin(ang) * spd,
			"life": 0.0,
			"max_life": 0.34 + hud._boss_fx_rng.randf() * 0.20,
		}
		s_rect.color = ivory_col if (s % 2 == 0) else spark_hi_col
		s_rect.modulate = Color.WHITE
		s_rect.position = Vector2(roundf(sx), roundf(sy))
		s_rect.visible = true

	hud._boss_num_slam_pop = 1.0
