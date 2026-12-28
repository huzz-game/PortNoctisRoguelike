class_name EnemyBrainCatalog
extends RefCounted
## Pure JSON-compatible declarative combat brain definitions for all official monsters,
## elites, mini-bosses, and region/final bosses.
## Dogfoods the exact `"brain"` schema consumed by `BrainCompiler` -> `StateMachineRunner`
## for external Mod `enemies/*.json` definitions (zero bespoke `.gd` behavior scripts).

const BRAINS: Dictionary = {
	# === #13 锈甲潮卫 (Heavy Tower-Shield Juggernaut Elite) ===
	"rust_guard": {
		"allow_threat_sense": true,
		"initial_state": "march",
		"stun_interrupt_state": "guard_break",
		"cooldowns": [
			{"init": 1.40, "tick_always": false, "enrage_rate": true},
			{"init": 0.35, "tick_always": false, "enrage_rate": true},
		],
		"states": [
			{
				"name": "march",
				"move": "guard_march",
				"move_f0": 0.42,
				"move_f1": 72.0,
				"lock_facing": true,
				"suppress_contact_dist": 40.0,
				"clear_anim_on_enter": true,
				"hide_telegraph_on_enter": true,
				"block_rage_stacks": 3,
				"block_rage_icd": 0.18,
				"block_rage_cd_slot": 0,
				"block_rage_cd_target": 0.55,
				"transitions": [
					{
						"cond": "dist_and_cd",
						"to": "slam_windup",
						"cd_slot": 1,
						"min_dist": 0.0,
						"max_dist": 86.0,
						"use_ellip": true,
					},
					{
						"cond": "dist_and_cd",
						"to": "charge_windup",
						"cd_slot": 0,
						"min_dist": 110.0,
						"max_dist": 350.0,
						"req_ground_los": true,
					},
					{
						"cond": "standoff_accum",
						"to": "pressure_buildup",
						"cd_slot": 1,
						"max_dist": 118.0,
						"wait_sec": 0.55,
						"stop_px": 72.0,
					},
				],
			},
			{
				"name": "pressure_buildup",
				"duration": 1.75,
				"next": "shield_shove",
				"move": "stationary",
				"lock_facing": true,
				"suppress_contact_dist": 40.0,
				"aim_init": "to_player",
				"aim_track_sec": 0.58,
				"aim_track_speed": 5.5,
				"telegraph": "charge_lane",
				"telegraph_f0": 168.0,
				"telegraph_f1": 96.0,
				"pulse_flashes": true,
				"anim_clip": "charge",
				"anim_fps": 2.4,
				"anim_loop": false,
				"anim_f0": 0,
				"anim_f1": 3,
				"rear_interrupt_ratio": 0.06,
				"rear_interrupt_crit": true,
				"rear_interrupt_state": "guard_break",
				"on_enter": [
					{
						"op": "flash_behavior", "uv_x": 0.72, "uv_y": 0.50, "r": 1.0, "g": 0.22, "b": 0.32,
						"dur": 0.24
					},
					{"op": "emit_telegraph_signal", "kind": "pressure_buildup"},
				],
				"transitions": [
					{
						"cond": "elapsed_and_dist_gt",
						"to": "charge_rush_direct",
						"wait_sec": 0.72,
						"min_dist": 185.0,
					},
				],
			},
			{
				"name": "shield_shove",
				"duration": 0.44,
				"next": "shove_recover",
				"move": "lunge_decay",
				"move_f0": 285.0,
				"unstoppable": true,
				"lock_facing": true,
				"suppress_contact_dist": 0.0,
				"hide_telegraph_on_enter": true,
				"anim_clip": "attack",
				"anim_fps": 11.0,
				"anim_loop": false,
				"anim_f0": 3,
				"anim_f1": 6,
				"on_enter": [
					{"op": "set_cd", "slot": 1, "sec": 2.6},
					{"op": "emit_impact_signal", "kind": "shield_shove", "fwd_offset": 46.0},
					{
						"op": "melee_box_hit", "len_px": 168.0, "half_width_px": 52.0, "point_blank_px": 56.0,
						"dmg_mult": 1.90, "knockback": 600.0, "max_prog": 0.60
					},
				],
				"on_tick": [
					{
						"op": "melee_box_hit", "len_px": 168.0, "half_width_px": 52.0, "point_blank_px": 56.0,
						"dmg_mult": 1.90, "knockback": 600.0, "max_prog": 0.60
					},
				],
			},
			{
				"name": "shove_recover",
				"duration": 0.60,
				"next": "march",
				"move": "stationary",
				"lock_facing": true,
				"suppress_contact_dist": 0.0,
				"hide_telegraph_on_enter": true,
				"anim_clip": "charge",
				"anim_fps": 5.0,
				"anim_loop": false,
				"anim_f0": 11,
				"anim_f1": 12,
			},
			{
				"name": "charge_windup",
				"duration": 0.62,
				"next": "charge_rush",
				"move": "stationary",
				"lock_facing": true,
				"aim_init": "to_player",
				"aim_track_sec": 0.20,
				"aim_track_speed": 8.0,
				"telegraph": "charge_lane",
				"telegraph_f0": 295.0,
				"telegraph_f1": 58.0,
				"anim_clip": "charge",
				"anim_fps": 7.0,
				"anim_loop": false,
				"anim_f0": 0,
				"anim_f1": 3,
				"rear_interrupt_ratio": 0.06,
				"rear_interrupt_crit": true,
				"rear_interrupt_state": "guard_break",
				"on_enter": [
					{
						"op": "flash_behavior", "uv_x": 0.74, "uv_y": 0.50, "r": 1.0, "g": 0.24, "b": 0.34,
						"dur": 0.22
					},
					{"op": "emit_telegraph_signal", "kind": "shield_charge"},
				],
			},
			{
				"name": "charge_rush",
				"duration": 0.66,
				"next": "charge_recover",
				"move": "dash_curve",
				"move_f0": 460.0,
				"move_f1": 310.0,
				"unstoppable": true,
				"allow_overlap": true,
				"lock_facing": true,
				"suppress_contact_dist": 0.0,
				"hide_telegraph_on_enter": true,
				"anim_clip": "charge",
				"anim_fps": 14.0,
				"anim_loop": true,
				"anim_f0": 4,
				"anim_f1": 10,
				"wall_mode": "headon_to_state",
				"wall_target": "guard_break",
				"on_enter": [
					{"op": "emit_impact_signal", "kind": "shield_charge_launch", "fwd_offset": 0.0},
				],
				"on_tick": [
					{
						"op": "dash_shield_hit", "front_offset": 22.0, "hit_radius": 54.0, "body_radius": 46.0,
						"dmg_mult": 1.35, "knockback": 240.0, "side_skew": 0.25, "impact_kind": "shield_charge_hit"
					},
				],
			},
			{
				"name": "charge_rush_direct",
				"duration": 0.66,
				"next": "charge_recover",
				"move": "dash_curve",
				"move_f0": 460.0,
				"move_f1": 310.0,
				"aim_init": "to_player",
				"unstoppable": true,
				"allow_overlap": true,
				"lock_facing": true,
				"suppress_contact_dist": 0.0,
				"hide_telegraph_on_enter": true,
				"anim_clip": "charge",
				"anim_fps": 14.0,
				"anim_loop": true,
				"anim_f0": 4,
				"anim_f1": 10,
				"wall_mode": "headon_to_state",
				"wall_target": "guard_break",
				"on_enter": [
					{"op": "emit_impact_signal", "kind": "shield_charge_launch", "fwd_offset": 0.0},
				],
				"on_tick": [
					{
						"op": "dash_shield_hit", "front_offset": 22.0, "hit_radius": 54.0, "body_radius": 46.0,
						"dmg_mult": 1.35, "knockback": 240.0, "side_skew": 0.25, "impact_kind": "shield_charge_hit"
					},
				],
			},
			{
				"name": "charge_recover",
				"duration": 1.05,
				"next": "march",
				"move": "skid_recover",
				"move_f0": 110.0,
				"lock_facing": true,
				"hide_telegraph_on_enter": true,
				"anim_clip": "charge",
				"anim_fps": 6.0,
				"anim_loop": false,
				"anim_f0": 11,
				"anim_f1": 12,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 4.6},
				],
			},
			{
				"name": "slam_windup",
				"duration": 0.50,
				"next": "slam_impact",
				"move": "stationary",
				"lock_facing": true,
				"aim_init": "to_player",
				"telegraph": "sector",
				"telegraph_f0": 128.0,
				"telegraph_f1": -0.09,
				"anim_clip": "attack",
				"anim_fps": 6.5,
				"anim_loop": false,
				"anim_f0": 0,
				"anim_f1": 2,
				"on_enter": [
					{"op": "emit_telegraph_signal", "kind": "shield_slam"},
				],
			},
			{
				"name": "slam_impact",
				"duration": 0.38,
				"next": "march",
				"move": "stationary",
				"unstoppable": true,
				"lock_facing": true,
				"suppress_contact_dist": 0.0,
				"hide_telegraph_on_enter": true,
				"anim_clip": "attack",
				"anim_fps": 11.5,
				"anim_loop": false,
				"anim_f0": 3,
				"anim_f1": 6,
				"on_enter": [
					{"op": "set_cd", "slot": 1, "sec": 2.6},
					{
						"op": "melee_sector_hit", "radius": 128.0, "half_cos": -0.09, "point_blank_px": 56.0,
						"dmg_mult": 1.20, "knockback": 210.0, "impact_kind": "shield_slam", "impact_offset": 38.0
					},
				],
			},
			{
				"name": "guard_break",
				"duration": 2.20,
				"next": "march",
				"move": "stationary",
				"lock_facing": true,
				"suppress_contact_dist": 0.0,
				"front_block": "off",
				"extra_vuln": 0.25,
				"hide_telegraph_on_enter": true,
				"anim_clip": "guard_break",
				"anim_fps": 9.0,
				"anim_loop": false,
				"anim_f0": 0,
				"anim_f1": 8,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.2, "is_min_clamp": true},
					{
						"op": "flash_behavior", "uv_x": 0.56, "uv_y": 0.50, "r": 0.58, "g": 0.94, "b": 1.0,
						"dur": 0.24
					},
					{"op": "emit_guard_broken"},
				],
			},
		],
	},

	# === #18 深潮拟态·海市 (Region 1 Boss — deterministic P1/P2/P3 casting, zero Time.get_ticks_msec) ===
	"haishi_boss": {
		"handles_boss_casting": true,
		"allow_threat_sense": true,
		"phase_locks": [0.60, 0.30],
		"phase_cd0_reset": 1.1,
		"cooldowns": [{"init": 1.7}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"rot_accum_speed": 2.0,
				"transitions": [
					{
						"cond": "dist_and_cd", "to": "cast_p1", "cd_slot": 0, "max_dist": 640.0, "phase_min": 1,
						"phase_max": 1, "inc_cycle": true
					},
					{
						"cond": "dist_and_cd", "to": "cast_p2", "cd_slot": 0, "max_dist": 640.0, "phase_min": 2,
						"phase_max": 2, "inc_cycle": true
					},
					{
						"cond": "dist_and_cd", "to": "cast_p3", "cd_slot": 0, "max_dist": 640.0, "phase_min": 3,
						"phase_max": 99, "inc_cycle": true
					},
				],
			},
			{
				"name": "cast_p1",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.6, "enrage_mult": true},
					{
						"op": "fire_orb_fan", "count": 5, "spread_rad": 0.24, "speed": 225.0, "dmg_mult": 1.0,
						"cut": "even"
					},
				],
			},
			{
				"name": "cast_p2",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.2, "enrage_mult": true},
					{"op": "cast_sigil", "ring_count": 3, "ring_offset": 95.0, "radius": 72.0, "dmg_mult": 1.30},
					{
						"op": "fire_orb_fan", "count": 4, "spread_rad": 0.30, "speed": 240.0, "dmg_mult": 1.0,
						"cut": "none"
					},
				],
			},
			{
				"name": "cast_p3",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"rot_accum_speed": 2.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 1.65, "enrage_mult": true},
					{
						"op": "fire_orb_ring", "count": 8, "speed": 245.0, "dmg_mult": 1.10, "cut": "even",
						"use_rot_accum": true
					},
					{"op": "cast_sigil", "radius": 76.0, "dmg_mult": 1.35},
				],
			},
		],
	},

	# === #54 玄溟 · 深海古骸 (True Final Boss) ===
	"noctos_leviathan": {
		"handles_boss_casting": true,
		"allow_threat_sense": true,
		"phase_locks": [0.60, 0.30],
		"phase_cd0_reset": 1.2,
		"phase_anim_clip": "phase",
		"phase_sfx_key": "enemy_leviathan_roar",
		"phase2_light_suppress_pct": 0.42,
		"phase2_light_suppress_dur": 6.0,
		"phase3_energy_grant": 1.5,
		"eclipse_shell": {
			"phase_trigger": 2,
			"shatter_phase": 3,
			"duration_sec": 24.0,
			"dmg_mult": 0.10,
			"shave_tag": "mechanic.starlight_beacon",
			"tag_shave_sec": 4.0,
			"normal_shave_sec": 0.6,
			"shatter_sfx": "enemy_leviathan_roar",
		},
		"relay_hp_ratio": 0.15,
		"relay_min_phase": 3,
		"relay_energy_bars": 3.0,
		"cooldowns": [{"init": 2.0}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{
						"cond": "dist_and_cd", "to": "p1_maw", "cd_slot": 0, "max_dist": 680.0, "phase_min": 1,
						"phase_max": 1, "cycle_mod": 2, "cycle_rem": 1, "inc_cycle": true
					},
					{
						"cond": "dist_and_cd", "to": "p1_sigil", "cd_slot": 0, "max_dist": 680.0, "phase_min": 1,
						"phase_max": 1, "cycle_mod": 2, "cycle_rem": 0, "inc_cycle": true
					},
					{
						"cond": "dist_and_cd", "to": "p2_eclipse", "cd_slot": 0, "max_dist": 680.0, "phase_min": 2,
						"phase_max": 2, "inc_cycle": true
					},
					{
						"cond": "dist_and_cd", "to": "p3_finale", "cd_slot": 0, "max_dist": 680.0, "phase_min": 3,
						"phase_max": 99, "inc_cycle": true
					},
				],
			},
			{
				"name": "p1_maw",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "gravity_maw",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.6},
					{"op": "emit_sfx", "sfx": "enemy_leviathan_roar"},
					{"op": "player_pull", "pull_speed": 84.0, "duration": 1.65},
					{
						"op": "fire_orb_fan", "count": 7, "spread_rad": 0.22, "speed": 230.0, "dmg_mult": 1.0,
						"cut": "even", "skip_idx": 3
					},
				],
			},
			{
				"name": "p1_sigil",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "leviathan_charge",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.6},
					{"op": "cast_sigil", "radius": 84.0, "dmg_mult": 1.35},
				],
			},
			{
				"name": "p2_eclipse",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "eclipse_roar",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.3},
					{"op": "emit_sfx", "sfx": "enemy_leviathan_roar"},
					{"op": "player_light_suppress", "pct": 0.38, "duration": 3.2},
					{"op": "cast_sigil", "radius": 78.0, "dmg_mult": 1.30},
					{
						"op": "fire_orb_ring", "count": 8, "speed": 235.0, "dmg_mult": 1.0, "spin_step": 0.28,
						"cut": "odd"
					},
				],
			},
			{
				"name": "p3_finale",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "cast",
				"anim_fps": 11.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 1.85},
					{"op": "emit_sfx", "sfx": "enemy_leviathan_roar"},
					{
						"op": "fire_orb_ring", "count": 10, "speed": 255.0, "dmg_mult": 1.05, "spin_step": 0.35,
						"cut": "even"
					},
					{"op": "cast_sigil", "radius": 82.0, "dmg_mult": 1.35, "only_even_cycle": true},
				],
			},
		],
	},

	# === #52 残日狱卒 (Region 3 Boss) ===
	"dying_sun_jailer": {
		"handles_boss_casting": true,
		"allow_threat_sense": true,
		"ceasefire_relic_id": "zero_pass",
		"ceasefire_range": 200.0,
		"phase_locks": [0.60, 0.30],
		"phase_cd0_reset": 1.1,
		"phase_anim_clip": "phase",
		"phase_sfx_key": "enemy_sun_spear",
		"phase2_diamond_pillars": true,
		"cooldowns": [{"init": 2.0}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{
						"cond": "dist_and_cd", "to": "lunge_windup", "cd_slot": 0, "max_dist": 600.0, "cycle_mod": 3,
						"cycle_rem": 1, "inc_cycle": true
					},
					{
						"cond": "dist_and_cd", "to": "chain_array", "cd_slot": 0, "max_dist": 600.0, "phase_min": 2,
						"cycle_mod": 3, "cycle_rem": 2, "inc_cycle": true
					},
					{"cond": "dist_and_cd", "to": "sun_sweep", "cd_slot": 0, "max_dist": 600.0, "inc_cycle": true},
				],
			},
			{
				"name": "lunge_windup",
				"duration": 0.65,
				"next": "lunge_rush",
				"move": "stationary",
				"lock_facing": true,
				"stance_idle": true,
				"aim_init": "to_player",
				"telegraph": "charge_lane",
				"telegraph_f0": 320.0,
				"telegraph_f1": 42.0,
				"hide_telegraph_on_exit": true,
				"anim_clip": "spear_lunge",
				"anim_fps": 12.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.6, "phase2_sec": 2.6, "phase3_sec": 1.85},
				],
			},
			{
				"name": "lunge_rush",
				"duration": 0.48,
				"next": "march",
				"move": "dash_constant",
				"move_f0": 4.6,
				"unstoppable": true,
				"lock_facing": true,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "emit_sfx", "sfx": "enemy_sun_spear"},
				],
			},
			{
				"name": "chain_array",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "chain_array",
				"anim_fps": 11.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 3.0, "phase2_sec": 3.0, "phase3_sec": 2.2},
					{"op": "emit_sfx", "sfx": "enemy_chain_hook"},
					{"op": "cast_sigil", "diamond_pillars": true},
				],
			},
			{
				"name": "sun_sweep",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "sun_sweep",
				"anim_fps": 12.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.4, "phase2_sec": 2.4, "phase3_sec": 1.75},
					{"op": "emit_sfx", "sfx": "enemy_sun_spear"},
					{
						"op": "fire_orb_fan", "count": 5, "count_p2": 7, "count_p3": 9, "spread_rad": 0.18,
						"speed": 250.0, "dmg_mult": 1.0, "cut": "odd"
					},
				],
			},
		],
	},

	# === #35 黄金船骸·贪婪号 (Region 2 Boss) ===
	"greed_galleon": {
		"handles_boss_casting": true,
		"allow_threat_sense": true,
		"phase_locks": [0.60, 0.30],
		"phase_cd0_reset": 1.2,
		"phase_anim_clip": "cast",
		"phase_sfx_key": "enemy_cannon_boom",
		"phase2_spawn_minion_id": "drown_jelly",
		"phase2_spawn_minion_count": 3,
		"cooldowns": [{"init": 2.2}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{
						"cond": "dist_and_cd", "to": "ram_windup", "cd_slot": 0, "max_dist": 620.0, "phase_min": 3,
						"cycle_mod": 2, "cycle_rem": 0, "inc_cycle": true
					},
					{
						"cond": "dist_and_cd", "to": "anchor_pull", "cd_slot": 0, "max_dist": 620.0, "phase_min": 2,
						"cycle_mod": 2, "cycle_rem": 1, "inc_cycle": true
					},
					{"cond": "dist_and_cd", "to": "broadside", "cd_slot": 0, "max_dist": 620.0, "inc_cycle": true},
				],
			},
			{
				"name": "ram_windup",
				"duration": 0.95,
				"next": "ram_rush",
				"move": "stationary",
				"lock_facing": true,
				"stance_idle": true,
				"aim_init": "horizontal_bias",
				"telegraph": "charge_lane",
				"telegraph_f0": 460.0,
				"telegraph_f1": 96.0,
				"hide_telegraph_on_exit": true,
				"anim_clip": "cast",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 4.6},
				],
			},
			{
				"name": "ram_rush",
				"duration": 0.85,
				"next": "grounded_vuln",
				"move": "dash_constant",
				"move_f0": 4.2,
				"unstoppable": true,
				"allow_overlap": true,
				"lock_facing": true,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "emit_sfx", "sfx": "enemy_cannon_boom"},
				],
			},
			{
				"name": "grounded_vuln",
				"duration": 2.20,
				"next": "march",
				"move": "stationary",
				"stance_idle": true,
				"extra_vuln": 0.30,
			},
			{
				"name": "anchor_pull",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "broadside_salvo",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 3.0},
					{"op": "emit_sfx", "sfx": "enemy_chain_hook"},
					{"op": "player_pull", "pull_speed": 115.0, "duration": 0.45},
					{"op": "cast_sigil", "radius": 82.0, "dmg_mult": 1.35},
					{"op": "spawn_minions", "enemy_id": "drown_jelly", "count": 2},
				],
			},
			{
				"name": "broadside",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "broadside_salvo",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.6, "phase2_sec": 2.1, "phase3_sec": 2.1},
					{"op": "emit_sfx", "sfx": "enemy_cannon_boom"},
					{
						"op": "fire_orb_fan", "count": 5, "count_p2": 7, "count_p3": 7, "spread_rad": 0.20,
						"speed": 235.0, "dmg_mult": 1.0, "cut": "odd"
					},
				],
			},
		],
	},

	# === #34 白骨海妖·塞壬 (Region 2 Mini-Boss) ===
	"siren_bone": {
		"handles_boss_casting": true,
		"cooldowns": [{"init": 2.0}],
		"states": [
			{
				"name": "orbit",
				"move": "orbit_spiral",
				"move_f0": -0.35,
				"move_f1": 0.45,
				"move_f2": 0.85,
				"move_f3": 230.0,
				"transitions": [
					{
						"cond": "dist_and_cd", "to": "dirge_cast", "cd_slot": 0, "max_dist": 560.0, "inc_cycle": true
					},
				],
			},
			{
				"name": "dirge_cast",
				"duration": 0.05,
				"next": "orbit",
				"move": "orbit_spiral",
				"move_f0": -0.35,
				"move_f1": 0.45,
				"move_f2": 0.85,
				"move_f3": 230.0,
				"anim_clip": "siren_dirge",
				"anim_fps": 11.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.5, "enrage_mult": true},
					{"op": "emit_sfx", "sfx": "enemy_siren_dirge"},
					{"op": "player_light_suppress", "pct": 0.22, "duration": 3.0},
					{
						"op": "fire_orb_ring", "count": 6, "speed": 225.0, "speed_uncut": 245.0, "dmg_mult": 1.0,
						"spin_step": 0.45, "cut": "cycle_alt"
					},
					{"op": "cast_sigil", "radius": 72.0, "dmg_mult": 1.25, "only_even_cycle": true},
				],
			},
		],
	},

	# === #51 第十三声敲钟人 (Region 3 Mini-Boss) ===
	"thirteenth_ringer": {
		"handles_boss_casting": true,
		"cooldowns": [{"init": 2.0}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "bell_toll", "cd_slot": 0, "max_dist": 580.0, "inc_cycle": true},
				],
			},
			{
				"name": "bell_toll",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "bell_toll_slam",
				"anim_fps": 11.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 3.1, "enrage_mult": true},
					{"op": "emit_sfx", "sfx": "enemy_clock_toll"},
					{"op": "tempo_toggle", "fast_mult": 1.55, "slow_mult": 0.42, "duration": 2.8},
					{
						"op": "fire_orb_ring", "count": 8, "speed": 220.0, "dmg_mult": 1.0, "cut": "even",
						"base_offset": -10.0
					},
					{"op": "cast_sigil", "radius": 74.0, "dmg_mult": 1.25},
				],
			},
		],
	},

	# === Region 1 Normal & Elite Combat Brains ===
	"frost_bat": {
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "swoop", "max_dist": 320.0},
				],
			},
			{
				"name": "swoop",
				"duration": 1.65,
				"next": "march",
				"move": "dash_weave",
				"move_f0": 1.55,
				"move_f1": 0.25,
				"aim_init": "to_player",
				"anim_clip": "swoop_dash",
				"anim_fps": 12.0,
				"anim_loop": true,
				"clear_anim_on_exit": true,
			},
		],
	},
	"hermit_crab": {
		"hit_shell": (
			{"hits": 2, "heavy_hp_ratio": 0.28, "state": "shell_hunker", "cd_slot": 0, "cd_sec": 3.20}
		),
		"cooldowns": [{"init": 0.0}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"front_block": "off",
			},
			{
				"name": "shell_hunker",
				"duration": 1.20,
				"next": "march",
				"move": "stationary",
				"lock_facing": true,
				"stance_idle": true,
				"front_block": "on",
				"anim_clip": "action",
				"anim_fps": 9.0,
				"clear_anim_on_exit": true,
			},
		],
	},
	"maelstrom_wisp": {
		"handles_boss_casting": true,
		"trail_hazard": {
			"interval_sec": 1.35, "init_cd": 1.0, "kind": "dark_mist", "radius": 56.0, "dmg_mult": 0.0,
			"duration_sec": 3.2
		},
		"cooldowns": [{"init": 2.8}],
		"states": [
			{
				"name": "orbit",
				"move": "orbit_spiral",
				"move_f0": 0.62,
				"move_f1": 0.85,
				"move_f2": 0.78,
				"move_f3": 240.0,
				"transitions": [
					{"cond": "dist_and_cd", "to": "spiral_burst", "cd_slot": 0, "max_dist": 460.0},
				],
			},
			{
				"name": "spiral_burst",
				"duration": 0.35,
				"next": "orbit",
				"move": "orbit_spiral",
				"move_f0": 0.62,
				"move_f1": 0.85,
				"move_f2": 0.78,
				"move_f3": 240.0,
				"anim_clip": "vortex_dash",
				"anim_fps": 12.0,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 4.6, "enrage_mult": true},
					{"op": "emit_sfx", "sfx": "enemy_vortex_cast"},
					{
						"op": "fire_orb_ring", "count": 3, "speed": 205.0, "dmg_mult": 0.85, "cut": "all",
						"use_torso": true
					},
				],
				"on_exit": [
					{
						"op": "fire_orb_ring", "count": 3, "speed": 205.0, "dmg_mult": 0.85, "cut": "all",
						"base_offset": 0.52, "use_torso": true
					},
				],
			},
		],
	},
	"shadow_mudskipper": {
		"cooldowns": [{"init": 1.6}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{
						"cond": "dist_and_cd", "to": "crouch_windup", "cd_slot": 0, "min_dist": 72.0,
						"max_dist": 280.0, "inc_cycle": true
					},
				],
			},
			{
				"name": "crouch_windup",
				"duration": 0.45,
				"next": "leap_dash",
				"move": "stationary",
				"lock_facing": true,
				"stance_idle": true,
				"aim_init": "to_player_alt_side",
				"aim_init_angle": 0.24,
				"anim_clip": "action",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.65},
				],
			},
			{
				"name": "leap_dash",
				"duration": 0.36,
				"next": "march",
				"move": "dash_constant",
				"move_f0": 2.85,
				"lock_facing": true,
				"anim_clip": "leap_dash",
				"anim_fps": 14.0,
				"clear_anim_on_exit": true,
			},
		],
	},
	"oil_roach": {
		"energy_sap": {"range_px": 36.0, "icd_sec": 3.2, "amount": 0.25},
		"cooldowns": [{"init": 1.5}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "skitter", "cd_slot": 0, "max_dist": 260.0},
				],
			},
			{
				"name": "skitter",
				"duration": 0.65,
				"next": "march",
				"move": "chase_boost",
				"move_f0": 1.65,
				"anim_clip": "sprint_dash",
				"anim_fps": 13.0,
				"anim_loop": true,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.5},
				],
			},
		],
	},
	"star_parasite": {
		"energy_sap": {"range_px": 36.0, "icd_sec": 3.2, "amount": 0.25},
		"cooldowns": [{"init": 1.5}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "skitter", "cd_slot": 0, "max_dist": 260.0},
				],
			},
			{
				"name": "skitter",
				"duration": 0.65,
				"next": "march",
				"move": "chase_boost",
				"move_f0": 1.65,
				"anim_clip": "action",
				"anim_fps": 13.0,
				"anim_loop": true,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.5},
				],
			},
		],
	},
	"pyro_moth_matron": {
		"handles_boss_casting": true,
		"death_explosion_radius": 118.0,
		"death_explosion_dmg_mult": 1.40,
		"cooldowns": [{"init": 2.4}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{
						"cond": "dist_and_cd", "to": "mine_swoop", "cd_slot": 0, "max_dist": 420.0, "inc_cycle": true
					},
				],
			},
			{
				"name": "mine_swoop",
				"duration": 0.85,
				"next": "march",
				"move": "dash_constant",
				"move_f0": 1.75,
				"aim_init": "to_player_alt_side",
				"aim_init_angle": 0.45,
				"anim_clip": "flame_swoop",
				"anim_fps": 11.0,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 4.5, "enrage_mult": true},
					{"op": "emit_sfx", "sfx": "enemy_vortex_cast"},
					{
						"op": "emit_hazard", "kind": "phosphor_mine", "count": 3, "fwd_offset": 48.0,
						"perp_step": 58.0, "radius": 58.0, "dmg_mult": 1.25, "duration": 2.5, "fuse_step": 0.12
					},
				],
			},
		],
	},
	"stone_turtle": {
		"non_piercing_dmg_mult": 0.65,
		"states": [{"name": "march", "move": "approach"}],
	},
	"tide_eye_scout": {
		"handles_boss_casting": true,
		"stun_interrupt_state": "kite",
		"stun_clears_telegraph": true,
		"cooldowns": [{"init": 2.2}],
		"states": [
			{
				"name": "kite",
				"move": "kite_retreat",
				"move_f0": 240.0,
				"move_f1": 0.65,
				"transitions": [
					{"cond": "dist_and_cd", "to": "snipe_aim", "cd_slot": 0, "max_dist": 480.0},
				],
			},
			{
				"name": "snipe_aim",
				"duration": 1.35,
				"next": "kite",
				"move": "stationary",
				"lock_facing": true,
				"stance_idle": true,
				"aim_init": "to_player",
				"aim_track_sec": 0.85,
				"aim_track_speed": 60.0,
				"telegraph": "charge_lane",
				"telegraph_f0": 420.0,
				"telegraph_f1": 20.0,
				"hide_telegraph_on_exit": true,
				"clear_anim_on_exit": true,
				"anim_clip": "snipe_charge",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 4.2, "enrage_mult": true},
				],
				"on_exit": [
					{"op": "emit_sfx", "sfx": "enemy_snipe_lock"},
					{"op": "fire_orb_fan", "count": 1, "speed": 440.0, "dmg_mult": 1.25, "cut": "none"},
					{"op": "player_light_suppress", "pct": 0.18, "duration": 2.2},
				],
			},
		],
	},
	"wisteria_weaver": {
		"handles_boss_casting": true,
		"cooldowns": [{"init": 3.2}, {"init": 4.5}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "lay_eggs", "cd_slot": 0, "max_dist": 480.0},
					{"cond": "dist_and_cd", "to": "pounce", "cd_slot": 1, "min_dist": 110.0, "max_dist": 320.0},
				],
			},
			{
				"name": "lay_eggs",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "cast",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 6.4, "enrage_mult": true},
					{"op": "emit_sfx", "sfx": "enemy_web_spit"},
					{
						"op": "emit_hazard", "kind": "wisteria_vines", "radius": 68.0, "dmg_mult": 0.0,
						"duration": 4.0
					},
					{"op": "spawn_minions", "enemy_id": "hydra_polyp", "count": 2},
				],
			},
			{
				"name": "pounce",
				"duration": 0.42,
				"next": "march",
				"move": "dash_constant",
				"move_f0": 2.6,
				"aim_init": "to_player",
				"anim_clip": "pounce_dash",
				"anim_fps": 13.0,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "set_cd", "slot": 1, "sec": 5.2},
				],
			},
		],
	},

	# === Region 2 Normal & Elite Combat Brains ===
	"cannon_crab": {
		"handles_boss_casting": true,
		"stun_interrupt_state": "march",
		"stun_clears_telegraph": true,
		"cooldowns": [{"init": 2.5}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "cannon_windup", "cd_slot": 0, "max_dist": 440.0},
				],
			},
			{
				"name": "cannon_windup",
				"duration": 1.30,
				"next": "march",
				"move": "stationary",
				"lock_facing": true,
				"stance_idle": true,
				"aim_init": "to_player",
				"telegraph": "charge_lane",
				"telegraph_f0": 340.0,
				"telegraph_f1": 34.0,
				"hide_telegraph_on_exit": true,
				"clear_anim_on_exit": true,
				"anim_clip": "heavy_salvo",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 4.6, "enrage_mult": true},
				],
				"on_exit": [
					{"op": "emit_sfx", "sfx": "enemy_cannon_boom"},
					{"op": "fire_orb_fan", "count": 1, "speed": 310.0, "dmg_mult": 1.15, "cut": "none"},
					{
						"op": "fire_orb_fan", "count": 4, "spread_rad": 0.28, "speed": 220.0, "dmg_mult": 0.78,
						"cut": "all"
					},
				],
			},
		],
	},
	"current_eel": {
		"cooldowns": [{"init": 2.4}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "volt_dash", "cd_slot": 0, "max_dist": 320.0},
				],
			},
			{
				"name": "volt_dash",
				"duration": 0.52,
				"next": "march",
				"move": "dash_constant",
				"move_f0": 2.15,
				"aim_init": "to_player",
				"anim_clip": "volt_dash",
				"anim_fps": 13.0,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 3.2},
					{
						"op": "emit_hazard", "kind": "shock_ring", "radius": 56.0, "dmg_mult": 0.90, "duration": 0.85
					},
				],
			},
		],
	},
	"drown_jelly": {
		"cooldowns": [{"init": 0.0}],
		"states": [
			{
				"name": "drift",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "ambush", "cd_slot": 0, "max_dist": 104.0},
				],
			},
			{
				"name": "ambush",
				"duration": 0.42,
				"next": "drift",
				"move": "dash_constant",
				"move_f0": 2.95,
				"aim_init": "to_player",
				"anim_clip": "ambush_dash",
				"anim_fps": 14.0,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.8},
				],
			},
		],
	},
	"ferryman_ghost": {
		"handles_boss_casting": true,
		"cooldowns": [{"init": 2.6}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "oar_slash", "cd_slot": 0, "max_dist": 460.0},
				],
			},
			{
				"name": "oar_slash",
				"duration": 0.45,
				"next": "march",
				"move": "dash_constant",
				"move_f0": 2.1,
				"aim_init": "to_player",
				"anim_clip": "oar_dash",
				"anim_fps": 12.0,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 4.8, "enrage_mult": true},
					{"op": "emit_sfx", "sfx": "enemy_vortex_cast"},
					{
						"op": "fire_orb_fan", "count": 3, "spread_rad": 0.22, "speed": 230.0, "dmg_mult": 0.95,
						"cut": "all"
					},
					{
						"op": "emit_hazard", "kind": "mist_wall", "half_dist_wall": true, "fwd_offset": 130.0,
						"radius": 78.0, "dmg_mult": 0.0, "duration": 5.0
					},
				],
			},
		],
	},
	"foghorn_conch": {
		"cooldowns": [{"init": 3.0}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "blow_horn", "cd_slot": 0, "max_dist": 440.0},
				],
			},
			{
				"name": "blow_horn",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "action",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 6.0},
					{"op": "ally_buff_aoe", "radius": 240.0, "haste_dur": 3.5, "haste_mult": 1.22},
				],
			},
		],
	},
	"greed_barnacle": {
		"cooldowns": [{"init": 2.4}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "roll_rush", "cd_slot": 0, "min_dist": 64.0, "max_dist": 300.0},
				],
			},
			{
				"name": "roll_rush",
				"duration": 0.72,
				"next": "march",
				"move": "dash_constant",
				"move_f0": 2.55,
				"unstoppable": true,
				"aim_init": "to_player",
				"anim_clip": "roll_charge",
				"anim_fps": 14.0,
				"anim_loop": true,
				"clear_anim_on_exit": true,
				"wall_mode": "any_to_state",
				"wall_target": "belly_up",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 3.6},
				],
			},
			{
				"name": "belly_up",
				"duration": 1.80,
				"next": "march",
				"move": "stationary",
				"stance_idle": true,
				"extra_vuln": 0.35,
				"clear_anim_on_enter": true,
			},
		],
	},
	"lantern_wisp_spirit": {
		"handles_boss_casting": true,
		"cooldowns": [{"init": 2.4}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "drop_lure", "cd_slot": 0, "max_dist": 460.0},
				],
			},
			{
				"name": "drop_lure",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "trap_dash",
				"anim_fps": 11.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 4.4, "enrage_mult": true},
					{"op": "emit_sfx", "sfx": "enemy_snipe_lock"},
					{
						"op": "emit_hazard", "kind": "fake_lure_trap", "at_ahead_player": true, "fwd_offset": 0.45,
						"radius": 76.0, "dmg_mult": 1.25, "duration": 1.55
					},
					{"op": "fire_orb_fan", "count": 1, "speed": 215.0, "dmg_mult": 0.85, "cut": "all"},
				],
			},
		],
	},
	"mast_puppet": {
		"lethal_intercept_state": "crawl_frenzy",
		"states": [
			{
				"name": "march",
				"move": "approach",
			},
			{
				"name": "crawl_frenzy",
				"duration": 2.20,
				"next": "march",
				"move": "chase_boost",
				"move_f0": 1.75,
				"anim_clip": "action",
				"anim_fps": 12.0,
				"anim_loop": true,
				"on_exit": [
					{"op": "self_expire"},
				],
			},
		],
	},
	"oil_devourer": {
		"handles_boss_casting": true,
		"cooldowns": [{"init": 2.8}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"override_false": true,
				"transitions": [
					{"cond": "dist_and_cd", "to": "tar_surge", "cd_slot": 0, "max_dist": 420.0},
				],
			},
			{
				"name": "tar_surge",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"override_false": true,
				"anim_clip": "tar_surge",
				"anim_fps": 11.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 4.8, "enrage_mult": true},
					{"op": "emit_sfx", "sfx": "enemy_web_spit"},
					{
						"op": "emit_hazard", "kind": "black_oil", "fwd_offset": 48.0, "radius": 74.0,
						"dmg_mult": 0.55, "duration": 4.5
					},
					{"op": "self_siphon_heal", "max_stacks": 6, "heal_pct": 0.06, "heal_icd": 0.5},
				],
			},
		],
	},
	"winch_guard": {
		"handles_boss_casting": true,
		"stun_interrupt_state": "march",
		"stun_clears_telegraph": true,
		"cooldowns": [{"init": 2.6}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"clear_anim_on_enter": true,
				"transitions": [
					{
						"cond": "dist_and_cd", "to": "hook_windup", "cd_slot": 0, "min_dist": 95.0, "max_dist": 290.0
					},
				],
			},
			{
				"name": "hook_windup",
				"duration": 0.72,
				"next": "march",
				"end_hook_target": "tether_pull",
				"end_hook_max_dist": 285.0,
				"end_hook_min_dot": 0.72,
				"move": "stationary",
				"lock_facing": true,
				"stance_idle": true,
				"aim_init": "to_player",
				"telegraph": "charge_lane",
				"telegraph_f0": 260.0,
				"telegraph_f1": 32.0,
				"hide_telegraph_on_exit": true,
				"anim_clip": "hook_slam",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 5.0, "enrage_mult": true},
				],
				"on_exit": [
					{"op": "emit_sfx", "sfx": "enemy_chain_hook"},
				],
			},
			{
				"name": "tether_pull",
				"duration": 0.55,
				"next": "march",
				"move": "stationary",
				"lock_facing": true,
				"clear_anim_on_exit": true,
				"on_tick": [
					{
						"op": "tether_pull_step", "pull_speed": 175.0, "end_slam_range": 115.0,
						"end_slam_dmg_mult": 1.25, "end_slam_kb": 180.0, "end_sfx": "enemy_chain_hook"
					},
				],
			},
		],
	},

	# === Region 3 Normal & Elite Combat Brains ===
	"chained_cerberus": {
		"handles_boss_casting": true,
		"stun_interrupt_state": "march",
		"stun_clears_telegraph": true,
		"cooldowns": [{"init": 2.2}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{
						"cond": "dist_and_cd", "to": "lunge_windup", "cd_slot": 0, "min_dist": 72.0,
						"max_dist": 340.0, "inc_cycle": true
					},
				],
			},
			{
				"name": "lunge_windup",
				"duration": 0.58,
				"next": "lunge_rush",
				"move": "stationary",
				"lock_facing": true,
				"stance_idle": true,
				"aim_init": "to_player",
				"telegraph": "charge_lane",
				"telegraph_f0": 280.0,
				"telegraph_f1": 44.0,
				"hide_telegraph_on_exit": true,
				"anim_clip": "chain_charge",
				"anim_fps": 12.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 3.8, "alt_odd_sec": 1.45},
				],
			},
			{
				"name": "lunge_rush",
				"duration": 0.55,
				"next": "march",
				"move": "dash_constant",
				"move_f0": 3.1,
				"unstoppable": true,
				"lock_facing": true,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "emit_sfx", "sfx": "enemy_chain_hook"},
					{
						"op": "emit_hazard", "kind": "scorch_crack", "radius": 44.0, "dmg_mult": 0.55, "duration": 2.8
					},
				],
				"on_tick": [
					{
						"op": "emit_hazard", "period": 0.22, "init_delay": 0.22, "kind": "scorch_crack",
						"radius": 44.0, "dmg_mult": 0.55, "duration": 2.8
					},
				],
			},
		],
	},
	"chain_colossus": {
		"handles_boss_casting": true,
		"stun_interrupt_state": "march",
		"stun_clears_telegraph": true,
		"cooldowns": [{"init": 2.6}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "cross_windup", "cd_slot": 0, "max_dist": 340.0},
				],
			},
			{
				"name": "cross_windup",
				"duration": 0.80,
				"next": "march",
				"move": "stationary",
				"stance_idle": true,
				"aim_init": "facing_forward",
				"telegraph": "sector",
				"telegraph_f0": 130.0,
				"telegraph_f1": -1.0,
				"hide_telegraph_on_exit": true,
				"clear_anim_on_exit": true,
				"anim_clip": "cross_slam",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 5.0, "enrage_mult": true},
				],
				"on_exit": [
					{"op": "emit_sfx", "sfx": "enemy_chain_hook"},
					{
						"op": "emit_hazard", "kind": "scorch_crack", "cardinal_cross": true, "fwd_offset": 88.0,
						"radius": 56.0, "dmg_mult": 0.65, "duration": 3.6
					},
					{
						"op": "fire_orb_ring", "count": 4, "speed": 235.0, "dmg_mult": 1.0, "cut": "none",
						"use_rot_accum": true
					},
				],
			},
		],
	},
	"chain_wyrm": {
		"trail_hazard": {
			"interval_sec": 1.65, "init_cd": 1.2, "kind": "scorch_crack", "radius": 46.0, "dmg_mult": 0.45,
			"duration_sec": 3.0
		},
		"states": [{"name": "march", "move": "approach"}],
	},
	"chrono_beetle": {
		"states": [
			{
				"name": "blink_pause",
				"duration": 0.55,
				"next": "blink_pause",
				"move": "stationary",
				"stance_idle": true,
				"on_exit": [
					{"op": "blink_step", "max_step_px": 56.0, "stop_margin_px": 28.0},
				],
				"anim_clip": "blink_dash",
				"anim_fps": 16.0,
			},
		],
	},
	"ember_hound": {
		"ignite_hp_ratio": 0.42,
		"ignite_state": "ignited_rush",
		"ignite_anim_clip": "ember_charge",
		"death_explosion_radius": 88.0,
		"death_explosion_dmg_mult": 1.25,
		"death_explosion_requires_ignite": true,
		"states": [
			{"name": "march", "move": "approach"},
			{"name": "ignited_rush", "move": "chase_boost", "move_f0": 1.55},
		],
	},
	"hollow_sentinel": {
		"handles_boss_casting": true,
		"cooldowns": [{"init": 2.2}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "burst_fire", "cd_slot": 0, "max_dist": 400.0},
				],
			},
			{
				"name": "burst_fire",
				"duration": 0.46,
				"next": "march",
				"move": "stationary",
				"lock_facing": true,
				"stance_idle": true,
				"aim_init": "to_player",
				"anim_clip": "action",
				"anim_fps": 12.0,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 3.8},
				],
				"on_tick": [
					{
						"op": "fire_orb_fan", "period": 0.16, "init_delay": 0.12, "count": 1, "speed": 250.0,
						"dmg_mult": 0.85, "cut": "all"
					},
				],
			},
		],
	},
	"hourglass_mage": {
		"handles_boss_casting": true,
		"cooldowns": [{"init": 3.2}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "rewind_chant", "cd_slot": 0, "max_dist": 500.0},
				],
			},
			{
				"name": "rewind_chant",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "rewind_chant",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 6.2, "enrage_mult": true},
					{"op": "emit_sfx", "sfx": "enemy_clock_toll"},
					{
						"op": "ally_buff_aoe", "radius": 280.0, "haste_dur": 3.2, "haste_mult": 1.22,
						"heal_pct": 0.15, "heal_icd": 12.0, "exclude_same_id": true
					},
					{"op": "fire_orb_fan", "count": 1, "speed": 225.0, "dmg_mult": 0.90, "cut": "all"},
				],
			},
		],
	},
	"mirror_sprite": {
		"cooldowns": [{"init": 2.8}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "mirror_stance", "cd_slot": 0, "max_dist": 9999.0},
				],
			},
			{
				"name": "mirror_stance",
				"duration": 0.80,
				"next": "march",
				"move": "stationary",
				"stance_idle": true,
				"reflect_active": true,
				"reflect_icd": 0.90,
				"reflect_orb_speed": 235.0,
				"reflect_dmg_mult": 0.75,
				"reflect_taken_mult": 0.25,
				"anim_clip": "action",
				"anim_fps": 10.0,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 4.0},
				],
			},
		],
	},
	"obsidian_roller": {
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "roll_spin", "max_dist": 340.0},
				],
			},
			{
				"name": "roll_spin",
				"duration": 2.40,
				"next": "march",
				"move": "dash_constant",
				"move_f0": 2.15,
				"unstoppable": true,
				"aim_init": "to_player",
				"wall_mode": "bounce_once",
				"anim_clip": "spin_charge",
				"anim_fps": 14.0,
				"anim_loop": true,
				"clear_anim_on_exit": true,
			},
		],
	},
	"prism_warden": {
		"handles_boss_casting": true,
		"cooldowns": [{"init": 2.4}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "laser_cross", "cd_slot": 0, "max_dist": 460.0},
				],
			},
			{
				"name": "laser_cross",
				"duration": 1.75,
				"next": "cool_vuln",
				"move": "stationary",
				"stance_idle": true,
				"non_pierce_mult": 0.30,
				"rot_accum_speed": 0.72,
				"anim_clip": "laser_cross",
				"anim_fps": 12.0,
				"anim_loop": true,
				"clear_anim_on_exit": true,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 5.2, "enrage_mult": true},
					{"op": "emit_sfx", "sfx": "enemy_snipe_lock"},
				],
				"on_tick": [
					{
						"op": "fire_orb_ring", "period": 0.42, "init_delay": 0.15, "count": 4, "speed": 250.0,
						"dmg_mult": 0.85, "cut": "none", "use_rot_accum": true
					},
				],
			},
			{
				"name": "cool_vuln",
				"duration": 1.80,
				"next": "march",
				"move": "approach",
				"extra_vuln": 0.25,
			},
		],
	},
	"rewind_raven": {
		"handles_boss_casting": true,
		"cooldowns": [{"init": 2.0}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"transitions": [
					{"cond": "dist_and_cd", "to": "needle_shot", "cd_slot": 0, "max_dist": 420.0},
				],
			},
			{
				"name": "needle_shot",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"anim_clip": "action",
				"anim_fps": 11.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 3.4},
					{"op": "fire_reverse_orb", "speed": 220.0, "dmg_mult": 1.0, "cut": true},
				],
			},
		],
	},
	"shadow_tailor": {
		"handles_boss_casting": true,
		"stun_interrupt_state": "march",
		"stun_clears_telegraph": true,
		"cooldowns": [{"init": 2.8}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"clear_anim_on_enter": true,
				"hide_telegraph_on_enter": true,
				"transitions": [
					{"cond": "dist_and_cd", "to": "tether_snip", "cd_slot": 0, "max_dist": 290.0},
				],
			},
			{
				"name": "tether_snip",
				"duration": 2.00,
				"next": "march",
				"move": "stationary",
				"lock_facing": true,
				"stance_idle": true,
				"telegraph": "tether_line",
				"telegraph_f0": 320.0,
				"telegraph_f1": 14.0,
				"hide_telegraph_on_exit": true,
				"clear_anim_on_exit": true,
				"anim_clip": "scissor_dash",
				"anim_fps": 10.0,
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 5.4, "enrage_mult": true},
				],
				"transitions": [
					{"cond": "tether_broken", "to": "march", "max_dist": 320.0},
				],
				"on_exit": [
					{"op": "emit_sfx", "sfx": "enemy_scissor_snip"},
					{"op": "spawn_minions", "enemy_id": "faceless_thrall", "count": 1, "at_player": true},
					{"op": "player_light_suppress", "pct": 0.16, "duration": 2.0},
				],
			},
		],
	},

	# === #55 腐藤盐母 (R1-B Saltmarsh Region Boss) ===
	"salt_rot_matron": {
		"handles_boss_casting": true,
		"allow_threat_sense": true,
		"phase_locks": [0.60, 0.30],
		"phase_cd0_reset": 1.1,
		"cooldowns": [{"init": 1.6}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"rot_accum_speed": 1.8,
				"transitions": [
					{"cond": "dist_and_cd", "to": "cast_p1", "cd_slot": 0, "max_dist": 640.0, "phase_min": 1, "phase_max": 1, "inc_cycle": true},
					{"cond": "dist_and_cd", "to": "cast_p2", "cd_slot": 0, "max_dist": 640.0, "phase_min": 2, "phase_max": 2, "inc_cycle": true},
					{"cond": "dist_and_cd", "to": "cast_p3", "cd_slot": 0, "max_dist": 640.0, "phase_min": 3, "phase_max": 99, "inc_cycle": true},
				],
			},
			{
				"name": "cast_p1",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.5, "enrage_mult": true},
					{"op": "cast_sigil", "ring_count": 4, "ring_offset": 85.0, "radius": 68.0, "dmg_mult": 1.15},
				],
			},
			{
				"name": "cast_p2",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.1, "enrage_mult": true},
					{"op": "fire_orb_fan", "count": 5, "spread_rad": 0.28, "speed": 215.0, "dmg_mult": 1.05, "cut": "even"},
					{"op": "cast_sigil", "ring_count": 3, "ring_offset": 100.0, "radius": 74.0, "dmg_mult": 1.25},
				],
			},
			{
				"name": "cast_p3",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 1.7, "enrage_mult": true},
					{"op": "fire_orb_ring", "count": 8, "speed": 230.0, "dmg_mult": 1.12, "cut": "even", "use_rot_accum": true},
					{"op": "cast_sigil", "ring_count": 3, "ring_offset": 110.0, "radius": 80.0, "dmg_mult": 1.35},
				],
			},
		],
	},

	# === #56 折翼灯塔守 (R1-C Ruined Beacon Cliff Region Boss) ===
	"broken_beacon_warden": {
		"handles_boss_casting": true,
		"allow_threat_sense": true,
		"phase_locks": [0.60, 0.30],
		"phase_cd0_reset": 1.1,
		"cooldowns": [{"init": 1.5}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"rot_accum_speed": 2.2,
				"transitions": [
					{"cond": "dist_and_cd", "to": "cast_p1", "cd_slot": 0, "max_dist": 660.0, "phase_min": 1, "phase_max": 1, "inc_cycle": true},
					{"cond": "dist_and_cd", "to": "cast_p2", "cd_slot": 0, "max_dist": 660.0, "phase_min": 2, "phase_max": 2, "inc_cycle": true},
					{"cond": "dist_and_cd", "to": "cast_p3", "cd_slot": 0, "max_dist": 660.0, "phase_min": 3, "phase_max": 99, "inc_cycle": true},
				],
			},
			{
				"name": "cast_p1",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.4, "enrage_mult": true},
					{"op": "fire_orb_fan", "count": 6, "spread_rad": 0.22, "speed": 240.0, "dmg_mult": 1.10, "cut": "even"},
				],
			},
			{
				"name": "cast_p2",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.0, "enrage_mult": true},
					{"op": "fire_orb_ring", "count": 8, "speed": 235.0, "dmg_mult": 1.12, "cut": "even", "use_rot_accum": true},
					{"op": "cast_sigil", "radius": 82.0, "dmg_mult": 1.30},
				],
			},
			{
				"name": "cast_p3",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 1.6, "enrage_mult": true},
					{"op": "fire_orb_ring", "count": 10, "speed": 255.0, "dmg_mult": 1.18, "cut": "even", "use_rot_accum": true},
					{"op": "cast_sigil", "ring_count": 2, "ring_offset": 90.0, "radius": 86.0, "dmg_mult": 1.35},
				],
			},
		],
	},

	# === #57 鲸骸·渊影 (R2-B Whalebone Oilpool Region Boss) ===
	"whalebone_abyssal": {
		"handles_boss_casting": true,
		"allow_threat_sense": true,
		"phase_locks": [0.60, 0.30],
		"phase_cd0_reset": 1.2,
		"cooldowns": [{"init": 1.7}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"rot_accum_speed": 1.9,
				"transitions": [
					{"cond": "dist_and_cd", "to": "cast_p1", "cd_slot": 0, "max_dist": 680.0, "phase_min": 1, "phase_max": 1, "inc_cycle": true},
					{"cond": "dist_and_cd", "to": "cast_p2", "cd_slot": 0, "max_dist": 680.0, "phase_min": 2, "phase_max": 2, "inc_cycle": true},
					{"cond": "dist_and_cd", "to": "cast_p3", "cd_slot": 0, "max_dist": 680.0, "phase_min": 3, "phase_max": 99, "inc_cycle": true},
				],
			},
			{
				"name": "cast_p1",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.6, "enrage_mult": true},
					{"op": "fire_orb_fan", "count": 5, "spread_rad": 0.25, "speed": 230.0, "dmg_mult": 1.15, "cut": "none"},
				],
			},
			{
				"name": "cast_p2",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.1, "enrage_mult": true},
					{"op": "cast_sigil", "ring_count": 4, "ring_offset": 105.0, "radius": 80.0, "dmg_mult": 1.32},
				],
			},
			{
				"name": "cast_p3",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 1.65, "enrage_mult": true},
					{"op": "fire_orb_ring", "count": 10, "speed": 250.0, "dmg_mult": 1.20, "cut": "even", "use_rot_accum": true},
					{"op": "cast_sigil", "ring_count": 3, "ring_offset": 115.0, "radius": 84.0, "dmg_mult": 1.40},
				],
			},
		],
	},

	# === #58 无声大司钟 (R2-C Mute Bell Sunken City Region Boss) ===
	"silent_archbell": {
		"handles_boss_casting": true,
		"allow_threat_sense": true,
		"phase_locks": [0.60, 0.30],
		"phase_cd0_reset": 1.2,
		"cooldowns": [{"init": 1.6}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"rot_accum_speed": 2.4,
				"transitions": [
					{"cond": "dist_and_cd", "to": "cast_p1", "cd_slot": 0, "max_dist": 680.0, "phase_min": 1, "phase_max": 1, "inc_cycle": true},
					{"cond": "dist_and_cd", "to": "cast_p2", "cd_slot": 0, "max_dist": 680.0, "phase_min": 2, "phase_max": 2, "inc_cycle": true},
					{"cond": "dist_and_cd", "to": "cast_p3", "cd_slot": 0, "max_dist": 680.0, "phase_min": 3, "phase_max": 99, "inc_cycle": true},
				],
			},
			{
				"name": "cast_p1",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.4, "enrage_mult": true},
					{"op": "fire_orb_ring", "count": 8, "speed": 225.0, "dmg_mult": 1.10, "cut": "even", "use_rot_accum": true},
				],
			},
			{
				"name": "cast_p2",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.0, "enrage_mult": true},
					{"op": "cast_sigil", "ring_count": 3, "ring_offset": 90.0, "radius": 78.0, "dmg_mult": 1.32},
					{"op": "player_light_suppress", "pct": 0.25, "duration": 3.0},
				],
			},
			{
				"name": "cast_p3",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 1.6, "enrage_mult": true},
					{"op": "fire_orb_ring", "count": 12, "speed": 250.0, "dmg_mult": 1.18, "cut": "even", "use_rot_accum": true},
					{"op": "cast_sigil", "radius": 84.0, "dmg_mult": 1.38},
				],
			},
		],
	},

	# === #59 千面折光偶 (R3-B Mirror Frost Gallery Region Boss) ===
	"myriad_prism_doll": {
		"handles_boss_casting": true,
		"allow_threat_sense": true,
		"phase_locks": [0.60, 0.30],
		"phase_cd0_reset": 1.1,
		"cooldowns": [{"init": 1.5}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"rot_accum_speed": 2.8,
				"transitions": [
					{"cond": "dist_and_cd", "to": "cast_p1", "cd_slot": 0, "max_dist": 700.0, "phase_min": 1, "phase_max": 1, "inc_cycle": true},
					{"cond": "dist_and_cd", "to": "cast_p2", "cd_slot": 0, "max_dist": 700.0, "phase_min": 2, "phase_max": 2, "inc_cycle": true},
					{"cond": "dist_and_cd", "to": "cast_p3", "cd_slot": 0, "max_dist": 700.0, "phase_min": 3, "phase_max": 99, "inc_cycle": true},
				],
			},
			{
				"name": "cast_p1",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.3, "enrage_mult": true},
					{"op": "fire_orb_fan", "count": 7, "spread_rad": 0.20, "speed": 240.0, "dmg_mult": 1.18, "cut": "even"},
				],
			},
			{
				"name": "cast_p2",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 1.9, "enrage_mult": true},
					{"op": "fire_orb_ring", "count": 10, "speed": 245.0, "dmg_mult": 1.20, "cut": "even", "use_rot_accum": true},
				],
			},
			{
				"name": "cast_p3",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 1.5, "enrage_mult": true},
					{"op": "fire_orb_ring", "count": 12, "speed": 250.0, "dmg_mult": 1.25, "cut": "even", "use_rot_accum": true},
					{"op": "cast_sigil", "ring_count": 3, "ring_offset": 100.0, "radius": 82.0, "dmg_mult": 1.42},
				],
			},
		],
	},

	# === #60 元老御用·嵌核重铠 (R3-C Council Siphon Ruins Region Boss) ===
	"senate_siphon_colossus": {
		"handles_boss_casting": true,
		"allow_threat_sense": true,
		"phase_locks": [0.60, 0.30],
		"phase_cd0_reset": 1.2,
		"cooldowns": [{"init": 1.6}],
		"states": [
			{
				"name": "march",
				"move": "approach",
				"rot_accum_speed": 2.0,
				"transitions": [
					{"cond": "dist_and_cd", "to": "cast_p1", "cd_slot": 0, "max_dist": 700.0, "phase_min": 1, "phase_max": 1, "inc_cycle": true},
					{"cond": "dist_and_cd", "to": "cast_p2", "cd_slot": 0, "max_dist": 700.0, "phase_min": 2, "phase_max": 2, "inc_cycle": true},
					{"cond": "dist_and_cd", "to": "cast_p3", "cd_slot": 0, "max_dist": 700.0, "phase_min": 3, "phase_max": 99, "inc_cycle": true},
				],
			},
			{
				"name": "cast_p1",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.5, "enrage_mult": true},
					{"op": "fire_orb_fan", "count": 7, "spread_rad": 0.24, "speed": 225.0, "dmg_mult": 1.22, "cut": "none"},
				],
			},
			{
				"name": "cast_p2",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 2.0, "enrage_mult": true},
					{"op": "cast_sigil", "ring_count": 4, "ring_offset": 110.0, "radius": 88.0, "dmg_mult": 1.40},
				],
			},
			{
				"name": "cast_p3",
				"duration": 0.05,
				"next": "march",
				"move": "approach",
				"on_enter": [
					{"op": "set_cd", "slot": 0, "sec": 1.55, "enrage_mult": true},
					{"op": "fire_orb_ring", "count": 12, "speed": 250.0, "dmg_mult": 1.28, "cut": "even", "use_rot_accum": true},
					{"op": "cast_sigil", "ring_count": 4, "ring_offset": 120.0, "radius": 90.0, "dmg_mult": 1.45},
				],
			},
		],
	},
}
