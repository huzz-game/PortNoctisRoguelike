shader_type canvas_item;
render_mode unshaded;
// Enchanted Star-Chart Scroll vista shader (gl_compatibility safe, zero early returns):
// 1) Crisp 192x96 pixel-grid-locked multi-element looping animations with strict landmark masks
//    so every region feels alive (foliage breeze, drifting clouds, lantern/lighthouse glow pulses,
//    moon/star halo breathing, water reflection ripples, drifting bay mist, ember sparks) with
//    ZERO tearing or clipping against static architecture.
// 2) Horizontal scroll-unroll wipe with golden starlight seam
// 3) Locked-region desaturated midnight veil

uniform float wipe_progress : hint_range(0.0, 1.0) = 1.0;
uniform float wipe_dir : hint_range(-1.0, 1.0) = 1.0;
uniform float locked_amount : hint_range(0.0, 1.0) = 0.0;
uniform float u_time = 0.0;
uniform int vista_anim_mode = 0; // 0: Wisteria Shallows, 1: Wreckmist Bay, 2: Sol-Crater
uniform vec2 pixel_grid = vec2(192.0, 96.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

bool is_wisteria_foliage(vec3 c) {
	// Lavender / violet wisteria blossom & highlight pixels (excludes dark brown trunks & orange lamps)
	return (c.b > c.g + 0.06 && c.r > 0.24 && c.b > 0.34) || (c.r > 0.72 && c.g > 0.62 && c.b > 0.72);
}

float point_halo(vec2 cell, vec2 center, float radius) {
	float d = length(cell - center);
	float t = clamp(1.0 - d / radius, 0.0, 1.0);
	// Quantize into crisp pixel-art light steps so halos never look blurry
	return floor(t * t * 4.0) / 4.0;
}

void fragment() {
	vec2 cell = floor(UV * pixel_grid);
	vec2 snapped_uv = (cell + 0.5) / pixel_grid;
	vec4 base_tex = texture(TEXTURE, snapped_uv);
	vec2 sample_cell = cell;
	float motion_scale = 1.0 - locked_amount * 0.65;

	// --- 1A. Safe pixel-grid-locked UV motion (strictly masked to avoid architectural tearing) ---
	if (vista_anim_mode == 0) {
		// (a) Wisteria Shallows: organic +/-1px breeze sway ONLY on dangling wisteria blossom clusters
		//     (left canopy x:[2..97], y:[2..37] and right shoreline tree x:[168..190], y:[22..44])
		bool in_left_canopy = (cell.x >= 2.0 && cell.x <= 97.0 && cell.y >= 2.0 && cell.y <= 37.0);
		bool in_right_tree = (cell.x >= 168.0 && cell.x <= 190.0 && cell.y >= 22.0 && cell.y <= 44.0);
		if (in_left_canopy || in_right_tree) {
			float sway_wave = sin(u_time * 1.85 + cell.y * 0.19 + cell.x * 0.08);
			// Organic cluster wave (no sharp horizontal cutoff line)
			float gust = 0.55 + 0.45 * sin(u_time * 0.9 + cell.x * 0.06);
			float dx = sign(sway_wave) * step(0.64, abs(sway_wave) * gust) * motion_scale;
			if (abs(dx) > 0.5) {
				vec2 cand_cell = vec2(clamp(cell.x + dx, 0.0, pixel_grid.x - 1.0), cell.y);
				vec4 cand_tex = texture(TEXTURE, (cand_cell + 0.5) / pixel_grid);
				bool base_sky = (base_tex.r < 0.24 && base_tex.g < 0.28 && base_tex.b < 0.42);
				bool cand_sky = (cand_tex.r < 0.24 && cand_tex.g < 0.28 && cand_tex.b < 0.42);
				// Strictly displace wisteria blossoms against night sky/foliage (never pull wood posts or lanterns!)
				if ((is_wisteria_foliage(base_tex.rgb) || base_sky) && (is_wisteria_foliage(cand_tex.rgb) || cand_sky)) {
					if (is_wisteria_foliage(base_tex.rgb) || is_wisteria_foliage(cand_tex.rgb)) {
						sample_cell = cand_cell;
					}
				}
			}
		}
		// (b) Wisteria Shallows: water reflection shimmer strictly inside open water (east of wooden pier pilings)
		float pier_edge_x = mix(84.0, 56.0, clamp((cell.y - 58.0) / 36.0, 0.0, 1.0));
		if (cell.y >= 58.0 && cell.x >= pier_edge_x) {
			float wave = sin(u_time * 2.15 + cell.y * 0.62 + cell.x * 0.09);
			float dx = floor(wave * 1.15 + 0.5) * step(0.45, abs(wave)) * motion_scale;
			sample_cell.x = clamp(cell.x + dx, pier_edge_x, pixel_grid.x - 1.0);
		}
	} else if (vista_anim_mode == 1) {
		// Wreckmist Bay: water reflection shimmer strictly inside open bay channel
		// (avoids bottom-left foreground rocks AND right-side wrecked ship hull)
		float rock_edge_x = mix(68.0, 108.0, clamp((cell.y - 64.0) / 30.0, 0.0, 1.0));
		float wreck_edge_x = mix(154.0, 188.0, clamp((cell.y - 64.0) / 24.0, 0.0, 1.0));
		float base_luma = dot(base_tex.rgb, vec3(0.299, 0.587, 0.114));
		if (cell.y >= 64.0 && cell.x >= rock_edge_x && cell.x <= wreck_edge_x && base_luma > 0.07) {
			float wave = sin(u_time * 1.85 + cell.y * 0.58 - cell.x * 0.08);
			float dx = floor(wave * 1.15 + 0.5) * step(0.46, abs(wave)) * motion_scale;
			vec2 cand_cell = vec2(clamp(cell.x + dx, rock_edge_x, wreck_edge_x), cell.y);
			vec4 cand_tex = texture(TEXTURE, (cand_cell + 0.5) / pixel_grid);
			if (dot(cand_tex.rgb, vec3(0.299, 0.587, 0.114)) > 0.07) {
				sample_cell = cand_cell;
			}
		}
	}

	vec2 sample_uv = (sample_cell + 0.5) / pixel_grid;
	vec4 tex = texture(TEXTURE, sample_uv);

	// --- 1B. Universal warm lantern / window / firelight core breathing (disabled when vista_anim_mode < 0 for real SpriteFrames loops) ---
	if (vista_anim_mode >= 0) {
		float warmth = smoothstep(0.55, 0.90, tex.r) * smoothstep(0.24, 0.68, tex.g) * (1.0 - smoothstep(0.32, 0.72, tex.b));
		if (warmth > 0.05) {
			float phase = floor(cell.x * 0.14) * 1.9 + floor(cell.y * 0.18) * 1.1;
			float flicker = 0.12 * sin(u_time * 2.8 + phase) + 0.06 * sin(u_time * 5.7 + phase * 1.7);
			tex.rgb += vec3(0.34, 0.21, 0.05) * warmth * flicker * motion_scale;
		}
	}

	// --- 1C. Per-region atmosphere: clouds, lanterns/lighthouse beacons, moon/star halos & particles ---
	if (vista_anim_mode == 0) {
		// 1) Slowly drifting night clouds across open twilight sky (never paints over bright moon or warm lamps)
		float sky_mask = smoothstep(42.0, 20.0, cell.y) * smoothstep(56.0, 76.0, cell.x) * smoothstep(184.0, 166.0, cell.x);
		float is_dark_sky = (1.0 - smoothstep(0.26, 0.42, tex.r)) * (1.0 - smoothstep(0.30, 0.48, tex.g));
		if (sky_mask > 0.01 && is_dark_sky > 0.05) {
			float c1 = sin((cell.x * 0.065 - u_time * 0.46) + sin(cell.y * 0.18) * 1.4);
			float c2 = sin((cell.x * 0.11 - u_time * 0.28) - cell.y * 0.15);
			float cloud_v = floor(clamp((c1 * 0.6 + c2 * 0.4) * 0.5 + 0.5, 0.0, 1.0) * 3.0) / 3.0;
			tex.rgb += vec3(0.055, 0.075, 0.14) * cloud_v * sky_mask * is_dark_sky * motion_scale;
		}

		// 2) Crescent moon (131, 13) soft breathing silver aura
		float moon_h = point_halo(cell, vec2(131.0, 13.0), 11.0);
		if (moon_h > 0.0) {
			float moon_pulse = 0.62 + 0.38 * sin(u_time * 1.5);
			tex.rgb += vec3(0.12, 0.15, 0.24) * moon_h * moon_pulse * motion_scale;
		}

		// 3) Four pier lanterns independent warm breathing halos: (31,31), (67,45), (80,50), (88,52)
		float lamp_glow = 0.0;
		lamp_glow += point_halo(cell, vec2(31.0, 31.0), 9.5) * (0.58 + 0.42 * sin(u_time * 2.5 + 0.4));
		lamp_glow += point_halo(cell, vec2(67.0, 45.0), 7.5) * (0.58 + 0.42 * sin(u_time * 2.9 + 2.1));
		lamp_glow += point_halo(cell, vec2(80.0, 50.0), 6.0) * (0.58 + 0.42 * sin(u_time * 3.2 + 4.0));
		lamp_glow += point_halo(cell, vec2(88.0, 52.0), 5.0) * (0.58 + 0.42 * sin(u_time * 2.7 + 5.2));
		if (lamp_glow > 0.01) {
			tex.rgb += vec3(0.26, 0.14, 0.03) * min(lamp_glow, 1.0) * motion_scale;
		}

		// 4) Twinkling 1px night stars in dark sky
		if (cell.y < 36.0 && cell.x > 64.0 && tex.r < 0.22 && tex.g < 0.25 && tex.b > 0.12) {
			float s_seed = hash21(cell);
			if (s_seed > 0.989) {
				float tw = 0.5 + 0.5 * sin(u_time * (2.2 + fract(s_seed * 41.0) * 2.4) + s_seed * 28.0);
				tex.rgb += vec3(0.68, 0.80, 0.98) * pow(tw, 2.0) * 0.65 * motion_scale;
			}
		}

		// 5) Sparse 1px drifting wisteria petals gently falling from canopy into night air
		vec2 p_grid = vec2(floor(cell.x - u_time * 2.4), floor(cell.y - u_time * 2.8));
		float p_seed = hash21(p_grid);
		if (p_seed > 0.9974 && cell.y >= 18.0 && cell.y <= 74.0 && cell.x >= 10.0 && cell.x <= 122.0) {
			float p_fade = 0.55 + 0.45 * sin(u_time * 3.0 + p_seed * 19.0);
			tex.rgb = mix(tex.rgb, vec3(0.84, 0.66, 0.98), 0.72 * p_fade * motion_scale);
		}
	} else if (vista_anim_mode == 1) {
		// 1) High-altitude twilight purple clouds slowly drifting across upper sky (avoid dark foreground cliffs)
		float sky_m = smoothstep(38.0, 14.0, cell.y) * smoothstep(14.0, 34.0, cell.x) * smoothstep(184.0, 168.0, cell.x);
		float is_cloud_sky = smoothstep(0.16, 0.34, tex.b) * (1.0 - smoothstep(0.75, 0.92, tex.r));
		if (sky_m > 0.01 && is_cloud_sky > 0.05) {
			float cw = 0.5 + 0.5 * sin(cell.x * 0.075 - u_time * 0.55 + sin(cell.y * 0.16) * 1.2);
			float cstep = floor(cw * 3.0) / 3.0;
			tex.rgb += vec3(0.065, 0.055, 0.13) * cstep * sky_m * is_cloud_sky * motion_scale;
		}

		// 2) Crescent moon (97, 9) silver breathing halo
		float moon_h = point_halo(cell, vec2(97.0, 9.0), 10.5);
		if (moon_h > 0.0) {
			float mp = 0.60 + 0.40 * sin(u_time * 1.4);
			tex.rgb += vec3(0.13, 0.17, 0.26) * moon_h * mp * motion_scale;
		}

		// 3) Clifftop Lighthouse rotating flash beacon at (154, 15) + sweeping horizontal beam (x: 154..186)
		float beacon_cycle = 0.5 + 0.5 * sin(u_time * 1.9);
		float beacon_flash = pow(beacon_cycle, 2.8);
		float lh_halo = point_halo(cell, vec2(154.0, 15.0), 11.5);
		if (lh_halo > 0.0) {
			tex.rgb += vec3(0.54, 0.38, 0.14) * lh_halo * (0.25 + 0.90 * beacon_flash) * motion_scale;
		}
		if (cell.x >= 153.0 && cell.x <= 188.0 && abs(cell.y - 15.5) <= 3.5) {
			float beam_falloff = (1.0 - abs(cell.y - 15.5) / 4.0) * (1.0 - (cell.x - 153.0) / 38.0);
			float sweep = 0.5 + 0.5 * sin(u_time * 3.8 - (cell.x - 153.0) * 0.18);
			tex.rgb += vec3(0.36, 0.25, 0.09) * max(0.0, beam_falloff) * (0.25 + 0.80 * beacon_flash * sweep) * motion_scale;
		}

		// 4) Hanging ship-wreck lanterns breathing warm halos: (29,45), (102,54), (112,58), (145,62), (156,53)
		float l_glow = 0.0;
		l_glow += point_halo(cell, vec2(29.0, 45.0), 9.5) * (0.55 + 0.45 * sin(u_time * 2.4 + 0.3));
		l_glow += point_halo(cell, vec2(102.0, 54.0), 6.5) * (0.55 + 0.45 * sin(u_time * 2.8 + 1.8));
		l_glow += point_halo(cell, vec2(112.0, 58.0), 5.5) * (0.55 + 0.45 * sin(u_time * 3.1 + 3.1));
		l_glow += point_halo(cell, vec2(145.0, 62.0), 6.5) * (0.55 + 0.45 * sin(u_time * 2.6 + 4.4));
		l_glow += point_halo(cell, vec2(156.0, 53.0), 9.0) * (0.55 + 0.45 * sin(u_time * 2.2 + 5.5));
		if (l_glow > 0.01) {
			tex.rgb += vec3(0.28, 0.15, 0.03) * min(l_glow, 1.0) * motion_scale;
		}

		// 5) Two-layer drifting bay mist ribbon across mid-ground water & wreck silhouettes
		float mist_band = smoothstep(34.0, 48.0, cell.y) * (1.0 - smoothstep(64.0, 80.0, cell.y));
		float m1 = 0.5 + 0.5 * sin(cell.x * 0.085 - u_time * 0.65 + sin(cell.y * 0.22));
		float m2 = 0.5 + 0.5 * sin(cell.x * 0.14 - u_time * 0.38 - cell.y * 0.14);
		float mist_step = floor((m1 * 0.6 + m2 * 0.4) * 3.0) / 3.0;
		tex.rgb += vec3(0.06, 0.11, 0.16) * mist_band * mist_step * 0.58 * motion_scale;
	} else if (vista_anim_mode == 2) {
		// 1) Zenith cross-star flare pulse at (118, 11) (rhythmic starlight flash)
		float star_p = 0.30 + 0.70 * pow(0.5 + 0.5 * sin(u_time * 2.4), 2.0);
		float star_core = point_halo(cell, vec2(118.0, 11.0), 9.0);
		float cross_arm = (abs(cell.x - 118.0) <= 0.6 && abs(cell.y - 11.0) <= 9.5) ? (1.0 - abs(cell.y - 11.0) / 10.0) : 0.0;
		cross_arm += (abs(cell.y - 11.0) <= 0.6 && abs(cell.x - 118.0) <= 9.5) ? (1.0 - abs(cell.x - 118.0) / 10.0) : 0.0;
		float star_tot = min(1.0, star_core * 0.85 + cross_arm * 0.60);
		if (star_tot > 0.01) {
			tex.rgb += vec3(0.48, 0.38, 0.16) * star_tot * star_p * motion_scale;
		}

		// 2) Drifting crimson storm clouds in upper crater sky + residual sun heartbeat at (106, 26)
		if (cell.y >= 6.0 && cell.y <= 32.0 && tex.r > 0.22 && tex.g < 0.30) {
			float cc = 0.5 + 0.5 * sin(cell.x * 0.07 - u_time * 0.55 + sin(cell.y * 0.25));
			float cstep = floor(cc * 3.0) / 3.0;
			tex.rgb += vec3(0.14, 0.03, 0.04) * cstep * motion_scale;
		}
		float crimson_hot = smoothstep(0.48, 0.86, tex.r) * (1.0 - smoothstep(0.28, 0.58, tex.g));
		float horiz_wave = 0.5 + 0.5 * sin(u_time * 1.9 + cell.x * 0.05);
		tex.rgb += vec3(0.20, 0.04, 0.05) * crimson_hot * horiz_wave * motion_scale;

		float sun_h = point_halo(cell, vec2(106.0, 26.0), 16.0);
		if (sun_h > 0.0) {
			float sun_p = 0.55 + 0.45 * sin(u_time * 1.6);
			tex.rgb += vec3(0.28, 0.10, 0.04) * sun_h * sun_p * motion_scale;
		}

		// 3) Molten-gold sheen traveling slowly along the colossal chains (pure brightness sheen, 0px tearing)
		float chain_gold = smoothstep(0.62, 0.92, tex.r) * smoothstep(0.32, 0.72, tex.g) * (1.0 - smoothstep(0.25, 0.52, tex.b));
		if (chain_gold > 0.08 && cell.y > 28.0) {
			float sheen = pow(0.5 + 0.5 * sin((cell.x + cell.y) * 0.12 - u_time * 2.2), 3.0);
			tex.rgb += vec3(0.34, 0.22, 0.06) * chain_gold * sheen * motion_scale;
		}

		// 4) Crater altar core pulse at (104, 82)
		float altar_h = point_halo(cell, vec2(104.0, 82.0), 10.5);
		if (altar_h > 0.0) {
			float ap = 0.5 + 0.5 * sin(u_time * 2.1 + 1.1);
			tex.rgb += vec3(0.30, 0.15, 0.08) * altar_h * ap * motion_scale;
		}

		// 5) Sparse 1px pixel-grid rising embers (refined density, atmospheric not noisy)
		vec2 ember_cell = vec2(floor(cell.x + sin(cell.y * 0.14 + u_time) * 0.5), floor(cell.y + u_time * 4.6));
		float e_seed = hash21(ember_cell);
		if (e_seed > 0.9972 && cell.y >= 12.0 && cell.y <= 88.0) {
			float glow = 0.5 + 0.5 * sin(u_time * 4.2 + e_seed * 31.0);
			vec3 e_col = fract(e_seed * 19.0) > 0.42 ? vec3(1.0, 0.84, 0.38) : vec3(1.0, 0.34, 0.38);
			tex.rgb = mix(tex.rgb, e_col, glow * 0.82 * motion_scale);
		}
	}

	// --- 2. Horizontal scroll-unroll wipe with golden seam ---
	float axis = wipe_dir >= 0.0 ? snapped_uv.x : (1.0 - snapped_uv.x);
	float edge_dist = wipe_progress - axis;
	if (edge_dist < 0.0) {
		tex.rgb = vec3(0.055, 0.071, 0.141);
		tex.a = 1.0;
	} else if (wipe_progress < 0.995 && edge_dist < 0.035) {
		tex.rgb = mix(tex.rgb, vec3(1.0, 0.90, 0.56), 0.72);
	}

	// --- 3. Locked region midnight veil ---
	if (locked_amount > 0.001) {
		float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		vec3 dim_col = mix(vec3(luma) * vec3(0.52, 0.58, 0.80), vec3(0.055, 0.068, 0.145), 0.42);
		tex.rgb = mix(tex.rgb, dim_col, locked_amount);
	}

	COLOR = tex * COLOR;
}
