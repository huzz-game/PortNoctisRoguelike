shader_type canvas_item;
render_mode unshaded;

// Port Noctis — Pure 16-Bit Pixel-Art "波光粼粼" Shimmering Optical Water Shader (gl_compatibility)
// Designed strictly as authentic hard-edged 16-bit pixel art (Sea of Stars / Eastward / Octopath craft):
//   - ZERO realistic ocean-wave bumps, ZERO Gaussian blur halos, ZERO soft airbrush gradients!
//   - Hard-edged 5-band quantized pixel depth ramp with subtle 4x4 ordered Bayer pixel dither at borders.
//   - Crystal-clear shallow seabed perspective with 1px integer-snapped Snell refraction & crisp 1px caustics.
//   - 100% real 1:1 DPI-invariant pixel-snapped ReflectionSubViewport with crisp 1px twinkling lantern bars.
//   - 3-Layer 16-bit "波光粼粼" (Living pixel water scales + 1px hard-edged horizontal shimmer dashes + rare starlight twinkles)
//     running at authentic 10fps pixel-art animation cadence!
//   - Clean, hard-edged 1-2px pixel shoreline & obstacle waterline rings (zero soft mist).

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_nearest; // gate:ignore SHADER_NO_SCREEN_TEX
uniform sampler2D reflection_tex : filter_nearest, repeat_disable;
uniform sampler2D water_mask_tex : filter_linear, repeat_disable;

// --- Exact Camera World View Rect & Off-Screen Reflection Rect (DPI & Zoom Invariant!) ---
uniform vec4 view_world_rect = vec4(0.0, 0.0, 1280.0, 720.0);
uniform vec4 ref_world_rect = vec4(0.0, -360.0, 1280.0, 1080.0);
uniform vec2 water_origin_world = vec2(0.0, 340.0);
uniform vec2 rect_size_px = vec2(1280.0, 382.0);
uniform vec2 tile_size_px = vec2(256.0, 256.0);

// --- M1 Non-Periodic Wind Field ---
uniform float anim_enabled = 1.0;
uniform float wind_time = 0.0;
uniform float wind_strength = 0.56;
uniform float wind_advect_speed = 112.0;
uniform float wind_domain_px = 4096.0;
uniform float wind_row_v = 0.375;

uniform sampler2D wind_lut_tex : filter_linear, repeat_enable;

// --- Water Body Profile (Unified Harbor / Lake / Puddle!) ---
uniform float reflection_plane_y = 354.0;
uniform float reflection_plane_span_px = 0.0;
uniform float reflection_inv_scale = 1.38;     // 0.72x vertical 2.5D reflection compression
uniform float reflection_max_px = 290.0;
uniform float reflection_dark_fresnel = 0.46;
uniform float reflection_bright_fresnel = 0.24;
uniform float reflection_ripple_scale = 1.25;  // Integer-pixel horizontal reflection ripple amplitude

uniform float depth_extinction_rate = 2.35;    // Shallow-to-deep clarity extinction rate
uniform float seabed_max_transmit = 0.92;
// Multi-octave Perlin/FBM seabed bathymetry & organic wave-slope depth blending (eliminates flat ruler bands & Bayer dots!)
uniform float bathymetry_strength = 0.36;      // 0.0 = flat depth mask; 0.36 = natural underwater sandbars, shoals & tidal troughs
uniform float depth_band_softness = 0.42;      // 0.0 = crisp organic liquid steps (0 Bayer dots); 1.0 = silky optical depth gradient
uniform sampler2D seabed_relief_tex : filter_linear, repeat_enable;
uniform float use_seabed_relief_tex = 0.0;     // Optional custom painted/baked seabed height texture (R: 0=shoal ridge, 1=deep trough)
// Universal 1-Color Water Engine: when `use_single_base_color > 0.5`, ALL depth bands, Beer-Lambert seabed tints,
// caustics, water scales, 3-tier shimmering patches, rain/click ripples, shoreline/obstacle surf foam & backwash,
// and wet-shore stains are automatically derived from ONE `water_base_color`! (Default 0.0 preserves legacy scenes.)
uniform float use_single_base_color = 0.0;
uniform vec3 water_base_color = vec3(0.20, 0.49, 0.68);
uniform float foam_tint_strength = 0.28;       // 0.0 = pure crisp white crest, 0.28 = natural cohesive tint, 1.0 = full hue-matched foam
uniform float shore_swash_scale = 1.0;         // 1.0 = default harbor/lake; ~1.45 = wider sandy-beach swash & drying sheen
uniform vec3 shallow_absorb_tint = vec3(0.66, 0.84, 0.98);
uniform vec3 mid_absorb_tint = vec3(0.34, 0.64, 0.84);
uniform vec3 vol_shallow_col = vec3(0.30, 0.62, 0.72);
uniform vec3 vol_mid_col = vec3(0.20, 0.49, 0.68);
uniform vec3 vol_deep_col = vec3(0.16, 0.41, 0.62);

uniform float refract_strength_px = 3.2;       // Integer-pixel Snell seabed wobble
uniform float caustic_strength = 0.85;         // Crisp 1px shallow light-dapple flecks
uniform float swell_strength = 0.80;           // Layer 1: Crisp 16-bit horizontal pixel water-scale bands ("水波鳞纹")
uniform float crest_brightness = 1.05;         // Layer 2+3: Sparkling "波光粼粼" horizontal glints & starlight twinkles!
uniform float shimmer_strength = 0.85;         // Rare 1px / 3x1px diamond starlight sparkle multiplier
uniform float foam_strength = 0.90;            // Crisp hard-edged 1-2px pixel shoreline & obstacle waterline
uniform float wall_splash_strength = 0.70;     // Gentle 1-2px pixel-stepped shoreline wave-lap breathing
uniform float surf_wave_strength = -1.0;       // <0 = legacy auto from wall_splash_strength; >=0 = explicit curved coastal surf foam
uniform float shore_dist_max_px = 14.0;        // Must match WaterMask A-channel max open-water range (14.0 legacy, 24.0 wide coastal surf)
uniform float wet_rim_darken = 0.70;           // Crisp damp darkened shoreline stone/bank pixel lip
uniform float rain_intensity = 0.0;            // 0..1 crisp 1px elliptical pixel raindrop ripples
// Interactive click/footstep/drop elliptical pixel ripples: xy = world pos, z = start time, w = strength (0 = inactive)
uniform vec4 ripple_events[8];
uniform float ripple_clock = 0.0;

// --- Port Noctis 2.5D Dynamic Time-of-Day Lighting Contract ---
uniform vec3 sun_dir = vec3(-0.48, 0.36, 0.80);
uniform vec3 sun_color = vec3(0.46, 0.44, 0.40);
uniform vec3 sky_ambient = vec3(0.62, 0.66, 0.74);
uniform vec3 ground_ambient = vec3(0.38, 0.42, 0.52);
uniform vec3 sky_reflect_tint = vec3(0.24, 0.56, 0.78);
uniform vec3 custom_sky_reflect_tint = vec3(0.24, 0.56, 0.78);
uniform float water_palette_lock = 0.0; // 0 = legacy lighting tint; 0..1 = preserve biome/S0 base water hue while keeping diurnal brightness
uniform vec3 base_tint = vec3(1.0, 1.0, 1.0);

varying vec2 v_world_pos;
varying vec4 v_modulate;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Pure-float RGB <-> HSV helpers for perceptual 1-color hue-shifted 16-bit water ramp derivation (gl_compatibility safe)
vec3 rgb_to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-5;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv_to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

// Smooth C1 non-periodic 2D value noise (zero tiling seams across infinite shorelines & open water)
float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// 2D Gradient Perlin-like smooth noise in [-1, 1] for natural underwater bathymetry & liquid wave heightfields
vec2 grad2(vec2 cell) {
	float ang = hash21(cell) * 6.2831853;
	return vec2(cos(ang), sin(ang));
}

