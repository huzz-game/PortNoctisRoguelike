class_name BrainCompiler
extends RefCounted
## Load-time compiler & reaction-window safety validator for declarative enemy `"brain"` specs.
##
## Safety Invariants (Charter #4):
## 1. Effective player reaction window: `tau = t_windup + d_min / v_proj >= 0.55s` for all
##    damaging enemy projectile, melee, and lunge attacks.
## 2. Unstoppable high-speed dashes (`v_peak > 220 px/s`) and ground/melee burst attacks
##    MUST be preceded by a windup state with `t_windup >= 0.45s` AND a mandatory visible
##    red ground telegraph (`CHARGE_LANE` or `SECTOR` — never `NONE`).

const MIN_REACTION_WINDOW_SEC: float = 0.55
const MIN_BURST_OR_FAST_DASH_WINDUP_SEC: float = 0.45
const FAST_UNSTOPPABLE_DASH_SPEED_PX: float = 220.0
const DEFAULT_RANGED_MIN_DIST_PX: float = 140.0

const MOVE_MAP: Dictionary = {
	"approach": CompiledBrainSpec.MoveMode.APPROACH,
	"stationary": CompiledBrainSpec.MoveMode.STATIONARY,
	"guard_march": CompiledBrainSpec.MoveMode.GUARD_MARCH,
	"orbit_spiral": CompiledBrainSpec.MoveMode.ORBIT_SPIRAL,
	"kite_retreat": CompiledBrainSpec.MoveMode.KITE_RETREAT,
	"dash_constant": CompiledBrainSpec.MoveMode.DASH_CONSTANT,
	"dash_curve": CompiledBrainSpec.MoveMode.DASH_CURVE,
	"lunge_decay": CompiledBrainSpec.MoveMode.LUNGE_DECAY,
	"skid_recover": CompiledBrainSpec.MoveMode.SKID_RECOVER,
	"dash_weave": CompiledBrainSpec.MoveMode.DASH_WEAVE,
	"chase_boost": CompiledBrainSpec.MoveMode.CHASE_BOOST,
}

const BLOCK_MAP: Dictionary = {
	"inherit": CompiledBrainSpec.FrontBlockMode.INHERIT,
	"off": CompiledBrainSpec.FrontBlockMode.FORCE_OFF,
	"on": CompiledBrainSpec.FrontBlockMode.FORCE_ON,
}

const TELEGRAPH_MAP: Dictionary = {
	"none": CompiledBrainSpec.TelegraphMode.NONE,
	"charge_lane": CompiledBrainSpec.TelegraphMode.CHARGE_LANE,
	"sector": CompiledBrainSpec.TelegraphMode.SECTOR,
	"tether_line": CompiledBrainSpec.TelegraphMode.TETHER_LINE,
}

const WALL_MAP: Dictionary = {
	"none": CompiledBrainSpec.WallMode.NONE,
	"headon_to_state": CompiledBrainSpec.WallMode.HEADON_TO_STATE,
	"any_to_state": CompiledBrainSpec.WallMode.ANY_TO_STATE,
	"bounce_once": CompiledBrainSpec.WallMode.BOUNCE_ONCE,
}

const AIM_MAP: Dictionary = {
	"keep": CompiledBrainSpec.AimInitMode.KEEP,
	"to_player": CompiledBrainSpec.AimInitMode.TO_PLAYER,
	"to_player_alt_side": CompiledBrainSpec.AimInitMode.TO_PLAYER_ALT_SIDE,
	"horizontal_bias": CompiledBrainSpec.AimInitMode.HORIZONTAL_BIAS,
	"facing_forward": CompiledBrainSpec.AimInitMode.FACING_FORWARD,
}

const COND_MAP: Dictionary = {
	"always": CompiledBrainSpec.CondType.ALWAYS,
	"dist_and_cd": CompiledBrainSpec.CondType.DIST_RANGE_AND_CD,
	"standoff_accum": CompiledBrainSpec.CondType.STANDOFF_ACCUM,
	"elapsed_and_dist_gt": CompiledBrainSpec.CondType.ELAPSED_AND_DIST_GT,
	"tether_broken": CompiledBrainSpec.CondType.TETHER_BROKEN,
}

const CUT_MAP: Dictionary = {
	"none": CompiledBrainSpec.CutMode.NONE,
	"all": CompiledBrainSpec.CutMode.ALL,
	"even": CompiledBrainSpec.CutMode.EVEN,
	"odd": CompiledBrainSpec.CutMode.ODD,
	"cycle_alt": CompiledBrainSpec.CutMode.CYCLE_ALT,
}

const OP_MAP: Dictionary = {
	"set_cd": CompiledBrainSpec.OpCode.SET_CD,
	"inc_cycle": CompiledBrainSpec.OpCode.INC_CYCLE,
	"emit_sfx": CompiledBrainSpec.OpCode.EMIT_SFX,
	"emit_telegraph_signal": CompiledBrainSpec.OpCode.EMIT_TELEGRAPH_SIGNAL,
	"emit_impact_signal": CompiledBrainSpec.OpCode.EMIT_IMPACT_SIGNAL,
	"emit_guard_broken": CompiledBrainSpec.OpCode.EMIT_GUARD_BROKEN,
	"flash_behavior": CompiledBrainSpec.OpCode.FLASH_BEHAVIOR,
	"fire_orb_fan": CompiledBrainSpec.OpCode.FIRE_ORB_FAN,
	"fire_orb_ring": CompiledBrainSpec.OpCode.FIRE_ORB_RING,
	"fire_reverse_orb": CompiledBrainSpec.OpCode.FIRE_REVERSE_ORB,
	"cast_sigil": CompiledBrainSpec.OpCode.CAST_SIGIL,
	"emit_hazard": CompiledBrainSpec.OpCode.EMIT_HAZARD,
	"spawn_minions": CompiledBrainSpec.OpCode.SPAWN_MINIONS,
	"melee_sector_hit": CompiledBrainSpec.OpCode.MELEE_SECTOR_HIT,
	"melee_box_hit": CompiledBrainSpec.OpCode.MELEE_BOX_HIT,
	"dash_shield_hit": CompiledBrainSpec.OpCode.DASH_SHIELD_HIT,
	"tether_pull_step": CompiledBrainSpec.OpCode.TETHER_PULL_STEP,
	"player_pull": CompiledBrainSpec.OpCode.PLAYER_PULL,
	"player_light_suppress": CompiledBrainSpec.OpCode.PLAYER_LIGHT_SUPPRESS,
	"ally_buff_aoe": CompiledBrainSpec.OpCode.ALLY_BUFF_AOE,
	"self_siphon_heal": CompiledBrainSpec.OpCode.SELF_SIPHON_HEAL,
	"tempo_toggle": CompiledBrainSpec.OpCode.TEMPO_TOGGLE,
	"blink_step": CompiledBrainSpec.OpCode.BLINK_STEP,
	"self_expire": CompiledBrainSpec.OpCode.SELF_EXPIRE,
}


