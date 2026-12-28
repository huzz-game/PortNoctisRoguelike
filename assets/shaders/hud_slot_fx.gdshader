shader_type canvas_item;
render_mode blend_add, unshaded;
// Crisp 16-bit pixel-art bottom-dock HUD linkage VFX (gl_compatibility safe, zero fragment return):
// fx_mode 0 = First-Time Learn (2-stage: 0.00..0.45 inward amber-gold forge charge -> 0.45..1.00 starburst reveal)
// fx_mode 1 = Weapon Upgrade Slot Surge (bottom-to-top energy curtain feeding toward top-right RankBadge)
// fx_mode 2 = Core Awakening Slot Surge (prismatic twin-ring burst + blazing border)
// fx_mode 3 = Portrait Ring (brief inward gather -> circular starlight bloom + cardinal diamond glints)
// fx_mode 4 = Roman Numeral Rank-Up Burst (BadgeFx: hollow-center numeral-preserving flare + ring + sparks + rising pixel ^)
// fx_mode 5 = Awakening Star Badge Burst (BadgeFx: hollow-center 8-point prismatic flare + twin rings + double rising ^)
// fx_mode 6 = Octagonal Innate Upgrade Surge (InnateSlot: strictly octagon-clipped upward sweep + chamfered rim)
// fx_mode 7 = Octagonal Innate Core Awakening (InnateSlot: strictly octagon-clipped twin octagonal rings + blazing rim)

