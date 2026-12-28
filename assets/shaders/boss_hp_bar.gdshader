shader_type canvas_item;
render_mode unshaded;
// Finalized Port Noctis Multi-Tube Boss HP Gauge Shader (gl_compatibility safe: zero early return in fragment()).
// Locked to user-approved HTML parameters:
// - 2.00x Length (720px) x 3.00x Thickness (48px) -> 360x24 2x-pixel grid (zero Mixels)
// - Uniform top-to-bottom saturation 2D isotropic domain-warped FBM fluid (flow_strength = 1.00)
// - Cross-free circular fade-in/fade-out glow-motes (忽隐忽现柔光微团, particle_density = 1.20)
// - Calm organic meniscus wave (edge_amp = 1.20px, edge_speed = 1.50x, edge_curve = 0.0px, edge_rim = 1.00x)
// - Dual-bar catch-up gauge + right-end scrim for built-in tube counter (`x50` / `x17`).

uniform vec2 rect_size_px = vec2(720.0, 48.0);
uniform vec2 grid_size = vec2(360.0, 24.0);
uniform float tube_fill : hint_range(0.0, 1.0) = 1.0;
uniform float trail_fill : hint_range(0.0, 1.0) = 1.0;
uniform float total_fill : hint_range(0.0, 1.0) = 1.0;
uniform int cur_color_idx = 4;
uniform int next_color_idx = 3;
uniform bool show_phase_locks = true;
uniform float phase_lock_flash : hint_range(0.0, 1.0) = 0.0;
uniform float break_flash : hint_range(0.0, 1.0) = 0.0;
uniform float flow_strength : hint_range(0.0, 2.0) = 1.0;
uniform float particle_density : hint_range(0.0, 2.0) = 1.20;
uniform float edge_amp : hint_range(0.0, 5.0) = 1.20;
uniform float edge_speed : hint_range(0.0, 3.0) = 1.50;
uniform float edge_rim : hint_range(0.0, 1.5) = 1.00;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float sample_noise_2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm_fluid_isotropic(vec2 px, float t) {
	// Equal X/Y spatial scale so swirling nebula pockets form uniformly across ALL heights (top, middle, bottom!)
	float qx = sample_noise_2d(vec2(px.x * 0.065 - t * 0.48, px.y * 0.075 + t * 0.23));
	float qy = sample_noise_2d(vec2(px.x * 0.060 + t * 0.29 + 17.7, px.y * 0.072 - t * 0.31 + 9.4));
	float n1 = sample_noise_2d(vec2(px.x * 0.105 - t * 0.78 + qx * 2.8, px.y * 0.115 + qy * 2.6));
	float n2 = sample_noise_2d(vec2(px.x * 0.210 + t * 0.41 - qy * 1.9 + 37.2, px.y * 0.220 - t * 0.36 + qx * 1.8));
	return n1 * 0.62 + n2 * 0.38;
}

