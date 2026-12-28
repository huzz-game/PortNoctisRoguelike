shader_type canvas_item;
render_mode blend_mix, unshaded;
// Shared pixel-crisp enemy melee telegraph shader (gl_compatibility safe, zero smooth vector rings).
// Strictly adheres to enemy danger color space: dark swallow-light core (#080710) + crimson spikes (#FF2B4A).
// Mode 0: Directional Shield Charge Lane (anchored at left center, extends rightward along +X).
// Mode 1: Directional Shield Slam Sector (centered at UV 0.5, oriented along +X, SY=0.62 handled by pivot).

// Zero-UBO shared material: per-telegraph (mode + progress, sector_half_cos, half_w_px, half_h_px)
// packed in ColorRect.color (0 instance uniform slots across all pooled enemies).

varying vec4 v_params;

void vertex() {
	v_params = COLOR;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void fragment() {
	bool is_warmup_default = (v_params.b > 0.99 && v_params.a > 0.99);
	bool is_sector = is_warmup_default ? true : (v_params.r >= 0.50);
	float telegraph_mode = is_sector ? 1.0 : 0.0;
	float prog = is_warmup_default
		? 0.65
		: (is_sector ? clamp((v_params.r - 0.52) / 0.48, 0.0, 1.0) : clamp(v_params.r / 0.48, 0.0, 1.0));
	float sector_half_cos = is_warmup_default ? -0.09 : (v_params.g * 2.0 - 1.0);
	vec2 rect_size_px = is_warmup_default
		? vec2(220.0, 220.0)
		: vec2(max(floor(v_params.b * 255.0 + 0.5) * 2.0, 16.0), max(floor(v_params.a * 255.0 + 0.5) * 2.0, 16.0));
	// Quantize to crisp 2x2 world-pixel grid (Zero Mixels, authentic 16-bit look)
	vec2 px = floor(UV * rect_size_px * 0.5) * 2.0 + 1.0;
	vec2 cell = floor(px * 0.5);
	float dither = hash21(cell);

	vec3 col_void = vec3(0.031, 0.027, 0.063);     // #080710 pure dark swallow-light core
	vec3 col_deep = vec3(0.48, 0.05, 0.16);        // deep scarlet fill
	vec3 col_crimson = vec3(1.0, 0.169, 0.290);    // #FF2B4A danger crimson rim
	vec3 col_hot = vec3(1.0, 0.62, 0.66);          // brief flash tip near detonation

	if (telegraph_mode < 0.5) {
		// === MODE 0: Directional Shield Charge Lane ===
		float u = px.x / max(rect_size_px.x, 1.0);
		float half_h = rect_size_px.y * 0.5;
		float dy = abs(px.y - half_h);
		float v_norm = dy / max(half_h, 1.0);

		// Jagged thorn border along top/bottom rails + tapered spearhead nose at far end
		float tooth = mod(floor(px.x / 6.0), 2.0) * 2.0;
		float tip_taper = smoothstep(0.84, 1.0, u) * 0.85;
		float edge_lim = 0.88 - tip_taper - tooth * 0.03;
		if (v_norm > edge_lim || u < 0.01 || u > 0.99) {
			discard;
		}

		float is_rim = step(edge_lim - 0.14, v_norm) + step(0.92, u);
		// Advancing directional chevron stripes moving from enemy toward target
		float chev_x = (px.x - dy * 0.95) - prog * 54.0;
		float chev_band = step(0.68, fract(chev_x / 22.0));
		float fill_wave = step(u, prog);
		float lead_front = smoothstep(0.08, 0.0, abs(u - prog));

		// Subtle pixel dither in unfilled zone; solid dark crimson behind advancing wave
		float base_a = mix(0.24, 0.50, fill_wave);
		if (is_rim < 0.5 && fill_wave < 0.5 && chev_band < 0.5 && dither > 0.58) {
			discard;
		}

		vec3 rgb = mix(col_void, col_deep, fill_wave * 0.72 + chev_band * 0.35);
		rgb = mix(rgb, col_crimson, clamp(is_rim * 0.95 + chev_band * 0.55 + lead_front * 0.9, 0.0, 1.0));
		if (prog > 0.78) {
			float pulse = step(0.5, fract(prog * 14.0));
			rgb = mix(rgb, col_hot, (is_rim * 0.45 + lead_front * 0.65) * pulse);
		}
		float final_a = clamp(base_a + is_rim * 0.48 + lead_front * 0.42 + chev_band * 0.22, 0.0, 0.94);
		COLOR = vec4(rgb, final_a);
	} else {
		// === MODE 1: Directional Heavy Shield Slam Sector ===
		vec2 center = rect_size_px * 0.5;
		vec2 d = px - center;
		float max_r = min(center.x, center.y) - 2.0;
		float r = length(d);
		float r_norm = r / max(max_r, 1.0);
		vec2 dir_n = r > 0.5 ? (d / r) : vec2(1.0, 0.0);
		float ang_cos = dir_n.x;

		// Point-blank core circle (r < 0.44) + 190-deg frontal shock sector
		bool in_core = r_norm <= 0.46;
		bool in_sector = (r_norm <= 1.0) && (ang_cos >= sector_half_cos);
		if (!in_core && !in_sector) {
			discard;
		}

		// Pixel-crisp jagged outer rim + radial edge lines
		float ang = atan(d.y, d.x);
		float thorn = mod(floor((ang + 3.14159) * 14.0), 2.0) * 0.035;
		float outer_lim = 0.98 - thorn;
		if (!in_core && r_norm > outer_lim) {
			discard;
		}

		float is_outer_rim = (!in_core && r_norm > outer_lim - 0.09) ? 1.0 : 0.0;
		float is_side_rim = (!in_core && abs(ang_cos - sector_half_cos) < 0.07) ? 1.0 : 0.0;
		float is_rim = clamp(is_outer_rim + is_side_rim, 0.0, 1.0);

		// Expanding radial fill ring from 0 -> 1 as windup completes
		float filled = step(r_norm, prog);
		float wave_front = smoothstep(0.08, 0.0, abs(r_norm - prog));
		// Broken pixel shock cracks radiating outward
		float crack = step(0.84, fract(ang * 3.82)) * step(0.32, r_norm);

		if (is_rim < 0.5 && filled < 0.5 && wave_front < 0.2 && dither > 0.50) {
			discard;
		}

		vec3 rgb = mix(col_void, col_deep, filled * 0.72 + crack * 0.35);
		rgb = mix(rgb, col_crimson, clamp(is_rim * 0.95 + wave_front * 0.92 + crack * 0.45, 0.0, 1.0));
		if (prog > 0.76) {
			float blink = step(0.5, fract(prog * 14.0));
			rgb = mix(rgb, col_hot, (is_rim * 0.45 + wave_front * 0.65) * blink);
		}
		float final_a = clamp(mix(0.24, 0.52, filled) + is_rim * 0.46 + wave_front * 0.42, 0.0, 0.94);
		COLOR = vec4(rgb, final_a);
	}
}
