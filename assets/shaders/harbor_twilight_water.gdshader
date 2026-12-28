shader_type canvas_item;
render_mode unshaded;
// Port Noctis — Painted-Texture-Driven Coastal Water Shader (W0.3 · issues_log#027)
// Strictly driven by hand-painted HD-128 seamless sea/shallow textures (`TEXTURE` + optional `shallow_tex`).
// ZERO procedural sin/hash fake water stripes! Only gentle UV drift, breathing dual-layer blend,
// subtle depth tinting, and soft starlight shimmer on existing painted wave crests.

uniform sampler2D shallow_tex : filter_nearest, repeat_enable;
uniform float use_shallow_blend = 0.0;
uniform float shallow_start_y = 0.62;
uniform float shallow_end_y = 0.96;

uniform vec2 tile_size_px = vec2(128.0, 128.0);
uniform vec2 world_size_px = vec2(2560.0, 1664.0);
uniform float pixel_snap = 1.0;

uniform vec2 flow_speed_a = vec2(5.5, 1.4);
uniform vec2 flow_speed_b = vec2(-3.2, 2.1);
uniform float layer_blend_weight = 0.26;

uniform vec3 deep_tint = vec3(0.86, 0.92, 1.00);
uniform vec3 mid_tint = vec3(0.96, 0.99, 1.00);
uniform vec3 shallow_tint = vec3(1.02, 1.04, 1.00);

uniform float shimmer_strength = 0.14;
uniform float shimmer_luma_thresh = 0.56;
uniform vec3 shimmer_color = vec3(0.84, 0.94, 0.99);

// Dynamic Weather Coupling (driven by WorldWeatherSystem via WorldLighting3DController)
uniform float weather_rain = 0.0;
uniform float weather_snow = 0.0;
uniform float weather_sand = 0.0;
uniform float weather_time = 0.0;
// Continuous integrated water flow phase (avoids UV jumps when speed changes smoothly)
uniform float water_flow_time = 0.0;

varying vec2 v_world_pos;
varying vec4 v_modulate;

float water_hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_modulate = COLOR;
}

