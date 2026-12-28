shader_type canvas_item;
render_mode blend_add, unshaded;
// Pixel-exact symmetric Level-Up Crest (96x48 grid):
// - Top: 3-tier pyramid-proportioned upward pixel chevrons (wide bottom -> mid -> crisp small apex)
//   igniting sequentially bottom-to-top for unmistakable ascension feel!
// - Middle: unobstructed "LV.X" text flanked left & right by symmetric golden starlight wings.
// - Bottom: CLEAN (zero horizontal bar above the HP bar!).

uniform float progress : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	// Exact integer pixel coordinates in 96x48 space: x in [-48..47], y in [-24..23]
	// Text "LV.X" sits centered around y = +6 (from y = 0..+12), top pyramid sits in y = -22..-2
	vec2 px = floor(UV * vec2(96.0, 48.0));
	float x = px.x - 47.5;
	float y = px.y - 23.5;
	float ax = abs(x);
	float p = clamp(progress, 0.0, 1.0);

	// 1. 3-tier Pyramid Upward Chevrons (bottom widest -> mid -> top smallest), sequential ignition!
	// Tier 1 (bottom, widest): apex at y=-11, reaches ax=11 (y=-2)
	float c1_ign = clamp(p / 0.14, 0.0, 1.0);
	float c1 = step(abs((y + 11.0) - ax * 0.85), 1.05) * step(ax, 11.2) * step(y, -1.5) * step(-11.5, y) * c1_ign;

	// Tier 2 (middle, medium): apex at y=-16.5, reaches ax=7.5 (y=-10)
	float c2_ign = clamp((p - 0.05) / 0.14, 0.0, 1.0);
	float c2 = step(abs((y + 16.5) - ax * 0.88), 1.0) * step(ax, 7.6) * step(y, -9.5) * step(-17.0, y) * c2_ign;

	// Tier 3 (top crown, smallest): apex at y=-21.5, reaches ax=4.2 (y=-17.5)
	float c3_ign = clamp((p - 0.10) / 0.14, 0.0, 1.0);
	float c3 = step(abs((y + 21.5) - ax * 0.92), 0.95) * step(ax, 4.3) * step(y, -17.0) * step(-22.0, y) * c3_ign;

	// 2. Left & right symmetric horizontal starlight wings strictly flanking "LV.X" at y = +7 (ax >= 21..45)
	float wing_y = y - 7.0;
	float wing_reach = mix(22.0, 45.5, clamp(p * 3.6, 0.0, 1.0));
	float wing_t = clamp(1.0 - (ax - 21.0) / max(wing_reach - 21.0, 1.0), 0.0, 1.0);
	float wing_half_h = 0.6 + 1.5 * wing_t;
	float wing_core = step(abs(wing_y), wing_half_h) * step(21.0, ax) * step(ax, wing_reach);
	float wing_glow = smoothstep(3.8, 0.5, abs(wing_y)) * smoothstep(wing_reach + 2.0, 21.0, ax) * step(19.0, ax);
	float hinge_star = step(abs(ax - 21.5) + abs(wing_y), 2.2);

	// Subtle specular shimmer sweeping outward along wings
	float glint_x = mix(20.0, 46.0, clamp((p - 0.08) / 0.42, 0.0, 1.0));
	float glint = smoothstep(4.5, 0.0, abs(ax - glint_x)) * wing_core;

	vec3 cyan_c = vec3(0.55, 0.90, 0.96);
	vec3 gold_c = vec3(1.0, 0.86, 0.42);
	vec3 white_c = vec3(1.0, 0.99, 0.92);

	vec3 rgb = cyan_c * (wing_glow * 0.35)
		+ gold_c * (wing_core * 0.95 + c1 * 0.95 + c2 * 0.72 + hinge_star * 0.8)
		+ white_c * (c1 * 0.28 + c2 * 0.65 + c3 * 1.0 + hinge_star * 0.65 + glint * 0.9);

	float fade_in = clamp(p / 0.12, 0.0, 1.0);
	float fade_out = p > 0.68 ? clamp((1.0 - p) / 0.32, 0.0, 1.0) : 1.0;
	float alpha = clamp((c1 * 0.92 + c2 * 0.95 + c3 * 0.98 + wing_core * 0.92 + wing_glow * 0.36 + hinge_star * 0.95) * fade_in * fade_out, 0.0, 0.96);
	COLOR = vec4(rgb * v_modulate.rgb, alpha * v_modulate.a);
}