vec3 get_jewel_ramp(int pal_idx, int band) {
	// 5 distinct vibrant uniform-saturation ramps:
	// band 0 = glow highlight, 1 = rich primary body, 2 = swirling mid-current, 3 = deep vortex core, 4 = recessed next-tube preview
	int idx = clamp(pal_idx, 0, 4);
	vec3 col = vec3(0.949, 0.220, 0.298);
	if (idx == 0) {
		// 0: Crimson (#ff9ca5 / #f2384c / #c91e34 / #941426 / #2e0913) — Final x1 & every 5th tube
		if (band == 0) { col = vec3(1.000, 0.612, 0.647); }
		else if (band == 1) { col = vec3(0.949, 0.220, 0.298); }
		else if (band == 2) { col = vec3(0.788, 0.118, 0.204); }
		else if (band == 3) { col = vec3(0.580, 0.078, 0.149); }
		else { col = vec3(0.180, 0.035, 0.075); }
	} else if (idx == 1) {
		// 1: Solar Amber (#ffea96 / #f5ad38 / #db861e / #ad5c14 / #2b190b)
		if (band == 0) { col = vec3(1.000, 0.918, 0.588); }
		else if (band == 1) { col = vec3(0.961, 0.678, 0.220); }
		else if (band == 2) { col = vec3(0.859, 0.525, 0.118); }
		else if (band == 3) { col = vec3(0.678, 0.361, 0.078); }
		else { col = vec3(0.169, 0.098, 0.043); }
	} else if (idx == 2) {
		// 2: Sea-Emerald (#a3f5fc / #3cb3ab / #26878c / #195c66 / #0e222b)
		if (band == 0) { col = vec3(0.639, 0.961, 0.988); }
		else if (band == 1) { col = vec3(0.235, 0.702, 0.671); }
		else if (band == 2) { col = vec3(0.149, 0.529, 0.549); }
		else if (band == 3) { col = vec3(0.098, 0.361, 0.400); }
		else { col = vec3(0.055, 0.133, 0.169); }
	} else if (idx == 3) {
		// 3: Astral Sapphire (#b5d0ff / #4c7ae0 / #3154b0 / #203880 / #101836)
		if (band == 0) { col = vec3(0.710, 0.816, 1.000); }
		else if (band == 1) { col = vec3(0.298, 0.478, 0.878); }
		else if (band == 2) { col = vec3(0.192, 0.329, 0.690); }
		else if (band == 3) { col = vec3(0.125, 0.220, 0.502); }
		else { col = vec3(0.063, 0.094, 0.212); }
	} else {
		// 4: Royal Amethyst (#e2bdff / #8f54de / #6836b5 / #482285 / #1a0f30)
		if (band == 0) { col = vec3(0.886, 0.741, 1.000); }
		else if (band == 1) { col = vec3(0.561, 0.329, 0.871); }
		else if (band == 2) { col = vec3(0.408, 0.212, 0.710); }
		else if (band == 3) { col = vec3(0.282, 0.133, 0.522); }
		else { col = vec3(0.102, 0.059, 0.188); }
	}
	return col;
}

vec4 eval_glowmote_layer(vec2 px, vec2 cell_dim, float seed_off, float density_gate, vec3 white_glow, vec3 tint_glow) {
	// Procedural jittered epoch-respawning circular glow-motes (忽隐忽现柔光微团, ZERO '+' cross spikes!):
	// Each cell smoothly breathes 0 -> 1 -> 0, then respawns at a brand-new random 2D spot on the next epoch.
	vec2 base_cell = floor(px / cell_dim);
	vec3 acc_rgb = vec3(0.0);
	float acc_a = 0.0;

	for (int cy = -1; cy <= 1; cy++) {
		for (int cx = -1; cx <= 1; cx++) {
			vec2 cid = base_cell + vec2(float(cx), float(cy));
			float h_base = hash12(cid + vec2(seed_off, seed_off * 1.37));
			if (h_base <= density_gate) {
				float life_dur = 1.15 + fract(h_base * 7.13) * 1.55;
				float t_shifted = TIME + fract(h_base * 13.71) * life_dur;
				float epoch = floor(t_shifted / life_dur);
				float life_ratio = fract(t_shifted / life_dur);

				vec2 rnd_pos = hash22(cid * 3.17 + vec2(epoch * 19.31 + seed_off, epoch * 11.73));
				vec2 rnd_vel = hash22(cid * 5.71 + vec2(epoch * 7.19, seed_off * 2.91)) - vec2(0.5);

				// Smooth bell fade-in & fade-out (0 -> 1 -> 0, guarded >= 0 for GLSL ES 3.00) + gentle organic breath
				float bell = pow(max(0.0, sin(life_ratio * PI)), 1.35);
				float breath_spd = 3.2 + fract(h_base * 23.1) * 3.6;
				float breath = 0.32 + 0.68 * (0.5 + 0.5 * sin(TIME * breath_spd + h_base * 62.8));
				float mote_a = bell * breath;

				vec2 drift = rnd_vel * vec2(5.5, 3.2) * life_ratio;
				vec2 center = (cid + vec2(0.16) + rnd_pos * vec2(0.68)) * cell_dim + drift;
				center.y = clamp(center.y, 2.2, 21.8);

				float tier_r = fract(h_base * 31.7 + epoch * 0.37);
				if (tier_r > 0.68) {
					// Tier 2: Soft circular Euclidean radial glow-orb (includes diagonals smoothly — ZERO cross spikes!)
					float d = length(px - center);
					if (d <= 2.15) {
						float falloff = pow(max(0.0, 1.0 - d / 2.35), 1.75);
						vec3 c = (d < 0.85) ? white_glow : tint_glow;
						float w = mote_a * falloff * 0.95;
						if (w > acc_a) {
							acc_a = w;
							acc_rgb = c;
						}
					}
				} else if (tier_r > 0.30) {
					// Tier 1: Rounded 2x2 pearl cluster
					vec2 dp = px - floor(center);
					if (dp.x >= 0.0 && dp.x <= 1.0 && dp.y >= 0.0 && dp.y <= 1.0) {
						float corner_k = (dp.x < 0.5 && dp.y < 0.5) ? 0.96 : ((dp.x > 0.5 && dp.y > 0.5) ? 0.62 : 0.78);
						vec3 c = (dp.x < 0.5 && dp.y < 0.5 && fract(h_base * 43.1) > 0.28) ? white_glow : tint_glow;
						float w = mote_a * corner_k;
						if (w > acc_a) {
							acc_a = w;
							acc_rgb = c;
						}
					}
				} else {
					// Tier 0: Crisp 1x1 fine ember speck
					vec2 dp = abs(px - floor(center));
					if (dp.x < 0.5 && dp.y < 0.5) {
						vec3 c = (fract(h_base * 53.7) > 0.30) ? white_glow : tint_glow;
						float w = mote_a * 0.92;
						if (w > acc_a) {
							acc_a = w;
							acc_rgb = c;
						}
					}
				}
			}
		}
	}
	return vec4(acc_rgb, acc_a);
}

