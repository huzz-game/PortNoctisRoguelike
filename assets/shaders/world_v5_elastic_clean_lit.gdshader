shader_type canvas_item;
render_mode unshaded;

// Port Noctis V5.1 — Smooth Elastic Mesh Wind Shader (gl_compatibility)
// Combines:
//   1. V4's silky-smooth 60fps elastic pendulum vertex bending + circular-arc droop + S-curve lag
//      (ZERO integer staircasing, ZERO fragment heat-haze, ZERO flickery quantized normal-glint!)
//   2. M1 verified non-repeating Kolmogorov + causal-gust wind LUT advection across world X
//   3. Strict Layer Separation: runs ONLY on pixel-exact extracted flexible PNG layers
//      (rigid poles/stone/trunks/flat moss sit on static Sprite2Ds -> 0.000 px movement guaranteed!)
//   4. Per-region bough phase & spatial windward->leeward gust lag for multi-region tree canopies.

uniform float anim_enabled = 1.0;
uniform float wind_time = 0.0;
uniform float wind_strength = 0.72;
uniform float wind_advect_speed = 112.0;
uniform float wind_domain_px = 4096.0;
uniform float wind_row_v = 0.375; // 0.125=breeze, 0.375=sea_breeze, 0.625=gusty, 0.875=gale
uniform float wind_dir_x = -1.0; // -1.0 matches coastal west-blowing storm direction

uniform sampler2D wind_lut_tex : filter_linear, repeat_enable;

// --- Per-Asset / Per-Region Elastic Physics Profile ---
uniform float max_sway_px = 4.5;
uniform float sway_freq = 2.2;
uniform float lean_bias = 0.40;
uniform float phase_lag_rad = 1.15;
uniform float branch_phase_scale = 2.2;
uniform float flutter_freq = 6.8;
uniform float flutter_amp_px = 0.65;
uniform float bob_amp_px = 0.0; // gentle vertical breathing for multi-region canopy boughs
uniform float object_height_px = 64.0;
uniform float anchor_top = 0.0; // 0.0 = bottom/pivot rooted, 1.0 = top-hanging cloth
uniform float unit_phase_offset = 0.0; // unique phase per pine bough / flower cluster
uniform float unit_world_x_offset = 0.0; // spatial offset for windward -> leeward gust sweep

// --- MultiMesh Native Grass UV Sub-Rect & Player Parting Wake ---
uniform float use_instance_uv_rect = 0.0;
uniform float interact_strength = 0.0;
uniform float interact_radius = 32.0;
uniform float interact_push_px = 6.0;
uniform vec4 actor_state = vec4(-9999.0, -9999.0, 0.0, 0.0);
uniform vec4 wake_0 = vec4(-9999.0, -9999.0, 0.0, 26.0);
uniform vec4 wake_1 = vec4(-9999.0, -9999.0, 0.0, 26.0);
uniform vec4 wake_2 = vec4(-9999.0, -9999.0, 0.0, 26.0);

// --- Clean V6 2.5D Lighting (exact match to static world_25d_modular_lit!) ---
uniform float use_flat_ground = 0.0;
uniform float sheen_strength = 0.0; // 0.0 = pure clean original shading (no normal distortion/flicker)
uniform vec3 depth_tint = vec3(1.0, 1.0, 1.0); // Cool blue-teal canopy shadow tint (back) -> warm crown highlight (apex)
uniform sampler2D normal_tex : filter_nearest;
uniform sampler2D height_tex : filter_nearest;
uniform sampler2D surface_attr_tex : filter_nearest;
uniform float use_surface_attr = 0.0;

uniform vec3 sun_dir = vec3(-0.48, 0.36, 0.80);
uniform vec3 sun_color = vec3(0.44, 0.42, 0.37);
uniform vec3 sky_ambient = vec3(0.60, 0.63, 0.70);
uniform vec3 ground_ambient = vec3(0.38, 0.40, 0.50);
uniform vec3 base_tint = vec3(1.0, 1.0, 1.0);
uniform float base_z_px = 0.0;

