shader_type canvas_item;
render_mode unshaded;

// Port Noctis — 1x Integer-Aligned Foreground Pixel Weather Overlay (gl_compatibility / OpenGL 3)
// Single-Draw-Call full-viewport overlay (CanvasLayer layer=6, below HUD layer=10, above world).
// ZERO Mixels, ZERO blurry radial sprites:
//   - Rain: 2-layer parallax 1px slanted pixel streaks + sparse world-space 3x2 pixel splash micro-flowers.
//   - Snow: 2-layer parallax strict 1x1 (far) & 2x2 (near) pixel flakes with integer sinusoidal drift.

uniform float weather_rain = 0.0;
uniform float weather_snow = 0.0;
uniform float weather_sand = 0.0;
uniform float wind_strength = 0.45;
uniform float weather_time = 0.0;
uniform vec2 wind_vec = vec2(-0.26, 1.0);
uniform vec2 camera_world_pos = vec2(640.0, 360.0);
uniform vec2 viewport_size = vec2(1280.0, 720.0);
uniform vec3 weather_tint = vec3(0.84, 0.91, 1.0);
uniform float clear_petal_strength = 0.0;
uniform float clear_cloud_shadow_strength = 0.0;

float w_hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float w_vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = w_hash21(i);
	float b = w_hash21(i + vec2(1.0, 0.0));
	float c = w_hash21(i + vec2(0.0, 1.0));
	float d = w_hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 4x4 Bayer ordered pixel-art dither matrix (0.0..0.9375) for crisp retro sandstorm billows (ZERO blurry fog!)
float w_bayer4(vec2 px) {
	vec2 m = mod(floor(px), 4.0);
	int ix = int(m.x);
	int iy = int(m.y);
	int idx = iy * 4 + ix;
	float b = 0.0;
	if (idx == 0) { b = 0.0; } else if (idx == 1) { b = 8.0; } else if (idx == 2) { b = 2.0; } else if (idx == 3) { b = 10.0; }
	else if (idx == 4) { b = 12.0; } else if (idx == 5) { b = 4.0; } else if (idx == 6) { b = 14.0; } else if (idx == 7) { b = 6.0; }
	else if (idx == 8) { b = 3.0; } else if (idx == 9) { b = 11.0; } else if (idx == 10) { b = 1.0; } else if (idx == 11) { b = 9.0; }
	else if (idx == 12) { b = 15.0; } else if (idx == 13) { b = 7.0; } else if (idx == 14) { b = 13.0; } else { b = 5.0; }
	return b / 16.0;
}

float w_fbm3(vec2 p) {
	float v = 0.0;
	v += 0.54 * w_vnoise(p);
	v += 0.30 * w_vnoise(p * 2.03 + vec2(19.3, 7.1));
	v += 0.16 * w_vnoise(p * 4.09 + vec2(5.7, 31.4));
	return v;
}