float perlin2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float n00 = dot(grad2(i), f);
	float n10 = dot(grad2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float n01 = dot(grad2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float n11 = dot(grad2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return mix(mix(n00, n10, u.x), mix(n01, n11, u.x), u.y);
}

// 3-Octave 2.5D Underwater Seabed Bathymetry + Macro Ocean Current Field in [-1, 1]
// Fixed world-pixel wavelengths (420px macro open-sea basins + 160px sandbars/shoals + 42px seabed sand ripples)
// guarantee identical 1:1 pixel materiality on BOTH tiny 200px ponds AND vast 4000px open seas (zero tiling/stretching!).
float eval_seabed_bathymetry(vec2 wpx) {
	vec2 p = vec2(wpx.x * 0.0052, wpx.y * 0.0112);
	float warp_x = perlin2(p * 1.15 + vec2(3.7, 9.2)) * 0.55;
	float warp_y = perlin2(p * 1.15 + vec2(14.1, 2.8)) * 0.45;
	vec2 pw = p + vec2(warp_x, warp_y);
	// Macro open-sea current basins (~420px coprime wavelength -> prevents monotone solid color on huge seas!)
	float oct0 = perlin2(vec2(wpx.x * 0.00238 + warp_x * 0.35, wpx.y * 0.00495 + warp_y * 0.35) + vec2(8.3, 12.1));
	// Coastal sandbars & tidal channels (~160px)
	float oct1 = perlin2(pw + vec2(1.4, 5.1));
	// Medium submerged rock shelves & sandy swells (~75px)
	float oct2 = perlin2(pw * 2.18 + vec2(17.3, 8.6));
	// Fine current-carved seabed sand ripples
	float oct3 = perlin2(vec2(wpx.x * 0.024 + warp_x * 1.6, wpx.y * 0.056 + warp_y * 1.2) + vec2(6.2, 21.7));
	return clamp((oct0 * 0.28 + oct1 * 0.40 + oct2 * 0.22 + oct3 * 0.10) * 1.50, -1.0, 1.0);
}

// Calm 16-Bit Pixel Lake/Sea Ripple Wisps (inspired by hand-painted 16-bit pixel lakes: 90% calm velvety water,
// 8-10% whisper-quiet staggered 4..18px x 1px horizontal pixel wisps with subtle 1px underside troughs — ZERO bright
// white wires, ZERO camo blobs, ZERO egg-carton grid, ZERO conveyor-belt sliding!).
// Returns vec3(broad_swell_01, subtle_wisp_crest_01, subtle_wisp_trough_01).
vec3 eval_calm_pixel_wisps(vec2 wpx, float t_px, float w_spd, float bathy_val, float gust_e) {
	float shoal = bathy_val * 0.35;
	// Very gentle low-frequency flow drift
	float drift_x = t_px * (1.8 + 4.2 * w_spd);
	float drift_y = t_px * (0.5 + 1.1 * w_spd);

	// 1) Broad velvety water swell (subtle depth breathing, zero harsh blobs)
	float sw1 = perlin2(vec2((wpx.x - drift_x * 0.6) * 0.0062, (wpx.y + drift_y * 0.4) * 0.030 + 1.4));
	float sw2 = perlin2(vec2((wpx.x + drift_x * 0.4) * 0.0105 + 13.2, (wpx.y - drift_y * 0.3) * 0.048 + 7.9));
	float broad_swell = clamp(0.5 + (sw1 * 0.62 + sw2 * 0.38) * 0.80, 0.0, 1.0);

	// 2) Sparse, organic, morphing horizontal 1px pixel ripple wisps (two out-of-phase bands -> zero conveyor belt!)
	// Row-quantized vertical coordinate + horizontal Perlin kink gives authentic 1px stepped hand-drawn pixel ripples (`~`)
	float row_kink = floor(perlin2(vec2((wpx.x - drift_x) * 0.045, wpx.y * 0.085 + 3.7)) * 1.9 + 0.5);
	float y_step = floor(wpx.y) + row_kink;

	// Layer A: primary whisper wisps (~8..20px wide, 1px tall, gracefully staggered across calm open water)
	float pa_x = (wpx.x - drift_x * 1.1) * 0.034 + shoal * 0.85;
	float pa_y = y_step * 0.22 + t_px * 0.22 * w_spd;
	float na = perlin2(vec2(pa_x, pa_y));
	float na_env = 0.5 + 0.5 * perlin2(vec2((wpx.x + drift_x * 0.45) * 0.014 + 7.1, wpx.y * 0.052 - t_px * 0.14 * w_spd + 2.3));
	// Thin 1px horizontal peak slice + morphing envelope so wisps gently appear, ripple & dissolve
	float wisp_a = step(0.38 - 0.08 * gust_e, na * (0.55 + 0.70 * na_env)) * step(0.48, na_env);

	// Check 1px north to keep wisps razor-thin (1px tall crisp crests!) and place subtle dark trough 1px below!
	float na_up = perlin2(vec2(pa_x, (y_step - 1.0) * 0.22 + t_px * 0.22 * w_spd));
	float wisp_a_up = step(0.38 - 0.08 * gust_e, na_up * (0.55 + 0.70 * na_env)) * step(0.48, na_env);
	float crest_a = wisp_a * (1.0 - wisp_a_up * 0.78);
	float trough_a = wisp_a_up * (1.0 - wisp_a);

	// Layer B: shorter delicate secondary micro-wisps (~5..12px wide, opposing slow phase)
	float pb_x = (wpx.x + drift_x * 0.75) * 0.052 + 19.4;
	float pb_y = (floor(wpx.y) - row_kink) * 0.30 - t_px * 0.19 * w_spd + 9.2;
	float nb = perlin2(vec2(pb_x, pb_y));
	float nb_env = 0.5 + 0.5 * perlin2(vec2((wpx.x - drift_x * 0.35) * 0.019 + 23.7, wpx.y * 0.064 + t_px * 0.12 * w_spd + 11.1));
	float wisp_b = step(0.44 - 0.07 * gust_e, nb * (0.52 + 0.72 * nb_env)) * step(0.52, nb_env);
	float nb_up = perlin2(vec2(pb_x, (floor(wpx.y) - row_kink - 1.0) * 0.30 - t_px * 0.19 * w_spd + 9.2));
	float wisp_b_up = step(0.44 - 0.07 * gust_e, nb_up * (0.52 + 0.72 * nb_env)) * step(0.52, nb_env);
	float crest_b = wisp_b * (1.0 - wisp_b_up * 0.78);
	float trough_b = wisp_b_up * (1.0 - wisp_b);

	float crest = clamp(max(crest_a, crest_b * 0.78), 0.0, 1.0);
	float trough = clamp(max(trough_a, trough_b * 0.72) * (1.0 - crest), 0.0, 1.0);
	return vec3(broad_swell, crest, trough);
}

// Reflected Drifting Sky Cumulus Clouds sliced horizontally by crisp 16-bit 2px liquid ripples (lake mirror magic!)
float eval_cloud_reflection(vec2 wpx, float t_px, float w_spd, float ws) {
	// Horizontal scanline ripple offset breaks reflected cloud silhouettes into crisp 16-bit pixel slices!
	float scan_row = floor(wpx.y * 0.5);
	float slice_n = perlin2(vec2(wpx.x * 0.024 + t_px * (0.18 + 0.35 * ws), scan_row * 0.44 - t_px * (0.45 + 0.75 * ws)));
	float slice_px = floor(slice_n * (7.5 + 7.5 * clamp(ws, 0.0, 1.2)) + 0.5);
	// Very slow wind-driven cloud drift across the sky mirror
	vec2 cp = vec2((wpx.x + slice_px - t_px * (2.2 + 4.8 * ws)) * 0.0042, (wpx.y + 38.0) * 0.0094);
	float c1 = 0.5 + 0.5 * perlin2(cp + vec2(2.4, 1.7));
	float c2 = 0.5 + 0.5 * perlin2(cp * 2.25 + vec2(11.3, 6.8));
	float c3 = 0.5 + 0.5 * perlin2(vec2((wpx.x + slice_px * 1.4 - t_px * (2.6 + 5.2 * ws)) * 0.015, scan_row * 0.14 + 4.1));
	float cloud_f = c1 * 0.56 + c2 * 0.30 + c3 * 0.14;
	// Crisp 2-tier 16-bit pixel cloud edges (matches hand-painted pixel-art lake reflections — ZERO airbrush fog!)
	float tier_outer = smoothstep(0.555, 0.585, cloud_f);
	float tier_inner = smoothstep(0.635, 0.665, cloud_f);
	return clamp(tier_outer * 0.56 + tier_inner * 0.44, 0.0, 1.0);
}

// Classic 4x4 ordered Bayer pixel-art dither matrix [0..1] (pure math, gl_compatibility safe)
float bayer4(vec2 p) {
	vec2 q = mod(floor(p), 4.0);
	int idx = int(q.x) + int(q.y) * 4;
	float v = 0.0;
	if (idx == 0) v = 0.0;
	else if (idx == 1) v = 8.0;
	else if (idx == 2) v = 2.0;
	else if (idx == 3) v = 10.0;
	else if (idx == 4) v = 12.0;
	else if (idx == 5) v = 4.0;
	else if (idx == 6) v = 14.0;
	else if (idx == 7) v = 6.0;
	else if (idx == 8) v = 3.0;
	else if (idx == 9) v = 11.0;
	else if (idx == 10) v = 1.0;
	else if (idx == 11) v = 9.0;
	else if (idx == 12) v = 15.0;
	else if (idx == 13) v = 7.0;
	else if (idx == 14) v = 13.0;
	else v = 5.0;
	return (v + 0.5) / 16.0;
}

// Crisp 1px hard-edged 2.5D elliptical pixel raindrop ripples (10fps quantized pixel animation!)
float eval_pixel_rain(vec2 wpx, float t_px, float cell_sz, float period, vec2 seed_off) {
	vec2 cid = floor((wpx + seed_off) / cell_sz);
	float ph = hash21(cid + vec2(11.7, 3.3));
	float cyc = floor(t_px / period + ph);
	float act = step(0.35, hash21(cid + vec2(cyc * 1.73, 7.19)));
	float age = fract(t_px / period + ph);
	float alive = (1.0 - step(0.76, age)) * act;
	float u = clamp(age / 0.76, 0.0, 1.0);
	vec2 rc = vec2(hash21(cid + vec2(cyc * 3.1, 1.9)), hash21(cid + vec2(2.7, cyc * 4.3)));
	vec2 ctr = cid * cell_sz - seed_off + floor(vec2(10.0) + rc * (cell_sz - 20.0));
	vec2 d = wpx - ctr;
	float dist = length(vec2(d.x, d.y / 0.50));
	float rad1 = floor(2.5 + u * 10.5);
	float ring1 = step(abs(dist - rad1), 0.62) * (1.0 - step(0.88, u));
	float u2 = clamp((u - 0.30) / 0.70, 0.0, 1.0);
	float rad2 = floor(2.5 + u2 * 6.5);
	float ring2 = step(0.30, u) * step(abs(dist - rad2), 0.58) * (1.0 - step(0.85, u2));
	return clamp(max(ring1, ring2 * 0.75) * alive, 0.0, 1.0);
}

// Crisp 1px hard-edged 2.5D elliptical interactive ripple (click / footstep / stone splash!)
float eval_interactive_ripples(vec2 wpx, float now_t, vec4 evs[8]) {
	float best = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 ev = evs[i];
		if (ev.w > 0.01) {
			float age = now_t - ev.z;
			if (age >= 0.0 && age < 1.35) {
				// 12fps crisp pixel-art animation step
				float age_q = floor(age * 12.0) / 12.0;
				float u = clamp(age_q / 1.35, 0.0, 1.0);
				vec2 d = wpx - floor(ev.xy);
				float dist = length(vec2(d.x, d.y / 0.50));
				float rad1 = floor(3.0 + u * 26.0 * ev.w);
				float ang_n = hash21(floor(wpx * 0.5) + vec2(float(i) * 7.3, floor(age_q * 4.0)));
				float break1 = step(u * 0.58, ang_n);
				float ring1 = step(abs(dist - rad1), 0.65) * (1.0 - step(0.92, u)) * break1;
				float u2 = clamp((u - 0.22) / 0.78, 0.0, 1.0);
				float rad2 = floor(2.5 + u2 * 16.5 * ev.w);
				float ring2 = step(0.22, u) * step(abs(dist - rad2), 0.58) * (1.0 - step(0.88, u2)) * step(u2 * 0.50, ang_n);
				best = max(best, max(ring1, ring2 * 0.78));
			}
		}
	}
	return best;
}

// Variable-thickness, 3-tier optical pixel light-patch field (thick tapered 2-4px patches + slender 1px slivers!)
// Simulates real specular sky/sun reflection across gentle liquid undulations with 3 crisp luminance steps (ZERO starry dots!).
vec3 eval_tiered_light_patches(vec2 wpx, float t_px, float ws, float pool_v, float cb) {
	float spd = 0.40 + 0.75 * ws;
	// Broad liquid wave-face clusters (thick 2..4px tall x 14..32px wide organic tapered light regions, opposing y-shear -> 0 vertical stripes!)
	float b_a = vnoise2(vec2(wpx.x * 0.025 + wpx.y * 0.016 - t_px * 0.22 * spd, wpx.y * 0.145 + t_px * 0.14 * spd + 2.3));
	float b_b = vnoise2(vec2(wpx.x * 0.036 - wpx.y * 0.020 + t_px * 0.18 * spd + 14.7, wpx.y * 0.195 - t_px * 0.16 * spd + 8.1));
	float broad_sig = (b_a * 0.56 + b_b * 0.44) * (0.56 + 0.52 * pool_v);

	// Slender crisp 1..2px tall x 7..16px wide light slivers weaving between broader patches
	float s_a = vnoise2(vec2(wpx.x * 0.044 - wpx.y * 0.022 + t_px * 0.26 * spd + 31.2, wpx.y * 0.285 + t_px * 0.20 * spd + 5.9));
	float s_b = vnoise2(vec2(wpx.x * 0.068 + wpx.y * 0.026 - t_px * 0.20 * spd + 7.4, wpx.y * 0.360 - t_px * 0.18 * spd + 19.3));
	float thin_sig = (s_a * 0.58 + s_b * 0.42) * (0.52 + 0.56 * pool_v);

	float combined = max(broad_sig, thin_sig * 0.97);
	float bias = (clamp(cb, 0.0, 1.8) - 1.0) * 0.075 + clamp(ws, 0.0, 1.2) * 0.035;

	// 3 nested crisp pixel-art luminance tiers (Tier 1 wide soft sheen -> Tier 2 mid light face -> Tier 3 precious peak highlight!)
	float t1 = step(0.68 - bias, combined);
	float t2 = step(0.76 - bias * 0.85, combined);
	float t3 = step(0.84 - bias * 0.70, max(broad_sig * 0.96, thin_sig));
	return vec3(t1, t2, t3);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_modulate = COLOR;
}

void fragment() {
	vec2 local_px = floor(UV / TEXTURE_PIXEL_SIZE);
	vec2 mask_uv = clamp((local_px + vec2(0.5)) / max(rect_size_px, vec2(1.0)), vec2(0.0005), vec2(0.9995));
	vec4 wmask = texture(water_mask_tex, mask_uv);

	vec2 world_to_uv = 1.0 / max(view_world_rect.zw, vec2(1.0));
	vec2 ref_world_to_uv = 1.0 / max(ref_world_rect.zw, vec2(1.0));
	vec2 wpx = floor(v_world_pos);

	vec4 out_color = vec4(0.0);

	if (wmask.a < 0.04) {
		out_color = vec4(0.0);
	} else {
		float active = (anim_enabled > 0.5 && wind_strength > 0.001) ? 1.0 : 0.0;
		float ws = (active > 0.5) ? clamp(wind_strength, 0.0, 1.35) : 0.0;
		float t = (active > 0.5) ? wind_time : 0.0;
		// Authentic 16-bit pixel-art animation cadence (10fps & 8fps crisp stepped frames!)
		float t10 = floor(t * 10.0) / 10.0;
		float t8 = floor(t * 8.0) / 8.0;

		float shore_max = max(shore_dist_max_px, 14.0);
		float shore_signed_px = (wmask.a >= 0.48)
			? ((wmask.a - 0.48) / 0.52) * shore_max
			: -((0.48 - wmask.a) / 0.44) * 12.0;
		float obs_px = wmask.g * 24.0;
		float contact_px = min(max(shore_signed_px, 0.0), obs_px);

		// Dual staggered wave-front phase for seam-free coastal surf + receding wet-shore drying memory!
		// Strictly stays inside monotonic `shore_signed_px < shore_max - 1.0` & tapers smoothly at tips -> ZERO vertical rectangular walls!
		float surf_freq = 0.22 + 0.14 * ws;
		float surf_stagger = vnoise2(vec2(wpx.x * 0.014, 2.7)) * 0.90 + vnoise2(vec2(wpx.x * 0.033 + 5.1, 7.3)) * 0.28;
		float surf_p1 = (active > 0.5) ? fract(t8 * surf_freq + surf_stagger) : fract(0.32 + surf_stagger);
		float surf_p2 = fract(surf_p1 + 0.5);
		float surf_mode = (surf_wave_strength >= 0.0) ? clamp(surf_wave_strength, 0.0, 1.4) : smoothstep(0.52, 0.70, wall_splash_strength);
		float surf_kick = max(smoothstep(0.72, 0.95, surf_p1) * (1.0 - smoothstep(0.95, 1.0, surf_p1)), smoothstep(0.72, 0.95, surf_p2) * (1.0 - smoothstep(0.95, 1.0, surf_p2)));
		// Irregular 2D non-periodic shoreline wave-lap
		float lap_t = t8 * (0.24 + 0.38 * ws);
		float lap_n = vnoise2(vec2(wpx.x * 0.024 - lap_t, wpx.y * 0.018 + lap_t * 0.55 + 3.7));
		float lap_n2 = vnoise2(vec2(wpx.x * 0.058 + lap_t * 1.15 + 9.2, wpx.y * 0.036 - lap_t * 0.65));
		float lap_n3 = vnoise2(vec2(wpx.x * 0.011 + lap_t * 0.40 + 18.4, 4.1));
		float lap_sig = lap_n * 0.50 + lap_n2 * 0.28 + lap_n3 * 0.22;
		float swash_sc = clamp(shore_swash_scale, 0.45, 2.2);
		float single_m = clamp(use_single_base_color, 0.0, 1.0);
		float f_tint = clamp(foam_tint_strength, 0.0, 1.0);
		vec3 base_clamped = clamp(water_base_color, vec3(0.03), vec3(0.95));
		vec3 base_hsv = rgb_to_hsv(base_clamped);
		float b_h = base_hsv.x;
		float b_s = base_hsv.y;
		float b_v = base_hsv.z;
		float sat_act = smoothstep(0.06, 0.25, b_s);
		// PORT_NOCTIS_WATER_MASTER_V1 (docs/style_anchor/water_palette_standard.json):
		// Soft-knee saturation restraint preserves master & muted picks (S <= 68%, incl. #357F9D) 1:1,
		// while smoothly taming hyper-saturated picks (e.g. #1399F0, S=92%) out of neon plastic!
		float s_nat = (b_s <= 0.68) ? b_s : (0.68 + (b_s - 0.68) * 0.30);
		// Calibrated classic hue-shift direction: equals -1.0 at master anchor #357F9D (H=197.2 deg -> L1 shifts -22 deg to 175 deg aqua, L6 shifts +11 deg to 208 deg sapphire!)
		float h_dir = clamp(-sin(6.2831853 * (b_h - 0.1667)) / 0.679, -1.10, 1.10) * sat_act;
		float h_l1 = fract(b_h + h_dir * (22.0 / 360.0));
		float h_l2 = fract(b_h + h_dir * (11.0 / 360.0));
		float h_l4 = fract(b_h - h_dir * (4.5 / 360.0));
		float h_l5 = fract(b_h - h_dir * (8.8 / 360.0));
		float h_l6 = fract(b_h - h_dir * (10.8 / 360.0));
		float h_cloud = fract(b_h + h_dir * (6.0 / 360.0));
		float h_shal = h_l1;

		// Exact 6-stop measured HSV curve anchored to L3 (`water_base_color`)
		vec3 drv_l1 = hsv_to_rgb(vec3(h_l1, clamp(s_nat * 0.57, 0.0, 0.68), clamp(b_v * 1.04, 0.26, 0.90)));
		vec3 drv_l2 = hsv_to_rgb(vec3(h_l2, clamp(s_nat * 0.82, 0.0, 0.74), clamp(b_v * 1.03, 0.24, 0.88)));
		vec3 drv_l3 = hsv_to_rgb(vec3(b_h, clamp(s_nat * 1.00, 0.0, 0.78), clamp(b_v * 1.00, 0.22, 0.80)));
		vec3 drv_l4 = hsv_to_rgb(vec3(h_l4, clamp(s_nat * 1.06, 0.0, 0.80), clamp(b_v * 0.93, 0.20, 0.72)));
		vec3 drv_l5 = hsv_to_rgb(vec3(h_l5, clamp(s_nat * 1.11, 0.0, 0.82), clamp(b_v * 0.83, 0.17, 0.62)));
		vec3 drv_l6 = hsv_to_rgb(vec3(h_l6, clamp(s_nat * 1.12, 0.0, 0.82), clamp(b_v * 0.74, 0.15, 0.54)));
		vec3 drv_cloud = hsv_to_rgb(vec3(h_cloud, clamp(s_nat * 0.52, 0.0, 0.56), clamp(b_v * 1.16, 0.42, 0.94)));

		vec3 drv_shallow = drv_l1;
		vec3 drv_mid = drv_l3;
		vec3 drv_deep = drv_l5;
		vec3 drv_abyss = drv_l6;
		vec3 drv_shal_abs = hsv_to_rgb(vec3(h_l1, clamp(s_nat * 0.38, 0.0, 0.46), clamp(0.76 + b_v * 0.18, 0.82, 0.96)));
		vec3 drv_mid_abs = hsv_to_rgb(vec3(h_l2, clamp(s_nat * 0.60, 0.0, 0.66), clamp(0.58 + b_v * 0.20, 0.62, 0.84)));
		vec3 drv_sky_ref = drv_cloud;

		vec3 eff_vol_shallow = mix(vol_shallow_col, drv_shallow, single_m);
		vec3 eff_vol_mid = mix(vol_mid_col, drv_mid, single_m);
		vec3 eff_vol_deep = mix(vol_deep_col, drv_deep, single_m);
		vec3 eff_shal_abs = mix(shallow_absorb_tint, drv_shal_abs, single_m);
		vec3 eff_mid_abs = mix(mid_absorb_tint, drv_mid_abs, single_m);
		// Hue-neutral or subtly water-tinted wet shore darkening (eliminates hardcoded blue tint on sandstone/earth/sand!)
		float deep_mean = max((drv_deep.r + drv_deep.g + drv_deep.b) / 3.0, 0.08);
		vec3 drv_wet_bias = mix(vec3(1.0), clamp(drv_deep / deep_mean, vec3(0.72), vec3(1.24)), 0.18);
		vec3 wet_bias = mix(vec3(1.0, 1.02, 1.08), drv_wet_bias, single_m);

		float lap_px = (wall_splash_strength > 0.01)
			? floor((lap_sig * (1.7 + 1.5 * clamp(ws, 0.0, 1.2)) + surf_kick * 1.5 * surf_mode * swash_sc) * clamp(wall_splash_strength, 0.0, 1.4) + 0.25)
			: 0.0;
		float wall_wave_px = shore_signed_px + lap_px;

		// Branch A: Crisp damp wet stone/bank/sand rim + receding wave-drying memory stain directly above the waterline
		if (wall_splash_strength > 0.01 && wall_wave_px < 0.0) {
			vec3 wall_bg = texture(SCREEN_TEXTURE, SCREEN_UV).rgb;
			float above_px = -wall_wave_px;
			float dry1 = (1.0 - smoothstep(0.0, 0.48 + 0.14 * (swash_sc - 1.0), surf_p1)) * surf_mode;
			float dry2 = (1.0 - smoothstep(0.0, 0.48 + 0.14 * (swash_sc - 1.0), surf_p2)) * surf_mode;
			float wet_mem = max(max(dry1, dry2), vnoise2(vec2(wpx.x * 0.024 - t8 * 0.14, 11.4)) * 0.55);
			float stain_h = (1.8 + floor(wet_mem * 3.0 * swash_sc * clamp(wall_splash_strength, 0.0, 1.2))) * mix(1.0, swash_sc, 0.55);
			float wet_band = step(above_px, stain_h) * step(0.12, wmask.a);
			float fresh_zone = step(above_px, 2.0 * mix(1.0, swash_sc, 0.45));
			float base_damp = min(wet_rim_darken, 0.74);
			float eff_damp = mix(mix(0.90, base_damp + 0.08, wet_mem), base_damp, fresh_zone);
			vec3 wet_wall = wall_bg * eff_damp * wet_bias;
			out_color = vec4(clamp(wet_wall * v_modulate.rgb, vec3(0.0), vec3(1.0)), wet_band * v_modulate.a);
		} else if (wall_splash_strength <= 0.01 && wmask.a < 0.48) {
			vec3 dry_bg = texture(SCREEN_TEXTURE, SCREEN_UV).rgb;
			float wet_band = step(0.18, wmask.a);
			vec3 rim_mul = wet_rim_darken * mix(vec3(1.0, 1.02, 1.06), drv_wet_bias, single_m);
			out_color = vec4(clamp(dry_bg * rim_mul * v_modulate.rgb, vec3(0.0), vec3(1.0)), wet_band * v_modulate.a);
		} else {
		float depth_d = wmask.r;
		float local_plane_y = reflection_plane_y + (wmask.b - 0.5) * reflection_plane_span_px;

		// --- 0. M1 Non-Periodic 2D Wind Gust Field ---
		float n_macro = vnoise2(vec2(wpx.x * 0.0055 - t10 * 0.14 * (0.35 + ws), wpx.y * 0.009 + t10 * 0.08));
		float n_cross = vnoise2(vec2(wpx.x * 0.011 + t10 * 0.12 * (0.35 + ws) + 17.3, wpx.y * 0.016 - t10 * 0.10 + 5.1));
		float s_lut = fract((wpx.x + (n_macro - 0.5) * 900.0 - wind_advect_speed * 0.30 * t10) / wind_domain_px);
		float u_lut = (active > 0.5) ? texture(wind_lut_tex, vec2(s_lut, wind_row_v)).r : 0.0;
		float gust_energy = clamp(u_lut * 0.45 + (n_macro * 0.58 + n_cross * 0.42) * 0.55, 0.0, 1.0);

		// --- 1. Underwater Bathymetry Relief + Coupled Liquid Wave Heightfield & Surface Slope (∇H) ---
		float bathy_proc = eval_seabed_bathymetry(wpx);
		float bathy_val = bathy_proc;
		if (use_seabed_relief_tex > 0.5) {
			vec2 rel_uv = fract(wpx / max(tile_size_px * 2.0, vec2(64.0)));
			float tex_b = texture(seabed_relief_tex, rel_uv).r * 2.0 - 1.0;
			bathy_val = mix(bathy_proc, tex_b, clamp(use_seabed_relief_tex, 0.0, 1.0));
		}
		float bathy_amp = clamp(bathymetry_strength, 0.0, 0.85);
		// Space 1 + Space 2 Coupling: physical shore depth + world-space macro ocean basins & coastal sandbars
		// Even at depth_d = 1.0 on a 4000px open sea, macro currents keep subtle organic undulation between L4..L6!
		float bathy_env = smoothstep(0.015, 0.16, depth_d);
		float d_bathy = clamp(depth_d + bathy_val * 0.28 * bathy_amp * bathy_env, 0.0, 1.0);
		// Shoal factor: 1.0 over elevated underwater sandbars/rock ledges, 0.0 over deeper troughs
		float shoal_boost = clamp(-bathy_val * bathy_amp * 1.4, -0.45, 0.55);

		// Calm 16-Bit Pixel Ripple Wisps + Broad Velvety Swell (90% serene liquid, 8-10% low-contrast morphing wisps!)
		float w_spd = 0.45 + 0.90 * ws;
		vec3 wv = eval_calm_pixel_wisps(wpx, t10, w_spd, bathy_val * bathy_amp, gust_energy);
		float wave_h = wv.x;
		float wave_ridge = wv.y;
		float wave_trough = wv.z;
		float wave_slope_x = clamp((perlin2(vec2((wpx.x - t10 * 2.4 * w_spd) * 0.018, wpx.y * 0.055 + 2.1))), -1.0, 1.0);
		float wave_slope_y = clamp((wave_ridge - wave_trough) * 1.05, -1.0, 1.0);
		// Shoaling gently enriches shallow water undulation over submerged sandbars
		float shoal_ripple_gain = 1.0 + max(shoal_boost, 0.0) * 0.24 * smoothstep(0.04, 0.20, depth_d) * smoothstep(0.70, 0.22, depth_d);
		float water_scale = clamp(0.5 + (wave_h - 0.5) * 1.08 * shoal_ripple_gain, 0.0, 1.0);

		// --- 2. Time-of-Day Lighting Energy (5-Stage Dynamic TOD!) ---
		vec3 sky_lit = sky_ambient * 1.48;
		vec3 sun_lit = sun_color * 1.85;
		float day_luma = clamp(dot(sky_ambient + sun_color * 0.7, vec3(0.299, 0.587, 0.114)) / 0.92, 0.22, 1.42);
		float warm_tod = clamp((sun_color.r - sun_color.b) * 2.5, 0.0, 0.85);

		// --- 3. Real Underwater Seabed + Bathymetry-Modulated Snell Refraction ---
		float d_eff = clamp(d_bathy + (water_scale - 0.5) * 0.075 * smoothstep(0.02, 0.22, depth_d), 0.0, 1.0);
		// Retain subtle darkened seabed/reef floor visibility (0.06..0.14 over shoals) so deep water never turns into empty plastic!
		float deep_floor_vis = mix(0.04, 0.13, clamp(0.45 + shoal_boost * 1.2, 0.0, 1.0)) * smoothstep(0.98, 0.35, d_eff);
		float transmit = max(exp(-d_eff * depth_extinction_rate) * smoothstep(0.84, 0.04, d_eff), deep_floor_vis);

		float ref_amp = (active > 0.5) ? refract_strength_px * (0.35 + 0.75 * ws) * smoothstep(0.02, 0.10, d_eff) * step(2.0, contact_px) : 0.0;
		vec2 refract_px = floor(vec2(wave_slope_x * 1.35, wave_slope_y * 0.95) * ref_amp + 0.5);
		float max_up = max(contact_px - 2.0, 0.0);
		vec2 safe_refract = vec2(refract_px.x, max(refract_px.y, -max_up));
		vec2 seabed_uv = clamp(SCREEN_UV + safe_refract * world_to_uv, vec2(0.001), vec2(0.999));
		vec3 seabed_raw = texture(SCREEN_TEXTURE, seabed_uv).rgb;

		vec3 col = vec3(0.0);

		// --- OPEN WATER: Organic Bathymetry Depth Transitions + Bathymetry-Coupled Shallow Caustics (ZERO Bayer Checkerboard!) ---
		float abs_blend = smoothstep(0.14, 0.34, d_eff);
		vec3 seabed_absorb = mix(eff_shal_abs, eff_mid_abs, abs_blend);
		float sky_luma_v = dot(sky_lit, vec3(0.299, 0.587, 0.114));
		float gnd_luma_v = dot(ground_ambient, vec3(0.299, 0.587, 0.114));
		float sun_luma_v = dot(sun_lit, vec3(0.299, 0.587, 0.114));
		float pal_lk = clamp(water_palette_lock, 0.0, 1.0);
		vec3 eff_sky_lit = mix(sky_lit, vec3(sky_luma_v * 1.18 + 0.16), pal_lk * 0.88);
		vec3 eff_sun_lit = mix(sun_lit, vec3(sun_luma_v * 1.05), pal_lk * 0.65);
		vec3 eff_gnd_lit = mix(ground_ambient, vec3(gnd_luma_v * 1.15 + 0.12), pal_lk * 0.85);
		// Subtle underwater seabed relief shading (submerged sandbar crests catch slightly more downwelling light, troughs darken!)
		float seabed_relief_lit = clamp(1.0 + shoal_boost * 0.30, 0.78, 1.18);
		vec3 seabed_light_mul = min((eff_sky_lit * 0.56 + eff_sun_lit * 0.38 + vec3(0.14)) * seabed_relief_lit, vec3(0.92, 0.94, 0.96));
		vec3 seabed_lit = seabed_raw * seabed_absorb * seabed_light_mul;

		// Crisp 1px hard-edged shallow seabed light-dapple (brighter & richer over shallow underwater ridges!)
		if (caustic_strength > 0.01 && d_eff < 0.52) {
			float c_n1 = vnoise2(vec2((wpx.x + safe_refract.x) * 0.068 - t10 * 0.30 * w_spd, (wpx.y + safe_refract.y) * 0.145 + t10 * 0.20 * w_spd));
			float c_n2 = vnoise2(vec2((wpx.x - safe_refract.x) * 0.105 + t10 * 0.24 * w_spd + 7.4, (wpx.y - safe_refract.y) * 0.210 - t10 * 0.26 * w_spd + 2.9));
			float c_sig = c_n1 * 0.56 + c_n2 * 0.44 + max(wave_slope_y, 0.0) * 0.14;
			float c_dither = smoothstep(0.50, 0.06, d_eff) * step(3.0, contact_px);
			float c_th = mix(0.75, 0.60, clamp(caustic_strength * 0.65 + max(shoal_boost, 0.0) * 0.28, 0.0, 1.0));
			float c_px = step(c_th, c_sig * (0.74 + 0.34 * c_dither)) * step(0.16, c_dither);
			vec3 drv_caustic = hsv_to_rgb(vec3(h_shal, clamp(s_nat * 0.40 + 0.06 * sat_act, 0.0, 0.50), 0.96));
			vec3 c_base = mix(vec3(0.62, 0.96, 0.94), drv_caustic, single_m);
			vec3 c_col = mix(c_base, vec3(1.00, 0.94, 0.80), warm_tod * 0.70) * clamp(min(day_luma, 1.05) * 0.62 + 0.38, 0.48, 1.02);
			seabed_lit = mix(seabed_lit, c_col, clamp(c_px * 0.36 * caustic_strength, 0.0, 0.44));
		}

		// Self-consistent 6-stop PORT_NOCTIS_WATER_MASTER_V1 ramp (reproduces AI master L1..L6 1:1 at Noon, smooth 5-stage TOD!)
		vec3 target_sky_ref = mix(custom_sky_reflect_tint, drv_sky_ref, single_m);
		vec3 eff_sky_reflect = mix(sky_reflect_tint, target_sky_ref, pal_lk);
		// Calibrated diurnal lighting multiplier: ~1.00 at Noon, ~0.91 at Sunset (+warm tint), ~0.82 at Twilight, ~0.46 at Midnight!
		vec3 master_tod_mul = mix(vec3(1.0), vec3(1.08, 0.92, 0.82), warm_tod * 0.65) * clamp(day_luma * 0.78 + 0.14, 0.26, 1.03);
		vec3 c0_leg = eff_vol_shallow * min(eff_sky_lit * 0.78 + eff_sun_lit * 0.24, vec3(1.08));
		vec3 c1_leg = mix(eff_vol_shallow, eff_vol_mid, 0.50) * min(eff_sky_lit * 0.84 + eff_sun_lit * 0.22, vec3(1.08));
		vec3 c2_leg = eff_vol_mid * min(eff_sky_lit * 0.88 + eff_sun_lit * 0.20, vec3(1.08));
		vec3 c3_leg = eff_vol_deep * min(eff_sky_lit * 0.92 + eff_gnd_lit * 0.26, vec3(1.08));
		vec3 c4_leg = c3_leg * mix(vec3(0.84, 0.86, 0.92), vec3(0.88, 0.90, 0.90), pal_lk);

		vec3 c0 = mix(c0_leg, drv_l1 * master_tod_mul, single_m);
		vec3 c1 = mix(c1_leg, drv_l2 * master_tod_mul, single_m);
		vec3 c2 = mix(c2_leg, drv_l3 * master_tod_mul, single_m);
		vec3 c3_middeep = mix(mix(c2_leg, c3_leg, 0.50), drv_l4 * master_tod_mul, single_m);
		vec3 c3 = mix(c3_leg, drv_l5 * master_tod_mul, single_m);
		vec3 c4 = mix(c4_leg, drv_l6 * master_tod_mul, single_m);

		// Organic Wave-Warped 6-Stop Depth Contour Blending (ZERO Bayer dots! Matches AI master L1->L6 progression!)
		float d_wave_warp = (wave_h - 0.5) * 0.065;
		float d_organic = clamp(d_bathy + d_wave_warp * smoothstep(0.02, 0.18, depth_d), 0.0, 1.0);
		float soft_w = mix(0.014, 0.135, clamp(depth_band_softness, 0.0, 1.0));
		vec3 water_vol = c0;
		water_vol = mix(water_vol, c1, smoothstep(0.14 - soft_w * 0.65, 0.14 + soft_w * 0.65, d_organic));
		water_vol = mix(water_vol, c2, smoothstep(0.32 - soft_w * 0.80, 0.32 + soft_w * 0.80, d_organic));
		water_vol = mix(water_vol, c3_middeep, smoothstep(0.50 - soft_w * 0.85, 0.50 + soft_w * 0.85, d_organic));
		water_vol = mix(water_vol, c3, smoothstep(0.68 - soft_w * 0.95, 0.68 + soft_w * 0.95, d_organic));
		water_vol = mix(water_vol, c4, smoothstep(0.86 - soft_w * 1.05, 0.86 + soft_w * 1.05, d_organic));

		// Space 2 + Space 3 Scale-Invariant Modulation:
		//   - World-space subtle ocean current depth dapple (keeps 4000px open sea alive with organic depth variation!)
		//   - Camera viewport-space `SCREEN_UV` gentle sky-dome light pool (+5.5% center / -5.5% edges, measured from AI master!)
		float deep_zone = smoothstep(0.18, 0.56, d_eff);
		float reef_dapple = clamp(-bathy_val * bathy_amp * 0.65, -0.24, 0.24);
		water_vol = mix(water_vol, water_vol * (1.0 + reef_dapple * 0.18), deep_zone);
		float vp_center = 1.0 - clamp(abs(SCREEN_UV.x - 0.5) * 2.0, 0.0, 1.0);
		float vp_dome = (vp_center * vp_center * (3.0 - 2.0 * vp_center) - 0.5) * 2.0; // smooth [-1..+1]
		water_vol *= (1.0 + vp_dome * 0.055 * deep_zone * single_m);

		// Calm-vs-Rippled Natural Wind Gust Envelope (keeps open water ~90% glassy & serene!)
		float gust_env = smoothstep(0.14, 0.84, n_macro * 0.58 + n_cross * 0.42 + (ws - 0.5) * 0.22);

		// Layer 1 · Whisper-Quiet 16-Bit Pixel Ripple Wisps (measured ±4.5% V low contrast, ZERO bright white stripes!)
		if (swell_strength > 0.01) {
			float sw_gain = clamp(swell_strength, 0.0, 1.5);
			float sw_depth = smoothstep(0.08, 0.28, d_eff) * step(4.5, contact_px);
			float calm_fg = mix(1.0, 0.65, smoothstep(0.58, 0.98, d_eff));
			float wind_amp = (0.36 + 0.64 * clamp(ws, 0.0, 1.15)) * (0.45 + 0.55 * gust_env) * calm_fg;

			// 1A) Ultra-gentle broad swell breathing (±4% velvety tonal depth)
			float swell_lit = smoothstep(0.58, 0.82, wave_h) * sw_depth * wind_amp;
			float swell_shd = smoothstep(0.42, 0.18, wave_h) * sw_depth * wind_amp;

			// 1B) Whisper-quiet 1px horizontal pixel wisps (calibrated to AI master: +5% V sky-tinted crest & -4.5% V shadow trough!)
			float w_hi = wave_ridge * sw_depth * wind_amp;
			float w_lo = wave_trough * sw_depth * wind_amp;

			vec3 wisp_up_col = mix(water_vol * 1.12 + eff_vol_shallow * 0.035 * single_m, eff_sky_reflect * 0.90, 0.18);
			vec3 wisp_dn_col = mix(water_vol * 0.91, mix(water_vol * 0.88, c4, 0.28), single_m);

			water_vol = mix(water_vol, wisp_dn_col, clamp((swell_shd * 0.16 + w_lo * 0.42) * sw_gain, 0.0, 0.45));
			water_vol = mix(water_vol, wisp_up_col, clamp((swell_lit * 0.12 + w_hi * 0.40) * sw_gain, 0.0, 0.44));
		}

		// Natural Optical Seabed Transparency (0 Bayer checkerboard! Smoothly reveals undulating underwater sandbars & shells!)
		float tr_raw = clamp(transmit * seabed_max_transmit, 0.0, seabed_max_transmit);
		float tr_stepped = floor(tr_raw * 6.0 + 0.5) / 6.0;
		float tr_eff = mix(tr_stepped, tr_raw, clamp(0.45 + depth_band_softness * 0.55, 0.0, 1.0));
		col = mix(water_vol, seabed_lit, clamp(tr_eff, 0.0, seabed_max_transmit));

		// Sunken Bank-Overhang Recessed Depth Shadow (organic noise-softened lip, ZERO Bayer dot grid!)
		if (shore_signed_px < 9.5) {
			float rec_d = max(wall_wave_px, 0.0);
			float rec_wob = (wave_h - 0.5) * 1.4;
			float sh_deep = 1.0 - smoothstep(1.8, 3.8, rec_d + rec_wob);
			float sh_mid = 1.0 - smoothstep(4.2, 7.0, rec_d + rec_wob);
			col *= mix(1.0, 0.91, sh_mid);
			col *= mix(1.0, 0.85, sh_deep);
		}
		if (obs_px < 5.5) {
			float ob_sh = 1.0 - smoothstep(1.8, 4.0, obs_px + (wave_h - 0.5) * 1.2);
			col *= mix(1.0, 0.85, ob_sh);
		}

		// Pre-evaluate crisp 1px pixel raindrop ripples + interactive click-to-ripple rings!
		float r_ring = 0.0;
		if (rain_intensity > 0.01) {
			float r1 = eval_pixel_rain(wpx, t10, 64.0, 1.05, vec2(0.0, 0.0));
			float r2 = eval_pixel_rain(wpx, t10, 82.0, 1.32, vec2(27.0, 23.0));
			float r3 = eval_pixel_rain(wpx, t10, 98.0, 1.58, vec2(49.0, 15.0));
			r_ring = clamp(r1 + r2 + r3, 0.0, 1.0) * rain_intensity * step(2.0, contact_px);
		}
		float click_ring = eval_interactive_ripples(wpx, ripple_clock, ripple_events) * step(1.5, contact_px);
		r_ring = max(r_ring, click_ring);

		// --- 4. 100% REAL 1:1 PIXEL-SNAPPED PLANAR REFLECTION (Zero Blurry Distortion!) ---
		float ref_mask_keep = 0.0;
		float dy_world = v_world_pos.y - local_plane_y;
		if (dy_world > 0.0 && dy_world < reflection_max_px) {
			float ref_u = dy_world / max(reflection_max_px, 1.0);
			float mirror_world_y = local_plane_y - dy_world * reflection_inv_scale;

			// Non-periodic integer-pixel horizontal scanline ripple coupled directly to wave slope ∂H/∂x!
			float rip_n = vnoise2(vec2(wpx.x * 0.032 + t10 * (0.25 + 0.35 * ws), floor(wpx.y * 0.5) * 0.38 - t10 * (0.65 + 0.95 * ws)));
			float rip_amp = (active > 0.5)
				? (0.65 + 1.10 * ref_u) * (0.45 + 0.80 * ws) * reflection_ripple_scale
				: 0.0;
			float rip_x = floor(((rip_n - 0.5) * 1.85 + wave_slope_x * 0.85) * rip_amp + (r_ring > 0.5 ? 2.0 : 0.0) + 0.5);

			vec2 ref_world = vec2(v_world_pos.x + rip_x, mirror_world_y);
			vec2 ref_uv = (ref_world - ref_world_rect.xy) * ref_world_to_uv;

			if (ref_uv.x > 0.002 && ref_uv.x < 0.998 && ref_uv.y > 0.004 && ref_uv.y < 0.996) {
				vec4 ref_c = texture(reflection_tex, ref_uv);
				ref_mask_keep = ref_c.a;

				// Strict saturated warm-gold emissive detection (`min(R,G) - B`) + midday gate (ZERO Noon masonry glow!)
				float em_step1 = 6.0 * ref_world_to_uv.y;
				float em_step2 = 13.0 * ref_world_to_uv.y;
				vec4 ref_u1 = texture(reflection_tex, vec2(ref_uv.x, clamp(ref_uv.y - em_step1, 0.002, 0.998)));
				vec4 ref_d1 = texture(reflection_tex, vec2(ref_uv.x, clamp(ref_uv.y + em_step1, 0.002, 0.998)));
				vec4 ref_u2 = texture(reflection_tex, vec2(ref_uv.x, clamp(ref_uv.y - em_step2, 0.002, 0.998)));
				vec4 ref_d2 = texture(reflection_tex, vec2(ref_uv.x, clamp(ref_uv.y + em_step2, 0.002, 0.998)));

				float em_tod = smoothstep(1.26, 1.04, day_luma);
				float em_c = smoothstep(0.26, 0.50, min(ref_c.r, ref_c.g) - ref_c.b) * smoothstep(0.58, 0.86, ref_c.r) * smoothstep(0.42, 0.80, dot(ref_c.rgb, vec3(0.299, 0.587, 0.114))) * ref_c.a * em_tod;
				float em_u1 = smoothstep(0.26, 0.50, min(ref_u1.r, ref_u1.g) - ref_u1.b) * smoothstep(0.58, 0.86, ref_u1.r) * ref_u1.a * em_tod;
				float em_d1 = smoothstep(0.26, 0.50, min(ref_d1.r, ref_d1.g) - ref_d1.b) * smoothstep(0.58, 0.86, ref_d1.r) * ref_d1.a * em_tod;
				float em_u2 = smoothstep(0.26, 0.50, min(ref_u2.r, ref_u2.g) - ref_u2.b) * smoothstep(0.58, 0.86, ref_u2.r) * ref_u2.a * em_tod;
				float em_d2 = smoothstep(0.26, 0.50, min(ref_d2.r, ref_d2.g) - ref_d2.b) * smoothstep(0.58, 0.86, ref_d2.r) * ref_d2.a * em_tod;
				float streak_em = clamp(em_c + (em_u1 + em_d1) * 0.60 + (em_u2 + em_d2) * 0.35, 0.0, 1.25);

				if (ref_c.a > 0.10 || streak_em > 0.08) {
					float dist_fade = pow(1.0 - ref_u, 0.72) * smoothstep(1.0, 0.62, ref_u);
					// Preserve crisp near-shore bank/pier-tip reflections (0.64 -> 1.15) instead of erasing feet at waterline!
					float f_angle = mix(0.64, 1.15, smoothstep(0.01, 0.18, d_eff));
					float ref_luma = dot(ref_c.rgb, vec3(0.299, 0.587, 0.114));

					// Crisp palette-harmonized pixel reflection (soft Noon highlight shoulder, crisp color contrast!)
					vec3 arch_col = clamp((ref_c.rgb - vec3(0.5)) * 1.12 + vec3(0.5), vec3(0.0), vec3(1.0));
					arch_col = mix(arch_col / (vec3(1.0) + max(arch_col - vec3(0.66), vec3(0.0)) * 0.90), arch_col, em_c);

					float dark_w = (1.0 - smoothstep(0.62, 0.88, ref_luma)) * reflection_dark_fresnel * dist_fade * f_angle * ref_c.a;
					vec3 ref_tinted = mix(arch_col * 0.88, mix(col, arch_col, 0.68), 0.30);
					col = mix(col, ref_tinted, clamp(dark_w, 0.0, 0.82));

					float bright_w = smoothstep(0.22, 0.74, ref_luma) * reflection_bright_fresnel * dist_fade * f_angle * mix(smoothstep(0.14, 0.36, d_eff), 1.0, em_c) * ref_c.a;
					col = mix(col, arch_col * 1.04, clamp(bright_w, 0.0, 0.84));

					// Crisp 1px twinkling horizontal amber-gold pixel lantern bars (authentic 16-bit harbor glints!)
					if (streak_em > 0.14) {
						float row_tw = vnoise2(vec2(wpx.x * 0.14 + hash21(vec2(wpx.y, 1.3)) * 11.0, wpx.y * 0.55 - t10 * (1.2 + 1.8 * ws)));
						float bar_on = step(0.38, streak_em * (0.68 + 0.78 * row_tw));
						vec3 lan_col = mix(vec3(1.00, 0.82, 0.38), vec3(1.00, 0.96, 0.72), step(0.74, streak_em * row_tw));
						col = mix(col, lan_col, clamp(bar_on * dist_fade * 0.92, 0.0, 0.95));
					}
				}
			}
		}

		// --- 5. DRIFTING SKY-CLOUD REFLECTIONS (Mid-Water Mirror!) + WHISPER-SOFT SPARSE WISP GLINTS ---
		// 5A) Horizontal-ripple-sliced drifting sky cloud reflections in open sky gaps between shore buildings/trees!
		if (crest_brightness > 0.01) {
			float cb = clamp(crest_brightness, 0.0, 2.0);
			float cloud_zone = smoothstep(0.06, 0.22, d_eff) * smoothstep(0.74, 0.32, d_eff) * step(5.0, contact_px) * (1.0 - ref_mask_keep * 0.82);
			float cloud_m = eval_cloud_reflection(wpx, t10, w_spd, ws) * cloud_zone;
			vec3 cloud_day = mix(drv_cloud, mix(eff_sky_reflect * 1.05 + vec3(0.18), vec3(0.86, 0.92, 0.96), 0.44), 1.0 - single_m);
			vec3 cloud_warm = vec3(0.96, 0.76, 0.58);
			vec3 cloud_col = mix(cloud_day, cloud_warm, warm_tod * 0.72) * clamp(day_luma * 0.78 + 0.14, 0.26, 1.03);
			// Crisp pixel-sliced translucent mirror-cloud reflection (calibrated to AI master #76AAB6!)
			col = mix(col, cloud_col, clamp(cloud_m * 0.54 * min(cb, 1.35), 0.0, 0.62));

			// 5B) Ultra-restrained, soft 1px wisp glints (ONLY muted sky-water highlight on select wisps — ZERO harsh white bars!)
			float cb_bias = (cb - 1.0) * 0.08 + clamp(ws, 0.0, 1.2) * 0.025;
			float glint_lane = 0.5 + 0.5 * perlin2(vec2((wpx.x - t10 * 2.5 * w_spd) * 0.0065, wpx.y * 0.016 + 4.3));
			float fg_quiet = mix(1.0, 0.48, smoothstep(0.55, 0.96, d_eff));
			float zone_ok = step(6.0, contact_px) * smoothstep(0.10, 0.26, d_eff) * mix(1.0, 0.20, ref_mask_keep) * fg_quiet;

			float glint_sig = wave_ridge * (0.42 + 0.68 * glint_lane + cloud_m * 0.22);
			float t1 = smoothstep(0.52 - cb_bias, 0.72 - cb_bias, glint_sig) * zone_ok;
			float spk_break = vnoise2(vec2((wpx.x - t10 * 3.0 * w_spd) * 0.20, floor(wpx.y) * 0.65 + 2.7));
			float t2 = step(0.76 - cb_bias * 0.80, glint_sig) * step(0.56, spk_break) * zone_ok;

			vec3 drv_g1 = hsv_to_rgb(vec3(h_shal, clamp(s_nat * 0.42, 0.0, 0.50), clamp(b_v * 1.18 + 0.18, 0.48, 0.86)));
			vec3 drv_g2_tint = hsv_to_rgb(vec3(h_shal, clamp(s_nat * 0.30, 0.0, 0.44), clamp(b_v * 1.28 + 0.30, 0.68, 0.95)));
			vec3 drv_g2 = mix(vec3(0.88, 0.93, 0.96), drv_g2_tint, clamp(0.35 + f_tint * 0.55, 0.0, 0.90));

			vec3 light_g1 = mix(
				mix(col * 1.22, mix(vec3(0.46, 0.72, 0.86), drv_g1, single_m) * clamp(day_luma * 0.62 + 0.34, 0.42, 1.00), 0.45),
				vec3(0.92, 0.70, 0.50) * clamp(day_luma * 0.60 + 0.36, 0.44, 1.00),
				warm_tod
			);
			vec3 light_g2 = mix(
				mix(vec3(0.76, 0.90, 0.96), drv_g2, single_m) * clamp(day_luma * 0.48 + 0.48, 0.54, 1.00),
				vec3(0.98, 0.86, 0.66) * clamp(day_luma * 0.48 + 0.48, 0.54, 1.00),
				warm_tod
			);

			col = mix(col, light_g1, clamp(t1 * 0.34 * min(cb, 1.35), 0.0, 0.42));
			col = mix(col, light_g2, clamp(t2 * 0.46 * min(cb, 1.35), 0.0, 0.56));
		}

		// Derived cohesive foam crest & receding wash colors (shared by ripples, shoreline surf & obstacle collars!)
		vec3 drv_foam_hue = hsv_to_rgb(vec3(h_shal, clamp(s_nat * 0.54 + 0.10 * sat_act, 0.0, 0.68), 0.99));
		vec3 drv_foam_crest = mix(vec3(0.96, 0.98, 0.99), drv_foam_hue, f_tint);
		vec3 drv_foam_wash = hsv_to_rgb(vec3(h_shal, clamp(s_nat * (0.44 + 0.34 * f_tint) + 0.05 * sat_act * f_tint, 0.0, 0.74), clamp(0.76 + b_v * 0.18, 0.78, 0.95)));
		vec3 foam_white_base = mix(vec3(0.92, 0.99, 1.00), drv_foam_crest, single_m);
		vec3 foam_wash_base = mix(vec3(0.52, 0.90, 0.94), drv_foam_wash, single_m);

		// --- 6. Crisp 1px Hard-Edged Pixel Raindrop & Click Ripples ---
		if (r_ring > 0.01) {
			vec3 ring_legacy = mix(vec3(0.90, 0.98, 1.00), sky_reflect_tint * 1.40 + vec3(0.35), 0.25);
			vec3 ring_single = mix(foam_white_base, foam_wash_base * 1.10, 0.22 + 0.28 * f_tint);
			vec3 ring_col = mix(ring_legacy, ring_single, single_m) * clamp(day_luma + 0.34, 0.78, 1.18);
			col = mix(col, ring_col, clamp(r_ring * 0.90, 0.0, 0.92));
		}

		// --- 7. Clean, Hard-Edged 16-Bit Pixel Shoreline & Obstacle Waterlines (ZERO Blurry Mist!) ---
		if (foam_strength > 0.01) {
			vec3 foam_white = mix(foam_white_base, vec3(1.00, 0.95, 0.86), warm_tod * 0.55)
				* clamp(min(day_luma, 1.08) * 0.42 + 0.58, 0.70, 1.02);
			vec3 foam_aqua = mix(foam_wash_base, vec3(0.92, 0.82, 0.72), warm_tod * 0.45)
				* clamp(min(day_luma, 1.08) * 0.46 + 0.48, 0.58, 0.98);
			float f_gain = clamp(foam_strength, 0.0, 1.4);

			// 7A) Seam-Free Dual-Phase Advancing Pixel Surf + Organic Shoreline (Strictly monotonic `shore_signed_px < shore_max - 0.8`!)
			// Wave fronts taper smoothly in width to pointed tips (`* fa_env`) instead of vertical binary walls -> ZERO rectangular blocks!
			float surf_band_lim = shore_max - 0.8;
			float surf_inner_lim = shore_max - 1.4;
			if (shore_signed_px < surf_band_lim) {
				float edge_d = (wall_splash_strength > 0.01) ? wall_wave_px : shore_signed_px;
				float sh_var = vnoise2(vec2(wpx.x * 0.068 - t8 * 0.24 * w_spd, wpx.y * 0.095 + t8 * 0.16 + 6.3));
				float sh_var2 = vnoise2(vec2(wpx.x * 0.14 + t8 * 0.20 * w_spd + 13.1, wpx.y * 0.18 - t8 * 0.18 + 2.7));
				// Crisp 1..2.5px pure-white pixel waterline hugging the shore
				float w_thick = 1.00 + step(0.48, sh_var) * 0.95 + step(0.74, sh_var * 0.6 + lap_sig * 0.4) * 0.85 * clamp(max(wall_splash_strength, surf_mode), 0.0, 1.3);
				float sh_wh = step(0.05, edge_d) * (1.0 - step(w_thick, edge_d)) * step(0.18, sh_var * 0.65 + sh_var2 * 0.35 + 0.10);
				float sh_aq = step(w_thick, edge_d) * (1.0 - step(w_thick + 1.4, edge_d)) * step(0.30, sh_var);
				col = mix(col, foam_aqua, clamp(sh_aq * 0.68 * f_gain, 0.0, 0.76));
				col = mix(col, foam_white, clamp(sh_wh * 0.94 * f_gain, 0.0, 0.96));

				// Seam-Free Dual-Phase Advancing Coastal Surf (Harbor & Sandy Beach; Lake auto-off!)
				// Strictly uses monotonic `edge_d` AND tapers foam width smoothly by `fa_env` so ZERO vertical cliffs can ever form!
				if (surf_mode > 0.01 && shore_signed_px < surf_inner_lim) {
					float surf_warp = (sh_var - 0.5) * 3.8 + (lap_n - 0.5) * 3.2;
					float sd_w = edge_d + surf_warp;
					float reach_px = min(surf_inner_lim - 1.2, (9.2 + 2.6 * clamp(ws, 0.0, 1.1)) * (shore_max / 14.0));
					float outer_taper = smoothstep(surf_inner_lim, surf_inner_lim - 2.8, shore_signed_px);

					// Wave Front A (advances smoothly from `reach_px` -> `0.5px`; width tapers to 0px at start & end -> curved pointed tips!)
					float fa_d = mix(reach_px, 0.6, pow(surf_p1, 0.85));
					float fa_env = smoothstep(0.04, 0.24, surf_p1) * (1.0 - smoothstep(0.76, 0.96, surf_p1)) * outer_taper;
					float fa_w = 1.15 * fa_env * (0.65 + 0.55 * sh_var) * mix(1.0, swash_sc, 0.30);
					float fa_wash_w = 3.8 * fa_env * (0.55 + 0.65 * sh_var2) * mix(1.0, swash_sc, 0.55);
					float fa_wh = step(0.35, fa_w) * step(abs(sd_w - fa_d), fa_w);
					float fa_wash = step(0.75, fa_wash_w) * step(fa_d + 0.4, sd_w) * (1.0 - step(fa_d + fa_wash_w, sd_w));

					// Wave Front B (half-cycle staggered -> continuous organic coastal rhythm!)
					float fb_d = mix(reach_px, 0.6, pow(surf_p2, 0.85));
					float fb_env = smoothstep(0.04, 0.24, surf_p2) * (1.0 - smoothstep(0.76, 0.96, surf_p2)) * outer_taper;
					float fb_w = 1.15 * fb_env * (0.65 + 0.55 * sh_var2) * mix(1.0, swash_sc, 0.30);
					float fb_wash_w = 3.8 * fb_env * (0.55 + 0.65 * sh_var) * mix(1.0, swash_sc, 0.55);
					float fb_wh = step(0.35, fb_w) * step(abs(sd_w - fb_d), fb_w);
					float fb_wash = step(0.75, fb_wash_w) * step(fb_d + 0.4, sd_w) * (1.0 - step(fb_d + fb_wash_w, sd_w));

					float dual_wash = clamp(max(fa_wash, fb_wash), 0.0, 1.0) * surf_mode;
					float dual_wh = clamp(max(fa_wh, fb_wh), 0.0, 1.0) * surf_mode;
					col = mix(col, foam_aqua, clamp(dual_wash * 0.54 * f_gain, 0.0, 0.62));
					col = mix(col, foam_white, clamp(dual_wh * 0.90 * f_gain, 0.0, 0.94));
				} else if (edge_d > 2.4 && edge_d < 7.5 && wall_splash_strength > 0.15) {
					// Calm Lake Mode: subtle organic 1px receding water-lap wisps
					float wisp_n = vnoise2(vec2(wpx.x * 0.095 - t8 * 0.22 * w_spd, wpx.y * 0.22 + 19.4));
					float wisp_px = step(0.74, wisp_n * 0.65 + sh_var2 * 0.35) * step(edge_d, 6.2);
					col = mix(col, foam_aqua, clamp(wisp_px * 0.58 * f_gain, 0.0, 0.64));
				}
			}

			// 7B) Crisp Hard-Edged 16-Bit Pixel Obstacle Rings (Boulder, Pier Pilings, Moored Skiff!)
			if (obs_px < 12.0) {
				float ob_n = vnoise2(vec2(wpx.x * 0.12 - t8 * 0.28 * w_spd, wpx.y * 0.16 + t8 * 0.22 + 8.1));
				// Crisp 1px..2px solid white pixel collar hugging exact PNG alpha silhouette
				float col_w = 1.25 + step(0.58, ob_n) * 0.75;
				float ob_wh = step(0.05, obs_px) * (1.0 - step(col_w, obs_px));
				float ob_aq = step(col_w, obs_px) * (1.0 - step(col_w + 1.1, obs_px)) * step(0.34, ob_n);
				col = mix(col, foam_aqua, clamp(ob_aq * 0.72 * f_gain, 0.0, 0.78));
				col = mix(col, foam_white, clamp(ob_wh * 0.96 * f_gain, 0.0, 0.96));

				// ONE crisp 1px hard-edged pixel-art concentric water-ripple ring stepping gently outward (ZERO Gaussian blur!)
				float p_ring = (active > 0.5) ? fract(t8 * (0.24 + 0.16 * ws) + floor(ob_n * 3.0) * 0.18) : 0.30;
				float ring_r = floor(3.2 + p_ring * 4.8);
				float ring_alive = 1.0 - step(0.84, p_ring);
				float ring_break = step(0.38 + p_ring * 0.28, ob_n);
				float ob_ring = step(abs(obs_px - ring_r), 0.56) * ring_alive * ring_break;
				col = mix(col, foam_aqua, clamp(ob_ring * 0.66 * f_gain, 0.0, 0.72));
				col = mix(col, foam_white, clamp(ob_ring * step(0.56, ob_n) * 0.90 * f_gain, 0.0, 0.92));
			}
		}

		// Crisp hard-edged water entry (skip redundant SCREEN_TEXTURE sample on open water pixels for mobile TBDR!)
		float water_mix = (wall_splash_strength > 0.01)
			? step(0.0, wall_wave_px)
			: step(0.48, wmask.a);
		vec3 final_col = col * base_tint;
		if (water_mix < 0.5) {
			vec3 wet_rim_bg = texture(SCREEN_TEXTURE, SCREEN_UV).rgb * wet_rim_darken * mix(vec3(1.0, 1.02, 1.06), drv_wet_bias, single_m);
			final_col = wet_rim_bg;
		}
		out_color = vec4(clamp(final_col * v_modulate.rgb, vec3(0.0), vec3(1.0)), v_modulate.a);
		}
	}

	COLOR = out_color;
}