void fragment() {
	vec2 g_size = max(grid_size, vec2(16.0, 8.0));
	vec2 px = floor(UV * g_size);
	int iy = int(clamp(px.y, 0.0, g_size.y - 1.0));
	int bot_border = int(g_size.y) - 1;

	vec3 void_col = vec3(0.031, 0.027, 0.063);       // #080710
	vec3 trough_col = vec3(0.059, 0.051, 0.110);     // #0f0d1c
	vec3 white_glow = vec3(1.000, 0.992, 0.941);     // #fffdf0
	vec3 trail_top = vec3(1.000, 1.000, 1.000);      // #ffffff
	vec3 trail_body = vec3(1.000, 0.980, 0.918);     // #fffaea
	vec3 trail_bot = vec3(0.831, 0.871, 0.941);      // #d4def0
	vec3 trail_amber = vec3(0.961, 0.678, 0.220);    // #f5ad38 (retained palette anchor)

	vec3 out_rgb = void_col;

	if (iy > 0 && iy < bot_border) {
		bool is_top_rim = (iy == 1);
		bool is_bot_rim = (iy == bot_border - 1);

		// Floor non-zero fill at 5.0 grid cols (10px) so <1% HP on final x1 always clears the left medallion bezel arc (px.x = 0..2)!
		float base_fill_w = (tube_fill > 0.0) ? max(5.0, round(tube_fill * g_size.x)) : 0.0;
		bool is_depleted_edge = (tube_fill > 0.0 && tube_fill < 0.996);

		// Calm user-locked meniscus wave (edge_amp = 1.20px, edge_speed = 1.50x, edge_curve = 0.0px)
		float te = TIME * edge_speed;
		float w1 = sin(px.y * 0.42 - te * 3.2) * 0.52;
		float w2 = sin(px.y * 0.89 + te * 4.3 + 1.9) * 0.31;
		float w3 = cos(px.y * 1.45 - te * 2.5 + 4.1) * 0.17;
		float turb = (sample_noise_2d(vec2(px.y * 0.45 + 3.1, te * 1.8)) - 0.5) * 0.55;
		float wave_off = is_depleted_edge ? (w1 + w2 + w3 + turb) * edge_amp : 0.0;

		float ef = is_depleted_edge ? clamp(base_fill_w + wave_off, 5.0, g_size.x - 1.0) : base_fill_w;
		float row_fill_w = round(ef);

		bool has_trail = (trail_fill > tube_fill + 0.0015);
		float trail_w = has_trail ? min(g_size.x, max(row_fill_w + 2.0, round(trail_fill * g_size.x))) : row_fill_w;

		vec3 c_hi = get_jewel_ramp(cur_color_idx, 0);
		vec3 c_b1 = get_jewel_ramp(cur_color_idx, 1);
		vec3 c_b2 = get_jewel_ramp(cur_color_idx, 2);
		vec3 c_b3 = get_jewel_ramp(cur_color_idx, 3);

		if (tube_fill > 0.0 && px.x < row_fill_w) {
			// 1. Uniform-saturation 2D isotropic swirling fluid (zero bleached white top, zero dark muddy bottom!)
			float tf = TIME * (0.45 + flow_strength * 0.85);
			float n = (flow_strength > 0.01) ? fbm_fluid_isotropic(px, tf) : 0.5;
			float v = 0.5 + (n - 0.5) * 1.18 * flow_strength;

			if (v > 0.68) {
				out_rgb = mix(c_b1, c_hi, 0.36);
			} else if (v > 0.44) {
				out_rgb = c_b1;
			} else if (v > 0.24) {
				out_rgb = c_b2;
			} else {
				out_rgb = c_b3;
			}

			if (is_top_rim) {
				out_rgb = mix(out_rgb, c_hi, 0.28);
			} else if (is_bot_rim) {
				out_rgb = mix(out_rgb, c_b3, 0.42);
			}

			// 2. Interior cross-free circular fade-in/fade-out glow-motes (忽隐忽现柔光微团)
			if (particle_density > 0.02 && iy > 1 && iy < bot_border - 1 && px.x > 1.0 && px.x < row_fill_w - 2.0) {
				float gate_a = clamp(0.46 * particle_density, 0.0, 0.95);
				float gate_b = clamp(0.38 * particle_density, 0.0, 0.95);
				vec4 m1 = eval_glowmote_layer(px, vec2(16.0, 8.0), 3.7, gate_a, white_glow, c_hi);
				vec4 m2 = eval_glowmote_layer(px + vec2(7.0, 4.0), vec2(21.0, 9.0), 19.3, gate_b, white_glow, c_hi);
				vec4 best_m = (m1.a >= m2.a) ? m1 : m2;
				if (best_m.a > 0.04) {
					out_rgb = mix(out_rgb, best_m.rgb, clamp(best_m.a, 0.0, 1.0));
				}
			}

			// 3. Meniscus highlight at depleted right cut-edge (edge_rim = 1.00x)
			if (is_depleted_edge && edge_rim > 0.01) {
				float dist_from_tip = ef - px.x;
				if (dist_from_tip <= 1.25) {
					float tip_k = clamp(max(0.25, 1.12 - dist_from_tip * 0.45) * edge_rim, 0.0, 1.0);
					out_rgb = mix(out_rgb, mix(c_hi, vec3(1.000, 0.984, 0.922), 0.65), tip_k);
				} else if (dist_from_tip <= 3.2) {
					float glow_k = clamp(((3.2 - dist_from_tip) / 1.95) * 0.42 * edge_rim, 0.0, 0.85);
					out_rgb = mix(out_rgb, c_hi, glow_k);
				}
			}

			// Subtle rim pulse during Boss 60%/30% phase-lock invulnerability (no stripes inside bar!)
			if (show_phase_locks && phase_lock_flash > 0.001 && (is_top_rim || is_bot_rim)) {
				out_rgb = mix(out_rgb, mix(trail_amber, white_glow, 0.65), phase_lock_flash * 0.55);
			}
			if (break_flash > 0.001) {
				out_rgb = mix(out_rgb, white_glow, break_flash * 0.26);
			}
		} else if (has_trail && px.x < trail_w) {
			// Clean luminous ivory-white dual-bar catch-up trail
			if (is_top_rim) {
				out_rgb = trail_top;
			} else if (is_bot_rim) {
				out_rgb = trail_bot;
			} else {
				out_rgb = trail_body;
			}
		} else if ((has_trail && px.x < trail_w + 2.0) || (!has_trail && is_depleted_edge && px.x < row_fill_w + 2.0)) {
			out_rgb = void_col;
		} else if (next_color_idx >= 0) {
			out_rgb = get_jewel_ramp(next_color_idx, 4);
		} else {
			out_rgb = (total_fill >= -1.0 && rect_size_px.x > 0.0) ? trough_col : void_col;
		}

		// Right-end smooth dark scrim (last 56 grid cols = 112px on 1280x720) so built-in `x50`/`x17` stays razor-sharp even over white catch-up trail
		if (px.x >= g_size.x - 56.0) {
			float right_dist = g_size.x - 1.0 - px.x;
			float scrim = smoothstep(56.0, 6.0, right_dist) * 0.64;
			out_rgb = mix(out_rgb, void_col, scrim);
		}
	}

	COLOR = vec4(out_rgb, 1.0);
}