// Hand-crafted 1x integer pixel-art snowflake crystals (mix of 3x3 '+'/'x' stars & sparse 5x5 hero ❄️ crystals!)
// Returns vec2(bright_crystal_alpha, crisp_1px_cool_shadow_under) — ZERO Mixels, unmistakable ❄️ silhouettes!
vec2 eval_snow_crystal_layer(vec2 screen_px, vec2 cam, float par, float vy, float wind_vx, float cell_sz, float density, float sway_amp, float t, vec2 seed) {
	vec2 p = floor(screen_px + cam * par);
	vec2 drifted = vec2(p.x - floor(t * wind_vx), p.y - floor(t * vy));
	vec2 cid = floor(drifted / cell_sz);
	vec2 local = drifted - cid * cell_sz;

	float r0 = w_hash21(cid + seed);
	float active = step(1.0 - density, r0);
	float pad = sway_amp + 5.0;
	float span_x = max(4.0, cell_sz - pad * 2.0);
	float span_y = max(4.0, cell_sz - 10.0);
	float cx = pad + floor(w_hash21(cid + seed + vec2(17.1, 3.7)) * span_x);
	float cy = 5.0 + floor(w_hash21(cid + seed + vec2(5.9, 23.3)) * span_y);
	float ph = w_hash21(cid + seed + vec2(31.7, 9.2)) * 6.2831853;
	float freq = mix(0.75, 1.40, w_hash21(cid + seed + vec2(11.3, 41.9)));
	float sway = floor(sin(t * freq + ph) * sway_amp + 0.5);
	float variant = w_hash21(cid + seed + vec2(53.3, 19.7));
	// Gentle slow crystalline spin phase (alternates '+' and 'x' orientation smoothly every ~1.4s)
	float spin_x = step(0.5, fract(t * 0.35 + variant));
	float twinkle = 0.84 + 0.16 * sin(t * 2.4 + ph);

	vec2 d = local - vec2(cx + sway, cy);
	float ax = abs(d.x);
	float ay = abs(d.y);

	float core = 0.0;
	float sh = 0.0;
	if (variant > 0.58) {
		// 5x5 pixel-art hero ❄️ snowflake crystal: bright center + cardinal arms (r=1..2) + diagonal facets (±1,±1)
		float c_center = (ax < 0.5 && ay < 0.5) ? 1.0 : 0.0;
		float c_inner = ((ax < 0.5 && abs(ay - 1.0) < 0.5) || (ay < 0.5 && abs(ax - 1.0) < 0.5)) ? 0.94 : 0.0;
		float c_outer = ((ax < 0.5 && abs(ay - 2.0) < 0.5) || (ay < 0.5 && abs(ax - 2.0) < 0.5)) ? 0.78 : 0.0;
		float c_diag = (abs(ax - 1.0) < 0.5 && abs(ay - 1.0) < 0.5) ? 0.82 : 0.0;
		core = max(max(c_center, c_inner), max(c_outer, c_diag));
		// 1px cool shadow directly south of the crystal silhouette (d.y - 1)
		vec2 ds = d - vec2(0.0, 1.0);
		float sax = abs(ds.x);
		float say = abs(ds.y);
		float s_hit = ((sax < 0.5 && say <= 2.2) || (say < 0.5 && sax <= 2.2) || (abs(sax - 1.0) < 0.5 && abs(say - 1.0) < 0.5)) ? 1.0 : 0.0;
		sh = s_hit * (1.0 - step(0.1, core));
	} else {
		// 3x3 crisp pixel-art ice star ('+' or 'x' depending on gentle tumble phase!)
		float c_center = (ax < 0.5 && ay < 0.5) ? 1.0 : 0.0;
		float c_plus = ((ax < 0.5 && abs(ay - 1.0) < 0.5) || (ay < 0.5 && abs(ax - 1.0) < 0.5)) ? 0.86 : 0.0;
		float c_cross = (abs(ax - 1.0) < 0.5 && abs(ay - 1.0) < 0.5) ? 0.84 : 0.0;
		core = max(c_center, mix(c_plus, c_cross, spin_x));
		vec2 ds = d - vec2(0.0, 1.0);
		float sax = abs(ds.x);
		float say = abs(ds.y);
		float s_plus = ((sax < 0.5 && say <= 1.2) || (say < 0.5 && sax <= 1.2)) ? 1.0 : 0.0;
		float s_cross = ((sax < 0.5 && say < 0.5) || (abs(sax - 1.0) < 0.5 && abs(say - 1.0) < 0.5)) ? 1.0 : 0.0;
		sh = mix(s_plus, s_cross, spin_x) * (1.0 - step(0.1, core));
	}
	return vec2(active * core * twinkle, active * sh * twinkle);
}

// Fine suspended 1x1 pixel sand dust motes drifting inside regional sandstorm clouds (ZERO straight needle lines!)
float eval_sand_motes(vec2 screen_px, vec2 cam, float par, float vx, float vy, float cell_sz, float density, float turb_amp, float t, vec2 seed) {
	vec2 p = floor(screen_px + cam * par);
	vec2 drifted = vec2(p.x - floor(t * vx), p.y - floor(t * vy));
	vec2 cid = floor(drifted / cell_sz);
	vec2 local = drifted - cid * cell_sz;
	float r0 = w_hash21(cid + seed);
	float active = step(1.0 - density, r0);
	float pad = turb_amp + 2.0;
	float span_x = max(2.0, cell_sz - 4.0);
	float span_y = max(2.0, cell_sz - pad * 2.0);
	float rx = 2.0 + floor(w_hash21(cid + seed + vec2(13.7, 5.1)) * span_x);
	float ry = pad + floor(w_hash21(cid + seed + vec2(7.3, 29.1)) * span_y);
	float ph = w_hash21(cid + seed + vec2(41.9, 11.7)) * 6.2831853;
	float freq = mix(2.0, 4.2, w_hash21(cid + seed + vec2(19.3, 37.1)));
	float bob = floor(sin(t * freq + ph) * turb_amp + 0.5);
	float on_px = (1.0 - step(0.5, abs(local.x - rx))) * (1.0 - step(0.5, abs(local.y - (ry + bob))));
	float glint = 0.72 + 0.28 * sin(t * 4.8 + ph);
	return active * on_px * glint;
}

