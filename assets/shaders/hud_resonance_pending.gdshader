shader_type canvas_item;
render_mode blend_add, unshaded;
// Shared friendly moon-white / star-cyan & warm amber-gold breathing rim glow for Lv.5 unawakened
// HUD weapon slots awaiting a Star-Core Reliquary awakening. Strictly gl_compatibility safe (zero red, zero return).

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float breath = 0.38 + 0.62 * (0.5 - 0.5 * cos(TIME * 3.20));
	float angle = atan(UV.y - 0.5, UV.x - 0.5);
	float orbit_wave = 0.5 + 0.5 * sin(angle * 2.0 - TIME * 2.80);
	vec3 moon_cyan = vec3(0.68, 0.96, 1.0);
	vec3 amber_gold = vec3(1.0, 0.88, 0.48);
	vec3 rgb = mix(amber_gold, moon_cyan, 0.42 + 0.46 * orbit_wave);

	// Enhance pixel-art border texture visibility at 1x 1280x720 without obscuring the weapon icon
	float lum = max(tex.r, max(tex.g, tex.b));
	vec2 d_edge = min(UV, vec2(1.0) - UV);
	float inner_halo = smoothstep(0.24, 0.05, min(d_edge.x, d_edge.y)) * step(0.08, min(d_edge.x, d_edge.y));
	float rim_alpha = tex.a * (0.75 + 0.65 * lum);
	float alpha = clamp(rim_alpha + inner_halo * 0.24 * (0.6 + 0.4 * orbit_wave), 0.0, 1.0) * breath;
	COLOR = vec4(rgb, alpha) * COLOR;
}