// Dynamic Night Point Lighting (matches world_25d_modular_lit so wind-swaying trees/stalls/grass catch lantern light!)
uniform vec3 player_light_screen = vec3(640.0, 480.0, 24.0);
uniform float player_light_radius = 200.0;
uniform float player_light_strength = 0.0;
uniform vec3 player_light_color = vec3(1.18, 0.78, 0.28);
uniform int lamp_count = 0;
uniform vec4 lamp_lights[16];
uniform float lamp_local_z[16];
uniform float lamp_strength = 0.0;
uniform vec3 lamp_color = vec3(1.24, 0.80, 0.26);

// --- Weather Synchronization (wet grass in Rain, frost/snow-tipped blades in Snow, dusty blades in Sand!) ---
uniform float weather_rain = 0.0;
uniform float deposit_amount = 0.0;
uniform vec3 deposit_crest_col = vec3(0.95, 0.97, 1.00);
uniform vec3 deposit_mid_col = vec3(0.85, 0.89, 0.94);
uniform vec3 deposit_trough_col = vec3(0.71, 0.77, 0.86);
uniform vec3 deposit_bevel_col = vec3(0.68, 0.75, 0.86);
uniform float deposit_adhesion = 0.85;
uniform float deposit_edge_shadow = 1.0;
uniform float deposit_cool_desat = 0.52;
uniform float deposit_thermal_melt = 0.0;
uniform float deposit_pattern_scale = 1.0;
uniform vec2 deposit_pattern_offset = vec2(0.0, 0.0);

varying float v_flex_w;
varying float v_bend_norm;
varying vec4 v_modulate;
varying vec2 v_world_px;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float eval_wake_x(vec2 wp, vec4 wk) {
	vec2 d = wp - wk.xy;
	float r = max(wk.w, 1.0);
	float dist = length(vec2(d.x * 0.88, d.y * 1.25));
	float fall = smoothstep(r, 0.0, dist);
	float dsign = (abs(d.x) > 0.5) ? sign(d.x) : 1.0;
	return dsign * fall * wk.z;
}