static func compile_brain(
	enemy_id: StringName,
	raw_brain: Dictionary,
	base_move_speed: float = 68.0,
	enemy_tier: int = EnemyData.Tier.ELITE,
	enforce_reaction_floor: bool = true
) -> CompiledBrainSpec:
	var spec := CompiledBrainSpec.new()
	spec.enemy_id = enemy_id
	if raw_brain.is_empty():
		return spec

	spec.handles_boss_casting = bool(raw_brain.get("handles_boss_casting", false))
	spec.allow_threat_sense = bool(raw_brain.get("allow_threat_sense", false))
	spec.non_piercing_dmg_mult = float(raw_brain.get("non_piercing_dmg_mult", 1.0))
	spec.ceasefire_relic_id = StringName(str(raw_brain.get("ceasefire_relic_id", "")))
	spec.ceasefire_range = float(raw_brain.get("ceasefire_range", 200.0))

	if raw_brain.has("phase_locks") and typeof(raw_brain["phase_locks"]) == TYPE_ARRAY:
		var pl := PackedFloat32Array()
		for v: Variant in raw_brain["phase_locks"] as Array:
			pl.append(clampf(float(v), 0.05, 0.95))
		if not pl.is_empty():
			spec.phase_locks = pl

	spec.phase_cd0_reset = float(raw_brain.get("phase_cd0_reset", 1.2))
	spec.phase_anim_clip = StringName(str(raw_brain.get("phase_anim_clip", "")))
	spec.phase_sfx_key = str(raw_brain.get("phase_sfx_key", ""))
	spec.phase2_light_suppress_pct = float(raw_brain.get("phase2_light_suppress_pct", 0.0))
	spec.phase2_light_suppress_dur = float(raw_brain.get("phase2_light_suppress_dur", 0.0))
	spec.phase2_diamond_pillars = bool(raw_brain.get("phase2_diamond_pillars", false))
	spec.phase2_spawn_minion_id = StringName(str(raw_brain.get("phase2_spawn_minion_id", "")))
	spec.phase2_spawn_minion_count = int(raw_brain.get("phase2_spawn_minion_count", 0))
	spec.phase3_energy_grant = float(raw_brain.get("phase3_energy_grant", 0.0))

	if typeof(raw_brain.get("eclipse_shell")) == TYPE_DICTIONARY:
		var sh: Dictionary = raw_brain["eclipse_shell"] as Dictionary
		spec.shell_phase_trigger = int(sh.get("phase_trigger", 2))
		spec.shell_shatter_phase = int(sh.get("shatter_phase", 3))
		spec.shell_duration_sec = float(sh.get("duration_sec", 24.0))
		spec.shell_dmg_mult = clampf(float(sh.get("dmg_mult", sh.get("damage_mult", 0.10))), 0.05, 1.0)
		spec.shell_shave_tag = StringName(str(sh.get("shave_tag", "mechanic.starlight_beacon")))
		spec.shell_tag_shave_sec = float(sh.get("tag_shave_sec", 4.0))
		spec.shell_normal_shave_sec = float(sh.get("normal_shave_sec", 0.6))
		spec.shell_shatter_sfx = str(sh.get("shatter_sfx", ""))

	spec.ignite_hp_ratio = float(raw_brain.get("ignite_hp_ratio", 0.0))
	spec.ignite_anim_clip = StringName(str(raw_brain.get("ignite_anim_clip", "")))
	spec.relay_hp_ratio = float(raw_brain.get("relay_hp_ratio", 0.0))
	spec.relay_min_phase = int(raw_brain.get("relay_min_phase", 3))
	spec.relay_energy_bars = float(raw_brain.get("relay_energy_bars", 0.0))

	spec.death_explosion_radius = float(raw_brain.get("death_explosion_radius", 0.0))
	spec.death_explosion_dmg_mult = float(raw_brain.get("death_explosion_dmg_mult", 0.0))
	spec.death_explosion_requires_ignite = bool(
		raw_brain.get("death_explosion_requires_ignite", false)
	)

	if typeof(raw_brain.get("trail_hazard")) == TYPE_DICTIONARY:
		var th: Dictionary = raw_brain["trail_hazard"] as Dictionary
		spec.trail_interval_sec = float(th.get("interval_sec", 1.5))
		spec.trail_init_cd = float(th.get("init_cd", 1.0))
		spec.trail_hazard_kind = StringName(str(th.get("kind", "")))
		spec.trail_radius = float(th.get("radius", 48.0))
		spec.trail_dmg_mult = float(th.get("dmg_mult", 0.0))
		spec.trail_duration_sec = float(th.get("duration_sec", 3.0))

	if typeof(raw_brain.get("energy_sap")) == TYPE_DICTIONARY:
		var es: Dictionary = raw_brain["energy_sap"] as Dictionary
		spec.sap_range_px = float(es.get("range_px", 36.0))
		spec.sap_icd_sec = maxf(0.5, float(es.get("icd_sec", 3.2)))
		spec.sap_amount = float(es.get("amount", 0.25))

	if typeof(raw_brain.get("cooldowns")) == TYPE_ARRAY:
		var cd_arr: Array = raw_brain["cooldowns"] as Array
		for i: int in range(mini(4, cd_arr.size())):
			if typeof(cd_arr[i]) == TYPE_DICTIONARY:
				var cd_d: Dictionary = cd_arr[i] as Dictionary
				spec.cooldown_init[i] = float(cd_d.get("init", 0.0))
				spec.cooldown_tick_in_all_states[i] = 1 if bool(cd_d.get("tick_always", true)) else 0
				spec.cooldown_enrage_rate_in_march[i] = 1 if bool(cd_d.get("enrage_rate", false)) else 0
			else:
				spec.cooldown_init[i] = float(cd_arr[i])

	var raw_states_in: Array = (raw_brain.get("states", []) as Array).duplicate(true)
	if raw_states_in.is_empty():
		raw_states_in.append({"name": "march", "move": "approach"})

	# Normalize alias keys (`initial`/`initial_state`, `timeout_next`/`next`, `aim`/`aim_init`)
	var name_to_raw: Dictionary = {}
	for st_v: Variant in raw_states_in:
		if typeof(st_v) == TYPE_DICTIONARY:
			var sd_norm: Dictionary = st_v as Dictionary
			if not sd_norm.has("next") and sd_norm.has("timeout_next"):
				sd_norm["next"] = str(sd_norm["timeout_next"])
			if not sd_norm.has("aim_init") and sd_norm.has("aim"):
				sd_norm["aim_init"] = str(sd_norm["aim"])
			name_to_raw[str(sd_norm.get("name", ""))] = sd_norm

	var first_state_name: String = str((raw_states_in[0] as Dictionary).get("name", "march"))
	var init_name: String = str(
		raw_brain.get("initial_state", raw_brain.get("initial", first_state_name))
	)
	if not name_to_raw.has(init_name):
		init_name = first_state_name

	# Pre-pass: for official brains (`enforce_reaction_floor=true`), auto-insert mandatory windup
	# state;
	# for external Mods (`enforce_reaction_floor=false`), never tamper with author's FSM (record
	# advisory only).
	var extra_windups: Array[Dictionary] = []
	if name_to_raw.has(init_name):
		var init_st: Dictionary = name_to_raw[init_name] as Dictionary
		if _state_requires_mandatory_windup(init_st, base_move_speed):
			if enforce_reaction_floor:
				init_name = _ensure_synth_windup(spec, enemy_id, init_name, init_st, name_to_raw, extra_windups)
			else:
				spec.compile_warnings.append(
					"%s: initial state '%s' enters fast dash/burst without >=%.2fs red telegraph windup (advisory)"
					% [String(enemy_id), init_name, MIN_BURST_OR_FAST_DASH_WINDUP_SEC]
				)

	for st_v2: Variant in raw_states_in:
		if typeof(st_v2) != TYPE_DICTIONARY:
			continue
		var src_st: Dictionary = st_v2 as Dictionary
		var src_dur: float = float(src_st.get("duration", 0.0))
		var src_tele: String = str(src_st.get("telegraph", "none")).to_lower()
		var valid_windup_src: bool = (
			src_dur >= MIN_BURST_OR_FAST_DASH_WINDUP_SEC
			and src_tele in ["charge_lane", "sector"]
		)

		if src_dur > 0.0 and src_st.has("next"):
			var nxt_nm: String = str(src_st.get("next", ""))
			if name_to_raw.has(nxt_nm) and nxt_nm != str(src_st.get("name", "")):
				var nxt_st: Dictionary = name_to_raw[nxt_nm] as Dictionary
				if _state_requires_mandatory_windup(nxt_st, base_move_speed) and not valid_windup_src:
					if enforce_reaction_floor:
						if (
							src_tele not in ["charge_lane", "sector"]
							and src_st.get("on_enter", []).is_empty()
							and src_st.get("on_tick", []).is_empty()
						):
							# Handled in state compile pass by clamping dur >= 0.45s & forcing CHARGE_LANE
							pass
						else:
							src_st["next"] = _ensure_synth_windup(
								spec, enemy_id, nxt_nm, nxt_st, name_to_raw, extra_windups
							)
					else:
						spec.compile_warnings.append(
							"%s: '%s' -> '%s' windup %.2fs / telegraph='%s' below %.2fs advisory"
							% [
								String(enemy_id), str(src_st.get("name", "")), nxt_nm, src_dur, src_tele,
								MIN_BURST_OR_FAST_DASH_WINDUP_SEC
							]
						)

		var transitions: Array = src_st.get("transitions", []) as Array
		for tr_i: int in range(transitions.size()):
			if typeof(transitions[tr_i]) != TYPE_DICTIONARY:
				continue
			var tr_item: Dictionary = transitions[tr_i] as Dictionary
			var tgt_name: String = str(tr_item.get("to", ""))
			if not name_to_raw.has(tgt_name):
				continue
			var tgt_st: Dictionary = name_to_raw[tgt_name] as Dictionary
			if _state_requires_mandatory_windup(tgt_st, base_move_speed) and not valid_windup_src:
				if enforce_reaction_floor:
					tr_item["to"] = _ensure_synth_windup(
						spec, enemy_id, tgt_name, tgt_st, name_to_raw, extra_windups
					)
				else:
					spec.compile_warnings.append(
						"%s: transition '%s' -> '%s' lacks >=%.2fs red telegraph windup (advisory)"
						% [String(enemy_id), str(src_st.get("name", "")), tgt_name, MIN_BURST_OR_FAST_DASH_WINDUP_SEC]
					)
	for ew: Dictionary in extra_windups:
		raw_states_in.append(ew)

	var state_idx_by_name: Dictionary = {}
	for idx: int in range(raw_states_in.size()):
		var sd_i: Dictionary = raw_states_in[idx] as Dictionary
		var sname := StringName(str(sd_i.get("name", "state_%d" % idx)))
		state_idx_by_name[String(sname)] = idx
		spec.state_names.append(sname)
	spec.state_count = spec.state_names.size()

	spec.initial_state_idx = int(state_idx_by_name.get(init_name, 0))
	spec.phase_reset_state_idx = int(
		state_idx_by_name.get(str(raw_brain.get("phase_reset_state", init_name)), spec.initial_state_idx)
	)

	var lethal_name: String = str(raw_brain.get("lethal_intercept_state", ""))
	if not lethal_name.is_empty() and state_idx_by_name.has(lethal_name):
		spec.lethal_intercept_state_idx = int(state_idx_by_name[lethal_name])

	var stun_name: String = str(raw_brain.get("stun_interrupt_state", ""))
	if not stun_name.is_empty() and state_idx_by_name.has(stun_name):
		spec.stun_interrupt_state_idx = int(state_idx_by_name[stun_name])
	spec.stun_clears_telegraph = bool(
		raw_brain.get("stun_clears_telegraph", spec.stun_interrupt_state_idx >= 0)
	)

	if typeof(raw_brain.get("hit_shell")) == TYPE_DICTIONARY:
		var hs: Dictionary = raw_brain["hit_shell"] as Dictionary
		spec.hit_accum_threshold = int(hs.get("hits", 2))
		spec.hit_heavy_hp_ratio = float(hs.get("heavy_hp_ratio", 0.28))
		spec.hit_shell_state_idx = int(state_idx_by_name.get(str(hs.get("state", "")), -1))
		spec.hit_shell_cd_slot = int(hs.get("cd_slot", 0))
		spec.hit_shell_cd_sec = float(hs.get("cd_sec", 3.2))

	var ign_name: String = str(raw_brain.get("ignite_state", ""))
	if not ign_name.is_empty() and state_idx_by_name.has(ign_name):
		spec.ignite_state_idx = int(state_idx_by_name[ign_name])

	for idx: int in range(spec.state_count):
		var sd: Dictionary = raw_states_in[idx] as Dictionary
		var dur: float = maxf(0.0, float(sd.get("duration", 0.0)))
		var next_name: String = str(sd.get("next", sd.get("timeout_next", init_name)))
		var next_idx: int = int(state_idx_by_name.get(next_name, spec.initial_state_idx))

		var t_key: String = str(sd.get("telegraph", "none")).to_lower()
		var t_mode: int = int(TELEGRAPH_MAP.get(t_key, CompiledBrainSpec.TelegraphMode.NONE))
		var tf0: float = float(sd.get("telegraph_f0", sd.get("telegraph_length", 260.0)))
		var tf1: float = float(sd.get("telegraph_f1", sd.get("telegraph_width", 40.0)))
		if (
			t_mode == CompiledBrainSpec.TelegraphMode.SECTOR
			and not sd.has("telegraph_f1")
			and sd.has("telegraph_angle_deg")
		):
			tf1 = cos(deg_to_rad(clampf(float(sd["telegraph_angle_deg"]), 10.0, 350.0) * 0.5))

		# Enforce windup >= 0.45s + mandatory red telegraph ({CHARGE_LANE, SECTOR}) only when
		# enforce_reaction_floor=true
		if (
			enforce_reaction_floor
			and dur > 0.0
			and next_idx >= 0
			and next_idx < raw_states_in.size()
			and next_idx != idx
		):
			var next_sd: Dictionary = raw_states_in[next_idx] as Dictionary
			if _state_requires_mandatory_windup(next_sd, base_move_speed):
				if dur < MIN_BURST_OR_FAST_DASH_WINDUP_SEC:
					spec.compile_warnings.append(
						"%s: windup '%s' duration %.2fs clamped to %.2fs"
						% [String(enemy_id), String(spec.state_names[idx]), dur, MIN_BURST_OR_FAST_DASH_WINDUP_SEC]
					)
					dur = MIN_BURST_OR_FAST_DASH_WINDUP_SEC + 0.001
				if (
					t_mode != CompiledBrainSpec.TelegraphMode.CHARGE_LANE
					and t_mode != CompiledBrainSpec.TelegraphMode.SECTOR
				):
					t_mode = CompiledBrainSpec.TelegraphMode.CHARGE_LANE
					spec.compile_warnings.append(
						"%s: windup '%s' forced red telegraph ON before '%s'"
						% [String(enemy_id), String(spec.state_names[idx]), next_name]
					)

		spec.state_durations.append(dur)
		spec.state_next_idx.append(next_idx)

		var m_key: String = str(sd.get("move", "approach")).to_lower()
		spec.state_move_mode.append(int(MOVE_MAP.get(m_key, CompiledBrainSpec.MoveMode.APPROACH)))
		var mf0: float = _resolve_move_f0(sd, m_key, base_move_speed)
		var mf1: float = float(
			sd.get("move_f1", sd.get("peak_speed", 0.0) if m_key == "dash_curve" else 0.0)
		)
		spec.state_move_f0.append(mf0)
		spec.state_move_f1.append(mf1)
		spec.state_move_f2.append(float(sd.get("move_f2", 0.0)))
		spec.state_move_f3.append(float(sd.get("move_f3", 0.0)))
		spec.state_unstoppable.append(1 if bool(sd.get("unstoppable", false)) else 0)
		spec.state_allow_overlap.append(1 if bool(sd.get("allow_overlap", false)) else 0)
		spec.state_lock_facing.append(1 if bool(sd.get("lock_facing", false)) else 0)
		spec.state_stance_idle.append(1 if bool(sd.get("stance_idle", false)) else 0)
		spec.state_suppress_contact_dist.append(float(sd.get("suppress_contact_dist", -1.0)))
		spec.state_override_false.append(1 if bool(sd.get("override_false", false)) else 0)

		var b_key: String = str(sd.get("front_block", "inherit")).to_lower()
		spec.state_front_block_mode.append(
			int(BLOCK_MAP.get(b_key, CompiledBrainSpec.FrontBlockMode.INHERIT))
		)
		spec.state_extra_vuln.append(float(sd.get("extra_vuln", 0.0)))
		spec.state_non_pierce_mult.append(float(sd.get("non_pierce_mult", 1.0)))

		var a_key: String = str(sd.get("aim_init", sd.get("aim", "keep"))).to_lower()
		spec.state_aim_init_mode.append(int(AIM_MAP.get(a_key, CompiledBrainSpec.AimInitMode.KEEP)))
		spec.state_aim_init_angle.append(float(sd.get("aim_init_angle", 0.0)))
		spec.state_aim_track_sec.append(float(sd.get("aim_track_sec", 0.0)))
		spec.state_aim_track_speed.append(float(sd.get("aim_track_speed", 8.0)))
		spec.state_rot_accum_speed.append(float(sd.get("rot_accum_speed", 0.0)))

		spec.state_telegraph_mode.append(t_mode)
		spec.state_telegraph_f0.append(tf0)
		spec.state_telegraph_f1.append(tf1)
		spec.state_pulse_flashes.append(1 if bool(sd.get("pulse_flashes", false)) else 0)
		spec.state_hide_telegraph_on_enter.append(
			1
			if bool(sd.get("hide_telegraph_on_enter", false))
			else 0
		)
		spec.state_hide_telegraph_on_exit.append(
			1
			if bool(sd.get("hide_telegraph_on_exit", false))
			else 0
		)

		spec.state_anim_clip.append(StringName(str(sd.get("anim_clip", ""))))
		spec.state_anim_fps.append(float(sd.get("anim_fps", 10.0)))
		spec.state_anim_loop.append(1 if bool(sd.get("anim_loop", false)) else 0)
		spec.state_anim_f0.append(int(sd.get("anim_f0", -1)))
		spec.state_anim_f1.append(int(sd.get("anim_f1", -1)))
		spec.state_clear_anim_on_enter.append(1 if bool(sd.get("clear_anim_on_enter", false)) else 0)
		spec.state_clear_anim_on_exit.append(1 if bool(sd.get("clear_anim_on_exit", false)) else 0)

		var w_key: String = str(sd.get("wall_mode", "none")).to_lower()
		spec.state_wall_mode.append(int(WALL_MAP.get(w_key, CompiledBrainSpec.WallMode.NONE)))
		spec.state_wall_target_idx.append(
			int(state_idx_by_name.get(str(sd.get("wall_target", "")), spec.initial_state_idx))
		)
		spec.state_rear_interrupt_ratio.append(float(sd.get("rear_interrupt_ratio", 0.0)))
		spec.state_rear_interrupt_crit.append(1 if bool(sd.get("rear_interrupt_crit", false)) else 0)
		spec.state_rear_interrupt_idx.append(
			int(state_idx_by_name.get(str(sd.get("rear_interrupt_state", "")), -1))
		)

		spec.state_block_rage_stacks.append(int(sd.get("block_rage_stacks", 0)))
		spec.state_block_rage_icd.append(float(sd.get("block_rage_icd", 0.18)))
		spec.state_block_rage_cd_slot.append(int(sd.get("block_rage_cd_slot", 0)))
		spec.state_block_rage_cd_target.append(float(sd.get("block_rage_cd_target", 0.55)))

		var refl_on: bool = bool(sd.get("reflect_active", false))
		spec.state_reflect_active.append(1 if refl_on else 0)
		spec.state_reflect_icd.append(maxf(0.15, float(sd.get("reflect_icd", 0.90))))
		var raw_refl_spd: float = float(sd.get("reflect_orb_speed", 235.0))
		var eff_refl_spd: float = (
			_clamp_proj_speed_for_reaction(
				spec, raw_refl_spd, 0.0, DEFAULT_RANGED_MIN_DIST_PX, enforce_reaction_floor
			)
			if refl_on
			else raw_refl_spd
		)
		spec.state_reflect_orb_speed.append(eff_refl_spd)
		spec.state_reflect_dmg_mult.append(float(sd.get("reflect_dmg_mult", 0.75)))
		spec.state_reflect_taken_mult.append(float(sd.get("reflect_taken_mult", 0.25)))

		var hook_tgt_name: String = str(sd.get("end_hook_target", ""))
		spec.state_end_hook_cone_target_idx.append(int(state_idx_by_name.get(hook_tgt_name, -1)))
		spec.state_end_hook_max_dist.append(float(sd.get("end_hook_max_dist", 285.0)))
		spec.state_end_hook_min_dot.append(float(sd.get("end_hook_min_dot", 0.72)))

		# Compile state op lists (with projectile reaction-window clamping: tau = windup + d_min / v_proj
		# >= 0.55s)
		var windup_before_enter: float = _infer_preceding_windup(
			idx, init_name, raw_states_in, state_idx_by_name
		)
		var min_dist_before_enter: float = _infer_min_trigger_dist(idx, raw_states_in, state_idx_by_name)

		var enter_start: int = spec.op_codes.size()
		for op_v: Variant in sd.get("on_enter", []) as Array:
			if typeof(op_v) == TYPE_DICTIONARY:
				_append_op(
					spec, op_v as Dictionary, windup_before_enter, min_dist_before_enter, enemy_tier,
					enforce_reaction_floor
				)
		spec.state_enter_op_start.append(enter_start)
		spec.state_enter_op_count.append(spec.op_codes.size() - enter_start)

		var tick_start: int = spec.op_codes.size()
		for op_v2: Variant in sd.get("on_tick", []) as Array:
			if typeof(op_v2) == TYPE_DICTIONARY:
				var tick_d: Dictionary = op_v2 as Dictionary
				var tick_delay: float = windup_before_enter + float(tick_d.get("init_delay", 0.0))
				_append_op(spec, tick_d, tick_delay, min_dist_before_enter, enemy_tier, enforce_reaction_floor)
		spec.state_tick_op_start.append(tick_start)
		spec.state_tick_op_count.append(spec.op_codes.size() - tick_start)

		var exit_start: int = spec.op_codes.size()
		for op_v3: Variant in sd.get("on_exit", []) as Array:
			if typeof(op_v3) == TYPE_DICTIONARY:
				_append_op(
					spec, op_v3 as Dictionary, windup_before_enter + dur, min_dist_before_enter, enemy_tier,
					enforce_reaction_floor
				)
		spec.state_exit_op_start.append(exit_start)
		spec.state_exit_op_count.append(spec.op_codes.size() - exit_start)

		# Compile transitions
		var tr_start: int = spec.trans_cond.size()
		for tr_v: Variant in sd.get("transitions", []) as Array:
			if typeof(tr_v) != TYPE_DICTIONARY:
				continue
			var trd: Dictionary = tr_v as Dictionary
			var c_key: String = str(trd.get("cond", "dist_and_cd")).to_lower()
			spec.trans_cond.append(int(COND_MAP.get(c_key, CompiledBrainSpec.CondType.DIST_RANGE_AND_CD)))
			spec.trans_target_idx.append(
				int(state_idx_by_name.get(str(trd.get("to", init_name)), spec.initial_state_idx))
			)
			spec.trans_cd_slot.append(int(trd.get("cd_slot", -1)))
			spec.trans_min_dist.append(float(trd.get("min_dist", 0.0)))
			spec.trans_max_dist.append(float(trd.get("max_dist", 99999.0)))
			spec.trans_use_ellip.append(1 if bool(trd.get("use_ellip", false)) else 0)
			spec.trans_req_ground_los.append(1 if bool(trd.get("req_ground_los", false)) else 0)
			spec.trans_phase_min.append(int(trd.get("phase_min", 1)))
			spec.trans_phase_max.append(int(trd.get("phase_max", 99)))
			spec.trans_cycle_mod.append(int(trd.get("cycle_mod", 0)))
			spec.trans_cycle_rem.append(int(trd.get("cycle_rem", 0)))
			spec.trans_wait_sec.append(float(trd.get("wait_sec", 0.55)))
			spec.trans_stop_px.append(float(trd.get("stop_px", 72.0)))
			spec.trans_pre_inc_cycle.append(1 if bool(trd.get("inc_cycle", false)) else 0)
		spec.state_trans_start.append(tr_start)
		spec.state_trans_count.append(spec.trans_cond.size() - tr_start)

	return spec