void fragment() {
	float snap = max(pixel_snap, 1.0);
	vec2 wpx = floor(v_world_pos / snap) * snap;
	vec2 tsz = max(tile_size_px, vec2(16.0));
	float rain_amt = clamp(weather_rain, 0.0, 1.0);
	float snow_amt = clamp(weather_snow, 0.0, 1.0);
	float sand_amt = clamp(weather_sand, 0.0, 1.0);
	// Fall back to TIME when WorldLighting3DController is not driving water_flow_time (e.g., Editor preview)
	float anim_t = (water_flow_time > 0.0001) ? water_flow_time : TIME;

	// Dual-layer pixel-snapped UV drift on the real painted seamless water texture
	// Layer B uses a subtly shifted prime-ratio period so wide open sea never shows a repeating diagonal grid
	vec2 drift_a = floor(flow_speed_a * anim_t / snap) * snap;
	vec2 drift_b = floor(flow_speed_b * anim_t / snap) * snap;
	vec2 uv_a = fract((wpx + drift_a) / tsz);
	vec2 tsz_b = tsz * vec2(1.43, 1.31);
	vec2 uv_b = fract((wpx + vec2(tsz.x * 0.47, tsz.y * 0.61) + drift_b) / tsz_b);

	vec4 tex_a = texture(TEXTURE, uv_a);
	vec4 tex_b = texture(TEXTURE, uv_b);
	vec3 col = mix(tex_a.rgb, tex_b.rgb, clamp(layer_blend_weight + 0.12, 0.0, 0.5));
	// Gentle macro open-sea swell modulation (low frequency, keeps painted texture primary)
	float swell = 0.96 + 0.06 * sin(wpx.x * 0.0085 + wpx.y * 0.013 + anim_t * 0.65);
	col *= swell;

	// World-space normalized vertical depth (ZERO per-tile UV.y horizontal seams!)
	float wy_norm = clamp(v_world_pos.y / max(world_size_px.y, 1.0), 0.0, 1.0);
	float coast_wave = 0.022 * sin(wpx.x * 0.011 + anim_t * 0.35) + 0.012 * cos(wpx.x * 0.023 - anim_t * 0.22);
	float depth_y = clamp(wy_norm + coast_wave, 0.0, 1.0);

	// Optional painted shallow-water texture blend near southern shoals / coasts
	if (use_shallow_blend > 0.5) {
		float sh_t = smoothstep(shallow_start_y, shallow_end_y, depth_y);
		vec3 sh_a = texture(shallow_tex, uv_a).rgb;
		vec3 sh_b = texture(shallow_tex, uv_b).rgb;
		vec3 sh_col = mix(sh_a, sh_b, clamp(layer_blend_weight, 0.0, 0.5));
		col = mix(col, sh_col, sh_t * 0.85);
	}

	// Subtle north-to-south coastal depth grading (preserves painted palette harmony)
	float north_t = smoothstep(0.05, 0.52, depth_y);
	float south_t = smoothstep(0.55, 0.95, depth_y);
	vec3 depth_grade = mix(deep_tint, mid_tint, north_t);
	depth_grade = mix(depth_grade, shallow_tint, south_t);
	col *= depth_grade;

	// Weather atmosphere tinting on painted sea: cool stormy teal in rain, crisp glacial indigo in snow
	if (rain_amt > 0.001) {
		col *= mix(vec3(1.0), vec3(0.76, 0.85, 0.94), rain_amt);
	}
	if (snow_amt > 0.001) {
		col *= mix(vec3(1.0), vec3(0.86, 0.92, 1.04), snow_amt);
	}
	if (sand_amt > 0.001) {
		col *= mix(vec3(1.0), vec3(1.04, 0.94, 0.78), sand_amt * 0.65);
	}

	// Gentle breathing starlight shimmer ONLY on already-painted bright wave crests
	float luma = dot(tex_a.rgb, vec3(0.299, 0.587, 0.114));
	float crest_mask = smoothstep(shimmer_luma_thresh, shimmer_luma_thresh + 0.12, luma);
	float breath = 0.5 + 0.5 * sin(anim_t * 1.85 + (wpx.x * 0.015 + wpx.y * 0.021));
	float eff_shimmer = shimmer_strength * (1.0 - 0.35 * rain_amt + 0.65 * snow_amt);
	vec3 eff_shimmer_col = mix(shimmer_color, vec3(0.92, 0.96, 1.0), snow_amt * 0.7);
	col = mix(col, eff_shimmer_col, crest_mask * breath * eff_shimmer);

	// Crisp 1-2px world-aligned raindrop impact flecks & micro-ripples on open sea during rain
	if (rain_amt > 0.001) {
		float rt = (weather_time > 0.0001) ? weather_time : TIME;
		vec2 cell_id = floor(wpx / 18.0);
		float ph = water_hash21(cell_id + vec2(5.1, 13.7));
		float cyc = floor(rt / 0.50 + ph);
		float act = step(0.42, water_hash21(cell_id + vec2(cyc * 2.3, 9.4)));
		float age = fract(rt / 0.50 + ph);
		float alive = (1.0 - step(0.58, age)) * act;
		float u = clamp(age / 0.58, 0.0, 1.0);
		vec2 rc = vec2(
			water_hash21(cell_id + vec2(cyc * 1.9, 3.1)),
			water_hash21(cell_id + vec2(7.3, cyc * 2.7))
		);
		vec2 ctr = cell_id * 18.0 + floor(vec2(4.0) + rc * 10.0);
		vec2 dd = wpx - ctr;
		float dist = length(vec2(dd.x, dd.y / 0.52));
		float rad = floor(1.0 + u * 3.5 + 0.5);
		float ring = (1.0 - step(0.70, abs(dist - rad))) * (1.0 - u) * alive;
		float dot_hit = (1.0 - step(0.85, dist)) * (1.0 - step(0.18, u)) * alive;
		col = mix(col, vec3(0.86, 0.94, 1.0), max(ring * 0.62, dot_hit * 0.78) * rain_amt);
	}

	COLOR = vec4(clamp(col * v_modulate.rgb, vec3(0.0), vec3(1.0)), tex_a.a * v_modulate.a);
}