instance uniform float fx_progress = 1.0;
instance uniform int fx_mode = 0;
instance uniform vec3 tint_rgb = vec3(1.0, 0.86, 0.42);

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float p = clamp(fx_progress, 0.0, 1.0);
	if (p >= 0.999) {
		discard;
	}

	float grid_n = (fx_mode == 4 || fx_mode == 5) ? 32.0 : ((fx_mode == 6 || fx_mode == 7) ? 20.0 : 28.0);
	vec2 u = (floor(UV * grid_n) + vec2(0.5)) / grid_n;
	vec2 c = (u - vec2(0.5)) * 2.0;
	float r = length(c);
	vec2 ac = abs(c);
	vec2 edge_d = min(u, vec2(1.0) - u);
	float min_edge = min(edge_d.x, edge_d.y);
	float frame_rim = smoothstep(0.14, 0.0, min_edge);

	float alpha = 0.0;
	float white_mix = 0.0;
	vec3 col_rgb = tint_rgb;

	if (fx_mode == 0) {
		// 2-stage First-Time Learn: Charge-Up (0.00..0.45) -> Forging Starburst Reveal (0.45..1.00)
		if (p < 0.45) {
			float t1 = p / 0.45;
			float t1_e = t1 * t1;
			float gather_r = mix(0.96, 0.14, t1_e);
			float gather_ring = smoothstep(0.16, 0.0, abs(r - gather_r)) * (0.40 + 0.60 * t1);
			float on_diag = smoothstep(0.14, 0.0, abs(ac.x - ac.y));
			float comet_head = mix(1.15, 0.10, t1_e);
			float comet_span = smoothstep(0.28, 0.0, abs(r - comet_head)) * step(0.06, r);
			float comets = on_diag * comet_span * (0.50 + 0.50 * t1);
			float pulse = 0.88 + 0.12 * sin(t1 * 24.0);
			float seed_r = mix(0.10, 0.42, t1_e);
			float seed = smoothstep(seed_r, 0.0, r) * (0.30 + 0.85 * t1_e) * pulse;
			float rim = frame_rim * (0.22 + 0.78 * t1_e) * pulse;

			alpha = gather_ring * 0.92 + comets * 0.96 + seed * 0.95 + rim * 0.88;
			white_mix = clamp(seed * 0.82 + comets * 0.50 + t1_e * 0.30, 0.0, 1.0);
			vec3 forge_amber = vec3(0.96, 0.56, 0.14);
			col_rgb = mix(forge_amber, tint_rgb, smoothstep(0.10, 0.90, t1));
		} else {
			float t2 = (p - 0.45) / 0.55;
			float fade = pow(1.0 - t2, 1.25);
			float burst_r = mix(0.14, 1.14, pow(t2, 0.65));
			float burst_ring = smoothstep(0.18, 0.0, abs(r - burst_r)) * fade;
			float ray_len = mix(0.35, 1.08, pow(t2, 0.55));
			float star_h = smoothstep(0.12, 0.0, ac.y) * smoothstep(ray_len, 0.0, ac.x);
			float star_v = smoothstep(0.12, 0.0, ac.x) * smoothstep(ray_len, 0.0, ac.y);
			float flash = smoothstep(0.72, 0.0, r) * pow(1.0 - t2, 2.4);
			float rim = frame_rim * pow(1.0 - t2, 1.4);

			alpha = burst_ring * 0.98 + (star_h + star_v) * fade * 0.95 + flash * 0.88 + rim * 0.95;
			white_mix = clamp(flash * 0.92 + (star_h + star_v) * 0.72 + burst_ring * 0.45, 0.0, 1.0);
		}
	} else if (fx_mode == 1) {
		// Upgrade Slot Surge: crisp upward energy wave sweeping into top-right RankBadge
		float env = sin(p * 3.1415926);
		float sweep_y = mix(1.15, -0.18, pow(p, 0.85));
		float band = smoothstep(0.22, 0.0, abs(u.y - sweep_y)) * env;
		float trail = smoothstep(0.34, 0.0, u.y - sweep_y) * step(sweep_y, u.y) * env * 0.45;
		float tr_d = length(u - vec2(0.78, 0.22));
		float tr_glow = smoothstep(0.45, 0.0, tr_d) * sin(clamp((p - 0.16) / 0.55, 0.0, 1.0) * 3.1415926) * 0.65;
		float rim = frame_rim * env * 0.85;

		alpha = band * 0.90 + trail + tr_glow + rim;
		white_mix = clamp(band * 0.72 + tr_glow * 0.55 + rim * 0.3, 0.0, 1.0);
	} else if (fx_mode == 2) {
		// Core Awakening Slot Surge: prismatic twin expanding rings + blazing border
		float env = sin(p * 3.1415926);
		float r1 = mix(0.10, 1.12, pow(p, 0.65));
		float r2 = mix(0.05, 0.82, pow(p, 0.82));
		float rings = (smoothstep(0.16, 0.0, abs(r - r1)) + smoothstep(0.14, 0.0, abs(r - r2)) * 0.85) * env;
		float rim = frame_rim * (1.0 - p * 0.55);
		float core = smoothstep(0.55, 0.0, r) * pow(1.0 - p, 1.7);

		alpha = rings + rim + core * 0.70;
		white_mix = clamp(rings * 0.60 + core * 0.85, 0.0, 1.0);
	} else if (fx_mode == 3) {
		// Portrait Medallion Ring: brief inward gather -> outward starlight bloom + cardinal glints
		if (r > 1.0) {
			discard;
		}
		if (p < 0.30) {
			float t1 = p / 0.30;
			float gather_r = mix(0.96, 0.56, t1 * t1);
			float ring = smoothstep(0.16, 0.0, abs(r - gather_r)) * (0.4 + 0.6 * t1);
			float rim = smoothstep(0.16, 0.0, abs(r - 0.88)) * t1 * 0.7;
			alpha = ring * 0.90 + rim;
			white_mix = clamp(ring * 0.55, 0.0, 1.0);
		} else {
			float t2 = (p - 0.30) / 0.70;
			float fade = pow(1.0 - t2, 1.2);
			float ring_r = mix(0.56, 0.98, pow(t2, 0.68));
			float ring = smoothstep(0.18, 0.0, abs(r - ring_r)) * fade;
			float rim = smoothstep(0.16, 0.0, abs(r - 0.88)) * pow(1.0 - t2, 1.35);
			float d_ns = length(vec2(ac.x, abs(ac.y - 0.88)));
			float d_ew = length(vec2(abs(ac.x - 0.88), ac.y));
			float glints = (smoothstep(0.16, 0.0, d_ns) + smoothstep(0.16, 0.0, d_ew)) * fade;

			alpha = ring * 0.95 + rim * 0.90 + glints * 0.95;
			white_mix = clamp(ring * 0.65 + glints * 0.90 + rim * 0.35, 0.0, 1.0);
		}
	} else if (fx_mode == 4) {
		// Roman Numeral Rank-Up Burst (BadgeFx: hollow center so Roman numeral stays razor-sharp!)
		float fade = pow(1.0 - p, 1.20);
		vec2 box_d = ac - vec2(0.40, 0.33);
		float rect_edge = max(box_d.x, box_d.y);
		float outside_mask = smoothstep(-0.08, 0.06, rect_edge);
		float plate_rim = smoothstep(0.10, 0.0, abs(rect_edge)) * pow(1.0 - p, 1.35);
		float ring_r = mix(0.42, 0.96, pow(p, 0.65));
		float ring = smoothstep(0.11, 0.0, abs(r - ring_r)) * fade * outside_mask;
		float ray_len = mix(0.55, 0.98, pow(p, 0.50));
		float star_h = smoothstep(0.10, 0.0, ac.y) * smoothstep(ray_len, 0.0, ac.x) * outside_mask;
		float star_v = smoothstep(0.10, 0.0, ac.x) * smoothstep(ray_len, 0.0, ac.y) * outside_mask;
		float spark_dist = mix(0.46, 0.92, pow(p, 0.72));
		float spark_d = length(ac - vec2(spark_dist * 0.72, spark_dist * 0.68));
		float sparks = smoothstep(0.11, 0.0, spark_d) * fade;
		float chev_y = mix(-0.48, -0.88, pow(p, 0.75));
		float chev_target = chev_y + ac.x * 0.85;
		float chev_band = smoothstep(0.09, 0.0, abs(c.y - chev_target)) * step(ac.x, 0.30);
		float chev_env = sin(clamp(p / 0.90, 0.0, 1.0) * 3.1415926);
		float chevron = chev_band * chev_env;

		alpha = plate_rim * 0.92 + ring * 0.85 + (star_h + star_v) * fade * 0.95 + sparks * 0.98 + chevron * 0.98;
		white_mix = clamp(plate_rim * 0.65 + (star_h + star_v) * 0.72 + chevron * 0.70 + sparks * 0.60, 0.0, 1.0);
	} else if (fx_mode == 5) {
		// Awakening Star Badge Burst (hollow center so ★ stays razor-sharp!)
		float fade = pow(1.0 - p, 1.15);
		vec2 box_d = ac - vec2(0.40, 0.33);
		float rect_edge = max(box_d.x, box_d.y);
		float outside_mask = smoothstep(-0.08, 0.06, rect_edge);
		float plate_rim = smoothstep(0.11, 0.0, abs(rect_edge)) * pow(1.0 - p, 1.25);
		float r1 = mix(0.42, 0.98, pow(p, 0.58));
		float r2 = mix(0.36, 0.78, pow(p, 0.78));
		float rings = (smoothstep(0.10, 0.0, abs(r - r1)) + smoothstep(0.09, 0.0, abs(r - r2)) * 0.85) * fade * outside_mask;
		float ray_len = mix(0.58, 1.0, pow(p, 0.46));
		float star_card = (smoothstep(0.10, 0.0, ac.y) * smoothstep(ray_len, 0.0, ac.x)
			+ smoothstep(0.10, 0.0, ac.x) * smoothstep(ray_len, 0.0, ac.y)) * outside_mask;
		float diag_d = abs(ac.x - ac.y) * 0.707;
		float star_diag = smoothstep(0.09, 0.0, diag_d) * smoothstep(ray_len * 0.92, 0.0, r) * outside_mask;
		float chev_y1 = mix(-0.46, -0.88, pow(p, 0.74));
		float chev_y2 = chev_y1 + 0.17;
		float c1 = smoothstep(0.085, 0.0, abs(c.y - (chev_y1 + ac.x * 0.85))) * step(ac.x, 0.30);
		float c2 = smoothstep(0.085, 0.0, abs(c.y - (chev_y2 + ac.x * 0.85))) * step(ac.x, 0.24);
		float chevrons = (c1 + c2 * 0.88) * sin(clamp(p / 0.92, 0.0, 1.0) * 3.1415926);

		alpha = plate_rim * 0.95 + rings * 0.92 + (star_card + star_diag * 0.85) * fade * 0.95 + chevrons * 0.98;
		white_mix = clamp(plate_rim * 0.70 + (star_card + star_diag) * 0.65 + chevrons * 0.72, 0.0, 1.0);
	} else if (fx_mode == 6) {
		// Octagonal Innate Weapon Upgrade Surge: strictly clipped to 45-degree chamfered octagon!
		float oct_d = max(max(ac.x, ac.y), (ac.x + ac.y) * 0.70710678 + 0.01);
		if (oct_d > 0.96) {
			discard;
		}
		float env = sin(p * 3.1415926);
		float sweep_y = mix(1.15, -0.18, pow(p, 0.85));
		float band = smoothstep(0.24, 0.0, abs(u.y - sweep_y)) * env;
		float trail = smoothstep(0.36, 0.0, u.y - sweep_y) * step(sweep_y, u.y) * env * 0.45;
		float oct_rim = smoothstep(0.18, 0.0, abs(oct_d - 0.84)) * env * 0.96;
		float tr_d = length(u - vec2(0.76, 0.24));
		float tr_glow = smoothstep(0.44, 0.0, tr_d) * sin(clamp((p - 0.16) / 0.55, 0.0, 1.0) * 3.1415926) * 0.65;

		alpha = band * 0.92 + trail + oct_rim + tr_glow;
		white_mix = clamp(band * 0.72 + oct_rim * 0.55 + tr_glow * 0.50, 0.0, 1.0);
	} else {
		// Octagonal Innate Weapon Core Awakening (fx_mode == 7): twin octagonal shockwaves + blazing chamfered rim!
		float oct_d = max(max(ac.x, ac.y), (ac.x + ac.y) * 0.70710678 + 0.01);
		if (oct_d > 0.96) {
			discard;
		}
		float env = sin(p * 3.1415926);
		float r1 = mix(0.12, 0.96, pow(p, 0.62));
		float r2 = mix(0.06, 0.74, pow(p, 0.80));
		float oct_rings = (smoothstep(0.16, 0.0, abs(oct_d - r1)) + smoothstep(0.14, 0.0, abs(oct_d - r2)) * 0.85) * env;
		float oct_rim = smoothstep(0.18, 0.0, abs(oct_d - 0.84)) * (1.0 - p * 0.45);
		float core = smoothstep(0.52, 0.0, oct_d) * pow(1.0 - p, 1.7);

		alpha = oct_rings * 0.95 + oct_rim * 0.98 + core * 0.75;
		white_mix = clamp(oct_rings * 0.62 + oct_rim * 0.58 + core * 0.88, 0.0, 1.0);
	}

	vec3 hot_white = vec3(1.0, 0.99, 0.92);
	vec3 rgb = mix(col_rgb, hot_white, white_mix);
	COLOR = vec4(rgb * v_modulate.rgb, clamp(alpha, 0.0, 0.96) * v_modulate.a);
}
