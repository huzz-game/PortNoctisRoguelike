shader_type canvas_item;
render_mode blend_add, unshaded;
// Port Noctis Recall Beacon — Bespoke Lighthouse Star-Cross Flare & Warp Lock-On Brackets
// Sits behind the floating Zero Star Seal (ZERO spiral/reliquary vortex!).
// gl_compatibility safe: zero return in fragment, shared material via instance uniforms.

instance uniform float cast_ratio = 0.0;
instance uniform float urgent_mix = 0.0;
instance uniform float fade_alpha = 1.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec2 px = floor(UV * 80.0);
	vec2 q = (px + vec2(0.5)) / 80.0;
	vec2 d = (q - vec2(0.5)) * 2.0;
	float r = length(d);
	if (r > 1.0) {
		discard;
	}

	float cr = clamp(cast_ratio, 0.0, 1.0);
	float urg = clamp(urgent_mix, 0.0, 1.0);
	float fa = clamp(fade_alpha, 0.0, 1.0);
	float pulse = 0.86 + 0.14 * sin(TIME * (4.2 + 5.0 * cr));

	// 1. Crisp Lighthouse 4-point horizontal & vertical cross-flare rays
	vec2 ad = abs(d);
	float h_flare = smoothstep(0.11 + 0.05 * cr, 0.0, ad.y) * smoothstep(0.96, 0.08, ad.x);
	float v_flare = smoothstep(0.11 + 0.05 * cr, 0.0, ad.x) * smoothstep(0.96, 0.08, ad.y);
	float cross_flare = max(h_flare, v_flare) * (0.48 + 0.48 * cr) * pulse;

	// 2. Diagonal 4-way harbor warp lock-on corner brackets that contract slightly during cast!
	float bracket_r = mix(0.84, 0.68, cr) + 0.03 * sin(TIME * 3.2);
	float diag_ang = abs(abs(d.x) - abs(d.y));
	float on_diag = smoothstep(0.24, 0.08, diag_ang);
	float bracket_arc = smoothstep(0.055, 0.015, abs(r - bracket_r)) * on_diag;

	// Soft core bloom right behind the 8-point Zero Star Seal
	float core_bloom = smoothstep(0.56, 0.0, r) * (0.28 + 0.42 * cr);

	vec3 cyan_c = vec3(0.46, 0.88, 0.96);
	vec3 urg_c = vec3(0.96, 0.58, 0.18);
	vec3 gold_c = vec3(1.0, 0.82, 0.30);
	vec3 cream_c = vec3(1.0, 0.98, 0.86);

	vec3 base_c = mix(cyan_c, urg_c, urg * (1.0 - cr));
	vec3 tint_c = mix(base_c, gold_c, clamp(cr * 1.15, 0.0, 1.0));
	vec3 rgb = mix(tint_c, cream_c, clamp(cross_flare * 0.65 + bracket_arc * 0.55, 0.0, 1.0));

	float alpha = clamp(cross_flare * 0.72 + bracket_arc * 0.78 + core_bloom * 0.45, 0.0, 0.88) * fa * v_modulate.a;
	COLOR = vec4(rgb * v_modulate.rgb, alpha);
}
