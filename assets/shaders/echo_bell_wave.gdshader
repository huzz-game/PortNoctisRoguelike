shader_type canvas_item;
render_mode blend_add, unshaded;
// Port Noctis W15 Echo-Bell / Eternal Requiem Bell — Texture-Driven Sonic Wave Shader.
// Polar-wraps the hand-crafted 128x32 wave ribbon texture onto a 1:1 pixel-snapped
// expanding ring (same hybrid approach as W01/W11 projectile trails: pixel art +
// lightweight shared gl_compatibility scrolling & pixel-dithered dissipation, zero pure-math rings!).

uniform sampler2D wave_ribbon_tex : filter_nearest, repeat_enable;

// Zero-UBO shared material: per-wave (progress, tier_code, seed_phase, max_radius_px) packed in ColorRect.color.
varying vec4 v_params;
varying flat int v_bell_code;

void vertex() {
	v_params = COLOR;
	v_bell_code = int(floor(COLOR.g * 32.0));
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	bool is_warmup_default = (v_bell_code <= 0 || v_bell_code > 15);
	float p = is_warmup_default ? 0.45 : clamp(v_params.r, 0.0, 1.0);
	float tier_level = is_warmup_default ? 3.0 : float(v_bell_code & 7);
	bool echo_mode = is_warmup_default ? false : (v_bell_code >= 8);
	float seed_phase = is_warmup_default ? 0.0 : (v_params.b * 6.2831853);
	float max_radius_px = is_warmup_default ? 165.0 : max(v_params.a * 510.0, 32.0);
	// Quantize UV to true 1:1 world pixel grid (Zero Mixels)
	float rect_px = max(max_radius_px * 2.2, 64.0);
	vec2 px_coord = floor(UV * rect_px) + 0.5;
	vec2 center_px = vec2(rect_px * 0.5);
	vec2 d_px = px_coord - center_px;
	float dist_px = length(d_px);
	float theta = atan(d_px.y, d_px.x);

	// Exact same ease-out expansion curve used by EchoBellField physics sweep
	float ease_p = 1.0 - pow(1.0 - p, 2.35);
	float front_r = mix(max_radius_px * 0.10, max_radius_px, ease_p);

	bool is_awakened = tier_level >= 5.5;
	bool is_finale = tier_level >= 6.5;

	// Radial band width in true pixels (maps directly onto the 32px-tall hand-drawn ribbon!)
	float band_h = echo_mode ? 18.0 : (is_finale ? 34.0 : (tier_level >= 3.0 ? 28.0 : 24.0));
	// Keep outer sparks slightly ahead of front_r (+4px) and cyan trailing ripples behind (-band_h)
	float behind = (front_r + 4.0) - dist_px;

	if (behind < 0.0 || behind > band_h) {
		discard;
	}

	// Polar texture coordinates into the 128x32 ribbon (tile count scales naturally by radius!)
	float circumference = max(6.2831853 * max(front_r, 24.0), 128.0);
	float tile_reps = max(2.0, floor(circumference / 128.0 + 0.5));
	float scroll = p * (echo_mode ? -0.35 : 0.28) + seed_phase * 0.15915;
	float u_raw = fract((theta / 6.2831853 + 0.5) * tile_reps + scroll);
	float v_raw = clamp(behind / max(band_h, 1.0), 0.0, 0.999);

	// Echo ring samples the star-cyan lower half of the ribbon in staggered arc segments
	if (echo_mode) {
		float seg = sin((theta + seed_phase - p * 0.5) * (is_awakened ? 10.0 : 6.0));
		if (seg < -0.15) {
			discard;
		}
		v_raw = mix(0.32, 0.96, v_raw);
	}

	// Snap sampling coordinates to exact texels of the 128x32 sprite!
	float u_tex = (floor(u_raw * 128.0) + 0.5) / 128.0;
	float v_tex = (floor(v_raw * 32.0) + 0.5) / 32.0;
	vec4 tex = texture(wave_ribbon_tex, vec2(u_tex, v_tex));

	if (tex.a < 0.08) {
		discard;
	}

	// Crisp 2px pixel-dithered terminal dissipation as wave reaches max radius
	vec2 cell_2px = floor(px_coord * 0.5);
	float dither = hash21(cell_2px + vec2(floor(p * 14.0) * 1.9, seed_phase * 5.0));
	float dissolve = smoothstep(0.68, 1.0, p);
	if (dissolve > 0.01 && (v_raw * 0.55 + dissolve * 0.95) > (1.05 - dither * 0.45)) {
		discard;
	}

	float life_fade = echo_mode
		? (smoothstep(1.0, 0.35, p) * smoothstep(0.0, 0.10, p) * 0.72)
		: (smoothstep(1.0, 0.50, p) * smoothstep(0.0, 0.06, p));

	vec3 col = tex.rgb;
	if (echo_mode) {
		// Tint echo slightly cooler star-cyan so main golden-cyan wave remains clear foreground
		col = mix(col, vec3(0.34, 0.88, 0.96) * max(col.r, max(col.g, col.b)), 0.55);
	} else if (is_finale) {
		// Subtle warm golden luminance lift on Awakened Grand Finale wave
		col = mix(col, col * vec3(1.18, 1.06, 0.82) + vec3(0.14, 0.08, 0.0), 0.35);
	}

	float out_a = clamp(tex.a * life_fade * (is_finale ? 1.0 : 0.94), 0.0, 1.0);
	if (out_a <= 0.02) {
		discard;
	}
	COLOR = vec4(col, out_a);
}
