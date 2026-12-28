shader_type canvas_item;
render_mode unshaded;
// Diegetic Imitation-Seal inner portrait aura ring (gl_compatibility safe, zero UBO).
// Renders a crisp pixel-quantized rotating cyan-gold starlight rune ring tucked cleanly along
// the inner edge of Yao's circular portrait medallion when the Imitation Seal is armed.

void fragment() {
	vec2 grid = vec2(82.0, 82.0);
	vec2 px = floor(UV * grid);
	vec2 rel = px - vec2(40.5, 40.5);
	float r = length(rel);
	float ang = atan(rel.y, rel.x);
	float t = TIME;

	// Inner circular portrait opening has radius ~36px; paint crisp pixel rune glow at r in [31.0 .. 36.2]
	float in_band = step(30.5, r) * step(r, 36.2);
	float out_a = 0.0;
	vec3 out_rgb = vec3(0.549, 0.878, 0.922);

	if (in_band > 0.5) {
		float breath = 0.68 + 0.32 * sin(t * 2.8);
		// Continuous subtle inner cyan rim (1.5px closest to brass bezel)
		float edge_rim = smoothstep(31.5, 35.6, r);
		// Rotating dashed star-seal runes (12 segments orbiting slowly)
		float seg = sin((ang - t * 0.95) * 12.0);
		float rune_dash = step(0.15, seg) * step(32.0, r) * step(r, 34.4);
		// 4 bright orbiting star-seal cardinal sparks riding right along r = 34.2
		float node_wave = pow(max(0.0, cos((ang + t * 1.15) * 2.0)), 14.0);
		float node_ring = step(32.5, r) * step(r, 35.8) * node_wave;

		float intensity = clamp(edge_rim * 0.55 * breath + rune_dash * 0.52 + node_ring * 0.95, 0.0, 1.0);
		vec3 col_cyan = vec3(0.549, 0.878, 0.922);
		vec3 col_gold = vec3(1.0, 0.941, 0.659);
		vec3 col_white = vec3(1.0, 0.984, 0.902);
		out_rgb = mix(col_cyan, col_gold, clamp(rune_dash * 0.55 + node_ring * 0.45, 0.0, 1.0));
		out_rgb = mix(out_rgb, col_white, clamp(node_ring * 0.85, 0.0, 1.0));
		out_a = intensity * 0.92;
	}

	COLOR = vec4(out_rgb, out_a * COLOR.a);
}