// True diagonal-flight irregular 1px pixel rain layer:
// Drops physically travel ALONG their exact slanted velocity vector `u_dir = normalize(vec2(slope, 1.0))`
// with per-lane random speed variance (0.72x..1.32x), per-drop random length & phase jitter — ZERO grid regularity & ZERO vertical-sliding tilted lines!
float eval_rain_layer(vec2 screen_px, vec2 cam, float par, float base_speed, float slope, float lane_w, float cell_h, float min_len, float max_len, float density, float t, vec2 seed) {
	vec2 p = floor(screen_px + cam * par);
	// True unit travel vector (points down-and-left when slope < 0) and perpendicular lane vector
	vec2 u_dir = normalize(vec2(slope, 1.0));
	vec2 v_perp = vec2(u_dir.y, -u_dir.x);

	float lane_coord = dot(p, v_perp);
	float along_coord = dot(p, u_dir);

	float lane_id = floor(lane_coord / lane_w);
	float lane_local = lane_coord - lane_id * lane_w;

	// Per-lane irregular speed & start phase so neighboring raindrops NEVER move in lockstep!
	float lane_r1 = w_hash21(vec2(lane_id, seed.x));
	float lane_r2 = w_hash21(vec2(lane_id + 17.3, seed.y));
	float lane_spd = base_speed * mix(0.74, 1.32, lane_r1);
	float lane_phase = lane_r2 * cell_h * 5.0;

	// Advance along the true diagonal flight axis (physically moves both X and Y!)
	float along_moved = along_coord - t * lane_spd - lane_phase;
	float seg_id = floor(along_moved / cell_h);
	float seg_local = along_moved - seg_id * cell_h;

	vec2 cid = vec2(lane_id, seg_id);
	float r0 = w_hash21(cid + seed);
	float active = step(1.0 - density, r0);

	// Per-drop irregular lane offset, length, and slight organic angle jitter (+-0.045)
	float rx = 2.0 + floor(w_hash21(cid + seed + vec2(13.7, 5.1)) * max(2.0, lane_w - 4.0));
	float slen = floor(mix(min_len, max_len, w_hash21(cid + seed + vec2(3.9, 19.3))));
	float ry = 2.0 + floor(w_hash21(cid + seed + vec2(27.1, 11.4)) * max(2.0, cell_h - slen - 4.0));
	float jitter_ang = (w_hash21(cid + seed + vec2(41.2, 8.7)) - 0.5) * 0.09;
	float along_u = clamp((seg_local - ry) / max(slen - 1.0, 1.0), 0.0, 1.0);
	float target_lane_x = rx + (seg_local - ry) * jitter_ang;

	float on_x = 1.0 - step(0.58, abs(lane_local - target_lane_x));
	float in_y = step(ry, seg_local) * (1.0 - step(ry + slen, seg_local));
	// Crisp tapered tail -> bright leading drop tip along travel direction
	return active * on_x * in_y * (0.24 + 0.76 * along_u);
}

// Sparse world-locked 3x2 pixel ground splash micro-flower
float eval_rain_splashes(vec2 screen_px, vec2 cam, float t) {
	vec2 wp = floor(screen_px + cam);
	float cell_sz = 68.0;
	vec2 cid = floor(wp / cell_sz);
	float ph = w_hash21(cid + vec2(7.3, 21.1));
	float period = 0.52;
	float cyc = floor(t / period + ph);
	float act = step(0.68, w_hash21(cid + vec2(cyc * 2.13, 14.7)));
	float age = fract(t / period + ph);
	float alive = (1.0 - step(0.42, age)) * act;
	float u = clamp(age / 0.42, 0.0, 1.0);

	vec2 rc = vec2(
		w_hash21(cid + vec2(cyc * 3.7, 5.3)),
		w_hash21(cid + vec2(9.1, cyc * 4.1))
	);
	vec2 ctr = cid * cell_sz + floor(vec2(10.0) + rc * (cell_sz - 20.0));
	vec2 d = wp - ctr;

	float shape = 0.0;
	if (u < 0.34) {
		// Impact dot + 1px crown
		float c0 = (abs(d.x) < 0.5 && (abs(d.y) < 0.5 || abs(d.y + 1.0) < 0.5)) ? 1.0 : 0.0;
		shape = c0;
	} else if (u < 0.70) {
		// Crisp V-spray pixels at (-1,-1) and (+1,-1)
		float c1 = (abs(abs(d.x) - 1.0) < 0.5 && abs(d.y + 1.0) < 0.5) ? 0.85 : 0.0;
		shape = c1;
	} else {
		// Outer settling flecks at (-2,0) and (+2,0)
		float c2 = (abs(abs(d.x) - 2.0) < 0.5 && abs(d.y) < 0.5) ? 0.45 : 0.0;
		shape = c2;
	}
	return shape * alive * (1.0 - u * 0.45);
}