static func validate_raw_brain_safety(
	enemy_id: StringName,
	raw_brain: Dictionary,
	base_move_speed: float = 68.0,
	enemy_tier: int = EnemyData.Tier.ELITE
) -> PackedStringArray:
	var compiled: CompiledBrainSpec = compile_brain(enemy_id, raw_brain, base_move_speed, enemy_tier)
	return compiled.compile_warnings


static func _ensure_synth_windup(
	spec: CompiledBrainSpec,
	enemy_id: StringName,
	tgt_name: String,
	tgt_st: Dictionary,
	name_to_raw: Dictionary,
	extra_windups: Array[Dictionary]
) -> String:
	var synth_name: String = "__auto_windup_" + tgt_name
	if not name_to_raw.has(synth_name):
		var req_w: float = MIN_REACTION_WINDOW_SEC + 0.001
		var synth_st: Dictionary = {
			"name": synth_name,
			"duration": req_w,
			"next": tgt_name,
			"move": "stationary",
			"lock_facing": true,
			"stance_idle": true,
			"aim_init": str(tgt_st.get("aim_init", tgt_st.get("aim", "to_player"))),
			"telegraph": "charge_lane",
			"telegraph_f0": 260.0,
			"telegraph_f1": 44.0,
			"hide_telegraph_on_exit": true,
		}
		tgt_st["aim_init"] = "keep"
		name_to_raw[synth_name] = synth_st
		extra_windups.append(synth_st)
	spec.compile_warnings.append(
		"%s: state '%s' requires >=%.2fs red telegraph windup (inserted '%s')"
		% [String(enemy_id), tgt_name, MIN_BURST_OR_FAST_DASH_WINDUP_SEC, synth_name]
	)
	return synth_name


