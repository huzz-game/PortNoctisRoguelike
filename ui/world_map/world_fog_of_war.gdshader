shader_type canvas_item;
render_mode unshaded;
// Pure Algorithmic Animated Height-Aware Volumetric Sunless Fog of War (v6.0 · GLES3 safe).
// - 100% procedural multi-octave domain-warped FBM mist (ZERO repeating cloud tile textures anywhere across 10240x10240!).
// - Smooth living multi-layer parallax drift & organic billowing curl driven by `fog_time` (runs even if SceneTree is paused!).
// - True 2.5D vertical height separation via `crest_map`: tall mountain peaks & monumental spires naturally pierce
//   above the rolling dark valley mist as mysterious cool moonlit silhouettes without spoiling town/house details.
// - Warm amber-gold (#F4C373) breathing starlight discovery frontier hugging the organic cloud edge.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear; // gate:ignore SHADER_NO_SCREEN_TEX — full-map UI post-FX fog desaturation & height-aware silhouette composite
uniform sampler2D crest_map : filter_linear, repeat_disable;
uniform sampler2D road_plaza_sdf : filter_linear, repeat_disable;
uniform vec2 world_size_px = vec2(10240.0, 10240.0);
uniform float fog_time = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm5(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.07 + vec2(17.3, 29.7);
		a *= 0.49;
	}
	return v;
}

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.09 + vec2(9.1, 21.4);
		a *= 0.48;
	}
	return v;
}