// Strict integer pixel snowflake layer (size_px = 1.0 for far, 2.0 for near; zero blurry circles!)
float eval_snow_layer(vec2 screen_px, vec2 cam, float par, float vy, float wind_vx, float cell_sz, float flake_px, float density, float sway_amp, float t, vec2 seed) {
	vec2 p = floor(screen_px + cam * par);
	vec2 drifted = vec2(p.x - floor(t * wind_vx), p.y - floor(t * vy));
	vec2 cid = floor(drifted / cell_sz);
	vec2 local = drifted - cid * cell_sz;

	float r0 = w_hash21(cid + seed);
	float active = step(1.0 - density, r0);
	float pad = sway_amp + flake_px + 2.0;
	float span_x = max(2.0, cell_sz - pad * 2.0);
	float span_y = max(2.0, cell_sz - flake_px - 4.0);
	float rx = pad + floor(w_hash21(cid + seed + vec2(17.1, 3.7)) * span_x);
	float ry = 2.0 + floor(w_hash21(cid + seed + vec2(5.9, 23.3)) * span_y);
	float ph = w_hash21(cid + seed + vec2(31.7, 9.2)) * 6.2831853;
	float freq = mix(0.75, 1.45, w_hash21(cid + seed + vec2(11.3, 41.9)));
	float sway = floor(sin(t * freq + ph) * sway_amp + 0.5);

	float fx = rx + sway;
	float in_x = step(fx, local.x) * (1.0 - step(fx + flake_px, local.x));
	float in_y = step(ry, local.y) * (1.0 - step(ry + flake_px, local.y));
	float twinkle = 0.82 + 0.18 * sin(t * 2.2 + ph);
	return active * in_x * in_y * twinkle;
}

// Wind-driven slanted 1px pixel streak layer returning vec2(bright_core, 1px_contrast_shadow_under)!
// Ensures gale blizzard & sandstorm streaks stay unmistakably readable over BOTH bright snow/sand AND dark cliffs/walls!
vec2 eval_slanted_streak(vec2 screen_px, vec2 cam, float par, float vx, float vy, float slant_y_per_x, float cw, float ch, float min_len, float max_len, float density, float t, vec2 seed) {
	vec2 p = floor(screen_px + cam * par);
	vec2 drifted = vec2(p.x - floor(t * vx), p.y - floor(t * vy));
	vec2 cid = floor(vec2(drifted.x / cw, drifted.y / ch));
	vec2 local = vec2(drifted.x - cid.x * cw, drifted.y - cid.y * ch);
	float r0 = w_hash21(cid + seed);
	float active = step(1.0 - density, r0);
	float slen = floor(mix(min_len, max_len, w_hash21(cid + seed + vec2(3.9, 19.3))));
	float pad_y = ceil(abs(slant_y_per_x) * slen) + 3.0;
	float rx = 2.0 + floor(w_hash21(cid + seed + vec2(19.1, 4.3)) * max(2.0, cw - slen - 4.0));
	float ry = pad_y + floor(w_hash21(cid + seed + vec2(7.7, 29.3)) * max(2.0, ch - pad_y * 2.0));
	float in_x = step(rx, local.x) * (1.0 - step(rx + slen, local.x));
	float dx_from_start = local.x - rx;
	float target_y = ry + floor(dx_from_start * slant_y_per_x + 0.5);
	float along = clamp(dx_from_start / max(slen - 1.0, 1.0), 0.0, 1.0);
	// Tapered bright leading tip + 1px dark contrast underline right below it (zero Mixels!)
	float taper = 0.35 + 0.65 * ((vx < 0.0) ? (1.0 - along) : along);
	float on_core = (1.0 - step(0.5, abs(local.y - target_y))) * active * in_x * taper;
	float on_shad = (1.0 - step(0.5, abs(local.y - (target_y + 1.0)))) * active * in_x * taper;
	return vec2(on_core, on_shad);
}

