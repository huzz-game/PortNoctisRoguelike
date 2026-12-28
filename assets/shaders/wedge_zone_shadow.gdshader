shader_type canvas_item;
render_mode unshaded;
// Crisp pixel cross-hatch dithered ground footprint shadow for W07 Star-Wedge closed zone.
// Zero-UBO shared material: (heat, burst, 0.0, fade_alpha) packed in Polygon2D.modulate.

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float heat = clamp(v_modulate.r, 0.0, 1.0);
	float burst = clamp(v_modulate.g, 0.0, 1.0);
	vec2 px = floor(FRAGCOORD.xy);
	float diag_a = mod(px.x + px.y, 4.0);
	float diag_b = mod(px.x - px.y + 4096.0, 4.0);
	float hatch = (diag_a < 1.0 || diag_b < 1.0) ? 1.0 : 0.0;

	vec3 cool_bg = vec3(0.06, 0.05, 0.14);
	vec3 cool_hatch = vec3(0.55, 0.36, 0.14);
	vec3 hot_bg = vec3(0.20, 0.13, 0.04);
	vec3 hot_hatch = vec3(1.0, 0.72, 0.18);
	vec3 burst_col = vec3(1.0, 0.92, 0.62);

	vec3 bg = mix(cool_bg, hot_bg, heat);
	vec3 ln = mix(cool_hatch, hot_hatch, heat);
	vec3 rgb = mix(bg, ln, hatch * 0.72);
	rgb = mix(rgb, burst_col, burst);

	float base_a = mix(0.36, 0.56, hatch) + heat * 0.14 + burst * 0.28;
	COLOR = vec4(rgb, clamp(base_a, 0.0, 0.88) * v_modulate.a);
}
