shader_type canvas_item;
render_mode blend_mix, unshaded;
// Crisp 16-bit hand-animated-style pixel fire tongues dancing off the upper circular crown of the right Q Medallion!
// Uses crisp pixel-stepped flame silhouette (blend_mix) so crimson-orange/amber/gold flames read vividly against any dark/bright world!
// 100% gl_compatibility safe (zero return in fragment()).

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	// Crisp 2x2 screen-pixel grid (44x48 quantized cells on 88x96 rect)
	vec2 cell = floor(UV * vec2(44.0, 48.0));
	vec2 px = (cell + vec2(0.5)) * 2.0; // pixel coords in [0..88, 0..96]
	float t = TIME;
	float cyc = fract(t);
	float ph = cyc * 6.2831853; // exact 1.0s seamless loop phase (0..TAU)

	// Medallion center at (44, 62), outer brass rim radius = 35px
	vec2 dc = px - vec2(44.0, 62.0);
	float ax = abs(dc.x);
	float r = length(dc);

	// Upper circular rim curve y_rim for |dc.x| <= 36
	float on_crown = step(ax, 36.0);
	float rim_y = 62.0 - sqrt(max(0.0, 35.0 * 35.0 - min(ax * ax, 35.0 * 35.0)));
	float rise = rim_y - px.y; // > 0 above the circular gold rim

	// Sculpted 5-crest flickering pixel flame tongues locked to exact 1.0s harmonic period (seamless loop!)
	float sway = sin(ph + rise * 0.22) * (rise * 0.14);
	float sx = dc.x + sway;
	float crest_env = smoothstep(37.0, 9.0, ax);
	float w_main = 0.5 + 0.5 * sin(sx * 0.29 - ph + rise * 0.10);
	float w_sub  = 0.5 + 0.5 * sin(sx * 0.55 + ph * 2.0 - rise * 0.18);
	float w_peak = exp(-pow(dc.x / 18.0, 2.0)) * (0.65 + 0.35 * sin(ph));
	float max_h = (6.0 + 13.5 * w_main + 7.5 * w_sub * w_main + 6.5 * w_peak) * crest_env * on_crown;

	// Taper each tongue horizontally into crisp pointed pixel tips as it rises!
	float h_norm = clamp(rise / max(max_h, 0.001), 0.0, 1.5);
	float tip_cut = 0.5 + 0.5 * sin(sx * 0.42 - ph + h_norm * 2.4);
	float in_fire = step(-2.0, rise) * step(h_norm, 0.72 + 0.36 * tip_cut) * step(2.0, max_h) * on_crown;

	// Distinct 16-bit 4-band pixel fire palette (deep orange-red rim -> vivid orange -> molten gold -> hot white base)
	vec3 col_red    = vec3(0.86, 0.20, 0.08);
	vec3 col_orange = vec3(0.98, 0.48, 0.11);
	vec3 col_gold   = vec3(1.00, 0.84, 0.28);
	vec3 col_white  = vec3(1.00, 0.98, 0.84);

	vec3 fire_rgb = col_red;
	if (h_norm < 0.24) {
		fire_rgb = col_white;
	} else if (h_norm < 0.52) {
		fire_rgb = col_gold;
	} else if (h_norm < 0.78) {
		fire_rgb = col_orange;
	}

	// Crisp floating pixel ember sparks above the flames (exact 1.0s period, staggered by 0.2s)
	float spark = 0.0;
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float sc = fract(t + fi * 0.20);
		float ex = 44.0 + (fi - 2.0) * 12.0 + sin(sc * 6.2831853 + fi * 1.7) * 3.8;
		float ey = mix(28.0, 3.0, sc);
		float ed = max(abs(px.x - ex), abs(px.y - ey));
		float alive = step(0.08, sc) * step(sc, 0.90);
		spark = max(spark, step(ed, 1.45) * alive);
	}

	// Subtle crisp warm outer glow along the upper rim only (never blurs the inner sun icon!)
	float rim_halo = smoothstep(4.5, 0.0, abs(r - 35.5)) * step(dc.y, 12.0) * 0.42;

	// Aggressive, 100% symmetric & seamlessly loopable (exact 1.0s) inner solar-reactor energy (r <= 21.5px):
	float in_chamber = step(r, 21.5);
	float ang = atan(dc.y, dc.x);
	// 1) Crisp 8-ray rotating solar corona: rotates exact 1/8 turn (45 deg) per 1.0s -> pixel-perfect seamless loop!
	float ray_wave = cos(ang * 8.0 - ph);
	float ray_len = 15.0 + 6.0 * smoothstep(0.10, 0.88, ray_wave);
	float in_rays = in_chamber * step(10.5, r) * step(r, ray_len) * step(0.25, ray_wave);
	// 2) Smooth C1-continuous incandescent core surge peaking at cyc = 0.50 (0.0 at both 0.0 & 1.0 -> zero snap!)
	float surge = pow(0.5 - 0.5 * cos(ph), 1.8);
	float core_surge = in_chamber * step(r, 9.5) * surge * 0.62;
	// 3) Causal outward shockwave ring blooming smoothly from the blazing core (ring_cyc = 0 at cyc = 0.38)
	//    Smooth fade-in (0.0->0.18) AND smooth fade-out (0.68->1.0) -> ZERO hard pop at loop boundary!
	float ring_cyc = fract(t - 0.38);
	float pulse_r = mix(4.5, 21.5, ring_cyc);
	float ring_env = smoothstep(0.0, 0.18, ring_cyc) * smoothstep(1.0, 0.68, ring_cyc);
	float pulse_ring = in_chamber * step(abs(r - pulse_r), 1.6) * ring_env;

	vec3 final_rgb = fire_rgb;
	float final_a = in_fire * 0.98;
	if (spark > 0.5 && final_a < 0.5) {
		final_rgb = col_gold;
		final_a = 0.95;
	} else if (final_a < 0.1 && pulse_ring > 0.08) {
		final_rgb = mix(col_gold, col_white, step(ring_cyc, 0.45));
		final_a = pulse_ring * 0.86;
	} else if (final_a < 0.1 && core_surge > 0.04) {
		final_rgb = col_white;
		final_a = core_surge;
	} else if (final_a < 0.1 && in_rays > 0.5) {
		final_rgb = mix(col_orange, col_gold, step(r, 17.0));
		final_a = 0.62;
	} else if (final_a < 0.1 && rim_halo > 0.05) {
		final_rgb = col_orange;
		final_a = rim_halo;
	}

	COLOR = vec4(final_rgb * v_modulate.rgb, final_a * v_modulate.a);
}