// Sparse sunlit pixel blossom petals & dandelion puffs (strict 1x integer pixels, gentle flutter)
// Returns vec3(alpha, variant_id_0_to_1, warm_shadow_under)
vec3 eval_sunlit_petal_layer(vec2 screen_px, vec2 cam, float par, float vy, float wind_vx, float cell_sz, float density, float sway_amp, float t, vec2 seed) {
	vec2 p = floor(screen_px + cam * par);
	vec2 drifted = vec2(p.x - floor(t * wind_vx), p.y - floor(t * vy));
	vec2 cid = floor(drifted / cell_sz);
	vec2 local = drifted - cid * cell_sz;
	float r0 = w_hash21(cid + seed);
	float active = step(1.0 - density, r0);
	float pad = sway_amp + 5.0;
	float span_x = max(4.0, cell_sz - pad * 2.0);
	float span_y = max(4.0, cell_sz - 10.0);
	float cx = pad + floor(w_hash21(cid + seed + vec2(17.1, 3.7)) * span_x);
	float cy = 5.0 + floor(w_hash21(cid + seed + vec2(5.9, 23.3)) * span_y);
	float ph = w_hash21(cid + seed + vec2(31.7, 9.2)) * 6.2831853;
	float freq = mix(0.85, 1.65, w_hash21(cid + seed + vec2(11.3, 41.9)));
	float sway = floor(sin(t * freq + ph) * sway_amp + 0.5);
	float bob = floor(cos(t * freq * 1.3 + ph) * 2.0 + 0.5);
	float variant = w_hash21(cid + seed + vec2(53.3, 19.7));
	float flip = step(0.5, fract(t * 0.55 + variant));
	vec2 d = local - vec2(cx + sway, cy + bob);
	float core = 0.0;
	float sh = 0.0;
	if (variant > 0.68) {
		// Crisp 3x3 cream dandelion puff ('+' silhouette)
		float c0 = (abs(d.x) < 0.5 && abs(d.y) < 0.5) ? 1.0 : 0.0;
		float c1 = ((abs(d.x) < 0.5 && abs(abs(d.y) - 1.0) < 0.5) || (abs(d.y) < 0.5 && abs(abs(d.x) - 1.0) < 0.5)) ? 0.92 : 0.0;
		core = max(c0, c1);
		sh = (abs(d.x) < 0.5 && abs(d.y - 2.0) < 0.5) ? 1.0 : 0.0;
	} else {
		// Crisp 3x2 / 4x3 fluttering sunlit blossom petal with 1px warm drop contrast
		float dx_e = (flip > 0.5) ? 1.0 : -1.0;
		float p0 = (abs(d.x) < 0.5 && abs(d.y) < 0.5) ? 1.0 : 0.0;
		float p1 = (abs(d.x - dx_e) < 0.5 && abs(d.y) < 0.5) ? 0.96 : 0.0;
		float p2 = (abs(d.x) < 0.5 && abs(d.y - 1.0) < 0.5) ? 0.92 : 0.0;
		float p3 = (abs(d.x + dx_e) < 0.5 && abs(d.y - 1.0) < 0.5) ? 0.88 : 0.0;
		core = max(max(p0, p1), max(p2, p3));
		sh = ((abs(d.x) < 0.5 || abs(d.x + dx_e) < 0.5) && abs(d.y - 2.0) < 0.5) ? 1.0 : 0.0;
	}
	return vec3(active * core, variant, active * sh * (1.0 - step(0.1, core)));
}

