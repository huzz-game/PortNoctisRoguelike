shader_type canvas_item;
render_mode blend_add, unshaded;
// Port Noctis Recall Beacon — Vertical Ascension Teleport Column Shader
// Connects the 3/4 ground astral-vine center star upward to the floating Zero Star Seal.
// Idle: delicate star-cyan guiding light column with rising chevrons/motes.
// Channeling: widens & intensifies into a warm golden-white ascension beam pulling player upward.
// gl_compatibility safe: zero return in fragment, shared material via instance uniforms.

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
	// Exact 1:1 native pixel grid (84 x 128) matching BeaconBeamRect dimensions (Zero Mixels!)
	vec2 px = floor(UV * vec2(84.0, 128.0));
	vec2 q = (px + vec2(0.5)) / vec2(84.0, 128.0);
	float cr = clamp(cast_ratio, 0.0, 1.0);
	float urg = clamp(urgent_mix, 0.0, 1.0);
	float fa = clamp(fade_alpha, 0.0, 1.0);

	// Taper slightly toward the floating Zero Star Seal at the top (q.y ~ 0.14)
	// and widen gently into the ground 8-point star base (q.y ~ 0.92).
	float dx = abs(q.x - 0.5) * 2.0;
	float y_taper = mix(0.44, 0.84, smoothstep(0.08, 0.94, q.y));
	float col_w = mix(0.50, 0.88, cr) * y_taper;
	float edge_mask = smoothstep(col_w, 0.0, dx);
	float core_mask = smoothstep(col_w * 0.34, 0.0, dx);

	// Soft top & bottom fade so there are zero hard rectangle cuts
	float v_fade = smoothstep(0.03, 0.22, q.y) * smoothstep(1.0, 0.84, q.y);

	// Upward-rising luminous stream ribbons & horizontal warp-lift scan rings!
	float rise_speed = mix(1.35, 3.8, cr);
	float stream_a = 0.5 + 0.5 * sin(q.y * 22.0 + TIME * rise_speed * 4.0 + dx * 5.0);
	float stream_b = 0.5 + 0.5 * sin(q.y * 38.0 + TIME * rise_speed * 6.2 - dx * 7.0);
	// Ascending 3/4 elliptical teleport scan-rings rising straight up toward the floating Seal!
	float lift_y = fract(q.y * 3.0 + TIME * mix(0.85, 2.35, cr));
	float lift_arc = smoothstep(0.09, 0.015, abs(lift_y - 0.5 - dx * dx * 0.06)) * smoothstep(col_w * 1.15, col_w * 0.25, dx);
	float lift_ring = lift_arc * (0.42 + 0.72 * cr);

	// Vertical pixel streaks (subtle ascending star-filaments)
	float streak = 0.5 + 0.5 * sin(px.x * 0.95 + sin(q.y * 8.0 + TIME * 2.5));
	float raw_body = edge_mask * (0.36 + 0.34 * stream_a + 0.22 * stream_b) * (0.68 + 0.32 * streak);

	// Subtle Bayer dithering keeps the 16-bit pixel-art texture crisp on dark stone
	float dither = bayer4x4(px);
	float dither_mask = step(dither * 0.22, raw_body + core_mask * 0.45 + lift_ring * 0.65);

	float idle_gain = mix(0.58, 0.94, cr);
	float alpha = (raw_body * 0.52 + core_mask * (0.28 + 0.54 * cr) + lift_ring * 0.70) * v_fade * idle_gain * dither_mask;

	// Palette-locked colors (zero-blue warm gold under blend_add avoids gray wash on slate)
	vec3 cyan_c = vec3(0.34, 0.86, 0.98);
	vec3 urg_c = vec3(0.98, 0.46, 0.04);
	vec3 gold_c = vec3(1.0, 0.68, 0.04);
	vec3 cream_c = vec3(1.0, 0.95, 0.64);

	vec3 base_c = mix(cyan_c, urg_c, urg * (1.0 - cr));
	vec3 beam_c = mix(base_c, gold_c, clamp(cr * 1.15, 0.0, 1.0));
	vec3 rgb = mix(beam_c, cream_c, clamp(core_mask * (0.32 + 0.52 * cr) + lift_ring * 0.48, 0.0, 1.0));

	COLOR = vec4(rgb * v_modulate.rgb, clamp(alpha, 0.0, 0.88) * fa * v_modulate.a);
}