void vertex() {
	float flex_w = COLOR.r;
	float follow_lag = COLOR.g;
	float branch_phase = COLOR.b;
	float edge_w = COLOR.a;

	if (use_instance_uv_rect > 0.5) {
		UV = INSTANCE_CUSTOM.xy + UV * INSTANCE_CUSTOM.zw;
	}

	vec2 obj_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float sample_wx = obj_origin.x + unit_world_x_offset;

	float bend_px = 0.0;
	float bob_px = 0.0;
	if (anim_enabled > 0.5 && wind_strength > 0.001 && flex_w > 0.001) {
		float ih = hash21(floor(obj_origin * 0.25) + vec2(unit_phase_offset * 13.7, 3.1));
		float ih2 = hash21(floor(obj_origin * 0.25) + vec2(19.7 + unit_phase_offset * 5.3, 7.3));

		// Sample M1 Kolmogorov + causal-gust wind LUT advected smoothly along world_x!
		float s1 = fract((sample_wx - wind_advect_speed * wind_time) / wind_domain_px);
		float s2 = fract((sample_wx * 1.65 + ih * 380.0 - wind_advect_speed * 1.22 * wind_time) / wind_domain_px);
		float u1 = texture(wind_lut_tex, vec2(s1, wind_row_v)).r;
		float u2 = texture(wind_lut_tex, vec2(s2, wind_row_v)).r;
		// Smooth gust envelope in [0..~1.35] preserving calm pauses and sharp gust fronts
		float gust_env = clamp((u1 * 0.72 + u2 * 0.28) * 2.15, 0.0, 1.45);

		float inst_freq = 0.86 + 0.30 * ih;
		float inst_amp = 0.85 + 0.30 * ih2;

		// Smooth elastic pendulum + golden-ratio secondary harmonic + root-to-tip follow-through lag
		float ph = wind_time * (sway_freq * inst_freq)
			- follow_lag * phase_lag_rad
			+ (branch_phase - 0.5) * branch_phase_scale
			+ unit_phase_offset * 6.2831
			+ ih * 6.2831;
		float osc = sin(ph) * 0.66 + sin(ph * 1.61803 + 1.25) * 0.34;
		float steady_lean = gust_env * lean_bias * wind_strength;
		float dynamic_sway = osc * (0.20 + 0.88 * gust_env) * wind_strength;

		// Subtle tip flutter only during gust peaks
		float fl_ph = wind_time * (flutter_freq * (0.90 + 0.20 * ih2))
			+ unit_phase_offset * 9.4 + follow_lag * 3.5;
		float flutter = (sin(fl_ph) * 0.6 + cos(fl_ph * 1.37) * 0.4)
			* gust_env * wind_strength * flutter_amp_px * edge_w;

		// Smooth Vogel-style tanh saturation strictly caps peak wind displacement <= max_sway_px
		// even in Gale so flexible layers NEVER over-swing past their overlap/backfill margin!
		float wdir = (wind_dir_x >= 0.0) ? 1.0 : -1.0;
		float raw_bend = (steady_lean * wdir + dynamic_sway) * max_sway_px * inst_amp + flutter;
		float safe_max = max(max_sway_px, 0.001);
		bend_px = safe_max * tanh(raw_bend / safe_max) * flex_w;

		// Gentle vertical breathing bob for multi-region pine canopy boughs (strictly capped)
		if (bob_amp_px > 0.001) {
			float raw_bob = cos(ph * 0.82 + 0.7) * (0.25 + 0.75 * gust_env) * wind_strength * bob_amp_px;
			bob_px = bob_amp_px * tanh(raw_bob / bob_amp_px) * flex_w;
		}

		// Optional player radial push + 3-point damped spring recovery wake (native grass tufts)
		if (interact_strength > 0.001) {
			float push_add = 0.0;
			vec2 dp = obj_origin - actor_state.xy;
			float adist = length(vec2(dp.x * 0.85, dp.y * 1.25));
			if (adist < interact_radius) {
				float pdir = (abs(dp.x) > 0.8) ? sign(dp.x) : ((ih > 0.5) ? 1.0 : -1.0);
				float p_amt = smoothstep(interact_radius, 3.0, adist);
				push_add += pdir * p_amt * interact_push_px * interact_strength;
			}
			float w_push = eval_wake_x(obj_origin, wake_0)
				+ eval_wake_x(obj_origin, wake_1)
				+ eval_wake_x(obj_origin, wake_2);
			push_add += clamp(w_push * 3.0 * interact_strength, -3.5, 3.5);
			bend_px += clamp(push_add, -interact_push_px, interact_push_px) * flex_w;
		}

		// True circular-arc pendulum droop preserves silhouette length (never stretches!)
		float droop = min(4.0, (bend_px * bend_px) / max(object_height_px * 1.45, 14.0));
		float sx = max(length(MODEL_MATRIX[0].xy), 0.001);
		float sy = max(length(MODEL_MATRIX[1].xy), 0.001);
		VERTEX.x += bend_px / sx;
		VERTEX.y += (((anchor_top < 0.5) ? droop : (-droop * 0.50)) + bob_px) / sy;
	}

	v_flex_w = flex_w;
	v_bend_norm = clamp(bend_px / max(max_sway_px, 1.0), -1.2, 1.2);
	v_modulate = vec4(1.0);
	v_world_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	COLOR = vec4(1.0);
}