void fragment() {
	float rain_amt = clamp(weather_rain, 0.0, 1.0);
	float snow_amt = clamp(weather_snow, 0.0, 1.0);
	float sand_amt = clamp(weather_sand, 0.0, 1.0);
	float wind_amt = clamp(wind_strength, 0.0, 1.0);
	float clear_sky = 1.0 - clamp(max(rain_amt, max(snow_amt, sand_amt)), 0.0, 1.0);
	float petal_amt = clamp(clear_petal_strength, 0.0, 1.0) * clear_sky;
	float cloud_amt = clamp(clear_cloud_shadow_strength, 0.0, 1.0) * clear_sky;
	float clear_gale = smoothstep(0.70, 1.0, wind_amt) * clear_sky;
	if (rain_amt <= 0.001 && snow_amt <= 0.001 && sand_amt <= 0.001 && clear_gale <= 0.001 && petal_amt <= 0.001 && cloud_amt <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec2 screen_px = floor(UV * max(viewport_size, vec2(1.0)));
		vec2 cam = floor(camera_world_pos);
		float t = (weather_time > 0.0001) ? weather_time : TIME;
		// True wind-driven slant: CALM = 0.0 (straight vertical), BREEZE = -0.30 (~17 deg), GALE = -0.86 (~41 deg!)
		float slope = clamp(wind_vec.x / max(abs(wind_vec.y), 0.35), -0.92, 0.92);
		float wind_dir_x = (wind_vec.x > 0.01) ? 1.0 : -1.0;

		vec3 out_col = vec3(0.0);
		float out_a = 0.0;

		if (rain_amt > 0.001) {
			// 3 prime-staggered non-repeating depth layers with slight per-layer angle dispersion & true diagonal velocity!
			float far_stage = smoothstep(0.0, 0.36, rain_amt);
			float mid_stage = smoothstep(0.06, 0.65, rain_amt);
			float near_stage = smoothstep(0.12, 0.88, rain_amt);
			float spd_boost = mix(1.0, 1.48, wind_amt);
			float r_far = eval_rain_layer(screen_px, cam, 0.76, 310.0 * spd_boost, slope * 0.90 - 0.03, 29.0, 59.0, 7.0, 12.0, mix(0.14, 0.38, far_stage), t, vec2(1.7, 9.3));
			float r_mid = eval_rain_layer(screen_px, cam, 0.96, 430.0 * spd_boost, slope * 1.00 + 0.02, 37.0, 73.0, 10.0, 17.0, mix(0.10, 0.34, mid_stage), t, vec2(79.3, 31.7));
			float r_near = eval_rain_layer(screen_px, cam, 1.22, 560.0 * spd_boost, slope * 1.08 - 0.02, 47.0, 89.0, 15.0, 25.0, mix(0.08, 0.32, near_stage), t, vec2(43.1, 17.9));
			vec3 rain_col_far = clamp(weather_tint * vec3(0.84, 0.92, 1.0) + vec3(0.10, 0.14, 0.18), vec3(0.0), vec3(1.0));
			vec3 rain_col_near = clamp(weather_tint * vec3(0.92, 0.97, 1.0) + vec3(0.16, 0.18, 0.22), vec3(0.0), vec3(1.0));

			float a_far = r_far * 0.30 * far_stage;
			float a_mid = r_mid * 0.38 * mid_stage;
			float a_near = r_near * 0.50 * near_stage;

			out_col = rain_col_far * (a_far + a_mid * 0.5) + rain_col_near * (a_mid * 0.5 + a_near);
			out_a = clamp(a_far + a_mid + a_near, 0.0, 0.74);
		}

		if (snow_amt > 0.001) {
			// Mixed depth pixel snowflakes: 1x1 far dots + 2x2 mid flakes + hand-crafted 3x3 & 5x5 hero ❄️ pixel crystals!
			// Wind velocity drives true diagonal sideways flight: CALM=-10 px/s gentle float, BREEZE=-48 px/s, GALE=-225 px/s!
			float wind_vx = wind_vec.x * mix(12.0, 245.0, wind_amt);
			float sway_mul = mix(1.0, 0.22, wind_amt);
			float gale_boost = smoothstep(0.55, 1.0, wind_amt);
			float s_far_stage = smoothstep(0.0, 0.26, snow_amt);
			float s_near_stage = smoothstep(0.04, 0.70, snow_amt);
			float s_far_a = eval_snow_layer(screen_px, cam, 0.78, mix(26.0, 48.0, wind_amt), wind_vx * 0.65, 31.0, 1.0, mix(0.20, 0.54 + 0.14 * gale_boost, s_far_stage), 4.0 * sway_mul, t, vec2(11.3, 7.1));
			float s_far_b = eval_snow_layer(screen_px, cam, 0.91, mix(36.0, 62.0, wind_amt), wind_vx * 0.85, 43.0, 1.0, mix(0.16, 0.48 + 0.12 * gale_boost, s_far_stage), 5.0 * sway_mul, t, vec2(71.9, 29.3));
			float s_mid = eval_snow_layer(screen_px, cam, 1.06, mix(42.0, 72.0, wind_amt), wind_vx * 1.02, 57.0, 2.0, mix(0.12, 0.34 + 0.12 * gale_boost, s_near_stage), 5.0 * sway_mul, t, vec2(137.3, 53.7));
			float s_mid_sh = eval_snow_layer(screen_px + vec2(0.0, -1.0), cam, 1.06, mix(42.0, 72.0, wind_amt), wind_vx * 1.02, 57.0, 2.0, mix(0.12, 0.34 + 0.12 * gale_boost, s_near_stage), 5.0 * sway_mul, t, vec2(137.3, 53.7)) * (1.0 - step(0.1, s_mid));
			// Foreground real pixel-art ❄️ star & 5x5 crystal snowflakes (never just plain white dots!)
			vec2 cry_a = eval_snow_crystal_layer(screen_px, cam, 1.22, mix(46.0, 80.0, wind_amt), wind_vx * 1.18, 76.0, mix(0.18, 0.44 + 0.14 * gale_boost, s_near_stage), 6.0 * sway_mul, t, vec2(191.3, 83.7));
			vec2 cry_b = eval_snow_crystal_layer(screen_px, cam, 1.32, mix(54.0, 92.0, wind_amt), wind_vx * 1.30, 96.0, mix(0.12, 0.32 + 0.16 * gale_boost, s_near_stage), 5.0 * sway_mul, t, vec2(263.9, 127.1));
			float s_cry = clamp(cry_a.x + cry_b.x, 0.0, 1.0);
			float s_cry_sh = clamp(cry_a.y + cry_b.y, 0.0, 1.0) * (1.0 - step(0.1, s_cry));

			vec3 snow_col_far = clamp(weather_tint * vec3(0.88, 0.93, 1.0) + vec3(0.14, 0.16, 0.18), vec3(0.0), vec3(1.0));
			vec3 snow_col_near = vec3(0.98, 0.99, 1.0);
			vec3 snow_shad_col = vec3(0.32, 0.42, 0.58);

			float a_sf = clamp((s_far_a + s_far_b) * 0.62, 0.0, 0.76) * s_far_stage;
			float a_sn = clamp((s_mid * 0.88 + s_cry * 0.96) * s_near_stage, 0.0, 0.94);
			float a_sh = clamp((s_mid_sh * 0.36 + s_cry_sh * 0.46) * s_near_stage, 0.0, 0.52);

			vec3 snow_rgb = snow_col_far * a_sf + snow_col_near * a_sn + snow_shad_col * a_sh;
			float snow_a = clamp(a_sf + a_sn + a_sh, 0.0, 0.94);
			out_col += snow_rgb;
			out_a = clamp(out_a + snow_a, 0.0, 0.94);
		}

		if (sand_amt > 0.001) {
			// Regional / Sheet-Like Billowing Yellow Sandstorm Clouds ("区域面状翻涌黄沙云浪" — ZERO straight rain-like needles!):
			//   1) Layer 1: Broad domain-warped scrolling regional golden-ochre dust cloud sheets with clear breathing troughs
			//   2) Layer 2: Faster curling upper sunlit sand-wisp plumes riding over Layer 1
			//   3) Layer 3: Crisp 4x4 Bayer pixel-dithered quantized edges (100% 16-bit pixel art, ZERO smooth plastic fog!)
			//   4) Layer 4: Fine suspended 1x1 sunlit pixel sand dust motes clustered naturally inside the rolling clouds!
			float s_early = smoothstep(0.0, 0.35, sand_amt);
			float dens = mix(0.68, 1.32, smoothstep(0.25, 1.0, sand_amt)) * mix(0.76, 1.18, wind_amt);

			// Rotate pixel coords into wind-aligned axis (blowing diagonally with wind_dir_x)
			float ang = wind_dir_x * mix(0.20, 0.38, wind_amt);
			float ca = cos(ang);
			float sa = sin(ang);
			vec2 wp1 = floor(screen_px + cam * 0.78);
			float u1 = wp1.x * ca - wp1.y * sa;
			float v1 = wp1.x * sa + wp1.y * ca;
			float drift1 = t * wind_dir_x * mix(34.0, 195.0, wind_amt);
			float drift2 = t * wind_dir_x * mix(54.0, 275.0, wind_amt);

			// Domain-warp eddies so every regional sand sheet curls, swells & meanders organically (ZERO straight lines!)
			float wx1 = w_fbm3(vec2((u1 - drift1 * 0.72) * 0.0042 + 3.1, v1 * 0.0075 + 1.7)) - 0.5;
			float wy1 = w_fbm3(vec2((u1 - drift1 * 0.72) * 0.0042 + 9.4, v1 * 0.0075 + 5.2)) - 0.5;
			float sheet1 = w_fbm3(vec2((u1 - drift1 + wx1 * 110.0) * 0.0028, (v1 + wy1 * 74.0) * 0.0074));
			float cloud1 = clamp((sheet1 - 0.44) / 0.34, 0.0, 1.0);

			// Faster upper sunlit curling wisps
			float wx2 = w_fbm3(vec2((u1 - drift2 * 0.78) * 0.0068 + 14.2, v1 * 0.0110 + 8.3)) - 0.5;
			float wy2 = w_fbm3(vec2((u1 - drift2 * 0.78) * 0.0068 + 2.7, v1 * 0.0110 + 19.1)) - 0.5;
			float sheet2 = w_fbm3(vec2((u1 - drift2 + wx2 * 68.0) * 0.0048 + 11.7, (v1 + wy2 * 50.0) * 0.0125 + 4.3));
			float cloud2 = clamp((sheet2 - 0.48) / 0.30, 0.0, 1.0);

			float b4 = w_bayer4(screen_px);
			float c1_q = clamp(floor(cloud1 * 5.0 + b4) / 5.0, 0.0, 1.0);
			float c2_q = clamp(floor(cloud2 * 4.0 + b4) / 4.0, 0.0, 1.0);

			vec3 col_deep = vec3(0.75, 0.58, 0.35);
			vec3 col_body = vec3(0.85, 0.70, 0.45);
			vec3 col_crest = vec3(0.96, 0.86, 0.62);

			float veil_amb = clamp(0.065 * dens * s_early, 0.0, 0.11);
			float a_c1 = clamp(c1_q * 0.35 * dens * s_early, 0.0, 0.48);
			float a_c2 = clamp(c2_q * 0.25 * dens * s_early, 0.0, 0.36);
			vec3 c1_col = mix(col_deep, col_body, cloud1);
			vec3 c2_col = mix(col_body, col_crest, cloud2);

			// Layer 4: Fine suspended 1x1 sunlit pixel sand motes clustered INSIDE the rolling sand clouds (ZERO needles!)
			float cloud_presence = clamp(max(cloud1, cloud2) * 1.15 + 0.18, 0.0, 1.0);
			float m_vx = wind_dir_x * mix(42.0, 290.0, wind_amt);
			float m_vy = mix(18.0, 88.0, wind_amt);
			float m_far = eval_sand_motes(screen_px, cam, 0.82, m_vx * 0.72, m_vy * 0.74, 19.0, mix(0.28, 0.66, s_early) * cloud_presence, 2.0, t, vec2(17.3, 9.1));
			float m_near = eval_sand_motes(screen_px, cam, 1.18, m_vx * 1.18, m_vy * 1.04, 25.0, mix(0.22, 0.56, s_early) * cloud_presence, 3.0, t, vec2(61.7, 23.9));
			float a_motes = clamp((m_far * 0.50 + m_near * 0.76) * s_early, 0.0, 0.78);
			vec3 mote_col = vec3(0.99, 0.92, 0.71);

			// Layered alpha-over composition matching our locked regional sandstorm prototype
			float sand_a_tot = clamp(veil_amb + a_c1 * (1.0 - veil_amb) + a_c2 * (1.0 - a_c1 * 0.6) + a_motes * 0.65, 0.0, 0.82);
			vec3 sand_rgb = col_deep * veil_amb + c1_col * a_c1 + c2_col * a_c2 + mote_col * a_motes;
			out_col += sand_rgb;
			out_a = clamp(out_a + sand_a_tot, 0.0, 0.86);
		}

		if (clear_gale > 0.01) {
			// Crisp sparse drifting coastal wind-gust streaks (1px thin, gently wind-slanted) + motes in Clear + Gale wind
			float g_vx = wind_dir_x * 260.0;
			vec2 g_mote = eval_slanted_streak(screen_px, cam, 1.12, g_vx, 22.0, -wind_dir_x * 0.14, 48.0, 44.0, 2.0, 3.0, 0.34 * clear_gale, t, vec2(101.7, 13.3));
			vec2 g_streak = eval_slanted_streak(screen_px, cam, 1.05, g_vx * 1.25, 16.0, -wind_dir_x * 0.12, 82.0, 64.0, 10.0, 16.0, 0.32 * clear_gale, t, vec2(157.3, 41.9));
			float a_g = clamp(g_mote.x * 0.44 + g_streak.x * 0.40, 0.0, 0.58) * clear_gale;
			float a_gs = clamp(g_streak.y * 0.24, 0.0, 0.32) * clear_gale;
			out_col += mix(weather_tint, vec3(0.92, 0.96, 1.0), 0.45) * a_g + vec3(0.28, 0.36, 0.48) * a_gs;
			out_a = clamp(out_a + a_g + a_gs, 0.0, 0.62);
		}

		if (cloud_amt > 0.001) {
			// Gentle Studio Ghibli drifting sunlit cloud shadows (crisp 4x4 Bayer dithered cool-blue dappled shade <= 15%)
			vec2 wp_c = floor(screen_px + cam);
			vec2 c_drift = vec2(t * wind_dir_x * mix(14.0, 32.0, wind_amt), t * 8.0);
			float cn = w_fbm3((wp_c - c_drift) * vec2(0.0019, 0.0025) + vec2(3.7, 11.2));
			float c_mask = clamp((cn - 0.50) / 0.24, 0.0, 1.0);
			float b4_c = w_bayer4(screen_px);
			float c_q = clamp(floor(c_mask * 3.0 + b4_c) / 3.0, 0.0, 1.0);
			float a_cloud = c_q * 0.15 * cloud_amt;
			out_col += vec3(0.22, 0.34, 0.50) * a_cloud;
			out_a = clamp(out_a + a_cloud, 0.0, 0.90);
		}

		if (petal_amt > 0.001) {
			// Sparse sunlit drifting blossom petals (rose-coral, cream-white, pale gold, iris-blue) & dandelion puffs
			float p_vx = wind_vec.x * mix(22.0, 62.0, wind_amt);
			vec3 pt_far = eval_sunlit_petal_layer(screen_px, cam, 0.92, 18.0, p_vx * 0.80, 92.0, 0.28 * petal_amt, 7.0, t, vec2(47.3, 19.1));
			vec3 pt_near = eval_sunlit_petal_layer(screen_px, cam, 1.18, 24.0, p_vx * 1.12, 116.0, 0.24 * petal_amt, 9.0, t, vec2(113.7, 67.9));
			vec3 col_far = (pt_far.y > 0.68) ? vec3(0.99, 0.97, 0.88) : ((pt_far.y > 0.34) ? vec3(0.97, 0.72, 0.66) : vec3(0.98, 0.88, 0.52));
			vec3 col_near = (pt_near.y > 0.68) ? vec3(1.0, 0.99, 0.93) : ((pt_near.y > 0.34) ? vec3(0.96, 0.58, 0.54) : vec3(0.52, 0.76, 0.96));
			vec3 sh_col = vec3(0.42, 0.34, 0.28);
			float a_pf = pt_far.x * 0.86 * petal_amt;
			float a_pn = pt_near.x * 0.95 * petal_amt;
			float a_psh = (pt_far.z * 0.34 + pt_near.z * 0.44) * petal_amt;
			out_col += col_far * a_pf + col_near * a_pn + sh_col * a_psh;
			out_a = clamp(out_a + a_pf + a_pn + a_psh, 0.0, 0.94);
		}

		if (out_a > 0.001) {
			out_col = clamp(out_col / out_a, vec3(0.0), vec3(1.0));
		}
		COLOR = vec4(out_col, out_a);
	}
}