static func _resolve_move_f0(sd: Dictionary, m_key: String, base_move_speed: float) -> float:
	if sd.has("move_f0"):
		return float(sd["move_f0"])
	if m_key in ["dash_constant", "dash_weave", "chase_boost"]:
		if sd.has("speed"):
			return float(sd["speed"]) / maxf(1.0, base_move_speed)
		return float(sd.get("speed_mult", 1.0))
	if m_key == "dash_curve":
		return float(sd.get("start_speed", sd.get("speed", 0.0)))
	if m_key == "lunge_decay":
		return float(sd.get("speed", sd.get("start_speed", 0.0)))
	return float(sd.get("speed_mult", 1.0))


static func _compute_peak_dash_speed_px(
	sd: Dictionary, m_key: String, base_move_speed: float
) -> float:
	var mf0: float = _resolve_move_f0(sd, m_key, base_move_speed)
	if m_key in ["dash_constant", "dash_weave", "chase_boost"]:
		return base_move_speed * mf0
	if m_key == "dash_curve":
		var mf1: float = float(sd.get("move_f1", sd.get("peak_speed", 0.0)))
		return maxf(mf0, mf1)
	if m_key == "lunge_decay":
		return mf0
	return base_move_speed * mf0


static func _state_requires_mandatory_windup(sd: Dictionary, base_move_speed: float) -> bool:
	var unstop: bool = bool(sd.get("unstoppable", false))
	var m_key: String = str(sd.get("move", "approach")).to_lower()
	if unstop:
		if _compute_peak_dash_speed_px(sd, m_key, base_move_speed) > FAST_UNSTOPPABLE_DASH_SPEED_PX:
			return true
	for list_key: String in ["on_enter", "on_tick", "on_exit"]:
		for op_v: Variant in sd.get(list_key, []) as Array:
			if typeof(op_v) == TYPE_DICTIONARY:
				var op_name: String = str((op_v as Dictionary).get("op", "")).to_lower()
				if op_name in ["melee_sector_hit", "melee_box_hit", "dash_shield_hit"]:
					return true
	return false