void fragment() {
	vec4 tex_col = texture(TEXTURE, UV);
	float alpha = tex_col.a * v_modulate.a;
	if (alpha <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec3 N = vec3(0.0, 0.0, 1.0);
		if (use_flat_ground < 0.5) {
			vec3 n_raw = texture(normal_tex, UV).rgb * 2.0 - 1.0;
			N = normalize(n_raw + vec3(0.0, 0.0, 0.0001));
		}
		vec3 sdir = normalize(sun_dir + vec3(0.0, 0.0, 0.0001));
		float ndotl_sun = max(dot(N, sdir), 0.0);
		float hemi_t = clamp(N.z * 0.5 + 0.5, 0.0, 1.0);
		vec3 surf_rgb = tex_col.rgb;
		// Wet darkening & saturation boost in Rain
		if (weather_rain > 0.01) {
			float r_luma = dot(surf_rgb, vec3(0.299, 0.587, 0.114));
			surf_rgb = mix(vec3(r_luma), surf_rgb, 1.0 + 0.18 * weather_rain) * mix(1.0, 0.78, weather_rain);
		}

		// Dynamic player & streetlamp 2.5D point lighting + stationary lamp thermal snow-melt (gl_compatibility safe)
		float pt_player = 0.0;
		if (player_light_strength > 0.001) {
			vec2 dp_p = v_world_px - player_light_screen.xy;
			float d_p = length(vec2(dp_p.x, dp_p.y * 1.15));
			float att_p = clamp(1.0 - d_p / max(player_light_radius, 1.0), 0.0, 1.0);
			pt_player = att_p * att_p * player_light_strength;
		}
		float pt_lamps = 0.0;
		float lamp_melt_heat = 0.0;
		if (lamp_strength > 0.001 && lamp_count > 0) {
			for (int li = 0; li < 16; li++) {
				if (li < lamp_count) {
					vec4 lp = lamp_lights[li];
					float rad = max(lp.w, 1.0);
					vec2 dp_l = v_world_px - lp.xy;
					float dz_l = max(lp.z - base_z_px, 16.0);
					float d_l = length(vec3(dp_l.x, dp_l.y * 1.12, dz_l * 0.55));
					float att_l = clamp(1.0 - d_l / rad, 0.0, 1.0);
					// Match 3D Lambert cosine attenuation on flat ground so grass beside lamp poles never overexposes!
					float lambert_l = (use_flat_ground > 0.5) ? clamp(dz_l / max(length(vec3(dp_l, dz_l)), 1.0), 0.25, 0.72) : 1.0;
					pt_lamps += att_l * att_l * lambert_l;
					// Match world_25d_modular_lit stationary lamp thermal snow-melt (exact local_z foot, elevation z_match & height falloff!)
					if (deposit_amount > 0.02 && deposit_thermal_melt > 0.01 && lamp_strength > 0.05) {
						float lh = (lamp_local_z[li] > 1.0) ? lamp_local_z[li] : 54.0;
						float lamp_base_z = max(lp.z - lh, 0.0);
						float z_match = 1.0 - smoothstep(64.0, 118.0, abs(base_z_px - lamp_base_z));
						vec2 foot_l = vec2(lp.x, lp.y + 0.903 * lh);
						float heat_r = clamp(rad * 0.20, 26.0, 48.0);
						float hd = length(vec2((v_world_px.x - foot_l.x) / heat_r, (v_world_px.y - foot_l.y) / (heat_r * 0.64)));
						float h_att = clamp(1.0 - hd, 0.0, 1.0);
						float h_norm = max(lh, 24.0) / 42.0;
						float height_att = clamp(1.0 / (0.45 + 0.55 * h_norm * h_norm), 0.20, 1.0);
						lamp_melt_heat += z_match * h_att * h_att * height_att * clamp(lamp_strength, 0.0, 1.0);
					}
				}
			}
			pt_lamps = min(pt_lamps, 1.4) * lamp_strength;
		}

		// Attribute-Driven Receiver x Deposit Top-Cap Accumulation on Wind Foliage & Trees:
		//   - Reads canonical `surface_attr_tex` (`R=SurfaceClass`, `G=top_cap_slot`, `B=avoid`) baked by
		//     `v6_surface_attr.py` (with automatic transparent-above silhouette fallback if `use_surface_attr < 0.5`).
		//   - Upward top rims of grass blades & tree canopies catch CRISP, SOLID pixel-art snow/sand caps
		//     driven strictly by `DepositProfile` (`adhesion`, `edge_shadow`, `crest/mid/trough/bevel`, `thermal_melt`,
		//     `cool_desat`), while the vertical/lower blade body keeps crisp readable foliage color & detail!
		float deposit_cov = 0.0;
		if (deposit_amount > 0.02) {
			float melt_cut = clamp(lamp_melt_heat * deposit_thermal_melt * mix(0.65, 0.38, clamp(deposit_amount, 0.0, 1.0)), 0.0, 0.72);
			float eff_dep = clamp(deposit_amount * (1.0 - melt_cut), 0.0, 1.0);
			if (eff_dep > 0.02) {
				float g_luma = dot(surf_rgb, vec3(0.299, 0.587, 0.114));
				float top_cap_slot = 0.0;
				float south_cap_slot = 0.0;
				float attr_avoid = 0.0;
				float is_wood_trunk = 0.0;
				if (use_surface_attr > 0.5) {
					vec4 sa = texture(surface_attr_tex, UV);
					top_cap_slot = sa.g;
					attr_avoid = sa.b;
					// CLS_GROUND_WOOD=0.30 (0.25..0.35): rigid lower tree trunks never get foliage top-caps
					is_wood_trunk = step(0.25, sa.r) * (1.0 - step(0.35, sa.r));
					vec2 uv_dn = clamp(UV + vec2(0.0, TEXTURE_PIXEL_SIZE.y), vec2(0.001), vec2(0.999));
					south_cap_slot = texture(surface_attr_tex, uv_dn).g;
				} else {
					// Backwards-compatible fallback for atlases without `*_attr.png`: detect 1..3px top silhouette rim
					float a_up1 = texture(TEXTURE, clamp(UV + vec2(0.0, -1.0 * TEXTURE_PIXEL_SIZE.y), vec2(0.001), vec2(0.999))).a;
					float a_up2 = texture(TEXTURE, clamp(UV + vec2(0.0, -2.0 * TEXTURE_PIXEL_SIZE.y), vec2(0.001), vec2(0.999))).a;
					float a_up3 = texture(TEXTURE, clamp(UV + vec2(0.0, -3.0 * TEXTURE_PIXEL_SIZE.y), vec2(0.001), vec2(0.999))).a;
					top_cap_slot = (a_up1 < 0.5) ? 0.98 : ((a_up2 < 0.5) ? 0.74 : ((a_up3 < 0.5) ? 0.46 : 0.0));
					float a_c = texture(TEXTURE, UV).a;
					south_cap_slot = (a_c < 0.5) ? 0.0 : ((a_up1 < 0.5) ? 0.74 : ((a_up2 < 0.5) ? 0.46 : 0.0));
					if (use_flat_ground < 0.5) {
						// Tree fallback: keep rigid lower trunk clean
						top_cap_slot *= smoothstep(0.08, 0.32, v_flex_w);
					}
				}

				// Spatial organic variation so individual tufts/boughs vary naturally (zero uniform cookie-cutter caps!)
				float w_var = hash21(floor((v_world_px * deposit_pattern_scale + deposit_pattern_offset) * 0.055));
				float cap_adhesion = clamp(mix(0.74, 1.06, deposit_adhesion), 0.55, 1.12);
				float cap_potential = top_cap_slot * cap_adhesion * (1.0 - attr_avoid) * (1.0 - is_wood_trunk) * (0.88 + 0.22 * w_var);
				// Progressive accumulation: light snow/sand = 1px rim frost; heavy snow/sand = crisp 2..3px cap!
				float cap_thresh = mix(0.92, 0.36, clamp(eff_dep, 0.0, 1.0));
				float on_cap = step(cap_thresh, cap_potential);

				if (on_cap > 0.5) {
					// True crisp pixel-art snow/sand cap sitting physically ON TOP of the grass blade / bough!
					float is_top_rim = step(0.84, top_cap_slot);
					float is_cap_bottom = 1.0 - step(cap_thresh, south_cap_slot * cap_adhesion * (1.0 - attr_avoid) * (0.88 + 0.22 * w_var));
					vec3 cap_col = mix(deposit_mid_col, deposit_crest_col, is_top_rim * mix(0.35, 0.85, deposit_cool_desat));
					// 1px shaded underside lip for packed snow (deposit_edge_shadow=1.0); loose sand feathers cleanly (0.0)!
					if (is_cap_bottom > 0.5 && is_top_rim < 0.5 && deposit_edge_shadow > 0.05) {
						cap_col = mix(cap_col, deposit_bevel_col, deposit_edge_shadow * 0.88);
					} else if (deposit_edge_shadow <= 0.05 && is_top_rim < 0.5) {
						// Loose sand transitions softly toward warm trough tone at the lower edge of the sand cap
						cap_col = mix(cap_col, deposit_trough_col, 0.45);
					}
					surf_rgb = cap_col;
					deposit_cov = 1.0;
				} else {
					// Uncapped lower blade/foliage body: preserve crisp original grass/leaf shape & color!
					// Apply only a gentle, clean winter chill or light sand dust so blades stay sharp and readable.
					vec3 ambient_tint = mix(vec3(0.90, 0.82, 0.66), vec3(0.84, 0.90, 0.98), deposit_cool_desat);
					float body_tint_amt = eff_dep * mix(0.24, 0.20, deposit_cool_desat) * (1.0 - is_wood_trunk);
					surf_rgb = mix(surf_rgb, mix(surf_rgb, vec3(g_luma) * ambient_tint, 0.72), body_tint_amt);
					// Subtle underside shadow cast directly beneath the snow/sand cap onto the foliage below
					if (top_cap_slot > 0.16 && is_wood_trunk < 0.5) {
						surf_rgb *= mix(1.0, 0.86, eff_dep * (0.45 + 0.45 * deposit_edge_shadow));
					}
					deposit_cov = eff_dep * 0.14;
				}
			} else if (melt_cut > 0.25 && deposit_thermal_melt > 0.1) {
				// Thawed damp grass right beneath warm lamp posts
				surf_rgb *= mix(1.0, 0.78, clamp(melt_cut * deposit_amount, 0.0, 1.0));
			}
		}

		// Match world_25d_modular_lit cool lighting desaturation under Snow so warm golden sun NEVER tints snow yellow!
		vec3 eff_sky_l = sky_ambient;
		vec3 eff_gnd_l = ground_ambient;
		vec3 eff_tint_l = base_tint;
		vec3 eff_sun_l = sun_color;
		if (deposit_cov > 0.04 && deposit_cool_desat > 0.01) {
			float cd = deposit_cool_desat * deposit_cov;
			float sky_m = dot(eff_sky_l, vec3(0.299, 0.587, 0.114));
			float gnd_m = dot(eff_gnd_l, vec3(0.299, 0.587, 0.114));
			float tint_m = dot(eff_tint_l, vec3(0.299, 0.587, 0.114));
			float sun_m = dot(eff_sun_l, vec3(0.299, 0.587, 0.114));
			eff_sky_l = mix(eff_sky_l, vec3(sky_m * 0.94, sky_m * 0.98, sky_m * 1.08), cd);
			eff_gnd_l = mix(eff_gnd_l, vec3(gnd_m * 0.92, gnd_m * 0.97, gnd_m * 1.08), cd);
			eff_tint_l = mix(eff_tint_l, vec3(tint_m * 0.96, tint_m * 0.99, tint_m * 1.05), cd);
			eff_sun_l = mix(eff_sun_l, vec3(sun_m * 0.95, sun_m * 0.98, sun_m * 1.04), cd);
		}
		vec3 norm_light = mix(eff_gnd_l, eff_sky_l, hemi_t) + eff_sun_l * ndotl_sun;
		// Cap excess daylight overexposure on deposit-covered grass so snow/sand stays crisp & matched to ground chunks!
		vec3 base_light = mix(eff_tint_l, norm_light * mix(1.15, 0.96, deposit_cov * 0.65), 0.62);
		vec3 pt_l = player_light_color * pt_player + lamp_color * pt_lamps;
		vec3 warm_add = vec3(0.14, 0.06, 0.005) * (pt_player + pt_lamps) * mix(1.0, mix(0.65, 0.24, deposit_cool_desat), deposit_cov);
		vec3 out_rgb = (surf_rgb * (base_light + pt_l * mix(1.0, mix(0.72, 0.42, deposit_cool_desat), deposit_cov)) + warm_add) * depth_tint;

		// Optional ultra-subtle sunlit wind breath (0.0 by default = 100% pure clean original pixel shading!)
		if (sheen_strength > 0.001 && anim_enabled > 0.5 && v_flex_w > 0.08) {
			out_rgb *= (1.0 + v_bend_norm * sheen_strength * v_flex_w);
		}
		COLOR = vec4(clamp(out_rgb, vec3(0.0), vec3(1.0)), alpha);
	}
}
