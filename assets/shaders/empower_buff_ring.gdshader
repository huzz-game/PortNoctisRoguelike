shader_type canvas_item;
render_mode unshaded;
// Crisp pixel-art horizontal dotted/luminous elliptical RPG buff ring rising around Yao.
// Matches approved chk_v6_buff.png (zero squashed blur, crisp pixel beads + warm golden halo).

uniform float phase = 0.0;
uniform vec4 ring_tint : source_color = vec4(1.0, 0.94, 0.62, 1.0);

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	// Pixel grid 44x16
	vec2 px = floor(UV * vec2(44.0, 16.0));
	vec2 centered = (px + vec2(0.5)) / vec2(44.0, 16.0) - vec2(0.5);
	vec2 ell = centered * vec2(2.08, 2.35);
	float r = length(ell);
	float band = abs(r - 0.84);
	if (band > 0.24) {
		discard;
	}

	float ang = atan(ell.y, ell.x);
	float front_factor = smoothstep(-0.35, 0.45, ell.y);
	float beads = step(0.15, sin(ang * 12.0 + phase * 8.0));
	float core_line = step(band, 0.10);
	float glow_line = smoothstep(0.24, 0.08, band);

	vec3 hot_white = vec3(1.0, 0.99, 0.90);
	vec3 rgb = mix(ring_tint.rgb, hot_white, core_line * (0.55 + 0.45 * beads));
	float alpha = (core_line * (0.65 + 0.35 * beads) + glow_line * 0.42) * mix(0.32, 1.0, front_factor);
	COLOR = vec4(rgb * v_modulate.rgb, clamp(alpha, 0.0, 1.0) * v_modulate.a * ring_tint.a);
}