static func _infer_preceding_windup(
	target_idx: int,
	init_name: String,
	raw_states: Array,
	idx_map: Dictionary
) -> float:
	var target_name: String = str((raw_states[target_idx] as Dictionary).get("name", ""))
	if target_name == init_name:
		return 0.0
	var found_any: bool = false
	var min_windup: float = 9999.0
	for i: int in range(raw_states.size()):
		if i == target_idx:
			continue
		var sd: Dictionary = raw_states[i] as Dictionary
		var dur: float = maxf(0.0, float(sd.get("duration", 0.0)))
		var nxt: String = str(sd.get("next", sd.get("timeout_next", "")))
		if dur > 0.0 and nxt == target_name:
			found_any = true
			min_windup = minf(min_windup, dur)
		for tr_v: Variant in sd.get("transitions", []) as Array:
			if typeof(tr_v) == TYPE_DICTIONARY and str((tr_v as Dictionary).get("to", "")) == target_name:
				found_any = true
				min_windup = minf(min_windup, dur)
	var _unused: int = idx_map.size()
	return min_windup if found_any else 0.0


static func _infer_min_trigger_dist(
	target_idx: int, raw_states: Array, idx_map: Dictionary
) -> float:
	var target_name: String = str((raw_states[target_idx] as Dictionary).get("name", ""))
	for sd_v: Variant in raw_states:
		var sd: Dictionary = sd_v as Dictionary
		for tr_v: Variant in sd.get("transitions", []) as Array:
			if typeof(tr_v) == TYPE_DICTIONARY:
				var tr_item2: Dictionary = tr_v as Dictionary
				if str(tr_item2.get("to", "")) == target_name:
					var md: float = float(tr_item2.get("min_dist", 0.0))
					if md > 0.0:
						return md
	var _unused: int = idx_map.size()
	return DEFAULT_RANGED_MIN_DIST_PX


