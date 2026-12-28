shader_type canvas_item;
render_mode blend_add, unshaded;
// Port Noctis Recall Beacon — Bespoke Harbor-Lighthouse Inward Convergence Shader
// Distinct from Star-Core Reliquary's curved spiral vortex:
//   - ZERO pinwheel/whirlpool twist!
//   - 8 straight radial harbor compass guide-lanes with pixel V-chevrons (>>>) marching
//     strictly INWARD from outside the vine perimeter toward the central 8-point star.
//   - Rhythmic contracting dashed nautical beacon wave-fronts pulling player gaze inward.
// gl_compatibility safe: zero return in fragment, shared material via instance uniforms.

instance uniform float pull_phase = 0.0;
instance uniform float cast_ratio = 0.0;
instance uniform float urgent_mix = 0.0;
instance uniform float fade_alpha = 1.0;

varying vec4 v_modulate;

float bayer4x4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int idx = y * 4 + x;
	float val = 0.0;
	if (idx == 0) { val = 0.0; }
	else if (idx == 1) { val = 8.0; }
	else if (idx == 2) { val = 2.0; }
	else if (idx == 3) { val = 10.0; }
	else if (idx == 4) { val = 12.0; }
	else if (idx == 5) { val = 4.0; }
	else if (idx == 6) { val = 14.0; }
	else if (idx == 7) { val = 6.0; }
	else if (idx == 8) { val = 3.0; }
	else if (idx == 9) { val = 11.0; }
	else if (idx == 10) { val = 1.0; }
	else if (idx == 11) { val = 9.0; }
	else if (idx == 12) { val = 15.0; }
	else if (idx == 13) { val = 7.0; }
	else if (idx == 14) { val = 13.0; }
	else { val = 5.0; }
	return (val + 0.5) / 16.0;
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	// Crisp 1:1 288x288 pixel grid (flattened 3/4 by parent BeaconDiskPivot).
	// Vine array texture radius is 96px -> normalized outer rim is r_border = 96/144 = 0.6667.
	// Strictly confined to exterior collar r in [0.64, 1.00] so inward pull ONLY reaches the
	// outer border and NEVER overlaps or obscures the receding astral-vine texture inside!
	vec2 px = floor(UV * 288.0);
	vec2 q = (px + vec2(0.5)) / 288.0;
	vec2 d = (q - vec2(0.5)) * 2.0;
	float r = length(d);

	if (r > 1.0 || r < 0.635) {
		discard;
	}

	float cr = clamp(cast_ratio, 0.0, 1.0);
	float urg = clamp(urgent_mix, 0.0, 1.0);
	float fa = clamp(fade_alpha, 0.0, 1.0);

	// Normalized collar coordinate u_col: 0.0 at vine outer border (r=0.667), 1.0 at outer edge (r=1.0)
	float u_col = clamp((r - 0.665) / 0.335, 0.0, 1.0);
	float border_fade = smoothstep(0.635, 0.685, r) * smoothstep(1.0, 0.90, r);

	// 8 compass bearings aligned with the 8-point central star (ZERO spiral twist!)
	float ang = atan(d.y, d.x);
	float sector_span = 0.78539816; // PI / 4 (8 bearings)
	float rel_ang = mod(ang + sector_span * 0.5, sector_span) - sector_span * 0.5;
	float perp = abs(rel_ang) * r;

	// 1. Inward-marching pixel V-chevrons (>>> pointing strictly inward to the outer rim!)
	float chev_u = u_col - perp * 1.15;
	float chev_cycle = fract(chev_u * 2.1 + pull_phase * 1.10);
	float chev_band = smoothstep(0.24, 0.05, abs(chev_cycle - 0.5));
	float lane_mask = smoothstep(0.115, 0.065, perp) * border_fade;
	float chevron = chev_band * lane_mask;

	// Fine straight radial guide-filament leading up to the outer rim
	float ray_line = smoothstep(0.022, 0.004, perp) * border_fade * (0.35 + 0.65 * chev_band);

	// 2. Contracting dashed nautical beacon wave-fronts stopping cleanly at the vine outer border!
	float wave_cycle = fract(u_col * 1.35 + pull_phase * 0.88);
	float wave_edge = smoothstep(0.13, 0.025, abs(wave_cycle - 0.5));
	float dash_mask = step(0.30, fract((ang / 6.2831853) * 16.0 + 0.15));
	float pulse_dashes = wave_edge * dash_mask * border_fade;

	// Subtle crisp rim kiss glow right at r = 0.67 when waves arrive at the outer border
	float rim_kiss = smoothstep(0.032, 0.0, abs(r - 0.675)) * (0.35 + 0.65 * wave_edge) * dash_mask;

	// Bayer 4x4 pixel dither so edges stay crisp 16-bit
	float raw_val = chevron * 0.92 + ray_line * 0.45 + pulse_dashes * 0.66 + rim_kiss * 0.45;
	float dither = bayer4x4(px);
	float lit = step(dither * 0.22, raw_val);

	// Palette-locked colors (zero-blue saturated amber-gold under blend_add prevents gray-beige wash on blue stone!)
	vec3 cyan_c = vec3(0.32, 0.86, 0.98);
	vec3 urg_c = vec3(0.98, 0.46, 0.04);
	vec3 gold_c = vec3(1.0, 0.72, 0.04);
	vec3 cream_c = vec3(1.0, 0.95, 0.62);

	vec3 base_c = mix(cyan_c, urg_c, urg * (1.0 - cr));
	vec3 main_c = mix(base_c, gold_c, clamp(cr * 1.15, 0.0, 1.0));
	float tip_hot = clamp(chevron * 0.72 + ray_line * 0.30 + rim_kiss * 0.40, 0.0, 1.0);
	vec3 rgb = mix(main_c, cream_c, tip_hot * (0.45 + 0.40 * cr));

	float gain = mix(0.74, 0.98, cr);
	float alpha = clamp(raw_val * lit * gain, 0.0, 0.88) * fa * v_modulate.a;
	COLOR = vec4(rgb * v_modulate.rgb, alpha);
}