void fragment() {
	vec2 wpx = UV * world_size_px;
	vec3 under_col = texture(screen_tex, SCREEN_UV).rgb;
	float t = fog_time;

	// 1. 2.5D Height & Base-Mist Channels (R=upper crest pierce, G=terrain ridge, B=valley base mist pool; A=1.0 solid!)
	vec4 hdata = texture(crest_map, UV);
	float crest_r = hdata.r;
	float ridge_g = hdata.g;
	float base_pool = hdata.b;
	float crown_b = pow(crest_r, 1.35);

	// Cap bright tan unexplored roads down to natural meadow shadow brightness (prevents bright road scars in fog!)
	float road_sdf = texture(road_plaza_sdf, UV).r;
	float road_mask = smoothstep(0.38, 0.52, road_sdf);

	// 2. 100% Procedural Multi-Layer Parallax Domain-Warped Volumetric Mist (ZERO tiling, visibly alive & flowing!)
	vec2 p_macro = wpx * 0.00072 + vec2(-t * 0.042, t * 0.020);
	vec2 q_flow = vec2(
		fbm3(p_macro + vec2(1.4, 3.7) + vec2(t * 0.024, -t * 0.016)),
		fbm3(p_macro + vec2(8.2, 12.9) + vec2(-t * 0.018, t * 0.022))
	);
	vec2 r_flow = vec2(
		fbm3(p_macro * 1.45 + 2.35 * q_flow + vec2(19.1, 4.3) + vec2(-t * 0.034, t * 0.014)),
		fbm3(p_macro * 1.45 + 2.35 * q_flow + vec2(5.7, 23.6) + vec2(t * 0.016, -t * 0.030))
	);

	// Layer A: Grand slow-rolling sunless obsidian cloud banks
	float cloud_bank = fbm5(p_macro * 1.24 + 2.55 * r_flow);
	// Layer B: Counter-shearing mid-altitude smoky indigo billows
	float billow_mid = fbm5(wpx * 0.00215 + 2.05 * q_flow + vec2(-t * 0.088, t * 0.038));
	// Layer C: Fine curling misty wisps breathing & drifting along the frontier
	float billow_hi = fbm3(wpx * 0.00540 + 1.55 * r_flow + vec2(t * 0.064, t * 0.048));
	float billow = billow_mid * 0.62 + billow_hi * 0.38;

	// 3. Living Multi-Scale Cloud-Eroded Organic Discovery Frontier (silky wisps even at 0.58x-1.50x zoom!)
	vec2 frontier_warp = (q_flow - 0.5) * 0.068 + (r_flow - 0.5) * 0.032
		+ vec2(billow_mid - 0.5, billow_hi - 0.5) * 0.022;
	vec2 rev_uv = clamp(UV + frontier_warp, vec2(0.002), vec2(0.998));
	float rev = texture(TEXTURE, rev_uv).r;
	float edge_breath = (billow_hi - 0.5) * 0.050 * sin(t * 0.85 + q_flow.x * 6.2831);
	float f_val = rev * 1.28 + (billow - 0.50) * 0.54 + (cloud_bank - 0.50) * 0.22 + edge_breath + crest_r * 0.04;

	// 4. Deeply Shadowed Unexplored World + 2.5D Mysterious Silhouettes of Tall Peaks & Monument Spires
	float u_lum = dot(under_col, vec3(0.299, 0.587, 0.114));
	float suppressed_lum = mix(u_lum, min(u_lum, 0.34), road_mask * 0.85);
	float sil_lum = pow(clamp(suppressed_lum * 1.05, 0.0, 1.0), 1.38);
	vec3 dark_lowland = mix(vec3(sil_lum), under_col * 0.45, 0.12) * vec3(0.20, 0.24, 0.34);

	// Towering mountain peaks & monumental spires: cold moonlit slate-indigo silhouette (no bright roof spoilers!)
	float peak_shade = smoothstep(0.10, 0.72, u_lum);
	vec3 peak_sil = mix(vec3(0.13, 0.16, 0.24), vec3(0.41, 0.49, 0.63), peak_shade);
	vec3 dark_world = mix(dark_lowland, peak_sil, clamp(crest_r * 0.88 + crown_b * 0.45, 0.0, 1.0));

	// 5. Volumetric Dark Indigo-Charcoal Mist Color Grade (deep sunless troughs vs drifting moonlit smoky plumes)
	vec3 mist_abyss = vec3(0.032, 0.042, 0.068);
	vec3 mist_body  = vec3(0.086, 0.106, 0.160);
	vec3 mist_plume = vec3(0.242, 0.280, 0.368);
	float bank_contrast = smoothstep(0.22, 0.78, cloud_bank);
	vec3 mist_col = mix(mist_abyss, mist_body, bank_contrast);
	mist_col = mix(mist_col, mist_plume, smoothstep(0.42, 0.82, cloud_bank * 0.56 + billow * 0.54) * 0.84);

	// 6. True 2.5D Elevation-Aware Rolling Mist Opacity:
	//    Valleys & foothills pool deeply in drifting mist; tall peaks & spires rise cleanly above the cloud deck!
	float dist_deep = clamp((0.46 - f_val) / 0.38, 0.0, 1.0);
	float low_mist = clamp(
		0.46 + bank_contrast * 0.34 + billow * 0.22 + dist_deep * 0.14
		+ base_pool * 0.28 - ridge_g * 0.18,
		0.26, 0.92
	);
	float mist_opacity = low_mist * (1.0 - crest_r * 0.86);
	vec3 unexplored_col = mix(dark_world, mist_col, mist_opacity);

	// 7. Ragged Billowing Volumetric Frontier Blend (puffy animated cloud tendrils curling smoothly at ALL zooms!)
	float shadow_blend = 1.0 - smoothstep(0.24, 0.72, f_val);
	float creep_band = smoothstep(0.20, 0.50, f_val) * (1.0 - smoothstep(0.52, 0.92, f_val));
	float creep_puff = smoothstep(0.18, 0.74, billow * 0.74 + cloud_bank * 0.34) * creep_band;

	vec3 blended = mix(under_col, unexplored_col, shadow_blend);
	vec3 edge_mist_col = mix(mist_plume * 1.08, vec3(0.78, 0.66, 0.48), smoothstep(0.42, 0.70, f_val) * 0.48);
	blended = mix(blended, edge_mist_col, creep_puff * 0.58);

	// 8. Living Breathing Warm Amber-Gold Starlight Rim (#F4C373) Backlighting the Moving Cloud Curls!
	float d_edge = f_val - 0.50;
	float star_pulse = 0.88 + 0.18 * sin(t * 1.15 + cloud_bank * 4.2);
	float cloud_catch = smoothstep(0.16, 0.76, billow * 0.76 + cloud_bank * 0.32);
	float warm_halo  = exp(-(d_edge * d_edge) / 0.0110) * 0.64 * (0.52 + 0.48 * cloud_catch) * star_pulse;
	float golden_rim = exp(-(d_edge * d_edge) / 0.0018) * 0.72 * (0.32 + 0.68 * cloud_catch) * star_pulse;
	vec3 starlight_scatter = vec3(0.957, 0.765, 0.451) * warm_halo + vec3(1.00, 0.92, 0.70) * golden_rim;
	blended = blended + starlight_scatter * (1.0 - blended * 0.42);

	float out_alpha = clamp(max(shadow_blend, max(creep_puff * 0.68, warm_halo * 0.85 + golden_rim)), 0.0, 1.0);
	if (f_val > 0.92 && out_alpha < 0.008) {
		out_alpha = 0.0;
	}
	COLOR = vec4(blended, out_alpha);
}