static func _clamp_proj_speed_for_reaction(
	spec: CompiledBrainSpec,
	raw_speed: float,
	windup_sec: float,
	min_dist_px: float,
	enforce_reaction_floor: bool = true
) -> float:
	var spd: float = maxf(40.0, raw_speed)
	if windup_sec >= MIN_REACTION_WINDOW_SEC:
		return spd
	var eff_dist: float = maxf(96.0, min_dist_px)
	var rem_tau: float = MIN_REACTION_WINDOW_SEC - windup_sec
	var max_allowed_spd: float = eff_dist / maxf(0.05, rem_tau)
	if spd > max_allowed_spd + 1.0:
		if enforce_reaction_floor:
			spec.compile_warnings.append(
				"%s: projectile speed %.1f clamped to %.1f to preserve >=%.2fs reaction window"
				% [String(spec.enemy_id), spd, max_allowed_spd, MIN_REACTION_WINDOW_SEC]
			)
			return max_allowed_spd
		spec.compile_warnings.append(
			"%s: projectile speed %.1f yields reaction window %.2fs < %.2fs (advisory)"
			% [String(spec.enemy_id), spd, windup_sec + eff_dist / spd, MIN_REACTION_WINDOW_SEC]
		)
	return spd


static func _append_op(
	spec: CompiledBrainSpec,
	od: Dictionary,
	windup_sec: float,
	min_dist_px: float,
	enemy_tier: int = EnemyData.Tier.ELITE,
	enforce_reaction_floor: bool = true
) -> void:
	var op_key: String = str(od.get("op", "")).to_lower()
	var code: int = int(OP_MAP.get(op_key, CompiledBrainSpec.OpCode.NOP))
	if code == CompiledBrainSpec.OpCode.NOP:
		return
	if code == CompiledBrainSpec.OpCode.EMIT_SFX:
		var sfx_req: String = str(od.get("sfx", ""))
		if enemy_tier == EnemyData.Tier.NORMAL:
			spec.compile_warnings.append(
				"%s: normal-tier enemy forbidden from emit_sfx '%s'"
				% [String(spec.enemy_id), sfx_req]
			)
			return
		if sfx_req in AudioSpec.HERO_RESERVED_SFX_KEYS:
			spec.compile_warnings.append(
				"%s: enemy forbidden from borrowing hero SFX '%s'"
				% [String(spec.enemy_id), sfx_req]
			)
			return

	spec.op_codes.append(code)
	spec.op_period_sec.append(float(od.get("period", 0.0)))
	spec.op_init_delay_sec.append(float(od.get("init_delay", 0.0)))

	var i0: int = 0
	var i1: int = 0
	var i2: int = 0
	var i3: int = 0
	var f0: float = 0.0
	var f1: float = 0.0
	var f2: float = 0.0
	var f3: float = 0.0
	var f4: float = 0.0
	var f5: float = 0.0
	var s0: StringName = &""
	var str_v: String = ""

	match code:
		CompiledBrainSpec.OpCode.SET_CD:
			i0 = int(od.get("slot", 0))
			i1 = 1 if bool(od.get("enrage_mult", false)) else 0
			i2 = 1 if bool(od.get("is_min_clamp", false)) else 0
			f0 = float(od.get("sec", od.get("value", 2.5)))
			f1 = float(od.get("phase2_sec", f0))
			f2 = float(od.get("phase3_sec", f1))
			f3 = float(od.get("alt_odd_sec", -1.0))

		CompiledBrainSpec.OpCode.EMIT_SFX:
			str_v = str(od.get("sfx", ""))

		CompiledBrainSpec.OpCode.EMIT_TELEGRAPH_SIGNAL:
			s0 = StringName(str(od.get("kind", "")))

		CompiledBrainSpec.OpCode.EMIT_IMPACT_SIGNAL:
			s0 = StringName(str(od.get("kind", "")))
			f0 = float(od.get("fwd_offset", 0.0))

		CompiledBrainSpec.OpCode.FLASH_BEHAVIOR:
			f0 = float(od.get("uv_x", 0.72))
			f1 = float(od.get("uv_y", 0.50))
			f2 = float(od.get("r", 1.0))
			f3 = float(od.get("g", 0.24))
			f4 = float(od.get("b", 0.34))
			f5 = float(od.get("dur", 0.22))

		CompiledBrainSpec.OpCode.FIRE_ORB_FAN:
			i0 = int(od.get("count", 1))
			i1 = int(od.get("count_p2", i0))
			i2 = int(od.get("count_p3", i1))
			var cut_k: String = str(od.get("cut", "all")).to_lower()
			i3 = int(
				CUT_MAP.get(cut_k, CompiledBrainSpec.CutMode.ALL)
			) | ((int(od.get("skip_idx", -1)) + 1) << 8)
			if bool(od.get("use_torso", false)):
				i3 |= (1 << 16)
			f0 = _clamp_proj_speed_for_reaction(
				spec, float(od.get("speed", 225.0)), windup_sec, min_dist_px, enforce_reaction_floor
			)
			f1 = float(od["dmg_mult"]) if od.has("dmg_mult") else (
				float(od["damage"]) / 16.0
				if od.has("damage")
				else 1.0
			)
			if od.has("spread_rad"):
				f2 = float(od["spread_rad"])
			elif od.has("spread_deg"):
				var deg_total: float = float(od["spread_deg"])
				f2 = deg_to_rad(
					deg_total / maxf(1.0, float(maxi(1, i0 - 1)))
				) if i0 > 1 else deg_to_rad(deg_total)
			else:
				f2 = 0.22
			f3 = float(od.get("angle_offset", 0.0))

		CompiledBrainSpec.OpCode.FIRE_ORB_RING:
			i0 = int(od.get("count", 6))
			var cut_kr: String = str(od.get("cut", "even")).to_lower()
			i1 = int(CUT_MAP.get(cut_kr, CompiledBrainSpec.CutMode.EVEN))
			i2 = 1 if bool(od.get("use_rot_accum", false)) else 0
			i3 = 1 if bool(od.get("use_torso", false)) else 0
			f0 = _clamp_proj_speed_for_reaction(
				spec, float(od.get("speed", 230.0)), windup_sec, min_dist_px, enforce_reaction_floor
			)
			f1 = float(od["dmg_mult"]) if od.has("dmg_mult") else (
				float(od["damage"]) / 16.0
				if od.has("damage")
				else 1.0
			)
			f2 = float(od.get("spin_step", 0.0))
			f3 = _clamp_proj_speed_for_reaction(
				spec, float(od.get("speed_uncut", f0)), windup_sec, min_dist_px, enforce_reaction_floor
			)
			f4 = float(od.get("base_offset", 0.0))

		CompiledBrainSpec.OpCode.FIRE_REVERSE_ORB:
			i0 = 1 if bool(od.get("cut", true)) else 0
			f0 = _clamp_proj_speed_for_reaction(
				spec, float(od.get("speed", 220.0)), windup_sec, min_dist_px, enforce_reaction_floor
			)
			f1 = float(od["dmg_mult"]) if od.has("dmg_mult") else (
				float(od["damage"]) / 16.0
				if od.has("damage")
				else 1.0
			)

		CompiledBrainSpec.OpCode.CAST_SIGIL:
			i0 = int(od.get("ring_count", 1))
			i1 = 1 if bool(od.get("only_even_cycle", false)) else 0
			i2 = 1 if bool(od.get("diamond_pillars", false)) else 0
			f0 = float(od.get("radius", 72.0))
			f1 = float(od.get("dmg_mult", 1.25))
			f2 = float(od.get("ring_offset", 0.0))

		CompiledBrainSpec.OpCode.EMIT_HAZARD:
			s0 = StringName(str(od.get("kind", "")))
			i0 = int(od.get("count", 1))
			i1 = 1 if bool(od.get("cardinal_cross", false)) else 0
			i2 = 1 if bool(od.get("at_ahead_player", false)) else 0
			i3 = 1 if bool(od.get("half_dist_wall", false)) else 0
			f0 = float(od.get("radius", 56.0))
			f1 = float(od.get("dmg_mult", 0.0))
			f2 = float(od.get("duration", 3.2))
			f3 = float(od.get("fwd_offset", 0.0))
			f4 = float(od.get("perp_step", 0.0))
			f5 = float(od.get("fuse_step", 0.0))

		CompiledBrainSpec.OpCode.SPAWN_MINIONS:
			s0 = StringName(str(od.get("enemy_id", "")))
			i0 = int(od.get("count", 1))
			i1 = 1 if bool(od.get("at_player", false)) else 0

		CompiledBrainSpec.OpCode.MELEE_SECTOR_HIT:
			s0 = StringName(str(od.get("impact_kind", "shield_slam")))
			f0 = float(od.get("radius", 128.0))
			f1 = float(od.get("half_cos", -0.09))
			f2 = float(od.get("point_blank_px", 56.0))
			f3 = float(od.get("dmg_mult", 1.20))
			f4 = float(od.get("knockback", 210.0))
			f5 = float(od.get("impact_offset", 38.0))

		CompiledBrainSpec.OpCode.MELEE_BOX_HIT:
			s0 = StringName(str(od.get("impact_kind", "shield_shove")))
			f0 = float(od.get("len_px", 168.0))
			f1 = float(od.get("half_width_px", 52.0))
			f2 = float(od.get("point_blank_px", 56.0))
			f3 = float(od.get("dmg_mult", 1.90))
			f4 = float(od.get("knockback", 600.0))
			f5 = float(od.get("max_prog", 0.60))

		CompiledBrainSpec.OpCode.DASH_SHIELD_HIT:
			s0 = StringName(str(od.get("impact_kind", "shield_charge_hit")))
			f0 = float(od.get("front_offset", 22.0))
			f1 = float(od.get("hit_radius", 54.0))
			f2 = float(od.get("body_radius", 46.0))
			f3 = float(od.get("dmg_mult", 1.35))
			f4 = float(od.get("knockback", 240.0))
			f5 = float(od.get("side_skew", 0.25))

		CompiledBrainSpec.OpCode.TETHER_PULL_STEP:
			str_v = str(od.get("end_sfx", "enemy_chain_hook"))
			f0 = float(od.get("pull_speed", 175.0))
			f1 = float(od.get("end_slam_range", 115.0))
			f2 = float(od.get("end_slam_dmg_mult", 1.25))
			f3 = float(od.get("end_slam_kb", 180.0))

		CompiledBrainSpec.OpCode.PLAYER_PULL:
			f0 = float(od.get("pull_speed", 84.0))
			f1 = float(od.get("duration", 1.65))

		CompiledBrainSpec.OpCode.PLAYER_LIGHT_SUPPRESS:
			f0 = float(od.get("pct", 0.22))
			f1 = float(od.get("duration", 3.0))

		CompiledBrainSpec.OpCode.ALLY_BUFF_AOE:
			i0 = 1 if bool(od.get("exclude_same_id", false)) else 0
			f0 = float(od.get("radius", 240.0))
			f1 = float(od.get("haste_dur", 3.5))
			f2 = float(od.get("haste_mult", 1.22))
			f3 = float(od.get("heal_pct", 0.0))
			f4 = float(od.get("heal_icd", 12.0))

		CompiledBrainSpec.OpCode.SELF_SIPHON_HEAL:
			i0 = int(od.get("max_stacks", 6))
			f0 = float(od.get("heal_pct", 0.06))
			f1 = float(od.get("heal_icd", 0.5))

		CompiledBrainSpec.OpCode.TEMPO_TOGGLE:
			f0 = float(od.get("fast_mult", 1.55))
			f1 = float(od.get("slow_mult", 0.42))
			f2 = float(od.get("duration", 2.8))

		CompiledBrainSpec.OpCode.BLINK_STEP:
			f0 = float(od.get("max_step_px", 56.0))
			f1 = float(od.get("stop_margin_px", 28.0))

	spec.op_i0.append(i0)
	spec.op_i1.append(i1)
	spec.op_i2.append(i2)
	spec.op_i3.append(i3)
	spec.op_f0.append(f0)
	spec.op_f1.append(f1)
	spec.op_f2.append(f2)
	spec.op_f3.append(f3)
	spec.op_f4.append(f4)
	spec.op_f5.append(f5)
	spec.op_s0.append(s0)
	spec.op_str.append(str_v)
